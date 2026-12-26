//
//  CALayer+ShownValueTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/29/26.
//  Copyright © 2024 Honghao Zhang.
//
//  MIT License
//
//  Copyright (c) 2024 Honghao Zhang (github.com/honghaoz)
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to
//  deal in the Software without restriction, including without limitation the
//  rights to use, copy, modify, merge, publish, distribute, sublicense, and/or
//  sell copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
//  FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS
//  IN THE SOFTWARE.
//

import QuartzCore

import ChouTiTest

@_spi(Private) @testable import ComposeUI

class CALayer_ShownValueTests: XCTestCase {

  private let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
  private let blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)

  // MARK: - Model Value

  func test_shownValue_nothingAnimating_isTheModelValue() throws {
    // given: a layer with model values and nothing animating
    let layer = CALayer()
    layer.opacity = 0.3
    layer.cornerRadius = 5
    layer.backgroundColor = red
    layer.shadowPath = CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil)
    layer.zPosition = 2

    // then: each key path shows its model value, and a layer without a background color shows none
    expect(layer.shownValue(forKeyPath: "opacity") as? Float) == 0.3
    expect(layer.shownValue(forKeyPath: "cornerRadius") as? CGFloat) == 5
    expect(layer.shownValue(forKeyPath: "backgroundColor") as AnyObject) === red
    expect(layer.shownValue(forKeyPath: "shadowPath") as AnyObject) === layer.shadowPath
    expect(layer.shownValue(forKeyPath: "zPosition") as? CGFloat) == 2
    expect(CALayer().shownValue(forKeyPath: "backgroundColor")) == nil
  }

  func test_shownValue_otherKeyPathsAnimating_isTheModelValue() {
    // given: a red layer whose position animates, directly and in a group
    let layer = TimeConversionCountingLayer()
    layer.backgroundColor = red
    layer.add(animation(keyPath: "position", from: CGPoint(x: 0, y: 0), to: CGPoint(x: 10, y: 10)), forKey: "position")
    layer.add(group(of: [CABasicAnimation(keyPath: "position")]), forKey: "group-move")

    // when: reading the background color
    let shown = AnimationClock.sharingTime(at: 1000.5) {
      layer.shownValue(forKeyPath: "backgroundColor")
    }

    // then: it's the model color, read without converting the clock's time to the layer's
    expect(shown as AnyObject) === red
    expect(layer.timeConversionCount) == 0
  }

  func test_shownValue_readsTheClocksTime() throws {
    // given: a layer whose border width animates from 0 to 20 over two seconds, from 1000
    let layer = TimeConversionCountingLayer()
    layer.add(animation(keyPath: "borderWidth", from: 0.0, to: 20.0), forKey: "borderWidth")

    // when: reading the border width with the clock at 1000.5
    let shown = AnimationClock.sharingTime(at: 1000.5) {
      layer.shownValue(forKeyPath: "borderWidth")
    }

    // then: it's a quarter of the way, with the clock's time converted to the layer's once
    expect(shown as? Double) == 5
    expect(layer.timeConversionCount) == 1
  }

  func test_shownValue_atTime() throws {
    // given: a layer whose border width animates from 0 to 20 over two seconds, from 1000, and whose position doesn't
    let layer = TimeConversionCountingLayer()
    layer.position = CGPoint(x: 3, y: 4)
    layer.add(animation(keyPath: "borderWidth", from: 0.0, to: 20.0), forKey: "borderWidth")

    // when: reading them at 1001.5, while the clock is at 1000.5
    let (borderWidth, position) = AnimationClock.sharingTime(at: 1000.5) {
      (layer.shownValue(forKeyPath: "borderWidth", at: 1001.5), layer.shownValue(forKeyPath: "position", at: 1001.5))
    }

    // then: the border width is three quarters of the way at the given time, without the clock's time, and the
    // position is the model value
    expect(borderWidth as? Double) == 15
    expect(position as? CGPoint) == CGPoint(x: 3, y: 4)
    expect(layer.timeConversionCount) == 0
  }

  // MARK: - Clamped Numbers

  func test_shownValue_opacity_isTheModelsType() throws {
    for keyPath in ["opacity", "shadowOpacity"] {
      // given: a layer whose opacity animates from 0.2 to 1 over two seconds, from 1000
      let layer = CALayer()
      layer.add(animation(keyPath: keyPath, from: 0.2, to: 1.0), forKey: keyPath)

      // when: reading the opacity at 1000.5
      let shown = AnimationClock.sharingTime(at: 1000.5) {
        layer.shownValue(forKeyPath: keyPath)
      }

      // then: it's a quarter of the way, as the property's Float
      expect(try unwrap(shown as? Float, keyPath)).to(beApproximatelyEqual(to: 0.4, within: 1e-6))
    }
  }

  func test_shownValue_opacity_clampsAfterEachAnimation() throws {
    // given: a layer at 0.5 with two additive opacity animations, from 0.8 and from -0.3 to 0, over two seconds
    let layer = CALayer()
    layer.opacity = 0.5
    layer.add(animation(keyPath: "opacity", from: 0.8, to: 0.0, isAdditive: true), forKey: "opacity")
    layer.add(animation(keyPath: "opacity", from: -0.3, to: 0.0, isAdditive: true), forKey: "opacity-1")

    // when: reading the opacity a quarter of the way
    let shown = AnimationClock.sharingTime(at: 1000.5) {
      layer.shownValue(forKeyPath: "opacity")
    }

    // then: the first animation takes it to 1.1, clamped to 1 as the render server does, and the second to 0.775,
    // instead of the unclamped sum 0.875
    expect(try unwrap(shown as? Float)).to(beApproximatelyEqual(to: 0.775, within: 1e-6))
  }

  func test_shownValue_cornerRadius_clampsAtZeroAfterEachAnimation() throws {
    // given: a layer with a corner radius of 2 and two additive animations, from -4 and from 2 to 0, beginning at 1000.5
    let layer = CALayer()
    layer.cornerRadius = 2
    layer.add(animation(keyPath: "cornerRadius", from: -4.0, to: 0.0, beginTime: 1000.5, isAdditive: true), forKey: "cornerRadius")
    layer.add(animation(keyPath: "cornerRadius", from: 2.0, to: 0.0, beginTime: 1000.5, isAdditive: true), forKey: "cornerRadius-1")

    // when: reading the corner radius as they begin
    let shown = AnimationClock.sharingTime(at: 1000.5) {
      layer.shownValue(forKeyPath: "cornerRadius")
    }

    // then: the first animation takes it to -2, clamped to 0 as the render server does, and the second to 2, as the
    // property's CGFloat, instead of the unclamped sum 0
    expect(shown as? CGFloat) == 2
  }

  func test_shownValue_clampedNumber_animationNotShowing_isTheModelValue() throws {
    // given: a layer at 0.3 whose opacity animation to 1 begins at 1001, without a backwards fill
    let layer = CALayer()
    layer.opacity = 0.3
    let opacityAnimation = animation(keyPath: "opacity", from: 0.0, to: 1.0, beginTime: 1001)
    opacityAnimation.fillMode = .removed
    layer.add(opacityAnimation, forKey: "opacity")

    // when: reading the opacity at 1000.5
    let shown = AnimationClock.sharingTime(at: 1000.5) {
      layer.shownValue(forKeyPath: "opacity")
    }

    // then: the animation doesn't show yet, so it's the model opacity
    expect(shown as? Float) == 0.3
  }

  // MARK: - Values

  func test_shownValue_color_interpolates() throws {
    // given: a layer whose background color animates from red to blue over two seconds, from 1000
    let layer = CALayer()
    layer.add(animation(keyPath: "backgroundColor", from: red, to: blue), forKey: "backgroundColor")

    // when: reading the background color a quarter of the way
    let shown = AnimationClock.sharingTime(at: 1000.5) {
      layer.shownValue(forKeyPath: "backgroundColor")
    }

    // then: it's a quarter of the way, see `AnimationInterpolation`
    try expectExtendedSRGBComponents(of: colorValue(shown), toBe: [0.75, 0, 0.25, 1])
  }

  func test_shownValue_additiveAndNonAdditiveAnimations_composeInOrder() throws {
    // given: a layer at (100, 100) whose position animates additively from (-40, 20) to (0, 0), and a layer whose
    // shadow radius animates additively from 4 to 0 under a non-additive animation from 2 to 10, over two seconds
    let pointLayer = CALayer()
    pointLayer.position = CGPoint(x: 100, y: 100)
    pointLayer.add(animation(keyPath: "position", from: CGPoint(x: -40, y: 20), to: CGPoint.zero, isAdditive: true), forKey: "position")
    let radiusLayer = CALayer()
    radiusLayer.shadowRadius = 10
    radiusLayer.add(animation(keyPath: "shadowRadius", from: 4.0, to: 0.0, isAdditive: true), forKey: "shadowRadius")
    radiusLayer.add(animation(keyPath: "shadowRadius", from: 2.0, to: 10.0), forKey: "shadowRadius-1")

    // when: reading them a quarter of the way
    let shown = AnimationClock.sharingTime(at: 1000.5) {
      (pointLayer.shownValue(forKeyPath: "position"), radiusLayer.shownValue(forKeyPath: "shadowRadius"))
    }

    // then: the additive animation adds to the model value, and the non-additive one replaces what's below it
    expect(shown.0 as? CGPoint) == CGPoint(x: 70, y: 115)
    expect(shown.1 as? Double) == 4
  }

  func test_shownValue_sizeAnimationAddedWithoutABeginTime_coversTheRunningResize() throws {
    // given: a layer 40% through a resize from 100 to 300 points wide
    let timeline = CALayer()
    timeline.speed = 0
    timeline.timeOffset = 10
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 10)
    timeline.addSublayer(layer)
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 300, height: 10), timing: .linear(duration: 1))
    timeline.timeOffset = 10.4

    // when: adding the app's own animation from 300 to 500, without a begin time
    layer.add(animation(keyPath: "bounds.size", from: CGSize(width: 300, height: 10), to: CGSize(width: 500, height: 10), beginTime: 0), forKey: "own")

    // then: the layer shows the start of that animation
    expect(layer.shownValue(forKeyPath: "bounds.size") as? CGSize) == CGSize(width: 300, height: 10)
  }

  func test_shownValue_animationBeginningNow_isItsFromValue() throws {
    // given: a layer whose background color animation from red to blue begins at 1000.5
    let layer = CALayer()
    layer.add(animation(keyPath: "backgroundColor", from: red, to: blue, beginTime: 1000.5), forKey: "backgroundColor")

    // when: reading the background color at 1000.5
    let shown = AnimationClock.sharingTime(at: 1000.5) {
      layer.shownValue(forKeyPath: "backgroundColor")
    }

    // then: it's the from color itself
    expect(shown as AnyObject) === red
  }

  func test_shownValue_animationOnALayerPausedAtZero_followsTheTimeline() throws {
    // given: a hosted layer paused at zero, with a committed animation from 0 to 1 over two seconds
    let testWindow = TestWindow()
    let layer = CALayer()
    layer.speed = 0
    testWindow.layer.addSublayer(layer)
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0
    animation.toValue = 1
    animation.duration = 2
    layer.add(animation, forKey: "opacity")
    CATransaction.flush()

    // when: moving its timeline to one second
    layer.timeOffset = 1
    CATransaction.flush()

    // then: it's halfway, as Core Animation has it
    expect(layer.shownValue(forKeyPath: "opacity") as? Float) == 0.5
    expect(layer.presentation()?.opacity) == 0.5
  }

  func test_shownValue_delayedAnimationThatIsNotCommitted_coversTheRunningOne() throws {
    // given: a layer with an animation that is in flight, and one that UIKit delays by half a second from the commit, which
    // shows its from value until then
    let layer = CALayer()
    layer.add(animation(keyPath: "opacity", from: 0.0, to: 0.4), forKey: "z")
    let delayed = animation(keyPath: "opacity", from: 0.9, to: 1.0, beginTime: 0.5)
    delayed.setValue("relative", forKey: "beginTimeMode")
    layer.add(delayed, forKey: "a")

    // then: the delayed one begins last, so it covers the other
    expect(layer.shownValue(forKeyPath: "opacity", at: 1001) as? Float) == 0.9
  }

  func test_shownValue_withoutAToValue_endsAtTheModelValue() throws {
    // given: a layer with animations over two seconds that only have a from value
    let layer = CALayer()
    layer.opacity = 0.5
    layer.shadowOffset = CGSize(width: 10, height: 20)
    layer.add(animation(keyPath: "opacity", from: 1.0, to: nil), forKey: "opacity")
    layer.add(animation(keyPath: "shadowOffset", from: CGSize.zero, to: nil), forKey: "shadowOffset")

    // then: halfway, they're between the from value and the model value
    expect(layer.shownValue(forKeyPath: "opacity", at: 1001) as? Float) == 0.75
    expect(layer.shownValue(forKeyPath: "shadowOffset", at: 1001) as? CGSize) == CGSize(width: 5, height: 10)
  }

  #if canImport(AppKit)
  func test_shownValue_withoutAToValue_matchesWhatRenders() throws {
    let cases: [(name: String, animations: [CABasicAnimation])] = [
      ("alone", [animation(keyPath: "opacity", from: 0.1, to: nil)]),
      ("additive", [animation(keyPath: "opacity", from: 0.1, to: nil, isAdditive: true)]),
      ("over another animation", [animation(keyPath: "opacity", from: 0.9, to: 0.9), animation(keyPath: "opacity", from: 0.1, to: nil)]),
    ]
    for (name, animations) in cases {
      // given: a rendered white layer at 0.4, with animations over two seconds from 1000
      let renderer = try PausedLayerRenderer(time: 999)
      let layer = renderer.layer
      layer.disableActions(for: "opacity") {
        layer.opacity = 0.4
      }
      for (index, animation) in animations.enumerated() {
        layer.add(animation, forKey: "\(index)")
      }

      for time in [1000.2, 1001, 1001.8] {
        // when: moving the timeline
        renderer.move(to: time)

        // then: the opacity is the one that renders
        let shown = try (layer.shownValue(forKeyPath: "opacity", at: time) as? Float).unwrap()
        expect(renderer.renderedOpacity(), "\(name) at \(time)").to(beApproximatelyEqual(to: Double(shown), within: 0.01))
      }
    }
  }
  #endif

  func test_shownValue_endedAnimation_showsItsToValueOnlyWhenKeptWithAForwardsFill() throws {
    let cases: [(name: String, isRemovedOnCompletion: Bool, fillMode: CAMediaTimingFillMode, shown: CGColor)] = [
      ("removed on completion", true, .both, red),
      ("kept with a forwards fill", false, .forwards, blue),
      ("kept with a backwards fill", false, .backwards, red),
    ]
    for testCase in cases {
      // given: a red layer whose background color animation to blue ended at 999
      let layer = CALayer()
      layer.backgroundColor = red
      let colorAnimation = animation(keyPath: "backgroundColor", from: CGColor(gray: 0, alpha: 1), to: blue, beginTime: 997)
      colorAnimation.isRemovedOnCompletion = testCase.isRemovedOnCompletion
      colorAnimation.fillMode = testCase.fillMode
      layer.add(colorAnimation, forKey: "backgroundColor")

      // when: reading the background color at 1000.5
      let shown = AnimationClock.sharingTime(at: 1000.5) {
        layer.shownValue(forKeyPath: "backgroundColor")
      }

      // then: a kept animation with a forwards fill shows its to color itself, and the others the model color
      expect(shown as AnyObject, testCase.name) === testCase.shown
    }
  }

  func test_shownValue_animationWithoutADuration_evaluatesWithTheDurationCoreAnimationGivesIt() throws {
    let cases: [(name: String, transactionDuration: TimeInterval?, shown: Double)] = [
      ("the default duration", nil, 5),
      ("the transaction's animation duration", 1, 1.25),
      ("a zero transaction duration, which drops the animation", 0, 20),
    ]
    for testCase in cases {
      // given: a layer with a border width of 20, and a linear animation of it from 0 to 10 from 1000 without a
      // duration, added in a fresh transaction, since one an earlier test left open could carry its own duration
      CATransaction.flush()
      let layer = CALayer()
      layer.borderWidth = 20
      let borderAnimation = CABasicAnimation(keyPath: "borderWidth")
      borderAnimation.fromValue = 0.0
      borderAnimation.toValue = 10.0
      borderAnimation.beginTime = 1000
      CATransaction.begin()
      if let duration = testCase.transactionDuration {
        CATransaction.setAnimationDuration(duration)
      }
      layer.add(borderAnimation, forKey: "borderWidth")
      CATransaction.commit()

      // when: reading the border width at 1000.125
      let shown = AnimationClock.sharingTime(at: 1000.125) {
        layer.shownValue(forKeyPath: "borderWidth")
      }

      // then: Core Animation gave the animation the transaction's animation duration, 0.25 s by default, which it's
      // evaluated with instead of being skipped as ended, and a zero one drops the animation, leaving the model value
      expect(try unwrap((shown as? NSNumber)?.doubleValue, testCase.name), testCase.name) == testCase.shown
    }
  }

  func test_shownValue_scheduledAnimation_showsItsFromValueOnlyWithABackwardsFill() throws {
    let cases: [(fillMode: CAMediaTimingFillMode, shown: CGColor)] = [
      (.removed, red),
      (.backwards, CGColor(gray: 0, alpha: 1)),
    ]
    for testCase in cases {
      // given: a red layer whose background color animation to blue begins at 1001
      let layer = CALayer()
      layer.backgroundColor = red
      let colorAnimation = animation(keyPath: "backgroundColor", from: testCase.shown, to: blue, beginTime: 1001)
      colorAnimation.fillMode = testCase.fillMode
      layer.add(colorAnimation, forKey: "backgroundColor")

      // when: reading the background color at 1000.5
      let shown = AnimationClock.sharingTime(at: 1000.5) {
        layer.shownValue(forKeyPath: "backgroundColor")
      }

      // then: with a backwards fill it's the from color, and without one the model color
      expect(shown as AnyObject, "\(testCase.fillMode)") === testCase.shown
    }
  }

  func test_shownValue_animationNotShowing_isSkippedWhateverItsValuesOrTiming() throws {
    for keyPath in ["borderWidth", "opacity"] {
      let laterToOnlyAnimation = animation(keyPath: keyPath, from: nil, to: 1.0, beginTime: 1001)
      laterToOnlyAnimation.fillMode = .removed
      let endedToOnlyAnimation = animation(keyPath: keyPath, from: nil, to: 1.0, beginTime: 997)
      let laterKeyframeAnimation = CAKeyframeAnimation(keyPath: keyPath)
      laterKeyframeAnimation.values = [0.0, 1.0]
      laterKeyframeAnimation.beginTime = 1001
      laterKeyframeAnimation.duration = 2
      func laterAnimation(_ configure: (CABasicAnimation) -> Void) -> CABasicAnimation {
        let animation = animation(keyPath: keyPath, from: 0.0, to: 1.0, beginTime: 1001)
        animation.fillMode = .removed
        configure(animation)
        return animation
      }

      let cases: [(name: String, animation: CAAnimation)] = [
        ("a to-only animation that begins later", laterToOnlyAnimation),
        ("a to-only animation that has ended", endedToOnlyAnimation),
        ("a keyframe animation that begins later", laterKeyframeAnimation),
        ("a repeating animation that begins later", laterAnimation { $0.repeatCount = 2 }),
        ("an animation repeating for a duration that begins later", laterAnimation { $0.repeatDuration = 4 }),
        ("an autoreversing animation that begins later", laterAnimation { $0.autoreverses = true }),
        ("an animation with a time offset that begins later", laterAnimation { $0.timeOffset = 0.5 }),
        ("a reversed animation that begins later", laterAnimation { $0.speed = -1 }),
        ("a paused animation that begins later", laterAnimation { $0.speed = 0 }),
      ]
      for testCase in cases {
        // given: a layer at 0.25, raised by an additive animation of 0.5 over two seconds from 1000, with an animation
        // that can't be evaluated and doesn't show at 1000.5, as it begins later without a backwards fill or has ended
        let layer = CALayer()
        layer.borderWidth = 0.25
        layer.opacity = 0.25
        layer.add(animation(keyPath: keyPath, from: 0.0, to: 0.5, isAdditive: true), forKey: "raise")
        layer.add(testCase.animation, forKey: "unevaluable")

        // when: reading the key path at 1000.5
        let shown = AnimationClock.sharingTime(at: 1000.5) {
          layer.shownValue(forKeyPath: keyPath)
        }

        // then: the animation that doesn't show is skipped, so the model value is raised by a quarter of 0.5
        let description = "\(testCase.name) of \(keyPath)"
        expect(try unwrap((shown as? NSNumber)?.doubleValue, description), description) == 0.375
      }
    }
  }

  // MARK: - Keyframes

  func test_shownValue_keyframes_linear_interpolatesBetweenKeyframes() throws {
    let cases: [(name: String, keyTimes: [NSNumber]?, shown: [(time: TimeInterval, value: Double)])] = [
      ("spread evenly", nil, [(1000.5, 5), (1001, 10), (1001.5, 20)]),
      ("at key times", [0, 0.25, 1], [(1000.25, 5), (1000.5, 10), (1001.25, 20)]),
    ]
    for testCase in cases {
      // given: a layer whose border width animates through 0, 10 and 30 over two seconds, from 1000
      let layer = CALayer()
      layer.add(keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: testCase.keyTimes), forKey: "borderWidth")

      for shown in testCase.shown {
        // when: reading the border width between two keyframes, or at one
        let borderWidth = layer.shownValue(forKeyPath: "borderWidth", at: shown.time)

        // then: it's as far between the two values as the time is between their key times
        let description = "\(testCase.name) at \(shown.time)"
        expect(try unwrap((borderWidth as? NSNumber)?.doubleValue, description), description) == shown.value
      }
    }
  }

  func test_shownValue_keyframes_discrete_showsEachValueUntilTheNext() throws {
    let cases: [(name: String, keyTimes: [NSNumber]?, shown: [(time: TimeInterval, value: Double)])] = [
      ("spread evenly", nil, [(1000.5, 0), (1001, 10), (1001.5, 30)]),
      ("at key times", [0, 0.25, 0.75, 1], [(1000.25, 0), (1000.5, 10), (1001.25, 10), (1001.5, 30)]),
    ]
    for testCase in cases {
      // given: a layer whose border width steps through 0, 10 and 30 over two seconds, from 1000, with timing functions
      // for its keyframes
      let layer = CALayer()
      let animation = keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: testCase.keyTimes, calculationMode: .discrete)
      animation.timingFunctions = [CAMediaTimingFunction(name: .easeIn), CAMediaTimingFunction(name: .easeIn), CAMediaTimingFunction(name: .easeIn)]
      layer.add(animation, forKey: "borderWidth")

      for shown in testCase.shown {
        // when: reading the border width within a value's time, or as it begins
        let borderWidth = layer.shownValue(forKeyPath: "borderWidth", at: shown.time)

        // then: it's the value itself, whatever the keyframes' timing functions
        let description = "\(testCase.name) at \(shown.time)"
        expect(try unwrap((borderWidth as? NSNumber)?.doubleValue, description), description) == shown.value
      }
    }
  }

  func test_shownValue_keyframes_timingFunctions() throws {
    let easeIn = CAMediaTimingFunction(name: .easeIn)
    let easeOut = CAMediaTimingFunction(name: .easeOut)
    // a curve that dips below 0 at first and goes past 1 before it ends
    let overshoot = CAMediaTimingFunction(controlPoints: 0.3, -0.5, 0.7, 1.5)
    // a curve that goes further below 0 and past 1 than an index can hold
    let hugeOvershoot = CAMediaTimingFunction(controlPoints: 0.3, -1e20, 0.7, 1e20)
    let cases: [(name: String, timingFunction: CAMediaTimingFunction?, timingFunctions: [CAMediaTimingFunction]?, shown: [(time: TimeInterval, value: Double)])] = [
      ("each keyframe's", nil, [easeIn, easeOut], [(1000.5, 10 * easeIn.solveForInput(0.5)), (1001.5, 10 + 20 * easeOut.solveForInput(0.5))]),
      ("fewer than keyframes", nil, [easeIn], [(1000.5, 10 * easeIn.solveForInput(0.5)), (1001.5, 20)]),
      ("more than keyframes", nil, [easeIn, easeOut, easeIn], [(1000.5, 10 * easeIn.solveForInput(0.5)), (1001.5, 10 + 20 * easeOut.solveForInput(0.5))]),
      ("the animation's", easeIn, nil, [(1001, 20 * easeIn.solveForInput(0.5)), (1001.5, 10 + 20 * (2 * easeIn.solveForInput(0.75) - 1))]),
      (
        "the animation's and each keyframe's",
        easeIn,
        [easeIn, easeOut],
        [(1001, 10 * easeIn.solveForInput(2 * easeIn.solveForInput(0.5))), (1001.5, 10 + 20 * easeOut.solveForInput(2 * easeIn.solveForInput(0.75) - 1))]
      ),
      ("the animation's past its ends", overshoot, nil, [(1000.2, 0), (1001, 10), (1001.8, 30)]),
      ("the animation's far past its ends", hugeOvershoot, nil, [(1000.6, 0), (1001.4, 30)]),
      ("each keyframe's past its ends", nil, [overshoot, overshoot], [(1000.1, 10 * overshoot.solveForInput(0.1)), (1001.9, 10 + 20 * overshoot.solveForInput(0.9))]),
    ]
    for testCase in cases {
      // given: a layer whose border width animates through 0, 10 and 30 over two seconds, from 1000, with timing functions
      let layer = CALayer()
      let animation = keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0])
      animation.timingFunction = testCase.timingFunction
      animation.timingFunctions = testCase.timingFunctions
      layer.add(animation, forKey: "borderWidth")

      for shown in testCase.shown {
        // when: reading the border width
        let borderWidth = layer.shownValue(forKeyPath: "borderWidth", at: shown.time)

        // then: the animation's timing function maps the time, kept within the duration, and a keyframe's paces the way
        // to the next keyframe, past the two values where it goes past its ends, and linearly without one
        let description = "\(testCase.name) at \(shown.time)"
        expect(try unwrap((borderWidth as? NSNumber)?.doubleValue, description), description).to(beApproximatelyEqual(to: shown.value, within: 1e-9))
      }
    }

    // then: the curve goes past its ends at the times read, so they tell a clamped value from one that isn't
    expect(overshoot.solveForInput(0.1)) < -0.01
    expect(overshoot.solveForInput(0.9)) > 1.01
  }

  func test_shownValue_keyframes_timingFunctionThatIsNotFinite_doesNotTrap() {
    // a curve with control points that aren't finite, which gives no number between its ends
    let notFinite = CAMediaTimingFunction(controlPoints: 0.3, -.infinity, 0.7, .infinity)
    let cases: [(name: String, keyTimes: [NSNumber]?, calculationMode: CAAnimationCalculationMode, timingFunction: CAMediaTimingFunction?, timingFunctions: [CAMediaTimingFunction]?)] = [
      ("the animation's", nil, .linear, notFinite, nil),
      ("the animation's, discrete", nil, .discrete, notFinite, nil),
      ("the animation's, at key times", [0, 0.5, 1], .linear, notFinite, nil),
      ("the animation's, discrete at key times", [0, 0.3, 0.6, 1], .discrete, notFinite, nil),
      ("each keyframe's", nil, .linear, nil, [notFinite, notFinite]),
    ]
    for testCase in cases {
      // given: a layer whose border width animates through 0, 10 and 30 over two seconds, from 1000, with a timing
      // function that isn't finite, which isn't supported
      let layer = CALayer()
      let animation = keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: testCase.keyTimes, calculationMode: testCase.calculationMode)
      animation.timingFunction = testCase.timingFunction
      animation.timingFunctions = testCase.timingFunctions
      layer.add(animation, forKey: "borderWidth")

      // then: reading the border width doesn't trap, whatever the value is
      _ = layer.shownValue(forKeyPath: "borderWidth", at: 1000.5)
    }
  }

  func test_shownValue_keyframes_equalKeyTimes_jumpToTheNextValue() throws {
    let cases: [(name: String, values: [Double], keyTimes: [NSNumber], calculationMode: CAAnimationCalculationMode, shown: [(time: TimeInterval, value: Double)])] = [
      ("in between", [0, 10, 30, 60], [0, 0.5, 0.5, 1], .linear, [(1000.5, 5), (1001, 30), (1001.5, 45)]),
      ("at the start", [5, 10, 30], [0, 0, 1], .linear, [(999, 10), (1000, 10), (1001, 20)]),
      ("several at the start", [0, 10, 30, 60], [0, 0, 0, 1], .linear, [(999, 30), (1000, 30), (1001, 45)]),
      ("at the end", [5, 10, 30], [0, 1, 1], .linear, [(1000, 5), (1001, 7.5), (1001.5, 8.75)]),
      ("in between, discrete", [0, 10, 30], [0, 0.5, 0.5, 1], .discrete, [(1000.5, 0), (1001, 30), (1001.5, 30)]),
      ("at the start, discrete", [0, 10, 30], [0, 0, 0.5, 1], .discrete, [(999, 10), (1000, 10), (1001, 30)]),
    ]
    for testCase in cases {
      // given: a layer whose border width animates through values, some of them at the same key time, over two seconds
      // from 1000
      let layer = CALayer()
      layer.add(keyframes(keyPath: "borderWidth", values: testCase.values, keyTimes: testCase.keyTimes, calculationMode: testCase.calculationMode), forKey: "borderWidth")

      for shown in testCase.shown {
        // when: reading the border width before, at and after the key time
        let borderWidth = layer.shownValue(forKeyPath: "borderWidth", at: shown.time)

        // then: it jumps to the last of the values at the key time, which the start begins with, while the end comes
        // before any of its values but the first shows, as Core Animation shows them
        let description = "\(testCase.name) at \(shown.time)"
        expect(try unwrap((borderWidth as? NSNumber)?.doubleValue, description), description) == shown.value
      }
    }
  }

  func test_shownValue_keyframes_fewerThanTwoValues_showNothing() throws {
    let cases: [(name: String, values: [Any]?, keyTimes: [NSNumber]?, calculationMode: CAAnimationCalculationMode)] = [
      ("no values", nil, nil, .linear),
      ("an empty array of values", [], nil, .linear),
      ("one value", [7.0], nil, .linear),
      ("one value at a key time", [7.0], [0], .linear),
      ("one discrete value", [7.0], nil, .discrete),
      ("one discrete value between key times", [7.0], [0, 1], .discrete),
    ]
    for testCase in cases {
      // given: a layer with a border width of 4, raised by an additive animation of 2 over two seconds from 1000, with
      // a keyframe animation of fewer than two values
      let layer = CALayer()
      layer.borderWidth = 4
      layer.add(animation(keyPath: "borderWidth", from: 0.0, to: 2.0, isAdditive: true), forKey: "raise")
      layer.add(keyframes(keyPath: "borderWidth", values: testCase.values, keyTimes: testCase.keyTimes, calculationMode: testCase.calculationMode), forKey: "keyframes")

      // when: reading the border width at 1000.5
      let shown = layer.shownValue(forKeyPath: "borderWidth", at: 1000.5)

      // then: the keyframe animation shows nothing, as in Core Animation, so the model value is raised by a quarter of 2
      expect(try unwrap((shown as? NSNumber)?.doubleValue, testCase.name), testCase.name) == 4.5
    }
  }

  func test_shownValue_keyframes_showWhileTheAnimationShows() throws {
    let cases: [(name: String, beginTime: TimeInterval, fillMode: CAMediaTimingFillMode, speed: Float, isRemovedOnCompletion: Bool, time: TimeInterval, shown: Double)] = [
      ("before it begins, with a backwards fill", 1001, .both, 1, true, 1000.5, 0),
      ("before it begins, without a backwards fill", 1001, .removed, 1, true, 1000.5, 4),
      ("waiting for the commit to begin", 0, .both, 1, true, 1000.5, 0),
      ("waiting for the commit to begin, at a negative time, without a backwards fill", 0, .removed, 1, true, -5, 0),
      ("as it begins", 1000, .both, 1, true, 1000, 0),
      ("at twice the speed", 1000, .both, 2, true, 1000.75, 20),
      ("once it has ended, kept with a forwards fill", 1000, .both, 1, false, 1002.5, 30),
      ("once it has ended, kept without a forwards fill", 1000, .backwards, 1, false, 1002.5, 4),
      ("once it has ended, removed on completion", 1000, .both, 1, true, 1002.5, 4),
    ]
    for testCase in cases {
      // given: a layer with a border width of 4, and a keyframe animation of it through 0, 10 and 30 over two seconds
      let layer = CALayer()
      layer.borderWidth = 4
      let animation = keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], beginTime: testCase.beginTime)
      animation.fillMode = testCase.fillMode
      animation.speed = testCase.speed
      animation.isRemovedOnCompletion = testCase.isRemovedOnCompletion

      // when: reading the border width
      let shown = layer.shownValue(forKeyPath: "borderWidth", animations: [.direct(animation)], at: testCase.time)

      // then: the animation shows its first value until it begins with a backwards fill, its last value once it has
      // ended when it's kept with a forwards fill, and otherwise the layer shows its model value
      expect(try unwrap((shown as? NSNumber)?.doubleValue, testCase.name), testCase.name) == testCase.shown
    }
  }

  func test_shownValue_keyframes_composeWithOtherAnimations() throws {
    // given: a layer at (100, 100) with an additive keyframe animation of its position, and a layer with a shadow radius
    // of 10 with an additive keyframe animation under a discrete one, over two seconds from 1000
    let pointLayer = CALayer()
    pointLayer.position = CGPoint(x: 100, y: 100)
    pointLayer.add(keyframes(keyPath: "position", values: [CGPoint(x: -40, y: 20), CGPoint(x: -20, y: 20), CGPoint.zero], isAdditive: true), forKey: "position")
    let radiusLayer = CALayer()
    radiusLayer.shadowRadius = 10
    radiusLayer.add(keyframes(keyPath: "shadowRadius", values: [4.0, 2.0, 0.0], isAdditive: true), forKey: "shadowRadius")
    radiusLayer.add(keyframes(keyPath: "shadowRadius", values: [2.0, 6.0], calculationMode: .discrete, isAdditive: true), forKey: "shadowRadius-1")
    radiusLayer.add(animation(keyPath: "shadowRadius", from: 1.0, to: 0.0, isAdditive: true), forKey: "shadowRadius-2")

    // when: reading them a quarter of the way
    let position = pointLayer.shownValue(forKeyPath: "position", at: 1000.5)
    let shadowRadius = radiusLayer.shownValue(forKeyPath: "shadowRadius", at: 1000.5)

    // then: each additive animation adds the value it shows to the value below it
    expect(position as? CGPoint) == CGPoint(x: 70, y: 120)
    expect(shadowRadius as? Double) == 15.75
  }

  func test_shownValue_keyframes_clampedNumbers() throws {
    // given: a layer whose opacity holds 0.2 for half a second, then eases out to 1 over a second and a half, from 1000,
    // and a layer at 0.5 with two additive keyframe animations of its opacity, through 0.8 and -0.3 to 0
    let easeOut = CAMediaTimingFunction(name: .easeOut)
    let fadeLayer = CALayer()
    let fade = keyframes(keyPath: "opacity", values: [0.2, 0.2, 1.0], keyTimes: [0, 0.25, 1])
    fade.timingFunctions = [CAMediaTimingFunction(name: .linear), easeOut]
    fadeLayer.add(fade, forKey: "opacity")
    let stackLayer = CALayer()
    stackLayer.opacity = 0.5
    stackLayer.add(keyframes(keyPath: "opacity", values: [0.8, 0.8, 0.0], keyTimes: [0, 0.5, 1], isAdditive: true), forKey: "opacity")
    stackLayer.add(keyframes(keyPath: "opacity", values: [-0.3, -0.3, 0.0], keyTimes: [0, 0.5, 1], isAdditive: true), forKey: "opacity-1")

    // when: reading the opacities
    let held = AnimationClock.sharingTime(at: 1000.25) {
      fadeLayer.shownOpacity(forKeyPath: "opacity")
    }
    let fading = AnimationClock.sharingTime(at: 1001.25) {
      fadeLayer.shownOpacity(forKeyPath: "opacity")
    }
    let stacked = stackLayer.shownValue(forKeyPath: "opacity", at: 1000.5)

    // then: the fade holds its first value, then eases to its last one, as the property's Float, and the stack is
    // clamped to [0, 1] after each animation, as the render server clamps it, instead of the unclamped sum 1
    expect(held) == 0.2
    expect(try unwrap(fading)).to(beApproximatelyEqual(to: Float(0.2 + 0.8 * easeOut.solveForInput(0.5)), within: 1e-6))
    expect(try unwrap(stacked as? Float)).to(beApproximatelyEqual(to: 0.7, within: 1e-6))
  }

  func test_shownValue_keyframes_interpolateValuesOfEachKind() throws {
    // given: a layer whose background color, shadow path and transform animate through keyframes over two seconds, from
    // 1000
    let layer = CALayer()
    let green = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)
    func rect(width: CGFloat) -> CGPath {
      CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 100), transform: nil)
    }
    let offsets: [CGFloat] = [0, 100, 300]
    let transforms = offsets.map { NSValue(caTransform3D: CATransform3DMakeTranslation($0, 0, 0)) }
    layer.add(keyframes(keyPath: "backgroundColor", values: [red, blue, green]), forKey: "backgroundColor")
    layer.add(keyframes(keyPath: "shadowPath", values: [rect(width: 100), rect(width: 200), rect(width: 400)]), forKey: "shadowPath")
    layer.add(keyframes(keyPath: "transform", values: transforms), forKey: "transform")

    // when: reading them three quarters of the way, and the color at the second keyframe
    let shown = AnimationClock.sharingTime(at: 1001.5) {
      (color: layer.shownColor(forKeyPath: "backgroundColor"), path: layer.shownPath(forKeyPath: "shadowPath"), transform: layer.shownValue(forKeyPath: "transform"))
    }
    let colorAtKeyframe = layer.shownValue(forKeyPath: "backgroundColor", at: 1001)

    // then: they're halfway between the second and the third keyframes, see `AnimationInterpolation`, and the color at
    // the keyframe is the keyframe's color itself
    try expectExtendedSRGBComponents(of: unwrap(shown.color), toBe: [0, 0.5, 0.5, 1])
    expect(try PathPoints(unwrap(shown.path))) == PathPoints(rect(width: 300))
    expect(try unwrap(shown.transform as? CATransform3D).m41).to(beApproximatelyEqual(to: 200, within: 1e-9))
    expect(colorAtKeyframe as AnyObject) === blue
  }

  // MARK: - Typed Values

  func test_shownColorPathAndOpacity() throws {
    // given: a layer whose background color, shadow path and shadow opacity animate over two seconds, from 1000
    let layer = CALayer()
    let square = CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 100), transform: nil)
    layer.add(animation(keyPath: "backgroundColor", from: red, to: blue), forKey: "backgroundColor")
    layer.add(animation(keyPath: "shadowPath", from: square, to: CGPath(rect: CGRect(x: 0, y: 0, width: 200, height: 100), transform: nil)), forKey: "shadowPath")
    layer.add(animation(keyPath: "shadowOpacity", from: 0.0, to: 1.0), forKey: "shadowOpacity")

    // when: reading them a quarter of the way
    let shown = AnimationClock.sharingTime(at: 1000.5) {
      (color: layer.shownColor(forKeyPath: "backgroundColor"), path: layer.shownPath(forKeyPath: "shadowPath"), opacity: layer.shownOpacity(forKeyPath: "shadowOpacity"))
    }

    // then: they're the values of their types a quarter of the way
    try expectExtendedSRGBComponents(of: unwrap(shown.color), toBe: [0.75, 0, 0.25, 1])
    expect(try PathPoints(unwrap(shown.path))) == PathPoints(CGPath(rect: CGRect(x: 0, y: 0, width: 125, height: 100), transform: nil))
    expect(shown.opacity) == 0.25

    // then: a key path without a value, or with a value of another type, has none of the type
    expect(CALayer().shownColor(forKeyPath: "backgroundColor")) == nil
    expect(layer.shownColor(forKeyPath: "opacity")) == nil
    expect(layer.shownPath(forKeyPath: "backgroundColor")) == nil
    expect(layer.shownOpacity(forKeyPath: "backgroundColor")) == nil
  }

  // MARK: - Unevaluable Animations

  func test_shownValue_unevaluableAnimation_withoutPresentation_isNil() throws {
    var callbacks = CGPatternCallbacks(version: 0, drawPattern: { _, _ in }, releaseInfo: nil)
    let pattern = try CGPattern(info: nil, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), matrix: .identity, xStep: 1, yStep: 1, tiling: .noDistortion, isColored: true, callbacks: &callbacks).unwrap()
    var alpha: CGFloat = 1
    let patternColor = try CGColor(patternSpace: CGColorSpace(patternBaseSpace: nil).unwrap(), pattern: pattern, components: &alpha).unwrap()
    let square = CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 100), transform: nil)
    let ellipse = CGPath(ellipseIn: CGRect(x: 0, y: 0, width: 100, height: 100), transform: nil)
    let pathAnimation = keyframes(keyPath: "position", values: [CGPoint.zero, CGPoint(x: 10, y: 10)])
    pathAnimation.path = CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil)
    let cumulativeKeyframeAnimation = keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0])
    cumulativeKeyframeAnimation.repeatCount = 2
    cumulativeKeyframeAnimation.isCumulative = true
    let keyframeRotation = keyframes(keyPath: "transform", values: [0.0, Double.pi / 2, Double.pi])
    keyframeRotation.valueFunction = CAValueFunction(name: .rotateZ)
    let byAnimation = animation(keyPath: "backgroundColor", from: red, to: nil)
    byAnimation.byValue = blue
    let cumulativeAnimation = animation(keyPath: "shadowOffset", from: CGSize.zero, to: CGSize(width: 8, height: 4))
    cumulativeAnimation.repeatCount = 2
    cumulativeAnimation.isCumulative = true
    let opacityByAnimation = animation(keyPath: "opacity", from: 0.0, to: nil)
    opacityByAnimation.byValue = 1.0
    let cumulativeOpacityAnimation = animation(keyPath: "opacity", from: 0.0, to: 0.3)
    cumulativeOpacityAnimation.repeatCount = 2
    cumulativeOpacityAnimation.isCumulative = true
    let backwardsCumulativeAnimation = animation(keyPath: "opacity", from: 0.0, to: 0.3)
    backwardsCumulativeAnimation.speed = -1
    backwardsCumulativeAnimation.isCumulative = true
    let rotation = animation(keyPath: "transform", from: 0.0, to: Double.pi)
    rotation.valueFunction = CAValueFunction(name: .rotateZ)

    let cases: [(name: String, keyPath: String, animation: CAAnimation)] = [
      ("paced keyframes", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], calculationMode: .paced)),
      ("cubic keyframes", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], calculationMode: .cubic)),
      ("cubic paced keyframes", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], calculationMode: .cubicPaced)),
      ("keyframes along a path", "position", pathAnimation),
      ("fewer key times than keyframes", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: [0, 1])),
      ("more key times than keyframes", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: [0, 0.5, 1, 1])),
      ("no key times in their array", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: [])),
      ("key times from after 0", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: [0.2, 0.5, 1])),
      ("key times to before 1", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: [0, 0.5, 0.8])),
      ("as many discrete key times as keyframes", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: [0, 0.2, 1], calculationMode: .discrete)),
      ("two more discrete key times than keyframes", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: [0, 0.2, 0.5, 1, 1], calculationMode: .discrete)),
      ("discrete key times from after 0", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: [0.1, 0.2, 0.5, 1], calculationMode: .discrete)),
      ("discrete key times to before 1", "borderWidth", keyframes(keyPath: "borderWidth", values: [0.0, 10.0, 30.0], keyTimes: [0, 0.2, 0.5, 0.8], calculationMode: .discrete)),
      ("cumulative keyframes", "borderWidth", cumulativeKeyframeAnimation),
      ("keyframes of other kinds", "shadowOffset", keyframes(keyPath: "shadowOffset", values: [1.0, CGSize(width: 8, height: 4)])),
      ("an unresolved keyframe", "backgroundColor", keyframes(keyPath: "backgroundColor", values: [red, NSNull()])),
      ("keyframes with a value function", "transform", keyframeRotation),
      ("paced opacity keyframes", "opacity", keyframes(keyPath: "opacity", values: [0.0, 0.5, 1.0], calculationMode: .paced)),
      ("opacity keyframes of colors", "opacity", keyframes(keyPath: "opacity", values: [red, blue])),
      ("a by value", "backgroundColor", byAnimation),
      ("an unresolved from value", "backgroundColor", animation(keyPath: "backgroundColor", from: NSNull(), to: blue)),
      ("an unresolved to value", "backgroundColor", animation(keyPath: "backgroundColor", from: red, to: NSNull())),
      ("a cumulative repeat", "shadowOffset", cumulativeAnimation),
      ("values of other kinds", "shadowOffset", animation(keyPath: "shadowOffset", from: 1.0, to: CGSize(width: 8, height: 4))),
      ("a pattern color", "backgroundColor", animation(keyPath: "backgroundColor", from: red, to: patternColor)),
      ("paths of other segments", "shadowPath", animation(keyPath: "shadowPath", from: square, to: ellipse)),
      ("an additive color", "backgroundColor", animation(keyPath: "backgroundColor", from: red, to: blue, isAdditive: true)),
      ("an additive number over a size", "shadowOffset", animation(keyPath: "shadowOffset", from: 1.0, to: 0.0, isAdditive: true)),
      ("an opacity by value", "opacity", opacityByAnimation),
      ("an opacity from a color", "opacity", animation(keyPath: "opacity", from: red, to: 1.0)),
      ("an opacity to a color", "opacity", animation(keyPath: "opacity", from: 0.0, to: red)),
      ("a cumulative opacity", "opacity", cumulativeOpacityAnimation),
      ("a cumulative opacity that plays backwards", "opacity", backwardsCumulativeAnimation),
      ("a value function", "transform", rotation),
      ("a group", "backgroundColor", group(of: [CABasicAnimation(keyPath: "backgroundColor")])),
      ("a group in a group", "backgroundColor", group(of: [group(of: [CABasicAnimation(keyPath: "backgroundColor")])])),
      ("an opacity group", "opacity", group(of: [CABasicAnimation(keyPath: "opacity")])),
      ("a component key path", "position", animation(keyPath: "position.x", from: 0.0, to: 10.0)),
      ("a parent key path", "bounds.size", animation(keyPath: "bounds", from: CGRect(x: 0, y: 0, width: 10, height: 10), to: CGRect(x: 0, y: 0, width: 20, height: 20))),
      ("a group of a component key path", "position", group(of: [CABasicAnimation(keyPath: "position.x")])),
    ]
    for testCase in cases {
      // given: a red layer without a presentation layer, with an animation that can't be evaluated
      let layer = CALayer()
      layer.backgroundColor = red
      layer.add(testCase.animation, forKey: "unevaluable")

      // when: reading the key path at 1000.5
      let shown = AnimationClock.sharingTime(at: 1000.5) {
        layer.shownValue(forKeyPath: testCase.keyPath)
      }

      // then: it's the presentation value, which the layer doesn't have
      expect(shown, testCase.name) == nil
    }
  }

  func test_shownValue_unevaluableAnimation_isThePresentationValue() throws {
    // given: a hosted red layer with a cubic keyframe animation of its background color that holds green
    let testWindow = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 10, height: 10)
    layer.backgroundColor = red
    testWindow.layer.addSublayer(layer)
    let green = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)
    let keyframeAnimation = CAKeyframeAnimation(keyPath: "backgroundColor")
    keyframeAnimation.values = [green, green]
    keyframeAnimation.calculationMode = .cubic
    keyframeAnimation.duration = 100
    layer.add(keyframeAnimation, forKey: "keyframes")
    CATransaction.flush()
    expect(layer.presentation()).toEventuallyNot(beNil())

    // when: reading the background color
    let shown = layer.shownValue(forKeyPath: "backgroundColor")

    // then: the animation can't be evaluated, so it's the color the presentation layer shows
    try expectExtendedSRGBComponents(of: colorValue(shown), toBe: [0, 1, 0, 1])
  }

  // MARK: - Core Animation

  func test_shownValue_matchesThePresentationLayer() throws {
    // given: layers on a paused timeline, with stacks of animations from 100 over 10 s, of values the render server
    // doesn't clamp, so the presentation layer reports what shows
    let testWindow = TestWindow()
    let root = CALayer()
    root.speed = 0
    root.timeOffset = 100
    testWindow.layer.addSublayer(root)
    CATransaction.flush()

    func basicAnimation(_ keyPath: String, from: Any, to: Any, beginTime: TimeInterval = 100, isAdditive: Bool = false, timingFunction: CAMediaTimingFunction? = nil) -> CABasicAnimation {
      let animation = CABasicAnimation(keyPath: keyPath)
      animation.fromValue = from
      animation.toValue = to
      animation.beginTime = beginTime
      animation.duration = 10
      animation.timingFunction = timingFunction
      animation.fillMode = .both
      animation.isAdditive = isAdditive
      return animation
    }

    // a slow, bouncy spring, still well away from landing at the times compared
    let spring = CASpringAnimation(keyPath: "position")
    spring.fromValue = CGPoint(x: -40, y: 20)
    spring.toValue = CGPoint.zero
    spring.isAdditive = true
    spring.stiffness = 10
    spring.damping = 1
    spring.beginTime = 100
    spring.duration = 10
    spring.fillMode = .both

    let cases: [(keyPath: String, model: Any, animations: [CABasicAnimation])] = [
      ("backgroundColor", blue, [basicAnimation("backgroundColor", from: red, to: blue, timingFunction: CAMediaTimingFunction(name: .easeInEaseOut))]),
      ("position", CGPoint(x: 50, y: 50), [spring]),
      ("borderWidth", 4.0, [basicAnimation("borderWidth", from: 2.0, to: 0.0, isAdditive: true), basicAnimation("borderWidth", from: -1.0, to: 0.0, isAdditive: true)]),
      ("shadowRadius", 10.0, [basicAnimation("shadowRadius", from: 4.0, to: 0.0, isAdditive: true), basicAnimation("shadowRadius", from: 2.0, to: 10.0)]),
      ("shadowOffset", CGSize(width: 1, height: 1), [basicAnimation("shadowOffset", from: CGSize(width: 4, height: 4), to: CGSize(width: 1, height: 1), beginTime: 104)]),
      ("opacity", Float(0.5), [basicAnimation("opacity", from: 0.2, to: 0.0, isAdditive: true)]),
      ("cornerRadius", 10.0, [basicAnimation("cornerRadius", from: -4.0, to: 0.0, isAdditive: true)]),
      ("shadowPath", CGPath(rect: CGRect(x: 0, y: 0, width: 200, height: 50), transform: nil), [basicAnimation("shadowPath", from: CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 100), transform: nil), to: CGPath(rect: CGRect(x: 0, y: 0, width: 200, height: 50), transform: nil))]),
    ]
    // each stack is on a hosted layer, which Core Animation shows, and on a detached twin, which the value is computed
    // for, since the twin has no presentation layer for the computation to fall back to
    func makeLayer(for testCase: (keyPath: String, model: Any, animations: [CABasicAnimation])) -> CALayer {
      let layer = CALayer()
      layer.frame = CGRect(x: 0, y: 0, width: 10, height: 10)
      // without implicit animations, which the stacks would include
      CATransaction.disableAnimations {
        layer.setValue(testCase.model, forKeyPath: testCase.keyPath)
      }
      for (index, animation) in testCase.animations.enumerated() {
        layer.add(animation, forKey: "\(testCase.keyPath)-\(index)")
      }
      return layer
    }
    let hostedLayers = cases.map { testCase -> CALayer in
      let layer = makeLayer(for: testCase)
      root.addSublayer(layer)
      return layer
    }

    for time in [103.0, 106.0] {
      // when: moving the timeline
      root.timeOffset = time
      CATransaction.flush()

      for (testCase, hostedLayer) in zip(cases, hostedLayers) {
        // then: the computed value is the one the presentation layer shows, within Core Animation's single precision
        // solving of timing functions and springs. the twin is made after the commit, which drops a detached layer's
        // animations
        let description = "\(testCase.keyPath) at \(time)"
        let shown = try unwrap(hostedLayer.presentation()?.value(forKeyPath: testCase.keyPath), description)
        let twin = makeLayer(for: testCase)
        let computed = try unwrap(twin.shownValue(forKeyPath: testCase.keyPath, animations: twin.propertyAnimations(forKeyPath: testCase.keyPath).map(KeyPathAnimation.direct), at: time), description)
        try expectValue(computed, toMatch: shown, ofKeyPath: testCase.keyPath, within: testCase.keyPath == "position" ? 1e-3 : 1e-4, description)
      }
    }
  }

  func test_shownValue_keyframes_matchThePresentationLayer() throws {
    // given: layers on a paused timeline, each with keyframe animations from 100 over 10 s, kept once they end, of values
    // the render server doesn't clamp, so the presentation layer reports what shows
    let testWindow = TestWindow()
    let root = CALayer()
    root.speed = 0
    root.timeOffset = 100
    testWindow.layer.addSublayer(root)
    CATransaction.flush()

    func keyframes(_ keyPath: String = "borderWidth",
                   _ values: [Any]? = [0.0, 10.0, 30.0],
                   keyTimes: [NSNumber]? = nil,
                   calculationMode: CAAnimationCalculationMode = .linear,
                   timingFunction: CAMediaTimingFunction? = nil,
                   timingFunctions: [CAMediaTimingFunction]? = nil,
                   isAdditive: Bool = false,
                   isCumulative: Bool = false,
                   speed: Float = 1) -> CAKeyframeAnimation
    {
      let animation = CAKeyframeAnimation(keyPath: keyPath)
      animation.values = values
      animation.keyTimes = keyTimes
      animation.calculationMode = calculationMode
      animation.timingFunction = timingFunction
      animation.timingFunctions = timingFunctions
      animation.isAdditive = isAdditive
      animation.isCumulative = isCumulative
      animation.speed = speed
      animation.beginTime = 100
      animation.duration = 10
      animation.fillMode = .both
      animation.isRemovedOnCompletion = false
      return animation
    }
    func rect(width: CGFloat) -> CGPath {
      CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 100), transform: nil)
    }

    let linear = CAMediaTimingFunction(name: .linear)
    let easeIn = CAMediaTimingFunction(name: .easeIn)
    let easeOut = CAMediaTimingFunction(name: .easeOut)
    // curves that dip below 0 at first and go past 1 before they end, the second by more than a third, past the first
    // and the last of three intervals
    let overshoot = CAMediaTimingFunction(controlPoints: 0.3, -0.5, 0.7, 1.5)
    let farOvershoot = CAMediaTimingFunction(controlPoints: 0.3, -2, 0.7, 3)
    let hugeOvershoot = CAMediaTimingFunction(controlPoints: 0.3, -1e20, 0.7, 1e20)
    let green = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)
    let transforms = [
      CATransform3DIdentity,
      CATransform3DTranslate(CATransform3DMakeRotation(.pi / 2, 0, 0, 1), 40, 0, 0),
      CATransform3DMakeScale(2, 3, 1),
    ].map { NSValue(caTransform3D: $0) }
    // settings that only the cubic modes and an animation along a path read
    let cubicSettingsKeyframes = keyframes()
    cubicSettingsKeyframes.tensionValues = [1, 1, 1]
    cubicSettingsKeyframes.continuityValues = [1, 1, 1]
    cubicSettingsKeyframes.biasValues = [1, 1, 1]
    let rotationModeKeyframes = keyframes("position", [CGPoint.zero, CGPoint(x: 40, y: 0), CGPoint(x: 40, y: 40)])
    rotationModeKeyframes.rotationMode = .rotateAuto

    let cases: [(name: String, keyPath: String, model: Any, animations: [CAKeyframeAnimation])] = [
      ("spread evenly", "borderWidth", 4.0, [keyframes()]),
      ("at key times", "borderWidth", 4.0, [keyframes(keyTimes: [0, 0.2, 1])]),
      ("equal key times", "borderWidth", 4.0, [keyframes("borderWidth", [0.0, 10.0, 30.0, 60.0], keyTimes: [0, 0.5, 0.5, 1])]),
      ("equal key times at the start", "borderWidth", 4.0, [keyframes("borderWidth", [5.0, 10.0, 30.0], keyTimes: [0, 0, 1])]),
      ("several key times at the start", "borderWidth", 4.0, [keyframes("borderWidth", [0.0, 10.0, 30.0, 60.0], keyTimes: [0, 0, 0, 1])]),
      (
        "equal key times at the start, with a timing function past its ends",
        "borderWidth",
        4.0,
        [keyframes("borderWidth", [5.0, 10.0, 30.0], keyTimes: [0, 0, 1], timingFunction: overshoot)]
      ),
      (
        "discrete with equal key times at the start, with a timing function past its ends",
        "borderWidth",
        4.0,
        [keyframes(keyTimes: [0, 0, 0.5, 1], calculationMode: .discrete, timingFunction: overshoot)]
      ),
      ("four values, with a timing function far past its ends", "borderWidth", 4.0, [keyframes("borderWidth", [0.0, 10.0, 30.0, 60.0], timingFunction: farOvershoot)]),
      ("a timing function further past its ends than an index holds", "borderWidth", 4.0, [keyframes(timingFunction: hugeOvershoot)]),
      ("discrete, with a timing function further past its ends than an index holds", "borderWidth", 4.0, [keyframes(calculationMode: .discrete, timingFunction: hugeOvershoot)]),
      ("discrete", "borderWidth", 4.0, [keyframes(calculationMode: .discrete)]),
      ("discrete at key times", "borderWidth", 4.0, [keyframes(keyTimes: [0, 0.2, 0.5, 1], calculationMode: .discrete)]),
      ("discrete with equal key times", "borderWidth", 4.0, [keyframes(keyTimes: [0, 0.5, 0.5, 1], calculationMode: .discrete)]),
      ("discrete with timing functions", "borderWidth", 4.0, [keyframes(calculationMode: .discrete, timingFunction: easeIn, timingFunctions: [easeIn, easeIn, easeIn])]),
      ("keyframe timing functions", "borderWidth", 4.0, [keyframes(timingFunctions: [easeIn, easeOut])]),
      ("fewer timing functions than keyframes", "borderWidth", 4.0, [keyframes(timingFunctions: [easeIn])]),
      ("more timing functions than keyframes", "borderWidth", 4.0, [keyframes(timingFunctions: [easeIn, easeOut, easeIn])]),
      ("the animation's timing function", "borderWidth", 4.0, [keyframes(timingFunction: easeIn)]),
      ("the animation's timing function past its ends", "borderWidth", 4.0, [keyframes(timingFunction: overshoot)]),
      ("keyframe timing functions past their ends", "borderWidth", 4.0, [keyframes(timingFunctions: [overshoot, overshoot])]),
      (
        "key times with both timing functions",
        "borderWidth",
        4.0,
        [keyframes("borderWidth", [0.0, 10.0, 30.0, 60.0], keyTimes: [0, 0.3, 0.7, 1], timingFunction: easeOut, timingFunctions: [easeIn, easeOut, easeIn])]
      ),
      ("additive", "borderWidth", 4.0, [keyframes(isAdditive: true)]),
      ("cumulative", "borderWidth", 4.0, [keyframes(isCumulative: true)]),
      ("at twice the speed", "borderWidth", 4.0, [keyframes(speed: 2)]),
      ("one value", "borderWidth", 4.0, [keyframes("borderWidth", [7.0])]),
      ("no values", "borderWidth", 4.0, [keyframes("borderWidth", nil)]),
      ("tension, continuity and bias values in the linear mode", "borderWidth", 4.0, [cubicSettingsKeyframes]),
      ("a rotation mode without a path", "position", CGPoint(x: 50, y: 50), [rotationModeKeyframes]),
      (
        "an additive stack",
        "borderWidth",
        4.0,
        [keyframes(isAdditive: true), keyframes(calculationMode: .discrete, isAdditive: true), keyframes("borderWidth", [7.0], isAdditive: true)]
      ),
      ("a hold, then a fade", "opacity", Float(1), [keyframes("opacity", [0.2, 0.2, 1.0], keyTimes: [0, 0.3, 1], timingFunctions: [linear, easeOut])]),
      ("colors", "backgroundColor", blue, [keyframes("backgroundColor", [red, blue, green], keyTimes: [0, 0.2, 1])]),
      ("additive points", "position", CGPoint(x: 50, y: 50), [keyframes("position", [CGPoint(x: -40, y: 20), CGPoint(x: -20, y: 20), CGPoint.zero], isAdditive: true)]),
      (
        "discrete sizes",
        "shadowOffset",
        CGSize(width: 1, height: 1),
        [keyframes("shadowOffset", [CGSize(width: 4, height: 4), CGSize(width: 2, height: 8), CGSize(width: 1, height: 1)], calculationMode: .discrete)]
      ),
      ("paths", "shadowPath", rect(width: 400), [keyframes("shadowPath", [rect(width: 100), rect(width: 200), rect(width: 400)])]),
      ("transforms", "transform", CATransform3DIdentity, [keyframes("transform", transforms)]),
    ]
    // each case is on a hosted layer, which Core Animation shows, and on a detached twin, which the value is computed
    // for, since the twin has no presentation layer for the computation to fall back to
    func makeLayer(for testCase: (name: String, keyPath: String, model: Any, animations: [CAKeyframeAnimation])) -> CALayer {
      let layer = CALayer()
      layer.frame = CGRect(x: 0, y: 0, width: 10, height: 10)
      // without implicit animations, which the value would include
      CATransaction.disableAnimations {
        layer.setValue(testCase.model, forKeyPath: testCase.keyPath)
      }
      for (index, animation) in testCase.animations.enumerated() {
        layer.add(animation, forKey: "\(testCase.keyPath)-\(index)")
      }
      return layer
    }
    let hostedLayers = cases.map { testCase -> CALayer in
      let layer = makeLayer(for: testCase)
      root.addSublayer(layer)
      return layer
    }

    // before the animations begin, as they begin, between and at keyframes, and after they end
    for time in [99, 100, 100.5, 102, 103, 105, 106, 108, 109.5, 111] {
      // when: moving the timeline
      root.timeOffset = time
      CATransaction.flush()

      for (testCase, hostedLayer) in zip(cases, hostedLayers) {
        // then: the computed value is the one the presentation layer shows, within Core Animation's single precision
        // solving of timing functions. the twin is made after the commit, which drops a detached layer's animations
        let description = "\(testCase.name) at \(time)"
        let shown = try unwrap(hostedLayer.presentation()?.value(forKeyPath: testCase.keyPath), description)
        let computed = try unwrap(makeLayer(for: testCase).shownValue(forKeyPath: testCase.keyPath, at: time), description)
        try expectValue(computed, toMatch: shown, ofKeyPath: testCase.keyPath, within: 1e-3, description)
      }
    }
  }

  func test_shownValue_keyframes_severalKeyframesAtTheEnd_fallBackFromTheEnd() throws {
    // a curve that dips below 0 at first and goes past 1 before it ends, from before 9 tenths of the way
    let overshoot = CAMediaTimingFunction(controlPoints: 0.3, -0.5, 0.7, 1.5)
    let cases: [(name: String, values: [Double], keyTimes: [NSNumber], calculationMode: CAAnimationCalculationMode, timingFunction: CAMediaTimingFunction?, endTime: TimeInterval, shownFromTheEnd: CGFloat)] = [
      ("two keyframes", [5, 10, 30], [0, 1, 1], .linear, nil, 110, 10),
      ("three keyframes", [0, 10, 30, 60], [0, 1, 1, 1], .linear, nil, 110, 10),
      ("two keyframes after another", [0, 10, 30, 60], [0, 0.5, 1, 1], .linear, nil, 110, 30),
      ("two discrete key times", [0, 10, 30], [0, 0.5, 1, 1], .discrete, nil, 110, 10),
      ("three discrete key times", [0, 10, 30], [0, 1, 1, 1], .discrete, nil, 110, 0),
      ("three keyframes, with a timing function past its end", [0, 10, 30, 60], [0, 1, 1, 1], .linear, overshoot, 109, 60),
      ("two discrete key times, with a timing function past its end", [0, 10, 30], [0, 0.5, 1, 1], .discrete, overshoot, 109, 30),
    ]
    // given: layers on a timeline paused at 100, each with a keyframe animation of its border width from 100 over 10 s,
    // kept once it ends, with several keyframes at 1
    let timeline = PausedTimeline(frame: CGRect(x: 0, y: 0, width: 10, height: 10), anchorPoint: CGPoint(x: 0.5, y: 0.5))
    // each animation is on a hosted layer, which Core Animation shows, and on a detached twin, which has no presentation
    // layer for the computation to fall back to
    func makeLayer(for testCase: (name: String, values: [Double], keyTimes: [NSNumber], calculationMode: CAAnimationCalculationMode, timingFunction: CAMediaTimingFunction?, endTime: TimeInterval, shownFromTheEnd: CGFloat)) -> CALayer {
      let layer = CALayer()
      let animation = keyframes(keyPath: "borderWidth", values: testCase.values, keyTimes: testCase.keyTimes, calculationMode: testCase.calculationMode, beginTime: 100)
      animation.timingFunction = testCase.timingFunction
      animation.duration = 10
      animation.isRemovedOnCompletion = false
      layer.add(animation, forKey: "borderWidth")
      return layer
    }
    let hostedLayers = cases.map { testCase -> CALayer in
      let layer = makeLayer(for: testCase)
      timeline.timeline.addSublayer(layer)
      return layer
    }

    for time in [99, 100.5, 105, 107, 109, 110, 111] {
      // when: moving the timeline
      timeline.show(at: time)

      for (testCase, hostedLayer) in zip(cases, hostedLayers) {
        let description = "\(testCase.name) at \(time)"
        let shown = try unwrap(hostedLayer.presentation(), description).borderWidth
        let computed = makeLayer(for: testCase).shownValue(forKeyPath: "borderWidth", at: time)
        if time < testCase.endTime {
          // then: before the animation is at its end, the computed value is the one the presentation layer shows
          expect(try numberScalar(unwrap(computed, description)), description).to(beApproximatelyEqual(to: shown, within: 1e-3))
        } else {
          // then: from its end on, where Core Animation shows the first of the keyframes at 1 as the animation ends, but
          // the last of them where the timing function is above 1, the value isn't computed, and is the presentation
          // value, which the twin doesn't have
          expect(computed, description) == nil
          expect(shown, description).to(beApproximatelyEqual(to: testCase.shownFromTheEnd, within: 1e-3))
          expect(try numberScalar(unwrap(hostedLayer.shownValue(forKeyPath: "borderWidth", at: time), description)), description) == shown
        }
      }
    }

    // then: the curve is above 1 from the time that the animations with it count as at their end
    expect(overshoot.solveForInput(0.9)) > 1
    expect(overshoot.solveForInput(0.7)) < 1
  }

  #if canImport(AppKit)
  func test_shownValue_clampedNumbers_matchWhatRenders() throws {
    // given: a rendered white layer at 0.5 opacity with additive opacity animations from 0.8 and from -0.3 to 0, over two
    // seconds from 10
    let opacityRenderer = try PausedLayerRenderer(time: 10)
    let opacityLayer = opacityRenderer.layer
    opacityLayer.disableActions(for: "opacity") {
      opacityLayer.opacity = 0.5
    }
    opacityLayer.add(animation(keyPath: "opacity", from: 0.8, to: 0.0, beginTime: 10, isAdditive: true), forKey: "a")
    opacityLayer.add(animation(keyPath: "opacity", from: -0.3, to: 0.0, beginTime: 10, isAdditive: true), forKey: "b")

    // when: moving the timeline a quarter of the way
    opacityRenderer.move(to: 10.5)

    // then: the computed opacity, clamped after each animation, is the one that renders, while the presentation layer
    // reports the unclamped sum
    let opacity = try unwrap(opacityLayer.shownValue(forKeyPath: "opacity", animations: opacityLayer.propertyAnimations(forKeyPath: "opacity").map(KeyPathAnimation.direct), at: 10.5) as? Float)
    expect(Double(opacity)).to(beApproximatelyEqual(to: 0.775, within: 1e-6))
    expect(opacityRenderer.renderedOpacity()).to(beApproximatelyEqual(to: Double(opacity), within: 0.01))
    expect(try Double(unwrap(opacityLayer.presentation()).opacity)).to(beApproximatelyEqual(to: 0.875, within: 1e-6))

    // given: a rendered white layer with a corner radius of 2 and additive animations from -4 and from 2 to 0, beginning
    // at 10
    let radiusRenderer = try PausedLayerRenderer(time: 10)
    let radiusLayer = radiusRenderer.layer
    radiusLayer.disableActions(for: "cornerRadius") {
      radiusLayer.cornerRadius = 2
    }
    radiusLayer.add(animation(keyPath: "cornerRadius", from: -4.0, to: 0.0, beginTime: 10, isAdditive: true), forKey: "a")
    radiusLayer.add(animation(keyPath: "cornerRadius", from: 2.0, to: 0.0, beginTime: 10, isAdditive: true), forKey: "b")

    // when: reading the corner radius as they begin, and rendering the corner's pixel
    let radius = try unwrap(radiusLayer.shownValue(forKeyPath: "cornerRadius", animations: radiusLayer.propertyAnimations(forKeyPath: "cornerRadius").map(KeyPathAnimation.direct), at: 10) as? CGFloat)
    let renderedCorner = radiusRenderer.renderedOpacity(x: 0, y: 0)

    // then: the computed radius, clamped at 0 after each animation, is 2, and the corner renders as a still corner of that
    // radius does, instead of the square corner of the unclamped sum 0
    expect(radius) == 2
    radiusLayer.removeAllAnimations()
    radiusLayer.disableActions(for: "cornerRadius") {
      radiusLayer.cornerRadius = radius
    }
    expect(radiusRenderer.renderedOpacity(x: 0, y: 0)).to(beApproximatelyEqual(to: renderedCorner, within: 0.01))
    radiusLayer.disableActions(for: "cornerRadius") {
      radiusLayer.cornerRadius = 0
    }
    expect(radiusRenderer.renderedOpacity(x: 0, y: 0)) > renderedCorner + 0.1
  }

  func test_shownValue_animationAddedWithoutABeginTime_matchesWhatRenders() throws {
    for beginTime in [9.0, 10.5] {
      // given: a rendered white layer with an opacity animation from 0 to 0.4 over two seconds, that runs or begins later
      let renderer = try PausedLayerRenderer(time: 10)
      let layer = renderer.layer
      layer.add(animation(keyPath: "opacity", from: 0.0, to: 0.4, beginTime: beginTime), forKey: "a")
      renderer.commit()

      // when: adding an animation from 0.6 to 1 without a begin time, which begins at the commit
      layer.add(animation(keyPath: "opacity", from: 0.6, to: 1.0, beginTime: 0), forKey: "b")
      let opacityBeforeTheCommit = try unwrap(layer.shownValue(forKeyPath: "opacity", at: 10) as? Float)

      // then: it's before the other animation in the layer's order, also once it's committed
      renderer.commit()
      expect(layer.animationKeys()) == ["b", "a"]

      // then: the opacity is the one that renders, where the animation that begins last covers the other one
      let isCovered = beginTime > 10
      expect(Double(opacityBeforeTheCommit)).to(beApproximatelyEqual(to: isCovered ? 0 : 0.6, within: 1e-6))
      expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: Double(opacityBeforeTheCommit), within: 0.01))
      renderer.move(to: 11)
      let opacity = try Double(unwrap(layer.shownValue(forKeyPath: "opacity", at: 11) as? Float))
      expect(opacity).to(beApproximatelyEqual(to: isCovered ? 0.1 : 0.8, within: 1e-6))
      expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: opacity, within: 0.01))
    }
  }

  func test_shownValue_byValueWithBothOtherValues_matchesWhatRenders() throws {
    // given: a rendered white layer with an opacity animation from 0.2 to 0.6 over two seconds from 10 that also has a by
    // value
    let renderer = try PausedLayerRenderer(time: 10)
    let animation = animation(keyPath: "opacity", from: 0.2, to: 0.6, beginTime: 10)
    animation.byValue = 0.8
    animation.isRemovedOnCompletion = false
    renderer.layer.add(animation, forKey: "opacity")

    for (time, opacity) in [(10.5, 0.3), (11, 0.4), (11.5, 0.5)] {
      // when: moving the timeline
      renderer.move(to: time)

      // then: the by value is ignored, also on a layer without a presentation layer to fall back to
      let layer = CALayer()
      layer.add(animation, forKey: "opacity")
      expect(renderer.renderedOpacity(), "\(time)").to(beApproximatelyEqual(to: opacity, within: 0.01))
      expect(try Double(unwrap(layer.shownValue(forKeyPath: "opacity", at: time) as? Float)), "\(time)").to(beApproximatelyEqual(to: opacity, within: 1e-6))
    }
  }

  func test_shownValue_steppedKeyframesThatEndOnAStep_matchWhatRenders() throws {
    // given: a rendered white layer with stepped opacity keyframes over two seconds from 10 that are kept once they end
    // after half of their duration, as the second value would begin
    let renderer = try PausedLayerRenderer(time: 10)
    let animation = keyframes(keyPath: "opacity", values: [0.2, 0.6], calculationMode: .discrete, beginTime: 10)
    animation.repeatCount = 0.5
    animation.fillMode = .both
    animation.isRemovedOnCompletion = false
    renderer.layer.add(animation, forKey: "opacity")

    for time in [10.5, 11, 12] {
      // when: moving the timeline
      renderer.move(to: time)

      // then: the first value shows, also once the animation has ended
      expect(renderer.renderedOpacity(), "\(time)").to(beApproximatelyEqual(to: 0.2, within: 0.01))
      expect(renderer.layer.shownValue(forKeyPath: "opacity", at: time) as? Float, "\(time)") == 0.2
    }
  }

  func test_shownValue_timingFunctionsPastTheirEnds_matchWhatRenders() throws {
    // a curve that dips well below 0 at first and goes well past 1 before it ends
    let overshoot = CAMediaTimingFunction(controlPoints: 0.3, -2, 0.7, 3)
    let basicAnimation = animation(keyPath: "opacity", from: 0.3, to: 0.6, beginTime: 10)
    basicAnimation.timingFunction = overshoot
    let keyframeAnimation = keyframes(keyPath: "opacity", values: [0.3, 0.45, 0.6], beginTime: 10)
    keyframeAnimation.timingFunction = overshoot
    let keyframeTimingAnimation = keyframes(keyPath: "opacity", values: [0.3, 0.45, 0.6], beginTime: 10)
    keyframeTimingAnimation.timingFunctions = [overshoot, overshoot]

    let cases: [(name: String, animation: CAPropertyAnimation, shown: [(time: TimeInterval, opacity: Double, presentedOpacity: Double)])] = [
      (
        "a basic animation's timing function",
        basicAnimation,
        [(10.2, 0.3 + 0.3 * overshoot.solveForInput(0.1), 0.3), (11.8, 0.3 + 0.3 * overshoot.solveForInput(0.9), 0.6)]
      ),
      ("a keyframe animation's timing function", keyframeAnimation, [(10.2, 0.3, 0.3), (11.8, 0.6, 0.6)]),
      (
        "keyframe timing functions",
        keyframeTimingAnimation,
        [
          (10.2, 0.3 + 0.15 * overshoot.solveForInput(0.2), 0.3 + 0.15 * overshoot.solveForInput(0.2)),
          (11.8, 0.45 + 0.15 * overshoot.solveForInput(0.8), 0.45 + 0.15 * overshoot.solveForInput(0.8)),
        ]
      ),
    ]
    for testCase in cases {
      // given: a rendered white layer whose opacity animates from 0.3 to 0.6 over two seconds from 10, with a timing
      // function that goes past its ends
      let renderer = try PausedLayerRenderer(time: 10)
      let layer = renderer.layer
      layer.disableActions(for: "opacity") {
        layer.opacity = 0.5
      }
      layer.add(testCase.animation, forKey: "opacity")

      for shown in testCase.shown {
        // when: moving the timeline to where the timing function is past an end
        renderer.move(to: shown.time)

        // then: the computed opacity is the one that renders: past the values for a basic animation's timing function and
        // a keyframe's, and within them for a keyframe animation's own, while the presentation layer keeps a basic
        // animation within its values too
        let description = "\(testCase.name) at \(shown.time)"
        let opacity = try Double(unwrap(layer.shownValue(forKeyPath: "opacity", animations: layer.propertyAnimations(forKeyPath: "opacity").map(KeyPathAnimation.direct), at: shown.time) as? Float, description))
        expect(opacity, description).to(beApproximatelyEqual(to: shown.opacity, within: 1e-6))
        expect(renderer.renderedOpacity(), description).to(beApproximatelyEqual(to: opacity, within: 0.01))
        expect(try Double(unwrap(layer.presentation(), description).opacity), description).to(beApproximatelyEqual(to: shown.presentedOpacity, within: 1e-4))
      }
    }

    // then: the curve is far enough past its ends at the times read to tell the values apart in the render
    expect(overshoot.solveForInput(0.1)) < -0.2
    expect(overshoot.solveForInput(0.9)) > 1.2
  }
  #endif

  // MARK: - Helpers

  /// Expects a computed value of a key path to be the one that a presentation layer shows, each number within a
  /// tolerance.
  private func expectValue(_ computed: Any, toMatch shown: Any, ofKeyPath keyPath: String, within tolerance: CGFloat, _ description: String) throws {
    switch keyPath {
    case "backgroundColor":
      try expectExtendedSRGBComponents(of: colorValue(computed), toBe: colorValue(shown).extendedSRGBComponents(), within: tolerance)
    case "position":
      let point = try unwrap(computed as? CGPoint, description)
      let shownPoint = try unwrap(shown as? CGPoint, description)
      expect(point.x, description).to(beApproximatelyEqual(to: shownPoint.x, within: tolerance))
      expect(point.y, description).to(beApproximatelyEqual(to: shownPoint.y, within: tolerance))
    case "shadowOffset":
      let size = try unwrap(computed as? CGSize, description)
      let shownSize = try unwrap(shown as? CGSize, description)
      expect(size.width, description).to(beApproximatelyEqual(to: shownSize.width, within: tolerance))
      expect(size.height, description).to(beApproximatelyEqual(to: shownSize.height, within: tolerance))
    case "shadowPath":
      expect(try pathValue(computed).boundingBoxOfPath.width, description).to(try beApproximatelyEqual(to: pathValue(shown).boundingBoxOfPath.width, within: tolerance))
      expect(try pathValue(computed).boundingBoxOfPath.height, description).to(try beApproximatelyEqual(to: pathValue(shown).boundingBoxOfPath.height, within: tolerance))
    case "transform":
      let transform = try unwrap(computed as? CATransform3D, description)
      let shownTransform = try unwrap(shown as? CATransform3D, description)
      let components: [KeyPath<CATransform3D, CGFloat>] = [\.m11, \.m12, \.m13, \.m14, \.m21, \.m22, \.m23, \.m24, \.m31, \.m32, \.m33, \.m34, \.m41, \.m42, \.m43, \.m44]
      for (index, component) in components.enumerated() {
        expect(transform[keyPath: component], "\(description), component \(index)").to(beApproximatelyEqual(to: shownTransform[keyPath: component], within: tolerance))
      }
    default:
      expect(try numberScalar(computed), description).to(try beApproximatelyEqual(to: numberScalar(shown), within: tolerance))
    }
  }

  /// A basic animation from a value to a value over two seconds, linear, from a begin time, with a backwards and a
  /// forwards fill.
  private func animation(keyPath: String, from: Any?, to: Any?, beginTime: TimeInterval = 1000, isAdditive: Bool = false) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: keyPath)
    animation.fromValue = from
    animation.toValue = to
    animation.beginTime = beginTime
    animation.duration = 2
    animation.timingFunction = CAMediaTimingFunction(name: .linear)
    animation.fillMode = .both
    animation.isAdditive = isAdditive
    return animation
  }

  /// A keyframe animation of values over two seconds from a begin time, with a backwards and a forwards fill.
  private func keyframes(keyPath: String,
                         values: [Any]?,
                         keyTimes: [NSNumber]? = nil,
                         calculationMode: CAAnimationCalculationMode = .linear,
                         beginTime: TimeInterval = 1000,
                         isAdditive: Bool = false) -> CAKeyframeAnimation
  {
    let animation = CAKeyframeAnimation(keyPath: keyPath)
    animation.values = values
    animation.keyTimes = keyTimes
    animation.calculationMode = calculationMode
    animation.beginTime = beginTime
    animation.duration = 2
    animation.fillMode = .both
    animation.isAdditive = isAdditive
    return animation
  }

  /// A group of animations over two seconds from 1000, with a backwards and a forwards fill.
  private func group(of animations: [CAAnimation]) -> CAAnimationGroup {
    let group = CAAnimationGroup()
    group.animations = animations
    group.beginTime = 1000
    group.duration = 2
    group.fillMode = .both
    return group
  }
}
