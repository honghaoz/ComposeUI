//
//  CAAnimation+BeginTimeTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/27/26.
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

@testable import ComposeUI

class CAAnimation_BeginTimeTests: XCTestCase {

  func test_beginTime() {
    // then: an animation added at a time begins at it, or the delay after it
    expect(CAAnimation.beginTime(at: 100)) == 100
    expect(CAAnimation.beginTime(at: 100, delay: 0.5)) == 100.5
  }

  func test_beginTime_nonpositiveDelay_isNoDelay() {
    // then: a delay of zero or less, a negative infinity included, which `AnimationTiming` keeps, is no delay, instead of
    // a begin time in the past
    expect(CAAnimation.beginTime(at: 100, delay: 0)) == 100
    expect(CAAnimation.beginTime(at: 100, delay: -0.5)) == 100
    expect(CAAnimation.beginTime(at: 100, delay: -.infinity)) == 100
  }

  func test_beginTime_onZero_isTheLeastPositiveTime() {
    // then: a begin time that falls on zero, which Core Animation takes as unset, is the least positive time instead,
    // whether it's the time itself or the time plus the delay, and a negative begin time is kept
    expect(CAAnimation.beginTime(at: 0)) == .leastNormalMagnitude
    expect(CAAnimation.beginTime(at: -0.5, delay: 0.5)) == .leastNormalMagnitude
    expect(CAAnimation.beginTime(at: -0.5)) == -0.5
  }

  func test_beginsAtCommit() throws {
    // given: layers in a window, one of them paused at zero
    let window = TestWindow()
    for isPausedAtZero in [false, true] {
      let layer = CALayer()
      if isPausedAtZero {
        layer.speed = 0
      }
      window.layer.addSublayer(layer)
      CATransaction.flush()

      // when: an animation without a begin time is added
      let animation = CABasicAnimation(keyPath: "opacity")
      animation.duration = 10
      expect(animation.beginsAtCommit) == true
      layer.add(animation, forKey: "opacity")
      expect(try layer.animation(forKey: "opacity").unwrap().beginsAtCommit) == true
      CATransaction.flush()

      // then: it has begun after the commit, also at a time of zero
      let committedAnimation = try layer.animation(forKey: "opacity").unwrap()
      expect(committedAnimation.beginTime == 0) == isPausedAtZero
      expect(committedAnimation.beginsAtCommit) == false
    }

    // when: an animation has a begin time
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.beginTime = 100

    // then: it doesn't wait for the commit
    expect(animation.beginsAtCommit) == false
  }

  func test_addedBeginTime() {
    // then: an animation added now begins at the time, or the delay after it
    expect(CAAnimation.addedBeginTime(at: 100)) == 100
    expect(CAAnimation.addedBeginTime(at: 100, delay: 0.5)) == 100.5

    // when: the animation clock begins animations at the commit
    AnimationClock.beginsAtCommit = true
    defer {
      AnimationClock.beginsAtCommit = false
    }

    // then: an animation without a delay begins at the commit, and one with a delay keeps its begin time
    expect(CAAnimation.addedBeginTime(at: 100)) == 0
    expect(CAAnimation.addedBeginTime(at: 100, delay: 0)) == 0
    expect(CAAnimation.addedBeginTime(at: 100, delay: -0.5)) == 0
    expect(CAAnimation.addedBeginTime(at: 100, delay: 0.5)) == 100.5
  }

  func test_waitsForCommit() {
    for beginsAtCommit in [false, true] {
      // given:
      AnimationClock.beginsAtCommit = beginsAtCommit
      defer {
        AnimationClock.beginsAtCommit = false
      }

      // then: only a change that begins now waits, while animations begin at the commit
      expect(CAAnimation.waitsForCommit(beginningAt: 100, at: 100)) == beginsAtCommit
      expect(CAAnimation.waitsForCommit(beginningAt: 99.9, at: 100)) == false
      expect(CAAnimation.waitsForCommit(beginningAt: 100.1, at: 100)) == false
      expect(CAAnimation.waitsForCommit(beginningAt: CAAnimation.beginTime(at: 0), at: 0)) == beginsAtCommit
    }
  }
}
