//
//  CABasicAnimation+Evaluate.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 8/26/26.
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

import Foundation
import QuartzCore

extension CABasicAnimation {

  /// The animation's progress from `fromValue` (0) to `toValue` (1) after the given elapsed time.
  ///
  /// The animation's curve, the spring animation itself or the timing function, maps the elapsed time to the progress
  /// the way Core Animation does, see `AnimationCurve`. The elapsed time is clamped to the animation's duration.
  ///
  /// - Parameter elapsed: The elapsed time in the animation's timeline, in seconds, see `elapsedTime(at:)`.
  /// - Returns: The progress, 1 for a zero-duration animation.
  func progress(forElapsedTime elapsed: TimeInterval) -> Double {
    AnimationCurve(self).progress(forElapsedTime: elapsed)
  }
}

extension CAAnimation {

  /// The time the animation has run at the given time, in its own timeline, see `timeSinceBegin(at:)`.
  ///
  /// - Parameter time: The time in the layer's time space, compared against `beginTime`.
  /// - Returns: The elapsed time, or `nil` for an animation whose timing `CABasicAnimation.progress(forElapsedTime:)`
  ///   doesn't evaluate, see `hasEvaluableTiming`.
  func elapsedTime(at time: TimeInterval) -> TimeInterval? {
    hasEvaluableTiming ? timeSinceBegin(at: time) : nil
  }

  /// Whether `CABasicAnimation.progress(forElapsedTime:)` evaluates the animation's timing: it has no `timeOffset`,
  /// `repeatCount`, `repeatDuration` or `autoreverses`.
  var hasEvaluableTiming: Bool {
    timeOffset == 0 && !repeats
  }

  /// Whether the animation has a `repeatCount`, a `repeatDuration` or `autoreverses`.
  var repeats: Bool {
    repeatCount != 0 || repeatDuration != 0 || autoreverses
  }

  /// The time since the animation's `beginTime` at the given time, scaled by its `speed`, whatever its timing.
  ///
  /// An animation with an unset (zero) `beginTime` hasn't been scheduled by Core Animation yet (it is resolved when the
  /// transaction commits), so it has run for zero seconds. An animation scheduled in the future at a positive speed has
  /// run for a negative time, even without a backwards fill, when it doesn't show its from value until it begins.
  ///
  /// - Parameter time: The time in the layer's time space, compared against `beginTime`.
  /// - Returns: The time since the animation began, negative before it begins.
  func timeSinceBegin(at time: TimeInterval) -> TimeInterval {
    CAAnimation.timeSinceBegin(beginTime: beginTime, speed: TimeInterval(speed), at: time)
  }

  /// The time since an animation of the given timing began at a time, see `timeSinceBegin(at:)`.
  ///
  /// - Parameters:
  ///   - beginTime: The animation's begin time, zero when it is still unset.
  ///   - speed: The animation's speed.
  ///   - time: The time in the layer's time space.
  /// - Returns: The time since the animation began, negative before it begins.
  static func timeSinceBegin(beginTime: TimeInterval, speed: TimeInterval, at time: TimeInterval) -> TimeInterval {
    // the fill mode isn't checked, so a rate of change sampled across the begin time still evaluates the animation on
    // both sides of it
    beginTime == 0 ? 0 : (time - beginTime) * speed
  }
}

public extension CAMediaTimingFunction {

  /// Solves the timing curve's output progress for the given input time fraction.
  ///
  /// The public-API counterpart of Core Animation's private `_solveForInput:`: solves the unit cubic bezier (anchored
  /// at (0, 0) and (1, 1)) defined by the timing function's control points for `y` at the given `x`, see `AnimationCurve`.
  ///
  /// - Parameter fraction: The input time fraction, in [0, 1].
  /// - Returns: The curve's output progress at `fraction`.
  func solveForInput(_ fraction: Double) -> Double {
    AnimationCurve(timingFunction: self).progress(atFraction: fraction)
  }
}

public extension CASpringAnimation {

  /// Solves the spring's progress for the given input time fraction. A timing function of the animation changes the time
  /// of the spring.
  ///
  /// Without a timing function, it's the public-API counterpart of Core Animation's private `_solveForInput:`: solves the
  /// damped spring physics from the animation's `mass`, `stiffness`, `damping`, and `initialVelocity` at the elapsed
  /// time `fraction * duration`, see `AnimationCurve`.
  ///
  /// - Parameter fraction: The input time fraction of the animation's `duration`.
  /// - Returns: The spring's progress at `fraction`.
  func solveForInput(_ fraction: Double) -> Double {
    AnimationCurve(self).progress(atFraction: fraction)
  }
}
