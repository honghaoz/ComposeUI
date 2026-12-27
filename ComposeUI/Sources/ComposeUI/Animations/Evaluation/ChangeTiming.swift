//
//  ChangeTiming.swift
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

/// The timing of a change of a layer's property: when the change begins, its curve and its speed, which give how far along
/// the change is at any time.
@_spi(Private)
public struct ChangeTiming {

  /// The time the change begins, in the layer's time space, never zero when it's from `CAAnimation.beginTime(at:delay:)`.
  public let beginTime: TimeInterval

  /// The curve of the change.
  let curve: AnimationCurve

  /// The speed of the change, as an animation keeps it, in a `Float`.
  let speed: Double

  /// Creates the timing of a change that begins at a time, after the timing's delay.
  ///
  /// - Parameters:
  ///   - timing: The timing.
  ///   - time: The time the change is made at, in the layer's time space.
  init(_ timing: AnimationTiming, at time: TimeInterval) {
    beginTime = CAAnimation.beginTime(at: time, delay: timing.delay)
    switch timing.timing {
    case .timingFunction(let duration, let timingFunction) where duration > 0:
      // making the timing's animation allocates, so the curve, the duration and the speed, which an animation keeps as a
      // `Float`, come from the timing as `CABasicAnimation.makeAnimation(_:)` sets them
      curve = AnimationCurve(timingFunction: timingFunction, duration: duration)
      speed = Double(Float(timing.speed))
    case .timingFunction,
         .spring:
      // Core Animation gives a spring its duration, and a zero duration makes a snap, so the timing's animation has the
      // curve, the duration and the speed that an animation of the change would have
      let animation = CABasicAnimation.makeAnimation(timing)
      curve = AnimationCurve(animation)
      speed = Double(animation.speed)
    }
  }

  /// Creates the timing of the change that an animation shows.
  ///
  /// - Parameters:
  ///   - animation: The animation, whose curve, duration and speed the change has.
  ///   - beginTime: The time the change begins, in the layer's time space.
  public init(_ animation: CABasicAnimation, beginTime: TimeInterval) {
    self.beginTime = beginTime
    curve = AnimationCurve(animation)
    speed = Double(animation.speed)
  }

  private init(beginTime: TimeInterval, curve: AnimationCurve, speed: Double) {
    self.beginTime = beginTime
    self.curve = curve
    self.speed = speed
  }

  /// The timing, beginning later by a time.
  ///
  /// - Parameter delay: The time.
  /// - Returns: The timing.
  func delayed(by delay: TimeInterval) -> ChangeTiming {
    ChangeTiming(beginTime: beginTime + delay, curve: curve, speed: speed)
  }

  /// The time the change ends, in the layer's time space.
  public var endTime: TimeInterval {
    beginTime + curve.duration / speed
  }

  /// Whether the change never ends, as a spring without damping doesn't, see `CAAnimation.neverFinishes(duration:)`.
  var neverFinishes: Bool {
    CAAnimation.neverFinishes(duration: curve.duration)
  }

  /// The time the change has left, see `CAAnimation.remainingTime(at:)`.
  ///
  /// - Parameter now: The layer's current time.
  /// - Returns: The remaining time, or `nil` when the change has ended.
  func remainingTime(at now: TimeInterval) -> TimeInterval? {
    CAAnimation.remainingTime(beginTime: beginTime, duration: curve.duration, speed: speed, at: now)
  }

  /// The change's progress at a time: 0 until it begins, and past 1 while a spring overshoots.
  ///
  /// - Parameter time: The time, in the layer's time space.
  /// - Returns: The progress. Once the change ends, it is 1, or where a spring cut short by its duration is then.
  @inline(__always)
  func progress(at time: TimeInterval) -> Double {
    progress(sinceBegin: time - beginTime)
  }

  /// The change's progress at a time from its begin, see `progress(at:)`.
  ///
  /// It's always inlined, since the timing is too big for registers, so a call would copy it to pass it, for each
  /// keyframe that follows the change.
  ///
  /// - Parameter elapsed: The time since the change began, negative before it begins.
  /// - Returns: The progress.
  @inline(__always)
  func progress(sinceBegin elapsed: TimeInterval) -> Double {
    curve.progress(forElapsedTime: elapsed * speed)
  }

  /// The part of the change left when it lands.
  ///
  /// It is zero unless the curve doesn't reach its end, as a spring cut short by its duration, and the change jumps
  /// from it to zero when it lands. A change of an infinite duration never lands, so it has no jump.
  var landingFactor: Double {
    // the curve's end is at an infinite time, where a spring's progress is undefined, so there is no jump to key
    guard curve.duration.isFinite else {
      return 0
    }
    return 1 - curve.progress(atFraction: 1)
  }

  /// The part of the change left at a time.
  ///
  /// - Parameters:
  ///   - time: The time from now, which is exact, unlike one in the layer's time space.
  ///   - now: The layer's current time.
  ///   - beforeLanding: Whether the change shows its landing factor at its landing time instead of zero.
  /// - Returns: One until the change begins, zero once it has landed.
  public func remainingFactor(at time: TimeInterval, now: TimeInterval, beforeLanding: Bool = false) -> Double {
    guard let remainingTime = remainingTime(at: now) else {
      return 0
    }

    // a spring doesn't reach exactly one at its end, so the change lands when its time is up, jumping from its landing
    // factor to zero. a time within the tolerance is the landing time, as a keyframe on it can be computed another way
    guard time < remainingTime - Self.timeTolerance else {
      return beforeLanding && time <= remainingTime + Self.timeTolerance ? landingFactor : 0
    }

    return 1 - progress(sinceBegin: now - beginTime + time)
  }

  /// The distance within which two times are the same time. Times computed in different ways differ by far less, and
  /// keyframes are far further apart.
  static let timeTolerance: TimeInterval = 1e-9
}
