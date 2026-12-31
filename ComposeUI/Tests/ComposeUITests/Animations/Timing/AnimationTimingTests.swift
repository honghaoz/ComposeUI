//
//  AnimationTimingTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 3/29/25.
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

class AnimationTimingTests: XCTestCase {

  func test_linear() {
    // when: creating a linear timing with default values
    do {
      let timing = AnimationTiming.linear()

      // then: the timing uses the linear timing function with default duration, delay, and speed
      expect(timing.timing) == .timingFunction(Animations.defaultAnimationDuration, CAMediaTimingFunction(name: .linear))
      expect(timing.timing.duration) == Animations.defaultAnimationDuration
      expect(timing.delay) == 0
      expect(timing.speed) == 1
    }

    // when: creating a linear timing with custom values
    do {
      let timing = AnimationTiming.linear(duration: 2, delay: 2, speed: 2)

      // then: the timing uses the custom duration, delay, and speed
      expect(timing.timing) == .timingFunction(2, CAMediaTimingFunction(name: .linear))
      expect(timing.timing.duration) == 2
      expect(timing.delay) == 2
      expect(timing.speed) == 2
    }
  }

  func test_easeIn() {
    // when: creating an ease in timing with default values
    do {
      let timing = AnimationTiming.easeIn()

      // then: the timing uses the ease in timing function with default duration, delay, and speed
      expect(timing.timing) == .timingFunction(Animations.defaultAnimationDuration, CAMediaTimingFunction(name: .easeIn))
      expect(timing.timing.duration) == Animations.defaultAnimationDuration
      expect(timing.delay) == 0
      expect(timing.speed) == 1
    }

    // when: creating an ease in timing with custom values
    do {
      let timing = AnimationTiming.easeIn(duration: 2, delay: 2, speed: 2)

      // then: the timing uses the custom duration, delay, and speed
      expect(timing.timing) == .timingFunction(2, CAMediaTimingFunction(name: .easeIn))
      expect(timing.timing.duration) == 2
      expect(timing.delay) == 2
      expect(timing.speed) == 2
    }
  }

  func test_easeOut() {
    // when: creating an ease out timing with default values
    do {
      let timing = AnimationTiming.easeOut()

      // then: the timing uses the ease out timing function with default duration, delay, and speed
      expect(timing.timing) == .timingFunction(Animations.defaultAnimationDuration, CAMediaTimingFunction(name: .easeOut))
      expect(timing.timing.duration) == Animations.defaultAnimationDuration
      expect(timing.delay) == 0
      expect(timing.speed) == 1
    }

    // when: creating an ease out timing with custom values
    do {
      let timing = AnimationTiming.easeOut(duration: 2, delay: 2, speed: 2)

      // then: the timing uses the custom duration, delay, and speed
      expect(timing.timing) == .timingFunction(2, CAMediaTimingFunction(name: .easeOut))
      expect(timing.timing.duration) == 2
      expect(timing.delay) == 2
      expect(timing.speed) == 2
    }
  }

  func test_easeInEaseOut() {
    // when: creating an ease in ease out timing with default values
    do {
      let timing = AnimationTiming.easeInEaseOut()

      // then: the timing uses the ease in ease out timing function with default duration, delay, and speed
      expect(timing.timing) == .timingFunction(Animations.defaultAnimationDuration, CAMediaTimingFunction(name: .easeInEaseOut))
      expect(timing.timing.duration) == Animations.defaultAnimationDuration
      expect(timing.delay) == 0
      expect(timing.speed) == 1
    }

    // when: creating an ease in ease out timing with custom values
    do {
      let timing = AnimationTiming.easeInEaseOut(duration: 2, delay: 2, speed: 2)

      // then: the timing uses the custom duration, delay, and speed
      expect(timing.timing) == .timingFunction(2, CAMediaTimingFunction(name: .easeInEaseOut))
      expect(timing.timing.duration) == 2
      expect(timing.delay) == 2
      expect(timing.speed) == 2
    }
  }

