//
//  CABasicAnimation+AnimationTiming.swift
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

public extension CABasicAnimation {

  /// Make an animation based on the timing.
  ///
  /// The timing's delay is not applied here: scheduling the begin time requires the target layer's time space, so
  /// `CALayer.animate` sets it when adding the animation.
  ///
  /// A timing with a zero duration makes an animation shorter than a frame at the normal speed, which lands as an
  /// instant change after the delay, as a zero duration has no timeline for the timing's speed to scale.
  ///
  /// The animation's fill mode is `.backwards`, so an animation scheduled to begin later holds its from value until it
  /// begins. After the end the model value shows, as a forwards fill would hold the value right before the end, which
  /// misses the jump that a spring cut off by its duration ends with.
  ///
  /// - Parameters:
  ///   - timing: The timing of the animation.
  /// - Returns: The animation.
  @_spi(Private)
  static func makeAnimation(_ timing: AnimationTiming) -> CABasicAnimation {
    makeAnimation(timing, basicAnimation: { CABasicAnimation() }, springAnimation: { CASpringAnimation() })
  }

  /// Make an animation based on the timing, from an animation the caller makes, see `makeAnimation(_:)`.
  ///
  /// - Parameters:
  ///   - timing: The timing of the animation.
  ///   - basicAnimation: Makes a new animation for a timing function.
  ///   - springAnimation: Makes a new animation for a spring.
  /// - Returns: The animation.
  internal static func makeAnimation(_ timing: AnimationTiming, basicAnimation: () -> CABasicAnimation, springAnimation: () -> CASpringAnimation) -> CABasicAnimation {
    let animation: CABasicAnimation
    switch timing.timing {
    case .spring(let spring, let duration):
      let springAnimation = springAnimation()
      springAnimation.initialVelocity = spring.initialVelocity

      springAnimation.mass = spring.mass
      springAnimation.damping = spring.damping
      springAnimation.stiffness = spring.stiffness

      // without setting the duration, the spring animation can abruptly stop before the completion
      springAnimation.duration = duration ?? springAnimation.perceptualDuration()
      animation = springAnimation

    case .timingFunction(let duration, let timingFunction):
      animation = basicAnimation()
      animation.timingFunction = timingFunction
      animation.duration = duration
    }

    // Core Animation runs an animation of a zero duration for its default duration, so the snap gets a duration
    // shorter than a frame instead, at the normal speed, as the timing's speed would stretch it past a frame
    let isSnap = animation.duration <= 0
    if isSnap {
      animation.duration = Constants.snapDuration
    }

    // setting a property stores it in the animation even when it has the default value, which allocates, so the
    // default speed of 1 isn't set
    let speed: Float = isSnap ? 1 : Float(timing.speed)
    if speed != 1 {
      animation.speed = speed
    }
    // backwards fill holds the from value while a scheduled animation waits out its delay, and avoids the final frame
    // appearing before the animation starts
    animation.fillMode = .backwards

    animation.applyPreferredFrameRateRange()

    return animation
  }

  // MARK: - Constants

  private enum Constants {

    /// The duration of an animation of a timing with a zero duration, so short that hardly any frame shows a value in
    /// between. Core Animation doesn't show an animation of a microsecond or less, not even its fill.
    static let snapDuration: TimeInterval = 0.0001
  }
}
