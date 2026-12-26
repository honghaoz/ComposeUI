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

  func test_interruptedOpacityState_animationAddedWithoutABeginTime_coversTheRunningOne() throws {
    // given: a layer halfway through a 10 s fade in from 0
    let layer = CALayer()
    layer.opacity = 1
    addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)

    // when: adding an animation from 0.2 that begins at the commit
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0.2
    animation.toValue = 0.4
    animation.duration = 1
    layer.add(animation, forKey: "own")

    // then: the layer shows the start of that animation, at rest
    let state = try layer.interruptedOpacityState().unwrap()
    expect(state.value).to(beApproximatelyEqual(to: 0.2, within: 1e-6))
    expect(state.velocity) == 0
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

  func test_interruptedOpacityState_animationPlayingBackwards_hasNoVelocity() throws {
    // given: a layer with an animation from 0.2 to 0.8 over a second that plays backwards
    let layer = CALayer()
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0.2
    animation.toValue = 0.8
    animation.beginTime = 1000
    animation.duration = 1
    animation.speed = -1
    layer.add(animation, forKey: "opacity")

    // when: reading the state a millisecond after it began, at the wrap from its start to its end
    let state = try AnimationClock.sharingTime(at: 1000.001) {
      try layer.interruptedOpacityState().unwrap()
    }

    // then: it's near its end, and the wrap isn't taken for its motion
    expect(state.value).to(beApproximatelyEqual(to: 0.7994, within: 1e-6))
    expect(state.velocity) == 0
  }

  func test_interruptedOpacityState_onALayerPausedAtZero_followsTheTimeline() throws {
    // given: a hosted layer paused at zero, with a committed fade to 0.5 over two seconds that replaced another one at 1
    let testWindow = TestWindow()
    let layer = CALayer()
    layer.speed = 0
    testWindow.layer.addSublayer(layer)
    CATransaction.flush()
    AnimationClock.beginsAtCommit = true
    defer {
      AnimationClock.beginsAtCommit = false
    }
    layer.animateOpacity(to: 0, timing: .linear(duration: 2))
    layer.animateOpacity(to: 0.5, timing: .linear(duration: 2))
    CATransaction.flush()

    // when: moving its timeline to one second
    layer.timeOffset = 1
    CATransaction.flush()

    // then: it's halfway, not at the opacity that it replaced
    expect(try layer.interruptedOpacityState().unwrap().value) == 0.75
    expect(layer.presentation()?.opacity) == 0.75
  }

  #if canImport(UIKit)
  func test_interruptedOpacityState_fadeOfUIKitThatIsNotCommitted_isAtItsStart() throws {
    for delay in [0, 0.5] {
      // given: a view that UIKit fades out, which gives the animation only a from value
      let view = UIView()
      UIView.animate(withDuration: 1, delay: delay) {
        view.alpha = 0
      }
      let animation = try (view.layer.animation(forKey: "opacity") as? CABasicAnimation).unwrap()
      expect(animation.toValue == nil, "\(delay)") == true

      // then: it still shows
      expect(try view.layer.interruptedOpacityState().unwrap().value, "\(delay)") == 1
    }
  }
  #endif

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

  func test_interruptedOpacityState_keyframeAnimation_addsItsOpacityAndNoRate() throws {
    func keyframeAnimation(_ values: [Double], keyTimes: [NSNumber]?, calculationMode: CAAnimationCalculationMode = .linear, duration: TimeInterval = 2) -> CAKeyframeAnimation {
      let animation = CAKeyframeAnimation(keyPath: "opacity")
      animation.values = values
      animation.keyTimes = keyTimes
      animation.calculationMode = calculationMode
      animation.beginTime = 1000
      animation.duration = duration
      return animation
    }
    // keyframes at 0, with a timing function that starts below 0, where the animation shows its first value
    let dippingKeyframes = keyframeAnimation([0.2, 0.8, 1], keyTimes: [0, 0, 1], duration: 1)
    dippingKeyframes.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, -1, 0.7, 1)
    let keptKeyframes = keyframeAnimation([0, 0.3, 0.6], keyTimes: [0, 0.99, 1], duration: 1)
    keptKeyframes.isRemovedOnCompletion = false
    keptKeyframes.fillMode = .forwards

    let cases: [(name: String, animation: CAKeyframeAnimation, time: TimeInterval, value: Float)] = [
      ("between keyframes", keyframeAnimation([0.2, 0.6, 1], keyTimes: nil), 1000.5, 0.4),
      ("at a key time", keyframeAnimation([0, 0.5, 1], keyTimes: [0, 0.5, 1]), 1001, 0.5),
      ("a millisecond after a key time", keyframeAnimation([0, 0.5, 1], keyTimes: [0, 0.5, 1]), 1001.001, 0.5005),
      ("a millisecond after a keyframe, without key times", keyframeAnimation([0, 0.5, 1], keyTimes: nil), 1001.001, 0.5005),
      ("a millisecond after a discrete step", keyframeAnimation([0.2, 0.8], keyTimes: nil, calculationMode: .discrete), 1001.001, 0.8),
      ("a millisecond after a jump between keyframes at one key time", keyframeAnimation([0, 0.2, 0.8, 1], keyTimes: [0, 0.5, 0.5, 1]), 1001.001, 0.8002),
      ("a millisecond after it begins, where its timing function is below 0, with keyframes at 0", dippingKeyframes, 1000.001, 0.2),
      ("a millisecond after it ended, kept with a forwards fill", keptKeyframes, 1001.001, 0.6),
    ]
    for testCase in cases {
      // given: a layer at 1 with a keyframe animation of its opacity, from 1000
      let layer = CALayer()
      layer.opacity = 1
      layer.add(testCase.animation, forKey: "keyframes")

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

      // then: the opacity is the one that the keyframes show, and it has no rate, which is a number too, without an
      // assertion
      expect(assertionMessage, testCase.name) == nil
      expect(state.value, testCase.name).to(beApproximatelyEqual(to: testCase.value, within: 1e-5))
      expect(state.velocity, testCase.name) == 0
    }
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

  func test_interruptedOpacityState_atEachPhaseOfAnAnimation() throws {
    // the times around an animation from 1000 to 1002, and whether the animation is in flight then
    let times: [(name: String, time: TimeInterval, phase: AnimationPhase)] = [
      ("well before it begins", 990, .before),
      ("a millisecond before it begins", 999.999, .before),
      ("as it begins", 1000, .start),
      ("a millisecond after it begins", 1000.001, .inFlight),
      ("halfway", 1001, .inFlight),
      ("a millisecond before it ends", 1001.999, .inFlight),
      ("as it ends", 1002, .after),
      ("a millisecond after it ends", 1002.001, .after),
      ("well after it ends", 1010, .after),
    ]
    let fills: [(name: String, fillMode: CAMediaTimingFillMode, isRemovedOnCompletion: Bool)] = [
      ("without a fill", .removed, true),
      ("with a backwards fill", .backwards, true),
      ("kept with a forwards fill", .forwards, false),
      ("kept with both fills", .both, false),
      ("removed with both fills", .both, true),
    ]
    let kinds: [(name: String, isAdditive: Bool, from: Double, to: Double)] = [
      ("an animation", false, 0.2, 0.6),
      ("an additive animation", true, -0.1, 0.1),
    ]
    for kind in kinds {
      for fill in fills {
        for isOverAFade in [false, true] {
          for (timeName, time, phase) in times {
            // given: a layer at 0.5 with a linear animation over two seconds from 1000, alone or over an additive fade
            // in from 0.3 over 100 s from 950, which is in flight at each time, rising at 0.002 per second, with
            // opacities that stay within 0 to 1, so nothing is clamped
            let layer = CALayer()
            layer.opacity = 0.5
            if isOverAFade {
              let fade = CABasicAnimation(keyPath: "opacity")
              fade.fromValue = -0.2
              fade.toValue = 0.0
              fade.beginTime = 950
              fade.duration = 100
              fade.isAdditive = true
              layer.add(fade, forKey: "fade")
            }
            let animation = CABasicAnimation(keyPath: "opacity")
            animation.fromValue = kind.from
            animation.toValue = kind.to
            animation.beginTime = 1000
            animation.duration = 2
            animation.fillMode = fill.fillMode
            animation.isRemovedOnCompletion = fill.isRemovedOnCompletion
            animation.isAdditive = kind.isAdditive
            layer.add(animation, forKey: "opacity")

            // when: reading the state at the time
            let state = try AnimationClock.sharingTime(at: time) {
              try layer.interruptedOpacityState().unwrap()
            }

            // then: the animation shows its start before it begins only with a backwards fill, and its end once it has
            // ended only when it's kept with a forwards fill. it adds its rate only while it's in flight, and is at rest
            // as it begins, and an animation that isn't additive covers the fade's opacity and rate while it shows
            let below = 0.5 + (isOverAFade ? -0.2 * (1 - (time - 950) / 100) : 0)
            let belowRate = isOverAFade ? 0.002 : 0
            let progress: Double?
            switch phase {
            case .before:
              progress = fill.fillMode == .backwards || fill.fillMode == .both ? 0 : nil
            case .start,
                 .inFlight:
              progress = (time - 1000) / 2
            case .after:
              progress = !fill.isRemovedOnCompletion && (fill.fillMode == .forwards || fill.fillMode == .both) ? 1 : nil
            }
            let ownRate = phase == .inFlight ? (kind.to - kind.from) / 2 : 0
            let expected: (value: Double, rate: Double)
            if let progress {
              let ownValue = kind.from + (kind.to - kind.from) * progress
              expected = kind.isAdditive ? (below + ownValue, belowRate + ownRate) : (ownValue, ownRate)
            } else {
              expected = (below, belowRate)
            }
            let description = "\(kind.name) \(fill.name)\(isOverAFade ? ", over a fade" : ""), \(timeName)"
            expect(Double(state.value), description).to(beApproximatelyEqual(to: expected.value, within: 1e-6))
            expect(state.velocity, description).to(beApproximatelyEqual(to: expected.rate, within: 1e-6))
          }
        }
      }
    }
  }

  func test_interruptedOpacityState_animationThatBeganOrEndedWithinTheSamplingInterval_isNotMeasuredAsARate() throws {
    func basicAnimation(from: Double, to: Double, beginTime: TimeInterval) -> CABasicAnimation {
      let animation = CABasicAnimation(keyPath: "opacity")
      animation.fromValue = from
      animation.toValue = to
      animation.beginTime = beginTime
      animation.duration = 1
      return animation
    }
    func keptAnimation() -> CABasicAnimation {
      let animation = basicAnimation(from: 0, to: 0.6, beginTime: 999)
      animation.isRemovedOnCompletion = false
      animation.fillMode = .forwards
      return animation
    }
    // an animation that can't be evaluated, which ended at 1000
    let byValueAnimation = basicAnimation(from: 0, to: 1, beginTime: 999)
    byValueAnimation.toValue = nil
    byValueAnimation.byValue = 1.0
    // a fade in from 0 over 10 s, halfway at 1000, rising at 0.1 per second
    let fade = basicAnimation(from: -1, to: 0, beginTime: 995)
    fade.duration = 10
    fade.isAdditive = true

    let pausedAnimation = basicAnimation(from: 0.2, to: 0.6, beginTime: 999)
    pausedAnimation.speed = 0
    let fastAnimation = basicAnimation(from: 0, to: 0.6, beginTime: 999.9)
    fastAnimation.speed = 2
    let repeatedAnimation = basicAnimation(from: 0, to: 0.6, beginTime: 999)
    repeatedAnimation.repeatCount = 2
    // keyframes from 0.2 to 0.6 over 2 s from 999, halfway at 1000, under an additive animation from -0.1 over a second
    // from 999.5, halfway at 1000, rising at 0.1 per second
    let keyframeAnimation = CAKeyframeAnimation(keyPath: "opacity")
    keyframeAnimation.values = [0.2, 0.6]
    keyframeAnimation.beginTime = 999
    keyframeAnimation.duration = 2
    let animationOverKeyframes = basicAnimation(from: -0.1, to: 0, beginTime: 999.5)
    animationOverKeyframes.isAdditive = true

    // an animation halfway at a time so large that the sampling interval before it rounds to the time itself
    let farAnimation = basicAnimation(from: 0.2, to: 0.6, beginTime: 1e17 - 512)
    farAnimation.duration = 1024

    let cases: [(name: String, opacity: Float, animations: [CAPropertyAnimation], time: TimeInterval, value: Float, velocity: Double)] = [
      ("an animation at a time too large to tell a sampling interval before it from", 1, [farAnimation], 1e17, 0.4, 0.4 / 1024),
      ("an animation that begins now, without a backwards fill", 1, [basicAnimation(from: 0.5, to: 1, beginTime: 1000)], 1000, 0.5, 0),
      ("an animation that waits for the commit to begin", 1, [basicAnimation(from: 0.5, to: 1, beginTime: 0)], 1000, 0.5, 0),
      ("a paused animation", 1, [pausedAnimation], 1000, 0.2, 0),
      ("an animation at twice the speed", 1, [fastAnimation], 1000, 0.12, 1.2),
      ("an animation a millisecond after it repeats", 1, [repeatedAnimation], 1000.001, 0.0006, 0),
      ("an animation in flight over a keyframe animation", 1, [keyframeAnimation, animationOverKeyframes], 1000, 0.35, 0.1),
      ("an animation a millisecond before it ends", 0.5, [basicAnimation(from: 0, to: 0.6, beginTime: 999)], 999.999, 0.5994, 0.6),
      ("an animation that ended a millisecond ago, on another value than the model's", 0.5, [basicAnimation(from: 0, to: 1, beginTime: 999)], 1000.001, 0.5, 0),
      ("an animation that ends now, kept with a forwards fill", 0.5, [keptAnimation()], 1000, 0.6, 0),
      ("an animation that ended a millisecond ago, kept with a forwards fill", 0.5, [keptAnimation()], 1000.001, 0.6, 0),
      ("an animation that can't be evaluated and ended a millisecond ago, with a fade in", 1, [byValueAnimation, fade], 1000.001, 0.5001, 0.1),
    ]
    for testCase in cases {
      // given: a layer with opacity animations, one of which began or ended within the sampling interval, or does now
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

      // then: the opacity is the one that shows, and the rate is the one of the animations in flight now, each over
      // its own time: an animation that holds its start or its end, or doesn't show, is at rest, instead of its jump or
      // its last motion over the sampling interval
      expect(assertionMessage, testCase.name) == nil
      expect(state.value, testCase.name).to(beApproximatelyEqual(to: testCase.value, within: 1e-5))
      expect(state.velocity, testCase.name).to(beApproximatelyEqual(to: testCase.velocity, within: 1e-6))
    }
  }

  func test_interruptedOpacityState_animationThatBeganLessThanAMicrosecondAgo_countsAsAtItsStart() throws {
    func animation(keyframes: Bool = false, from: Double, to: Double, beginTime: TimeInterval, duration: TimeInterval = 1) -> CAPropertyAnimation {
      if keyframes {
        let animation = CAKeyframeAnimation(keyPath: "opacity")
        animation.values = [from, to]
        animation.beginTime = beginTime
        animation.duration = duration
        animation.isAdditive = true
        return animation
      } else {
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = from
        animation.toValue = to
        animation.beginTime = beginTime
        animation.duration = duration
        animation.isAdditive = true
        return animation
      }
    }
    // a time that a sum of two others rounds up to, so an animation that begins at the sum as written began a
    // rounding error before it
    let roundedUpTime = 0.1 + 0.2
    expect(roundedUpTime) > 0.3
    expect(roundedUpTime - 0.3) < 1e-15

    let cases: [(name: String, fadeBeginTime: TimeInterval, animation: CAPropertyAnimation, time: TimeInterval, value: Float, velocity: Double)] = [
      ("a keyframe animation that began a rounding error ago", 0.1, animation(keyframes: true, from: 0, to: 0, beginTime: 0.3), roundedUpTime, 0.55, 0.25),
      ("an animation that began a rounding error ago", 0.1, animation(from: 0.1, to: 0.2, beginTime: 0.3), roundedUpTime, 0.65, 0.25),
      ("an animation that began half a microsecond ago", 999.5, animation(from: 0.1, to: 0.2, beginTime: 1000), 1000 + 0.5e-6, 0.725, 0.25),
      // the shortest animation to try: a layer doesn't take an animation of a microsecond or less
      ("an animation of two microseconds that began half a microsecond ago", 999.5, animation(from: 0.1, to: 0.2, beginTime: 1000, duration: 2e-6), 1000 + 0.5e-6, 0.75, 0.25),
      ("an animation that began half a microsecond ago, after the fade began two microseconds ago", 1000 - 2e-6, animation(from: 0, to: -0.5, beginTime: 1000 - 0.5e-6, duration: 0.25), 1000, 0.5, 0.25),
      ("an animation that began two microseconds ago", 999.5, animation(from: 0.1, to: 0.2, beginTime: 1000), 1000 + 2e-6, 0.725, 0.35),
    ]
    for testCase in cases {
      // given: a layer at 1 with a fade in from 0.5 over two seconds, rising at 0.25 per second, and an additive
      // animation over it, or keyframes that add nothing
      let layer = CALayer()
      layer.opacity = 1
      let fade = CABasicAnimation(keyPath: "opacity")
      fade.fromValue = 0.5
      fade.toValue = 1.0
      fade.beginTime = testCase.fadeBeginTime
      fade.duration = 2
      layer.add(fade, forKey: "fade")
      layer.add(testCase.animation, forKey: "opacity")

      // when: reading the state
      let state = try AnimationClock.sharingTime(at: testCase.time) {
        try layer.interruptedOpacityState().unwrap()
      }

      // then: an animation that began less than a microsecond ago adds its opacity and no rate, as one at its start,
      // whatever it has moved by since, and the fade keeps its own rate, measured over its own time. an animation that
      // began earlier adds its own rate, measured since it began
      expect(state.value, testCase.name).to(beApproximatelyEqual(to: testCase.value, within: 1e-5))
      expect(state.velocity, testCase.name).to(beApproximatelyEqual(to: testCase.velocity, within: 1e-6))
    }
  }

  func test_interruptedOpacityState_rate_atABound() throws {
    let cases: [(name: String, from: Double, to: Double, isAdditive: Bool, value: Float, velocity: Double)] = [
      ("past the upper bound", 0.9, 1.3, false, 1, 0),
      ("at the upper bound, on its way past it", 0.8, 1.2, false, 1, 0),
      ("at the upper bound, on its way back", 1.2, 0.8, false, 1, -0.2),
      ("past the lower bound", 0.1, -0.3, false, 0, 0),
      ("at the lower bound, on its way past it", 0.2, -0.2, false, 0, 0),
      ("at the lower bound, on its way back", -0.2, 0.2, false, 0, 0.2),
      ("over an opacity held at the upper bound", -0.4, 0, true, 0.8, 0.2),
    ]
    for testCase in cases {
      // given: a layer at 1 with an additive animation from 0.5 over two seconds from 1000, which takes the opacity past
      // 1 at a rate of -0.25 per second, and an animation over two seconds from 1000 over it, halfway at 1001
      let layer = CALayer()
      layer.opacity = 1
      let pastTheBound = CABasicAnimation(keyPath: "opacity")
      pastTheBound.fromValue = 0.5
      pastTheBound.toValue = 0.0
      pastTheBound.beginTime = 1000
      pastTheBound.duration = 2
      pastTheBound.isAdditive = true
      layer.add(pastTheBound, forKey: "pastTheBound")
      let animation = CABasicAnimation(keyPath: "opacity")
      animation.fromValue = testCase.from
      animation.toValue = testCase.to
      animation.beginTime = 1000
      animation.duration = 2
      animation.isAdditive = testCase.isAdditive
      layer.add(animation, forKey: "opacity")

      // when: reading the state at 1001
      let state = try AnimationClock.sharingTime(at: 1001) {
        try layer.interruptedOpacityState().unwrap()
      }

      // then: an opacity that is past a bound, or at it on its way past it, is held at the bound, at rest, as after
      // the additive animation below. an opacity at a bound on its way back keeps its rate, and an animation over an
      // opacity held at a bound adds its own rate to none
      expect(state.value, testCase.name).to(beApproximatelyEqual(to: testCase.value, within: 1e-6))
      expect(state.velocity, testCase.name).to(beApproximatelyEqual(to: testCase.velocity, within: 1e-9))
    }
  }

  func test_interruptedOpacityState_unevaluableAnimation_assertsAndIsThePresentationOpacity() throws {
    // given: a hosted layer at 0.5 with a cumulative animation that holds 0.2, which can't be evaluated, and shows it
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
    animation.isCumulative = true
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

  func test_interruptedOpacityState_presentationOpacityThatIsNotANumber_isTheModelOpacity() throws {
    // given: a hosted layer at 0.5 on a paused timeline, with an animation whose timing function gives no number, which
    // the presentation layer shows no number for either
    let timeline = PausedTimeline(frame: CGRect(x: 0, y: 0, width: 10, height: 10), anchorPoint: CGPoint(x: 0.5, y: 0.5))
    let layer = timeline.layer
    layer.opacity = 0.5
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0.2
    animation.toValue = 0.8
    animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, -.infinity, 0.7, .infinity)
    animation.beginTime = 100
    animation.duration = 10
    layer.add(animation, forKey: "opacity")
    timeline.show(at: 105)
    expect(try unwrap(layer.presentation()).opacity.isNaN) == true

    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessage = message
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: reading the state
    let state = try layer.interruptedOpacityState().unwrap()

    // then: it asserts, and the state is the model opacity, at rest, instead of no number
    expect(assertionMessage?.hasPrefix("unsupported in-flight opacity animation")) == true
    expect(state.value) == 0.5
    expect(state.velocity) == 0
  }

  func test_interruptedOpacityState_unevaluableAnimation_withoutPresentation_isTheModelOpacity() throws {
    let cumulativeAnimation = CABasicAnimation(keyPath: "opacity")
    cumulativeAnimation.fromValue = 0.2
    cumulativeAnimation.toValue = 0.2
    cumulativeAnimation.duration = 100
    cumulativeAnimation.repeatCount = 2
    cumulativeAnimation.isCumulative = true
    // an animation in flight whose timing function gives no number
    let notFiniteAnimation = CABasicAnimation(keyPath: "opacity")
    notFiniteAnimation.fromValue = 0.2
    notFiniteAnimation.toValue = 0.8
    notFiniteAnimation.duration = 100
    notFiniteAnimation.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, -.infinity, 0.7, .infinity)
    notFiniteAnimation.beginTime = 950
    let notFiniteKeyframes = CAKeyframeAnimation(keyPath: "opacity")
    notFiniteKeyframes.values = [0.2, 0.5, 0.8]
    notFiniteKeyframes.duration = 100
    notFiniteKeyframes.timingFunctions = [CAMediaTimingFunction(controlPoints: 0.3, -.infinity, 0.7, .infinity), CAMediaTimingFunction(controlPoints: 0.3, -.infinity, 0.7, .infinity)]
    notFiniteKeyframes.beginTime = 975
    // an animation halfway between two values so large that the opacity is 0 and its rate is past the largest number
    let overflowingAnimation = CABasicAnimation(keyPath: "opacity")
    overflowingAnimation.fromValue = -1e305
    overflowingAnimation.toValue = 1e305
    overflowingAnimation.duration = 0x1p-16
    overflowingAnimation.beginTime = 1000 - 0x1p-17

    let cases: [(name: String, animation: CAPropertyAnimation)] = [
      ("a cumulative animation", cumulativeAnimation),
      ("an animation with a timing function that isn't finite", notFiniteAnimation),
      ("a keyframe animation with a timing function that isn't finite", notFiniteKeyframes),
      ("an animation with a rate that isn't finite", overflowingAnimation),
    ]
    for testCase in cases {
      // given: a layer at 0.5 without a presentation layer, with an animation whose opacity can't be evaluated, or
      // whose opacity or rate isn't a number at 1000
      let layer = CALayer()
      layer.opacity = 0.5
      layer.add(testCase.animation, forKey: "opacity")

      var assertionMessage: String?
      Assert.setTestAssertionFailureHandler { message, _, _, _ in
        assertionMessage = message
      }
      defer {
        Assert.resetTestAssertionFailureHandler()
      }

      // when: reading the state at 1000
      let state = try AnimationClock.sharingTime(at: 1000) {
        try layer.interruptedOpacityState().unwrap()
      }

      // then: it asserts, and the state is the model opacity, at rest
      expect(assertionMessage?.hasPrefix("unsupported in-flight opacity animation"), testCase.name) == true
      expect(state.value, testCase.name) == 0.5
      expect(state.velocity, testCase.name) == 0
    }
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

  /// Where a time is in an animation's duration.
  private enum AnimationPhase {

    /// Before the animation begins.
    case before

    /// As the animation begins.
    case start

    /// After the animation begins and before it ends.
    case inFlight

    /// As the animation ends, or after it.
    case after
  }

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
