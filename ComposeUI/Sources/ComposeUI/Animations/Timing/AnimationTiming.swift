//
//  AnimationTiming.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 11/25/21.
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

/// A descriptor for an animation timing.
public struct AnimationTiming: Hashable {

  /// Create a linear animation timing.
  ///
  /// - Parameters:
  ///   - duration: The duration of the animation. Defaults to `Animations.defaultAnimationDuration`.
  ///   - delay: The delay of the animation. Defaults to `0`.
  ///   - speed: The speed of the animation. Defaults to `1`.
  /// - Returns: The animation timing.
  public static func linear(duration: TimeInterval = Animations.defaultAnimationDuration,
                            delay: TimeInterval = 0,
                            speed: CGFloat = 1) -> AnimationTiming
  {
    AnimationTiming(timing: .timingFunction(duration, CAMediaTimingFunction(name: .linear)), delay: delay, speed: speed)
  }

  /// Create an ease in animation timing.
  ///
  /// - Parameters:
  ///   - duration: The duration of the animation. Defaults to `Animations.defaultAnimationDuration`.
  ///   - delay: The delay of the animation. Defaults to `0`.
  ///   - speed: The speed of the animation. Defaults to `1`.
  /// - Returns: The animation timing.
  public static func easeIn(duration: TimeInterval = Animations.defaultAnimationDuration,
                            delay: TimeInterval = 0,
                            speed: CGFloat = 1) -> AnimationTiming
  {
    AnimationTiming(timing: .timingFunction(duration, CAMediaTimingFunction(name: .easeIn)), delay: delay, speed: speed)
  }

  /// Create an ease out animation timing.
  ///
  /// - Parameters:
  ///   - duration: The duration of the animation. Defaults to `Animations.defaultAnimationDuration`.
  ///   - delay: The delay of the animation. Defaults to `0`.
  ///   - speed: The speed of the animation. Defaults to `1`.
  /// - Returns: The animation timing.
  public static func easeOut(duration: TimeInterval = Animations.defaultAnimationDuration,
                             delay: TimeInterval = 0,
                             speed: CGFloat = 1) -> AnimationTiming
  {
    AnimationTiming(timing: .timingFunction(duration, CAMediaTimingFunction(name: .easeOut)), delay: delay, speed: speed)
  }

  /// Create an ease in ease out animation timing.
  ///
  /// - Parameters:
  ///   - duration: The duration of the animation. Defaults to `Animations.defaultAnimationDuration`.
  ///   - delay: The delay of the animation. Defaults to `0`.
  ///   - speed: The speed of the animation. Defaults to `1`.
  /// - Returns: The animation timing.
  public static func easeInEaseOut(duration: TimeInterval = Animations.defaultAnimationDuration,
                                   delay: TimeInterval = 0,
                                   speed: CGFloat = 1) -> AnimationTiming
  {
    AnimationTiming(timing: .timingFunction(duration, CAMediaTimingFunction(name: .easeInEaseOut)), delay: delay, speed: speed)
  }

  /// Create a spring animation timing.
  ///
  /// - Parameters:
  ///   - dampingRatio: The damping ratio of the spring. Defaults to `Animations.defaultSpringDampingRatio`.
  ///   - response: The response of the spring. Defaults to `Animations.defaultSpringResponse`.
  ///   - initialVelocity: The initial velocity of the spring. Defaults to `0`.
  ///   - duration: The duration of the animation. Defaults to `nil` which means the duration is determined by the spring descriptor.
  ///   - delay: The delay of the animation. Defaults to `0`.
  ///   - speed: The speed of the animation. Defaults to `1`.
  /// - Returns: The animation timing.
  public static func spring(dampingRatio: CGFloat = Animations.defaultSpringDampingRatio,
                            response: CGFloat = Animations.defaultSpringResponse,
                            initialVelocity: CGFloat = 0,
                            duration: TimeInterval? = nil,
                            delay: TimeInterval = 0,
                            speed: CGFloat = 1) -> AnimationTiming
  {
    AnimationTiming(
      timing: .spring(
        SpringDescriptor(dampingRatio: dampingRatio, response: response, initialVelocity: initialVelocity),
        duration: duration
      ),
      delay: delay,
      speed: speed
    )
  }

  /// The timing type.
  public enum Timing: Hashable {

    /// A spring animation.
    ///
    /// - Parameters:
    ///   - springDescriptor: The spring descriptor.
    ///   - duration: The duration of the animation. Defaults to `nil` which means the duration is determined by the spring descriptor.
    case spring(SpringDescriptor, duration: TimeInterval? = nil)