  func test_spring() {
    // when: creating a spring timing with default values
    do {
      let timing = AnimationTiming.spring()
      let springDescriptor = SpringDescriptor(dampingRatio: Animations.defaultSpringDampingRatio, response: Animations.defaultSpringResponse, initialVelocity: 0)

      // then: the timing uses the default spring descriptor with the settling duration, default delay, and speed
      expect(timing.timing) == .spring(springDescriptor, duration: nil)
      expect(timing.timing.duration) == springDescriptor.settlingDuration()
      expect(timing.delay) == 0
      expect(timing.speed) == 1
    }

    // when: creating a spring timing with custom values
    do {
      let timing = AnimationTiming.spring(dampingRatio: 0.5, response: 0.5, initialVelocity: 0.5, duration: 2, delay: 2, speed: 2)

      // then: the timing uses the custom spring descriptor, duration, delay, and speed
      expect(timing.timing) == .spring(SpringDescriptor(dampingRatio: 0.5, response: 0.5, initialVelocity: 0.5), duration: 2)
      expect(timing.timing.duration) == 2
      expect(timing.delay) == 2
      expect(timing.speed) == 2
    }
  }

  func test_init_speedNotPositive_assertsAndFallsBackToOne() {
    // given: an assertion handler that records the messages
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    for speed in [0, -1, CGFloat.nan, 1e-50] {
      // when: creating a timing with a speed that never moves the animation forward, including one too small for Core
      // Animation's `Float` speed, which rounds it to 0
      assertionMessages = []
      let timing = AnimationTiming(timing: .timingFunction(1), speed: speed)

      // then: it asserts and falls back to a speed of 1
      expect(assertionMessages) == ["the speed must be positive as a Float, got \(speed)"]
      expect(timing.speed) == 1
    }
  }

  func test_init_delayNotFinite_assertsAndFallsBackToNoDelay() {
    // given: an assertion handler that records the messages
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    for delay in [TimeInterval.infinity, .nan] {
      // when: creating a timing with a delay that never starts the animation
      assertionMessages = []
      let timing = AnimationTiming(timing: .timingFunction(1), delay: delay)

      // then: it asserts and falls back to no delay
      expect(assertionMessages) == ["the delay must be finite, got \(delay)"]
      expect(timing.delay) == 0
    }
  }

  func test_init_timingFunctionDurationNotFinite_assertsAndFallsBackToDefaultDuration() {
    // given: an assertion handler that records the messages
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    for duration in [TimeInterval.infinity, .nan] {
      // when: creating a linear timing with a duration that never moves the animation past its start
      assertionMessages = []
      let timing = AnimationTiming.linear(duration: duration)

      // then: it asserts and falls back to the default duration, keeping the timing function
      expect(assertionMessages) == ["the timing function's duration must be finite, got \(duration)"]
      expect(timing.timing) == .timingFunction(Animations.defaultAnimationDuration, CAMediaTimingFunction(name: .linear))
    }
  }

  func test_init_springDurationNotFinite_assertsAndFallsBackToSpringDuration() {
    // given: an assertion handler that records the messages
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    for duration in [TimeInterval.infinity, .nan] {
      // when: creating a spring timing with a duration that isn't finite, over which Core Animation holds the start
      assertionMessages = []
      let timing = AnimationTiming.spring(dampingRatio: 0.5, response: 0.5, duration: duration)

      // then: it asserts and falls back to the spring's own duration
      expect(assertionMessages) == ["the spring's duration must be finite, got \(duration)"]
      expect(timing.timing) == .spring(SpringDescriptor(dampingRatio: 0.5, response: 0.5, initialVelocity: 0), duration: nil)
    }
  }

  func test_init_edgeValues_areKept() {
    // given: an assertion handler that records the messages
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }
    let undampedSpring = SpringDescriptor(dampingRatio: 0, response: 0.5, initialVelocity: 0)

    let slowestSpeed = CGFloat(Float.leastNonzeroMagnitude)

    // when: creating timings that snap, have a delay that is ignored, run at an instant speed or the slowest speed Core
    // Animation can store, or never settle
    let timings = [
      AnimationTiming(timing: .timingFunction(0)),
      AnimationTiming(timing: .timingFunction(-.infinity)),
      AnimationTiming(timing: .timingFunction(1), delay: -.infinity),
      AnimationTiming(timing: .timingFunction(1), speed: .infinity),
      AnimationTiming(timing: .timingFunction(1), speed: slowestSpeed),
      AnimationTiming(timing: .spring(undampedSpring, duration: nil)),
    ]

