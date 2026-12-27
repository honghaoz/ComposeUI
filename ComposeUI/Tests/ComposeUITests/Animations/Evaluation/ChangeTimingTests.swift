//
//  ChangeTimingTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/26/26.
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

class ChangeTimingTests: XCTestCase {

  // MARK: - Making a Timing

  func test_init_fromATiming_matchesTheTimingsAnimation() {
    // given: timing functions with a delay or a speed that a `Float` doesn't hold exactly, springs, and a timing of no
    // duration with a delay, whose animation makes a snap
    let customCurve = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
    let timings: [(name: String, timing: AnimationTiming)] = [
      ("linear", .linear(duration: 1)),
      ("ease in and out with a delay", .easeInEaseOut(duration: 0.3, delay: 0.2)),
      ("custom curve at 1.1 times the speed", AnimationTiming(timing: .timingFunction(0.5, customCurve), speed: 1.1)),
      ("spring", .spring(dampingRatio: 0.5, response: 0.4)),
      ("spring cut short at 1.1 times the speed", .spring(dampingRatio: 0.5, response: 0.4, duration: 0.2, speed: 1.1)),
      ("no duration with a delay", .linear(duration: 0, delay: 0.5)),
    ]

    for testCase in timings {
      // when: making the timing of a change from the timing, and from the animation that the timing makes
      let changeTiming = ChangeTiming(testCase.timing, at: 100)
      let animation = CABasicAnimation.makeAnimation(testCase.timing)
      let animationChangeTiming = ChangeTiming(animation, beginTime: CAAnimation.beginTime(at: 100, delay: testCase.timing.delay))

      // then: they have the same begin, duration and speed, and make the same progress
      expect(changeTiming.beginTime, testCase.name) == animationChangeTiming.beginTime
      expect(changeTiming.curve.duration, testCase.name) == animation.duration
      expect(changeTiming.speed, testCase.name) == Double(animation.speed)
      expect(changeTiming.endTime, testCase.name) == animationChangeTiming.endTime
      for time in [100, 100.1, 100.25, 100.4, 100.5, 101] {
        expect(changeTiming.progress(at: time), "\(testCase.name) at \(time)") == animationChangeTiming.progress(at: time)
      }
    }
  }

  func test_init_fromATiming_beginsAfterTheDelay() {
    // then: the change begins after the delay, where a negative one is none
    expect(ChangeTiming(.linear(duration: 1), at: 100).beginTime) == 100
    expect(ChangeTiming(.linear(duration: 1, delay: 0.5), at: 100).beginTime) == 100.5
    expect(ChangeTiming(.linear(duration: 1, delay: -0.5), at: 100).beginTime) == 100
    expect(ChangeTiming(.spring(delay: 0.5), at: 100).beginTime) == 100.5
  }

  func test_init_fromATiming_neverBeginsAtZero() {
    // then: a change at a layer time of zero, or whose delay ends at it, begins at the least positive time, since Core
    // Animation takes a begin time of zero as unset
    expect(ChangeTiming(.linear(duration: 1), at: 0).beginTime) == .leastNormalMagnitude
    expect(ChangeTiming(.linear(duration: 1, delay: 0.5), at: -0.5).beginTime) == .leastNormalMagnitude
    expect(ChangeTiming(.spring(), at: 0).beginTime) == .leastNormalMagnitude
  }

  func test_init_fromAnAnimation_takesTheBeginTimeItIsGiven() {
    // given: an animation with a begin time, a duration and a speed of its own
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.beginTime = 7
    animation.duration = 3
    animation.speed = 2

    // when: making the timing of a change that begins at another time
    let changeTiming = ChangeTiming(animation, beginTime: 100)

    // then: only the begin time isn't the animation's
    expect(changeTiming.beginTime) == 100
    expect(changeTiming.curve.duration) == 3
    expect(changeTiming.speed) == 2
  }

  func test_delayed_movesOnlyTheTimes() {
    // given: a change of a curve at twice the speed
    let changeTiming = ChangeTiming(.easeIn(duration: 1, speed: 2), at: 100)

    // when: delaying it
    let delayed = changeTiming.delayed(by: 0.25)

    // then: it begins and ends later, and makes the same progress from its begin
    expect(delayed.beginTime) == 100.25
    expect(delayed.endTime) == 100.75
    expect(delayed.speed) == 2
    expect(delayed.curve.duration) == 1
    expect(delayed.progress(at: 100.5)) == changeTiming.progress(at: 100.25)
  }

  // MARK: - The End

  func test_endTime_dependsOnTheSpeed() {
    // then: a faster change ends earlier, and a slower one later
    expect(ChangeTiming(.linear(duration: 1), at: 100).endTime) == 101
    expect(ChangeTiming(.linear(duration: 1, speed: 2), at: 100).endTime) == 100.5
    expect(ChangeTiming(.linear(duration: 1, delay: 1, speed: 0.5), at: 100).endTime) == 103
  }

