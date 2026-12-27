//
//  AnimationCurveTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/24/26.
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

class AnimationCurveTests: XCTestCase {

  func test_isSpring() {
    // then: springs with any damping are springs, and timing functions aren't
    for dampingRatio in [0, 0.5, 1, 2] {
      expect(AnimationCurve(CABasicAnimation.makeAnimation(.spring(dampingRatio: dampingRatio, response: 0.5))).isSpring, "\(dampingRatio)") == true
    }
    expect(AnimationCurve(CABasicAnimation.makeAnimation(.linear(duration: 1))).isSpring) == false
    expect(AnimationCurve(CABasicAnimation.makeAnimation(.easeOut(duration: 1))).isSpring) == false
  }

  func test_init_readsTheAnimationOnce() {
    // given: the curve of an ease in animation of two seconds
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.duration = 2
    animation.timingFunction = CAMediaTimingFunction(name: .easeIn)
    let curve = AnimationCurve(animation)
    let progress = curve.progress(forElapsedTime: 0.5)

    // when: the animation changes afterwards
    animation.duration = 4
    animation.timingFunction = CAMediaTimingFunction(name: .linear)

    // then: the curve keeps what it read
    expect(curve.duration) == 2
    expect(curve.progress(forElapsedTime: 0.5)) == progress
    expect(progress) < 0.25
  }

  func test_init_timingFunction() {
    // given: the curve of an ease in timing function, and the curve of an ease in animation of one second
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.duration = 1
    animation.timingFunction = CAMediaTimingFunction(name: .easeIn)

    // when: reading the curve of the timing function alone
    let curve = AnimationCurve(timingFunction: CAMediaTimingFunction(name: .easeIn))

    // then: it lasts one second, so a time is a fraction, and it matches the animation's curve
    expect(curve.duration) == 1
    expect(curve.progress(forElapsedTime: 0.3)) == curve.progress(atFraction: 0.3)
    expect(curve.progress(atFraction: 0.3)) == AnimationCurve(animation).progress(atFraction: 0.3)
  }

  func test_progress_linear() {
    // given: the curves of an animation without a timing function, and of an animation with a diagonal timing function
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.duration = 2
    let withoutTimingFunction = AnimationCurve(animation)
    animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 0.3, 0.8, 0.8)
    let diagonal = AnimationCurve(animation)

    // then: both are linear, exactly, since a linear curve isn't solved
    for curve in [withoutTimingFunction, diagonal] {
      expect(curve.progress(forElapsedTime: 0.5)) == 0.25
      expect(curve.progress(forElapsedTime: 1)) == 0.5
    }