    // then: they are kept without asserting
    expect(assertionMessages) == []
    expect(timings.map(\.timing)) == [.timingFunction(0), .timingFunction(-.infinity), .timingFunction(1), .timingFunction(1), .timingFunction(1), .spring(undampedSpring, duration: nil)]
    expect(timings.map(\.delay)) == [0, 0, -.infinity, 0, 0, 0]
    expect(timings.map(\.speed)) == [1, 1, 1, .infinity, slowestSpeed, 1]
  }

  func test_scaled_spring_keepsTheMotion() {
    // given: a spring with an initial velocity
    let spring = AnimationTiming.spring(dampingRatio: 0.4, response: 1, initialVelocity: 3).timing
    let animation = CABasicAnimation.makeAnimation(AnimationTiming(timing: spring))

    // when: its timing is made 4 times as fast
    let fastAnimation = CABasicAnimation.makeAnimation(AnimationTiming(timing: spring.scaled(by: 4)))

    // then: it's at the same progress at the same fraction of its duration
    expect(fastAnimation.duration).to(beApproximatelyEqual(to: animation.duration / 4, within: 1e-6))
    for fraction: Float in [0.05, 0.1, 0.2, 0.5, 0.9] {
      expect(AnimationCurve(fastAnimation).progress(atFraction: Double(fraction))).to(beApproximatelyEqual(to: AnimationCurve(animation).progress(atFraction: Double(fraction)), within: 1e-3))
    }
  }

  func test_scaled_spring() {
    // given: a spring
    let spring = SpringDescriptor(initialVelocity: 3, mass: 1, stiffness: 100, damping: 10)

    // then: the spring is scaled with its duration, and one without a duration gets the one that its animation has
    let fastSpring = SpringDescriptor(initialVelocity: 6, mass: 1, stiffness: 400, damping: 20)
    expect(AnimationTiming.Timing.spring(spring, duration: 3).scaled(by: 2)) == .spring(fastSpring, duration: 1.5)
    expect(AnimationTiming.Timing.spring(spring, duration: nil).scaled(by: 2)) == .spring(fastSpring, duration: spring.perceptualDuration() / 2)
    expect(AnimationTiming.Timing.spring(spring, duration: nil).scaled(by: 1)) == .spring(spring, duration: spring.perceptualDuration())
  }

  func test_scaled_spring_criticallyDamped_duration() {
    // given: a critically damped spring, whose scaled damping ratio can round to just below 1
    let spring = AnimationTiming.spring(dampingRatio: 1, response: 0.3).timing
    let duration = CABasicAnimation.makeAnimation(AnimationTiming(timing: spring)).duration

    for speed in [0.75, 1.5, 3] {
      // when: making an animation of the scaled spring
      let animation = CABasicAnimation.makeAnimation(AnimationTiming(timing: spring.scaled(by: speed)))

      // then: its duration is scaled by the speed
      expect(animation.duration).to(beApproximatelyEqual(to: duration / speed, within: 1e-9))
    }
  }

  func test_scaled_spring_undamped_neverFinishes() {
    // given: a spring without damping, which never settles
    let spring = AnimationTiming.spring(dampingRatio: 0, response: 0.5).timing

    for speed in [0.5, 2] {
      // when: making an animation of the scaled spring
      let animation = CABasicAnimation.makeAnimation(AnimationTiming(timing: spring.scaled(by: speed)))

      // then: it still never finishes
      expect(CAAnimation.neverFinishes(duration: animation.duration)) == true
    }
  }

  func test_scaled_timingFunction() {
    // given: a timing function
    let easeIn = CAMediaTimingFunction(name: .easeIn)

    // then: the duration changes
    expect(AnimationTiming.Timing.timingFunction(4, easeIn).scaled(by: 2)) == .timingFunction(2, easeIn)
    expect(AnimationTiming.Timing.timingFunction(4, easeIn).scaled(by: 0.5)) == .timingFunction(8, easeIn)
  }

  func test_scaled_durationNaN_isStillReported() {
    // given: an assertion handler that records the messages
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: creating a timing from a scaled one with an invalid duration
    let timing = AnimationTiming(timing: AnimationTiming.Timing.timingFunction(.nan).scaled(by: 2))

    // then: it asserts and falls back to the default duration, as without scaling
    expect(assertionMessages) == ["the timing function's duration must be finite, got nan"]
    expect(timing.timing) == .timingFunction(Animations.defaultAnimationDuration)
  }

  func test_scaled_invalidSpeed_assertsAndKeepsTheTiming() {
    // given: an assertion handler that records the messages
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    for speed in [0, -1, Double.infinity, .nan] {
      // when: scaling a timing by a speed that gives it no valid duration
      assertionMessages = []
      let timing = AnimationTiming.Timing.timingFunction(4).scaled(by: speed)

      // then: it asserts and keeps the timing
      expect(assertionMessages) == ["the speed must be finite and greater than 0, got \(speed)"]
      expect(timing) == .timingFunction(4)
    }
  }
}
