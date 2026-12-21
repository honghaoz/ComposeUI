//
//  CALayer+OpacityTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/25/26.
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

import ChouTiTest

@_spi(Private) @testable import ComposeUI

class CALayer_OpacityTests: XCTestCase {

  // MARK: - animateOpacity

  func test_animateOpacity_withoutInFlightAnimation_startsFromTheModelValue() throws {
    // given: a layer at 0.3 with nothing in flight
    let layer = CALayer()
    layer.opacity = 0.3

    // when: animating to 1 without a fresh start value or completion
    layer.animateOpacity(to: 1, timing: .linear(duration: 1))

    // then: one animation starts from the model's 0.3, with no delegate
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    let animation = try animations.first.unwrap()
    expect(animation.isAdditive) == true
    expect(try (animation.fromValue as? Float).unwrap()).to(beApproximatelyEqual(to: -0.7, within: 1e-6))
    expect(animation.delegate) == nil
    expect(layer.opacity) == 1
  }

  // MARK: - retargetOpacity

  func test_retargetOpacity_withoutInFlightAnimation_setsTheValue() {
    // given: a layer at 0.3 with nothing in flight
    let layer = CALayer()
    layer.opacity = 0.3

    // when: retargeting the opacity to 0.6
    layer.retargetOpacity(to: 0.6)

    // then: the value is set without an animation
    expect(layer.opacity) == 0.6
    expect(layer.animationKeys()) == nil
  }

  func test_retargetOpacity_toTheModelValue_leavesTheInFlightAnimation() throws {
    // given: a layer fading in to 1, halfway through
    let layer = CALayer()
    layer.opacity = 1
    addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)
    let inFlightAnimation = try layer.animation(forKey: "opacity").unwrap()

    // when: retargeting to 1, where the fade lands
    layer.retargetOpacity(to: 1)