  func test_neverFinishes() {
    // then: only a spring without damping never finishes
    expect(ChangeTiming(.spring(dampingRatio: 0), at: 100).neverFinishes) == true
    expect(ChangeTiming(.spring(dampingRatio: 0.1), at: 100).neverFinishes) == false
    expect(ChangeTiming(.linear(duration: 1000), at: 100).neverFinishes) == false
  }

  func test_remainingTime() {
    // given: a change of a second at twice the speed, after a delay of a second
    let changeTiming = ChangeTiming(.linear(duration: 1, delay: 1, speed: 2), at: 100)

    // then: the time left counts the delay and the speed, and there is none from the end on
    expect(changeTiming.remainingTime(at: 100)) == 1.5
    expect(changeTiming.remainingTime(at: 101)) == 0.5
    expect(changeTiming.remainingTime(at: 101.25)) == 0.25
    expect(changeTiming.remainingTime(at: 101.5)) == nil
    expect(changeTiming.remainingTime(at: 200)) == nil
  }

  // MARK: - Progress

  func test_progress_beforeDuringAndAfterTheChange() {
    // given: a change of a second at twice the speed, after a delay of a second
    let changeTiming = ChangeTiming(.linear(duration: 1, delay: 1, speed: 2), at: 100)

    // then: the progress is 0 until the change begins, follows the speed, and is 1 from the end on
    expect(changeTiming.progress(at: 100)) == 0
    expect(changeTiming.progress(at: 101)) == 0
    expect(changeTiming.progress(at: 101.125)) == 0.25
    expect(changeTiming.progress(at: 101.25)) == 0.5
    expect(changeTiming.progress(at: 101.5)) == 1
    expect(changeTiming.progress(at: 200)) == 1
  }

  func test_progress_bouncySpring_goesPastOne() {
    // given: a spring that overshoots
    let changeTiming = ChangeTiming(.spring(dampingRatio: 0.3, response: 0.4), at: 100)

    // then: it is past its target half a response later
    expect(changeTiming.progress(at: 100.2)) > 1.2
  }

  func test_progress_springCutShort_endsWhereItIs() {
    // given: a spring cut short long before it settles
    let changeTiming = ChangeTiming(.spring(dampingRatio: 1, response: 1, duration: 0.1), at: 100)

    // then: from the end on, the progress is where the spring is then instead of 1
    let end = changeTiming.progress(at: changeTiming.endTime)
    expect(end) > 0
    expect(end) < 0.5
    expect(changeTiming.progress(at: 200)) == changeTiming.curve.progress(atFraction: 1)
    expect(end).to(beApproximatelyEqual(to: changeTiming.curve.progress(atFraction: 1), within: 1e-9))
  }

  func test_progressSinceBegin_doesNotRoundAtTheMagnitudeOfAMediaTime() {
    // given: a change that begins at the media time of a machine that has been on for months, where a double is exact to
    // about a nanosecond
    let changeTiming = ChangeTiming(.linear(duration: 1), at: 7654321.1)

    // then: a time from the begin is exact, before the begin too, and a time in the layer's time space is close to it
    expect(changeTiming.progress(sinceBegin: 0.3)) == 0.3
    expect(changeTiming.progress(sinceBegin: -0.3)) == 0
    expect(changeTiming.progress(at: 7654321.4)).to(beApproximatelyEqual(to: 0.3, within: 1e-8))
  }

  // MARK: - Remaining Factor

  func test_remainingFactor() {
    // given: a linear change of a second, after a delay of a second
    let changeTiming = ChangeTiming(.linear(duration: 1, delay: 1), at: 100)

    // then: all of the change is left until it begins, and none once it has landed
    expect(changeTiming.remainingFactor(at: 0, now: 100)) == 1
    expect(changeTiming.remainingFactor(at: 1, now: 100)) == 1
    expect(changeTiming.remainingFactor(at: 1.25, now: 100)) == 0.75
    expect(changeTiming.remainingFactor(at: 0.25, now: 101)) == 0.75
    expect(changeTiming.remainingFactor(at: 2, now: 100)) == 0
    expect(changeTiming.remainingFactor(at: 0, now: 103)) == 0
  }

  func test_remainingFactor_springCutShort_jumpsWhereItLands() {
    // given: a spring cut short long before it settles
    let changeTiming = ChangeTiming(.spring(dampingRatio: 1, response: 1, duration: 0.1), at: 100)

    // then: the part left jumps to zero where it lands, and only the side before the landing shows it
    expect(changeTiming.landingFactor) > 0.5
    expect(changeTiming.remainingFactor(at: 0.1, now: 100, beforeLanding: true)) == changeTiming.landingFactor
    expect(changeTiming.remainingFactor(at: 0.1, now: 100)) == 0
    expect(changeTiming.remainingFactor(at: 0.2, now: 100, beforeLanding: true)) == 0
  }

  func test_landingFactor_isZeroWithoutAJump() {
    // given: a change that never ends
    let endless = CABasicAnimation(keyPath: "opacity")
    endless.duration = .infinity

    // then: it has no jump, as a change whose curve reaches its end
    expect(ChangeTiming(endless, beginTime: 100).landingFactor) == 0
    expect(ChangeTiming(.easeInEaseOut(duration: 1), at: 100).landingFactor) == 0
  }
}