    // then: the elapsed time is clamped to the duration
    expect(withoutTimingFunction.progress(forElapsedTime: -1)) == 0
    expect(withoutTimingFunction.progress(forElapsedTime: 3)) == 1
  }

  func test_progress_cubicBezier() {
    // given: the curve of an ease in ease out timing function
    let curve = AnimationCurve(timingFunction: CAMediaTimingFunction(name: .easeInEaseOut))

    // then: it starts at zero and ends at one, exactly, also for fractions outside of the curve
    expect(curve.progress(atFraction: -0.5)) == 0
    expect(curve.progress(atFraction: 0)) == 0
    expect(curve.progress(atFraction: 1)) == 1
    expect(curve.progress(atFraction: 1.5)) == 1

    // then: it is symmetric, slower than linear at the start, and faster than linear near the end
    expect(curve.progress(atFraction: 0.5)).to(beApproximatelyEqual(to: 0.5, within: 1e-6))
    expect(curve.progress(atFraction: 0.25)) < 0.25
    expect(curve.progress(atFraction: 0.75)) > 0.75
  }

  func test_progress_cubicBezier_flatInflection() {
    // given: the curve of control points (1, 0) and (0, 1), whose x stalls in the middle: x(t) = 0.5 + 0.5(2t - 1)³
    let curve = AnimationCurve(timingFunction: CAMediaTimingFunction(controlPoints: 1, 0, 0, 1))

    // then: the progress matches the exact inverse, t = 0.5 + ∛(2(x - 0.5)) / 2 and y(t) = 3t² - 2t³, also right by the
    // stall, where a tiny difference in x is a large difference in t
    for fraction in [0.1, 0.4, 0.5 - 1e-3, 0.5 - 1e-9, 0.5, 0.5 + 1e-9, 0.5 + 1e-3, 0.6, 0.9] {
      let t = 0.5 + cbrt(2 * (fraction - 0.5)) / 2
      expect(curve.progress(atFraction: fraction)).to(beApproximatelyEqual(to: 3 * t * t - 2 * t * t * t, within: 1e-8))
    }
  }

  func test_progress_cubicBezier_flatEnds() {
    // given: the curve of control points (0, 1) and (1, 0), whose x starts and ends flat
    let curve = AnimationCurve(timingFunction: CAMediaTimingFunction(controlPoints: 0, 1, 1, 0))

    // then: the progress at the x of a point on the curve is the y of the point, near the flat ends too
    for t in [0.001, 0.01, 0.05, 0.3, 0.7, 0.95, 0.99, 0.999] {
      let x = 3 * t * t - 2 * t * t * t
      let y = 3 * (1 - t) * (1 - t) * t + t * t * t
      expect(curve.progress(atFraction: x)).to(beApproximatelyEqual(to: y, within: 1e-9))
    }
  }

  func test_progress_cubicBezier_solverSteps() {
    let cases: [(name: CAMediaTimingFunctionName, totalSteps: Int, maxSteps: Int)] = [
      (.easeIn, 4889, 10),
      (.easeOut, 4889, 10),
      (.easeInEaseOut, 3894, 4),
      (.default, 5083, 6),
    ]
    for testCase in cases {
      // given: the curve of a named timing function
      let curve = AnimationCurve(timingFunction: CAMediaTimingFunction(name: testCase.name))

      // when: solving the curve at 999 fractions spread over (0, 1)
      var maxSteps = 0
      let counts = WorkCounter.counting {
        for index in 1 ..< 1000 {
          let steps = WorkCounter.counting {
            _ = curve.progress(atFraction: Double(index) / 1000)
          }.bezierSolverSteps
          maxSteps = max(maxSteps, steps)
        }
      }

      // then: the solver takes the pinned steps, so a change to its convergence shows here. ease out mirrors ease in,
      // so the two take the same steps
      expect(counts.bezierSolverSteps, testCase.name.rawValue) == testCase.totalSteps
      expect(maxSteps, testCase.name.rawValue) == testCase.maxSteps
    }
  }

  func test_progress_cubicBezier_ends_takeNoSolverSteps() {
    // given: the curve of an ease in ease out timing function
    let curve = AnimationCurve(timingFunction: CAMediaTimingFunction(name: .easeInEaseOut))

    // when: evaluating it at and beyond its ends
    let counts = WorkCounter.counting {
      for fraction in [-0.5, 0, 1, 1.5] {
        _ = curve.progress(atFraction: fraction)
      }
    }

    // then: the ends are exact without solving
    expect(counts.bezierSolverSteps) == 0
  }

  func test_progress_zeroDuration() {
    // given: the curve of an animation without a duration
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.duration = 0
    let curve = AnimationCurve(animation)

    // then: it has landed at any time
    expect(curve.progress(forElapsedTime: 0)) == 1
    expect(curve.progress(forElapsedTime: 10)) == 1
  }

  func test_progress_spring_underdamped_overshoots() throws {
    // given: the curve of a lightly damped spring
    let animation = try makeSpring(stiffness: 100, damping: 4)
    let curve = AnimationCurve(animation)

    // when: sampling the curve over the spring's duration
    let samples = stride(from: 0.0, through: animation.duration, by: 0.01).map { curve.progress(forElapsedTime: $0) }

    // then: it starts at zero, passes one, and settles at one
    expect(samples.first) == 0
    expect(try samples.max().unwrap()) > 1
    expect(try samples.last.unwrap()).to(beApproximatelyEqual(to: 1, within: 0.01))
  }

  func test_progress_spring_criticallyDamped_doesNotOvershoot() throws {
    // given: the curve of a critically damped spring
    let animation = try makeSpring(stiffness: 100, damping: 20)
    let curve = AnimationCurve(animation)

    // when: sampling the curve over the spring's duration
    let samples = stride(from: 0.0, through: animation.duration, by: 0.01).map { curve.progress(forElapsedTime: $0) }

    // then: it rises from zero to one without passing it
    expect(samples.first) == 0
    expect(zip(samples, samples.dropFirst()).allSatisfy { $0 <= $1 }) == true
    expect(try samples.max().unwrap()) <= 1
    expect(try samples.last.unwrap()).to(beApproximatelyEqual(to: 1, within: 0.01))
  }

  func test_progress_spring_overdamped_isCriticallyDamped() throws {
    // given: the curves of a critically damped spring and of an overdamped spring with the same stiffness
    let critical = try AnimationCurve(makeSpring(stiffness: 100, damping: 20, duration: 2))
    let overdamped = try AnimationCurve(makeSpring(stiffness: 100, damping: 30, duration: 2))

    // then: Core Animation clamps the damping at critical, so the curves are the same
    for time in stride(from: 0.0, through: 2, by: 0.1) {
      expect(overdamped.progress(forElapsedTime: time)) == critical.progress(forElapsedTime: time)
    }
  }

  func test_progress_spring_overdamped_allowed_matchesCoreAnimation() throws {
    guard #available(macOS 14.0, iOS 17.0, tvOS 17.0, *) else {
      try skip("allowsOverdamping needs macOS 14, iOS 17 or tvOS 17")
    }

    // given: springs that are allowed to be overdamped, still and moving in both directions, and the progress that Core
    // Animation draws at 0.05, 0.2 and 1, measured from the pixels of a `CARenderer`
    let springs: [(initialVelocity: CGFloat, drawnProgresses: [Double])] = [
      (0, [0.901, 1.045, 1.005]),
      (5, [1.005, 1.129, 1.015]),
      (-5, [0.797, 0.960, 0.995]),
    ]
    for (initialVelocity, drawnProgresses) in springs {
      let animation = try makeSpring(stiffness: 100, damping: 40, initialVelocity: initialVelocity, duration: 1)
      animation.allowsOverdamping = true

      // when: reading the curve
      let curve = AnimationCurve(animation)

      // then: it's what Core Animation draws
      for (fraction, drawnProgress) in zip([0.05, 0.2, 1], drawnProgresses) {
        expect(curve.progress(atFraction: fraction)).to(beApproximatelyEqual(to: drawnProgress, within: 1e-3))
      }
      expect(curve.progress(atFraction: 0)).to(beApproximatelyEqual(to: 0, within: 1e-12))
    }

    // when: allowing it for a spring that isn't overdamped
    let animation = try makeSpring(stiffness: 100, damping: 12)
    let progress = AnimationCurve(animation).progress(atFraction: 0.3)
    animation.allowsOverdamping = true

    // then: nothing changes
    expect(AnimationCurve(animation).progress(atFraction: 0.3)) == progress
  }

  func test_progress_spring_initialVelocity() throws {
    // given: the curves of a still spring and of a spring moving towards the target
    let still = try AnimationCurve(makeSpring(stiffness: 100, damping: 20))
    let moving = try AnimationCurve(makeSpring(stiffness: 100, damping: 20, initialVelocity: 5))

    // then: the moving spring is further along early on
    expect(moving.progress(forElapsedTime: 0.1)) > still.progress(forElapsedTime: 0.1)
  }

  func test_progress_spring_timingFunction() throws {
    // given: springs that settle and that end before they settle, and timing functions, one of which goes past its ends
    let timingFunctions = [CAMediaTimingFunction(name: .easeIn), CAMediaTimingFunction(controlPoints: 0.4, -0.5, 0.6, 1.5)]
    for duration in [1.5, 0.3] {
      for timingFunction in timingFunctions {
        let spring = try makeSpring(stiffness: 100, damping: 12, duration: duration)
        let timedSpring = try makeSpring(stiffness: 100, damping: 12, duration: duration)
        timedSpring.timingFunction = timingFunction

        // when: sampling the spring with the timing function
        for fraction in stride(from: 0.0, through: 1, by: 0.05) {
          let progress = AnimationCurve(timedSpring).progress(atFraction: fraction)

          // then: it's the spring at the time that the timing function gives, also past its ends
          expect(progress) == AnimationCurve(spring).progress(atFraction: timingFunction.solveForInput(fraction))
          expect(timedSpring.solveForInput(fraction)) == progress
        }
      }
    }
  }

  func test_progress_spring_timingFunction_matchesCoreAnimation() throws {
    // given: a spring with a timing function that goes past its ends
    let animation = CASpringAnimation(keyPath: "position.x")
    animation.stiffness = 100
    animation.damping = 12
    animation.duration = 0.3
    animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, -0.5, 0.6, 1.5)

    // when: reading its curve
    let curve = AnimationCurve(animation)

    // then: the progress is what Core Animation draws, measured from the pixels of a `CARenderer`
    let drawnProgresses = [(0.05, 0.0122), (0.1, 0.0292), (0.3, 0.0159), (0.5, 0.5685), (0.8, 1.0586), (0.9, 1.0651), (1, 1.0382)]
    for (fraction, drawnProgress) in drawnProgresses {
      expect(curve.progress(atFraction: fraction)).to(beApproximatelyEqual(to: drawnProgress, within: 1e-3))
    }
  }

  // MARK: - Helpers

  /// A spring animation of a mass of 1, lasting its settling duration unless given a duration.
  private func makeSpring(stiffness: CGFloat, damping: CGFloat, initialVelocity: CGFloat = 0, duration: TimeInterval? = nil) throws -> CASpringAnimation {
    let descriptor = SpringDescriptor(initialVelocity: initialVelocity, mass: 1, stiffness: stiffness, damping: damping)
    return try (CABasicAnimation.makeAnimation(AnimationTiming(timing: .spring(descriptor, duration: duration))) as? CASpringAnimation).unwrap()
  }
}