    /// A timing function animation.
    ///
    /// - Parameters:
    ///   - duration: The duration of the animation.
    ///   - timingFunction: The timing function. Defaults to `easeInEaseOut`.
    case timingFunction(_ duration: TimeInterval, _ timingFunction: CAMediaTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut))

    /// The timing's duration.
    public var duration: TimeInterval {
      switch self {
      case .spring(let springDescriptor, let duration):
        return duration ?? springDescriptor.settlingDuration()
      case .timingFunction(let duration, _):
        return duration
      }
    }

    /// Makes a timing that runs the same motion faster or slower.
    ///
    /// A spring without a duration gets the one that its animation has.
    ///
    /// Unlike the speed of an `AnimationTiming`, it changes the motion's duration and spring, so that Core Animation doesn't
    /// scale the animation's frame rate.
    ///
    /// - Parameter speed: How many times as fast the motion runs, such as 2 for half the duration. A speed that isn't finite
    ///   and greater than 0 asserts in debug builds and changes nothing.
    /// - Returns: The timing.
    public func scaled(by speed: Double) -> Timing {
      guard speed > 0, speed.isFinite else {
        ComposeUI.assertFailure("the speed must be finite and greater than 0, got \(speed)")
        return self
      }

      func scaled(_ duration: TimeInterval) -> TimeInterval {
        // Core Animation's duration for forever is a number too
        CAAnimation.neverFinishes(duration: duration) ? duration : duration / speed
      }

      switch self {
      case .spring(let spring, let duration):
        return .spring(
          SpringDescriptor(
            initialVelocity: spring.initialVelocity * speed,
            mass: spring.mass,
            stiffness: spring.stiffness * speed * speed,
            damping: spring.damping * speed
          ),
          // Core Animation gives a spring's duration in steps, and a much longer one just below critical damping, so the
          // duration of the scaled spring isn't the scaled duration
          duration: scaled(duration ?? spring.perceptualDuration())
        )
      case .timingFunction(let duration, let timingFunction):
        return .timingFunction(scaled(duration), timingFunction)
      }
    }
  }

  /// The timing type.
  public let timing: Timing

  /// The delay before the animation begins, in seconds.
  ///
  /// The delay elapses in the animated layer's time space: a paused or speed-scaled layer (or ancestor) scales the
  /// delay with it. The delay is not scaled by `speed`, which only scales the animation's own timeline. A zero-duration
  /// timing with a delay applies as a snap right after the delay window. A delay of zero or less is no delay.
  public let delay: TimeInterval

  /// The speed of the animation.
  public let speed: CGFloat

  /// Creates an animation timing.
  ///
  /// Invalid values assert in debug builds and fall back:
  /// - A speed of 0 or less, or NaN, becomes 1. Core Animation stores the speed as a `Float`, so a speed too small for it counts as 0.
  /// - An infinite or NaN delay becomes 0.
  /// - An infinite or NaN duration becomes `Animations.defaultAnimationDuration`, or `nil` for a spring, so the spring descriptor determines it.
  ///
  /// - Parameters:
  ///   - timing: The timing type.
  ///   - delay: The delay of the animation. Defaults to `0`.
  ///   - speed: The speed of the animation. Defaults to `1`.
  public init(timing: Timing, delay: TimeInterval = 0, speed: CGFloat = 1) {
    switch timing {
    case .spring(let springDescriptor, let duration):
      if let duration, duration.isNaN || duration == .infinity {
        ComposeUI.assertFailure("the spring's duration must be finite, got \(duration)")
        self.timing = .spring(springDescriptor, duration: nil)
      } else {
        self.timing = timing
      }
    case .timingFunction(let duration, let timingFunction):
      if duration.isNaN || duration == .infinity {
        ComposeUI.assertFailure("the timing function's duration must be finite, got \(duration)")
        self.timing = .timingFunction(Animations.defaultAnimationDuration, timingFunction)
      } else {
        self.timing = timing
      }
    }

    if delay.isNaN || delay == .infinity {
      ComposeUI.assertFailure("the delay must be finite, got \(delay)")
      self.delay = 0
    } else {
      self.delay = delay
    }

    if Float(speed) > 0 {
      self.speed = speed
    } else {
      ComposeUI.assertFailure("the speed must be positive as a Float, got \(speed)")
      self.speed = 1
    }
  }
}