    // then: the fade is kept
    expect(layer.animationKeys()) == ["opacity"]
    expect(layer.animation(forKey: "opacity")) === inFlightAnimation
    expect(layer.opacity) == 1
  }

  func test_retargetOpacity_withInFlightAnimation_glidesFromTheShownOpacityOverTheRemainingTime() throws {
    // given: a layer fading from 1 to 0.2 over 10 s, halfway through at 0.6
    let layer = CALayer()
    layer.opacity = 0.2
    addInFlightAnimation(to: layer, from: 0.8, progress: 0.5, duration: 10)
    let fadeEndTime = try layer.animation(forKey: "opacity").unwrap().beginTime + 10

    // when: retargeting the opacity to 1
    layer.retargetOpacity(to: 1)

    // then: an ease-out glide replaces the fade, from the shown 0.6 to 1, landing when the fade would have
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    let glide = try animations.first.unwrap()
    expect(glide.isAdditive) == true
    expect(try (glide.fromValue as? Float).unwrap()).to(beApproximatelyEqual(to: -0.4, within: 0.01))
    expect(glide.toValue as? Float) == 0
    expect(glide.duration).to(beApproximatelyEqual(to: 5, within: 0.05))
    expect(glide.beginTime + glide.duration).to(beApproximatelyEqual(to: fadeEndTime, within: 1e-9))
    expect(glide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
    expect(layer.opacity) == 1
  }

  func test_retargetOpacity_withAnimationThatNeverFinishes_glidesOverTheDefaultDuration() throws {
    // given: a layer with an opacity animation that never finishes
    let layer = CALayer()
    layer.opacity = 0.2
    addInFlightAnimation(to: layer, from: 0.8, progress: 0, duration: TimeInterval(Float.greatestFiniteMagnitude))

    // when: retargeting the opacity to 1
    layer.retargetOpacity(to: 1)

    // then: the glide takes the default duration
    let glide = try layer.basicAnimations(forKeyPath: "opacity").first.unwrap()
    expect(glide.duration) == Animations.defaultAnimationDuration
    expect(layer.opacity) == 1
  }

  func test_retargetOpacity_withEndedAnimation_setsTheValue() {
    // given: a layer with an ended opacity animation that hasn't been removed yet
    let layer = CALayer()
    layer.opacity = 0.2
    addInFlightAnimation(to: layer, from: 0.8, progress: 2, duration: 1)

    // when: retargeting the opacity to 1
    layer.retargetOpacity(to: 1)

    // then: the value is set without a new animation
    expect(layer.opacity) == 1
    expect(layer.animationKeys()) == ["opacity"]
  }

  // MARK: - interruptedOpacityState

  func test_interruptedOpacityState_clampsAfterEachAnimation() throws {
    // given: a layer at 1 with two additive animations adding -2, then +0.5
    let layer = CALayer()
    layer.opacity = 1
    addInFlightAnimation(to: layer, from: -2, progress: 0, duration: 10, key: "a")
    addInFlightAnimation(to: layer, from: 0.5, progress: 0, duration: 10, key: "b")

    // then: the first animation clamps at 0 before the second adds 0.5, as the render server does
    expect(try layer.interruptedOpacityState().unwrap().value).to(beApproximatelyEqual(to: 0.5, within: 1e-3))
  }

  func test_interruptedOpacityState_justReachedABound_hasNoVelocity() throws {
    // given: a layer on a timeline paused at t = 10, whose opacity rose to 1 within the last sampling interval
    let root = CALayer()
    root.speed = 0
    root.timeOffset = 10
    let layer = CALayer()
    root.addSublayer(layer)
    layer.opacity = 0.75
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0.0
    animation.toValue = 0.5
    animation.duration = 1
    animation.timingFunction = CAMediaTimingFunction(name: .linear)
    animation.isAdditive = true
    animation.beginTime = 9.498
    layer.add(animation, forKey: "opacity")

    // then: it's at 1 with no velocity, as the motion past the bound doesn't show
    let state = try layer.interruptedOpacityState().unwrap()
    expect(state.value) == 1
    expect(state.velocity) == 0
  }

  func test_interruptedOpacityState_animationNotBegun_hasTheReplacedVelocity() throws {
    // given: a layer at 1, halfway through a 10 s fade in from 0, showing 0.5 and rising at 0.1 per second
    let layer = CALayer()
    layer.opacity = 1
    addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)

    // when: an animation to 0.8 replaces it at the current time, so the new animation hasn't begun
    layer.animateOpacity(to: 0.8, timing: .linear(duration: 1))

    // then: the layer still shows 0.5, rising at 0.1 per second
    let state = try layer.interruptedOpacityState().unwrap()
    expect(state.value).to(beApproximatelyEqual(to: 0.5, within: 1e-3))
    expect(state.velocity).to(beApproximatelyEqual(to: 0.1, within: 1e-3))
  }

  func test_interruptedOpacityState_animationBeginningAtTheCommit_hasTheReplacedVelocity() throws {
    // given: a layer at 1, halfway through a 10 s fade in from 0, showing 0.5 and rising at 0.1 per second
    let layer = CALayer()
    layer.opacity = 1
    addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)

    // when: an animation to 0.8 that begins at the commit replaces it
    AnimationClock.beginsAtCommit = true
    layer.animateOpacity(to: 0.8, timing: .linear(duration: 1))
    AnimationClock.beginsAtCommit = false

    // then: the animation hasn't begun, so the layer still shows 0.5, rising at 0.1 per second
    expect(try unwrap(layer.animation(forKey: "opacity")).beginTime) == 0
    let state = try layer.interruptedOpacityState().unwrap()
    expect(state.value).to(beApproximatelyEqual(to: 0.5, within: 1e-3))
    expect(state.velocity).to(beApproximatelyEqual(to: 0.1, within: 1e-3))
  }

  func test_interruptedOpacityState_animationNotBegun_opacitySetDirectly_hasTheReplacedState() throws {
    // given: a layer at 1, halfway through a 10 s fade in from 0, showing 0.5 and rising at 0.1 per second
    let layer = CALayer()
    layer.opacity = 1
    addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)

    // when: an animation to 0.8 replaces it, and the opacity is set directly to 0.2, at the current time
    layer.animateOpacity(to: 0.8, timing: .linear(duration: 1))
    layer.disableActions(for: "opacity") {
      layer.opacity = 0.2
    }

    // then: the layer still shows 0.5, rising at 0.1 per second
    let state = try layer.interruptedOpacityState().unwrap()
    expect(state.value).to(beApproximatelyEqual(to: 0.5, within: 1e-3))
    expect(state.velocity).to(beApproximatelyEqual(to: 0.1, within: 1e-3))
  }

  func test_interruptedOpacityState_animationNotBegun_replacedNothing_hasNoVelocity() throws {
    // given: a layer at 0.3 with nothing in flight
    let layer = CALayer()
    layer.opacity = 0.3

    // when: an animation to 1 starts at the current time, so it hasn't begun
    layer.animateOpacity(to: 1, timing: .linear(duration: 1))

    // then: the layer shows 0.3 at rest
    let state = try layer.interruptedOpacityState().unwrap()
    expect(state.value).to(beApproximatelyEqual(to: 0.3, within: 1e-6))
    expect(state.velocity) == 0
  }

  func test_interruptedOpacityState_pausedTimelineAtZero_animationNotBegun_hasTheReplacedVelocity() throws {
    // given: a layer on a timeline paused at zero, at 1, halfway through a 10 s fade in from 0, showing 0.5 and rising
    // at 0.1 per second
    let layer = CALayer()
    layer.speed = 0
    layer.timeOffset = 0
    layer.opacity = 1
    addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)

    // when: an animation to 0.8 replaces it at the timeline's zero, which gives it the least positive begin time instead
    // of zero, so the new animation hasn't begun
    layer.animateOpacity(to: 0.8, timing: .linear(duration: 1))

    // then: the layer still shows 0.5, rising at 0.1 per second
    let state = try layer.interruptedOpacityState().unwrap()
    expect(state.value).to(beApproximatelyEqual(to: 0.5, within: 1e-3))
    expect(state.velocity).to(beApproximatelyEqual(to: 0.1, within: 1e-3))
  }

  func test_interruptedOpacityState_animationAddedEarlier_isEvaluatedFromItsBeginTime() throws {
    // given: a layer at 1, halfway through a 10 s fade in from 0, showing 0.5 and rising at 0.1 per second, and an
    // animation to 0.8 over a second that replaced it at 1000
    let layer = CALayer()
    layer.opacity = 1
    AnimationClock.sharingTime(at: 1000) {
      addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)
      layer.animateOpacity(to: 0.8, timing: .linear(duration: 1))
    }

    // when: reading the state a quarter second later
    let state = try AnimationClock.sharingTime(at: 1000.25) {
      try layer.interruptedOpacityState().unwrap()
    }

    // then: the new animation has begun, so the state is its own: a quarter of the way from 0.5 to 0.8, rising at 0.3
    // per second, instead of the motion it replaced
    expect(state.value).to(beApproximatelyEqual(to: 0.575, within: 1e-6))
    expect(state.velocity).to(beApproximatelyEqual(to: 0.3, within: 1e-6))
  }

  func test_interruptedOpacityState_animationBeganWithinTheSamplingInterval_hasItsOwnVelocity() throws {
    // given: a layer at 0.8, with an animation from 0.5 over a second that began a millisecond ago, shorter than the
    // velocity sampling interval
    let layer = CALayer()
    layer.opacity = 0.8
    AnimationClock.sharingTime(at: 1000) {
      addInFlightAnimation(to: layer, from: -0.3, progress: 0, duration: 1)
    }

    // when: reading the state
    let state = try AnimationClock.sharingTime(at: 1000.001) {
      try layer.interruptedOpacityState().unwrap()
    }

    // then: the rate is the animation's own 0.3 per second, measured from where it began, instead of mixing in the from
    // value it held before
    expect(state.value).to(beApproximatelyEqual(to: 0.5003, within: 1e-6))
    expect(state.velocity).to(beApproximatelyEqual(to: 0.3, within: 1e-6))
  }

  func test_animateOpacity_twiceAtTheSameTime_springCarriesTheVelocityShown() throws {
    // given: a layer at 1, halfway through a 10 s fade in from 0, showing 0.5 and rising at 0.1 per second
    let layer = CALayer()
    layer.opacity = 1
    addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)

    // when: an animation to 0.8 replaces it, then a spring to 0 replaces that one, at the same time
    layer.animateOpacity(to: 0.8, timing: .linear(duration: 1))
    layer.animateOpacity(to: 0, timing: .spring())

    // then: the spring continues from the shown 0.5 with the shown velocity
    let spring = try (layer.basicAnimations(forKeyPath: "opacity").first as? CASpringAnimation).unwrap()
    expect(try (spring.fromValue as? Float).unwrap()).to(beApproximatelyEqual(to: 0.5, within: 1e-3))
    // opacity velocity +0.1/s over a delta of 0.5 towards 0 is -0.2 in Core Animation's convention
    expect(spring.initialVelocity).to(beApproximatelyEqual(to: -0.2, within: 0.01))
  }

  func test_animateOpacity_springWithNegativeDelay_carriesTheVelocityShown() throws {
    for delay in [-0.5, -.infinity] {
      // given: a layer at 1, halfway through a 10 s fade in from 0, showing 0.5 and rising at 0.1 per second
      let layer = CALayer()
      layer.opacity = 1
      addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)

      // when: a spring to 0 with a negative delay replaces it
      layer.animateOpacity(to: 0, timing: .spring(delay: delay))

      // then: the spring begins now, as without a delay, so it continues from the shown 0.5 with the shown velocity,
      // instead of from rest
      let spring = try (layer.basicAnimations(forKeyPath: "opacity").first as? CASpringAnimation).unwrap()
      expect(spring.beginTime, "delay \(delay)") == layer.currentTime
      expect(try (spring.fromValue as? Float).unwrap(), "delay \(delay)").to(beApproximatelyEqual(to: 0.5, within: 1e-3))
      // opacity velocity +0.1/s over a delta of 0.5 towards 0 is -0.2 in Core Animation's convention
      expect(spring.initialVelocity, "delay \(delay)").to(beApproximatelyEqual(to: -0.2, within: 0.01))
    }
  }

  func test_interruptedOpacityState_keyframeAnimation_isEvaluated() throws {
    // given: a layer at 1 whose opacity animates through 0.2, 0.6 and 1 over two seconds, from 1000
    let layer = CALayer()
    layer.opacity = 1
    let keyframeAnimation = CAKeyframeAnimation(keyPath: "opacity")
    keyframeAnimation.values = [0.2, 0.6, 1.0]
    keyframeAnimation.beginTime = 1000
    keyframeAnimation.duration = 2
    layer.add(keyframeAnimation, forKey: "keyframes")

    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessage = message
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: reading the state half a second in
    let state = try AnimationClock.sharingTime(at: 1000.5) {
      try layer.interruptedOpacityState().unwrap()
    }

    // then: it's halfway between the first two keyframes, rising at 0.4 per second, without an assertion
    expect(assertionMessage) == nil
    expect(state.value).to(beApproximatelyEqual(to: 0.4, within: 1e-6))
    expect(state.velocity).to(beApproximatelyEqual(to: 0.4, within: 1e-6))
  }

  func test_interruptedOpacityState_animationThatDoesNotShow_isLeftOut() throws {
    let cases: [(name: String, beginTime: TimeInterval, fillMode: CAMediaTimingFillMode, isRemovedOnCompletion: Bool, value: Float)] = [
      ("scheduled later, without a backwards fill", 1001, .removed, true, 0.5),
      ("scheduled later, with a backwards fill", 1001, .backwards, true, 0),
      ("ended, removed on completion", 998, .both, true, 0.5),
      ("ended, kept without a forwards fill", 998, .backwards, false, 0.5),
      ("ended, kept with a forwards fill", 998, .forwards, false, 1),
    ]
    for testCase in cases {
      // given: a layer at 0.5 with an animation from 0 to 1 over a second, which hasn't begun or has ended at 1000
      let layer = CALayer()
      layer.opacity = 0.5
      let animation = CABasicAnimation(keyPath: "opacity")
      animation.fromValue = 0.0
      animation.toValue = 1.0
      animation.beginTime = testCase.beginTime
      animation.duration = 1
      animation.fillMode = testCase.fillMode
      animation.isRemovedOnCompletion = testCase.isRemovedOnCompletion
      layer.add(animation, forKey: "opacity")

      // when: reading the state at 1000
      let state = try AnimationClock.sharingTime(at: 1000) {
        try layer.interruptedOpacityState().unwrap()
      }

      // then: the animation shows its from value before it begins only with a backwards fill, and its to value once it
      // has ended only when it's kept with a forwards fill, and otherwise the layer shows its model opacity, at rest
      expect(state.value, testCase.name) == testCase.value
      expect(state.velocity, testCase.name) == 0
    }
  }

  func test_interruptedOpacityState_jumpWithinTheSamplingInterval_isNotMeasuredAsARate() throws {
    func basicAnimation(from: Double, to: Double, beginTime: TimeInterval) -> CABasicAnimation {
      let animation = CABasicAnimation(keyPath: "opacity")
      animation.fromValue = from
      animation.toValue = to
      animation.beginTime = beginTime
      animation.duration = 1
      return animation
    }
    func keyframeAnimation(_ values: [Double], keyTimes: [NSNumber]?, calculationMode: CAAnimationCalculationMode) -> CAKeyframeAnimation {
      let animation = CAKeyframeAnimation(keyPath: "opacity")
      animation.values = values
      animation.keyTimes = keyTimes
      animation.calculationMode = calculationMode
      animation.beginTime = 1000
      animation.duration = 2
      return animation
    }
    // an animation that can't be evaluated, which ended at 1000
    let byValueAnimation = basicAnimation(from: 0, to: 1, beginTime: 999)
    byValueAnimation.byValue = 1.0
    // a fade in from 0 over 10 s, halfway at 1000, rising at 0.1 per second
    let fade = basicAnimation(from: -1, to: 0, beginTime: 995)
    fade.duration = 10
    fade.isAdditive = true

    let cases: [(name: String, opacity: Float, animations: [CAPropertyAnimation], time: TimeInterval, value: Float, velocity: ClosedRange<Double>)] = [
      ("an animation that begins now, without a backwards fill", 1, [basicAnimation(from: 0.5, to: 1, beginTime: 1000)], 1000, 0.5, 0 ... 0),
      ("an animation that ended a millisecond ago, on another value than the model's", 0.5, [basicAnimation(from: 0, to: 1, beginTime: 999)], 1000.001, 0.5, 0 ... 0),
      ("a discrete keyframe animation that stepped a millisecond ago", 1, [keyframeAnimation([0.2, 0.8], keyTimes: nil, calculationMode: .discrete)], 1001.001, 0.8, 0 ... 0),
      (
        "a keyframe animation that jumped a millisecond ago, between keyframes at one key time",
        1,
        [keyframeAnimation([0, 0.2, 0.8, 1], keyTimes: [0, 0.5, 0.5, 1], calculationMode: .linear)],
        1001.001,
        0.8002,
        0 ... 0.2
      ),
      ("an animation that can't be evaluated and ended a millisecond ago, with a fade in", 1, [byValueAnimation, fade], 1000.001, 0.5001, 0.0999 ... 0.1001),
    ]
    for testCase in cases {
      // given: a layer with opacity animations, one of which makes the opacity jump within the sampling interval
      let layer = CALayer()
      layer.opacity = testCase.opacity
      for (index, animation) in testCase.animations.enumerated() {
        layer.add(animation, forKey: "opacity-\(index)")
      }

      var assertionMessage: String?
      Assert.setTestAssertionFailureHandler { message, _, _, _ in
        assertionMessage = message
      }
      defer {
        Assert.resetTestAssertionFailureHandler()
      }

      // when: reading the state
      let state = try AnimationClock.sharingTime(at: testCase.time) {
        try layer.interruptedOpacityState().unwrap()
      }

      // then: the opacity is the one that shows, and the rate is of the motion that shows now, at most its own rate,
      // instead of the jump over the sampling interval, which would be 24 per second or more
      expect(assertionMessage, testCase.name) == nil
      expect(state.value, testCase.name).to(beApproximatelyEqual(to: testCase.value, within: 1e-5))
      expect(testCase.velocity.contains(state.velocity), "\(testCase.name): \(state.velocity)") == true
    }
  }

  func test_interruptedOpacityState_unevaluableAnimation_assertsAndIsThePresentationOpacity() throws {
    // given: a hosted layer at 0.5 with a repeating animation that holds 0.2, which can't be evaluated, and shows it
    let testWindow = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 10, height: 10)
    layer.opacity = 0.5
    testWindow.layer.addSublayer(layer)
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0.2
    animation.toValue = 0.2
    animation.duration = 100
    animation.repeatCount = 2
    layer.add(animation, forKey: "opacity")
    CATransaction.flush()
    expect(layer.presentation()?.opacity).toEventually(beEqual(to: 0.2))

    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessage = message
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: reading the state
    let state = try layer.interruptedOpacityState().unwrap()

    // then: it asserts, and the state is the opacity the presentation layer shows, at rest
    expect(assertionMessage?.hasPrefix("unsupported in-flight opacity animation")) == true
    expect(state.value) == 0.2
    expect(state.velocity) == 0
  }

  func test_interruptedOpacityState_unevaluableAnimation_withoutPresentation_isTheModelOpacity() throws {
    // given: a layer at 0.5 without a presentation layer, with a repeating animation, which can't be evaluated
    let layer = CALayer()
    layer.opacity = 0.5
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0.2
    animation.toValue = 0.2
    animation.duration = 100
    animation.repeatCount = 2
    layer.add(animation, forKey: "opacity")

    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessage = message
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: reading the state
    let state = try layer.interruptedOpacityState().unwrap()

    // then: it asserts, and the state is the model opacity, at rest
    expect(assertionMessage?.hasPrefix("unsupported in-flight opacity animation")) == true
    expect(state.value) == 0.5
    expect(state.velocity) == 0
  }

  #if canImport(AppKit)
  func test_interruptedOpacityState_matchesTheRenderedOpacity() throws {
    // given: a rendered layer at 1 with two additive animations adding -2, then +0.5, both fading out over 10 s
    let renderer = try PausedLayerRenderer(time: 10)
    let layer = renderer.layer
    layer.opacity = 1
    addInFlightAnimation(to: layer, from: -2, progress: 0, duration: 10, key: "a")
    addInFlightAnimation(to: layer, from: 0.5, progress: 0, duration: 10, key: "b")

    for time in [10.0, 15.0] {
      // when: moving the timeline
      renderer.move(to: time)

      // then: the computed opacity is the rendered one
      let computedOpacity = try Double(layer.interruptedOpacityState().unwrap().value)
      expect(renderer.renderedOpacity(), "\(time)").to(beApproximatelyEqual(to: computedOpacity, within: 0.01))
    }
  }
  #endif

  // MARK: - Helpers

  /// Adds a linear additive opacity animation from `from` to 0 that is `progress` of the way through.
  private func addInFlightAnimation(to layer: CALayer, from: Double, progress: Double, duration: TimeInterval, key: String = "opacity") {
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = from
    animation.toValue = 0.0
    animation.duration = duration
    animation.timingFunction = CAMediaTimingFunction(name: .linear)
    animation.isAdditive = true
    animation.beginTime = layer.currentTime - duration * progress
    layer.add(animation, forKey: key)
  }
}
