//
//  KeyframeValuesTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/25/26.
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

class KeyframeValuesTests: XCTestCase {

  func test_init_unevaluableAnimations() {
    // then: the paced and cubic modes and a path aren't evaluated
    expect(KeyframeValues(keyframes([0, 1], mode: .linear)) == nil) == false
    expect(KeyframeValues(keyframes([0, 1], mode: .discrete)) == nil) == false
    expect(KeyframeValues(keyframes([0, 1], mode: .paced)) == nil) == true
    expect(KeyframeValues(keyframes([0, 1], mode: .cubic)) == nil) == true
    expect(KeyframeValues(keyframes([0, 1], mode: .cubicPaced)) == nil) == true
    let pathAnimation = keyframes([0, 1])
    pathAnimation.path = CGPath(rect: CGRect(x: 0, y: 0, width: 1, height: 1), transform: nil)
    expect(KeyframeValues(pathAnimation) == nil) == true
    expect(KeyframeValues(CAKeyframeAnimation(keyPath: "opacity"))?.values.isEmpty) == true
  }

  func test_interval_linear() throws {
    // then: without key times the values are spread evenly, and a time past the ends shows the first or the last value
    let even = try unwrap(KeyframeValues(keyframes([0, 10, 30])))
    expect(interval(of: even, at: -1)) == [0, 10, 0]
    expect(interval(of: even, at: 0.25)) == [0, 10, 0.5]
    expect(interval(of: even, at: 0.5)) == [10, 30, 0]
    expect(interval(of: even, at: 1)) == [10, 30, 1]
    expect(interval(of: even, at: 2)) == [10, 30, 1]

    // then: with key times, each value is at its own
    let timed = try unwrap(KeyframeValues(keyframes([0, 10, 30], keyTimes: [0, 0.8, 1])))
    expect(interval(of: timed, at: 0.4)) == [0, 10, 0.5]
    expect(interval(of: timed, at: 0.8)) == [10, 30, 0]
    expect(interval(of: timed, at: 1)) == [10, 30, 1]
  }

  func test_interval_discrete() throws {
    // then: each value shows until the next one
    let even = try unwrap(KeyframeValues(keyframes([0, 10], mode: .discrete)))
    expect(interval(of: even, at: 0.49)) == [0, 0, 0]
    expect(interval(of: even, at: 0.5)) == [10, 10, 0]
    expect(interval(of: even, at: 1)) == [10, 10, 0]

    let timed = try unwrap(KeyframeValues(keyframes([0, 10], keyTimes: [0, 0.8, 1], mode: .discrete)))
    expect(interval(of: timed, at: 0.79)) == [0, 0, 0]
    expect(interval(of: timed, at: 0.8)) == [10, 10, 0]
  }

  func test_interval_keyTimesThatDoNotFit() throws {
    // then: key times that aren't as many as the mode takes, or not from 0 to 1, aren't evaluated
    for keyTimes in [[0, 1], [0, 0.5, 0.8, 1], [0.1, 0.5, 1], [0, 0.5, 0.9]] as [[NSNumber]] {
      let values = try unwrap(KeyframeValues(keyframes([0, 10, 30], keyTimes: keyTimes)))
      expect(interval(of: values, at: 0.5), "\(keyTimes)") == nil
    }

    // then: with several keyframes at 1, they're evaluated until then
    let values = try unwrap(KeyframeValues(keyframes([0, 10, 30], keyTimes: [0, 1, 1])))
    expect(interval(of: values, at: 0.5)) == [0, 10, 0.5]
    expect(interval(of: values, at: 1)) == nil
  }

  func test_interval_timingFunctions() throws {
    // given: keyframes with a timing function for the first interval only
    let animation = keyframes([0, 10, 30])
    let easeIn = CAMediaTimingFunction(name: .easeIn)
    animation.timingFunctions = [easeIn]
    let values = try unwrap(KeyframeValues(animation))

    // then: it paces that interval, and the other one is linear
    expect(interval(of: values, at: 0.25)) == [0, 10, easeIn.solveForInput(0.5)]
    expect(interval(of: values, at: 0.75)) == [10, 30, 0.5]
  }

  private func interval(of values: KeyframeValues, at time: Double) -> [Double]? {
    values.interval(at: time).flatMap { interval in
      guard let from = interval.from as? Double, let to = interval.to as? Double else {
        return nil
      }
      return [from, to, interval.progress]
    }
  }

  private func keyframes(_ values: [Double], keyTimes: [NSNumber]? = nil, mode: CAAnimationCalculationMode = .linear) -> CAKeyframeAnimation {
    let animation = CAKeyframeAnimation(keyPath: "opacity")
    animation.values = values
    animation.keyTimes = keyTimes
    animation.calculationMode = mode
    return animation
  }
}
