//
//  CALayer+RetargetTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/21/26.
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

class CALayer_RetargetTests: XCTestCase {

  // MARK: - Retarget

  func test_retarget_withoutInFlightAnimation_setsValue() {
    // given: a hosted layer with a background color and an animation of another key path
    let testWindow = TestWindow()
    let layer = TimeConversionCountingLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    layer.backgroundColor = Color.red.cgColor
    testWindow.layer.addSublayer(layer)
    CATransaction.flush()

    let spinAnimation = CABasicAnimation(keyPath: "transform.rotation.z")
    spinAnimation.duration = 60
    layer.add(spinAnimation, forKey: "spin")
    let timeConversionCount = layer.timeConversionCount

    // when: retargeting the background color to a new color
    layer.retarget(keyPath: "backgroundColor", to: Color.blue.cgColor)

    // then: the color is set without an animation, implicit or otherwise, the other animation is left alone, and the
    // layer's current time isn't read
    expect(layer.backgroundColor) == Color.blue.cgColor
    expect(layer.animationKeys()) == ["spin"]
    expect(layer.timeConversionCount) == timeConversionCount
  }

  func test_retarget_endedAnimation_isSkipped() {
    // given: a layer whose corner radius animation ended, still on the layer as nothing has committed since
    let layer = CALayer()
    let endedAnimation = CABasicAnimation(keyPath: "cornerRadius")
    endedAnimation.fromValue = CGFloat(0)
    endedAnimation.toValue = CGFloat(20)
    endedAnimation.duration = 10
    endedAnimation.beginTime = layer.currentTime - 20
    layer.add(endedAnimation, forKey: "ended")

    // when: retargeting the corner radius to 5
    layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))

    // then: the ended animation isn't in flight, so the value is set directly, and the animation is left for Core
    // Animation to remove
    expect(layer.animationKeys()) == ["ended"]
    expect(layer.cornerRadius) == 5
  }

  func test_retarget_pausedAnimation_pastItsDuration_isReplaced() throws {
    // given: a layer with a paused opacity animation that began longer ago than its duration, so its time is frozen
    let layer = CALayer()
    let fadeAnimation = CABasicAnimation(keyPath: "opacity")
    fadeAnimation.fromValue = Float(1)
    fadeAnimation.toValue = Float(0)
    fadeAnimation.duration = 2
    fadeAnimation.speed = 0
    fadeAnimation.beginTime = layer.currentTime - 5
    layer.add(fadeAnimation, forKey: "fade")

    // when: retargeting the opacity
    layer.retarget(keyPath: "opacity", to: Float(0.5))

    // then: the frozen animation isn't taken for an ended one, which would be skipped, it is replaced like any in-flight
    // animation, over its duration
    expect(layer.animationKeys()) == ["opacity"]
    let animation = try (layer.animation(forKey: "opacity") as? CABasicAnimation).unwrap()
    expect(animation.toValue as? Float) == 0.5
    expect(animation.duration) == 2
  }

  func test_retarget_endedAnimationKeptOnCompletion_isRemoved() {
    // given: a layer with a kept corner radius animation that ended, holding its end value with a forwards fill
    let layer = CALayer()
    let keptAnimation = CABasicAnimation(keyPath: "cornerRadius")
    keptAnimation.fromValue = CGFloat(0)
    keptAnimation.toValue = CGFloat(20)
    keptAnimation.duration = 10
    keptAnimation.beginTime = layer.currentTime - 20
    keptAnimation.isRemovedOnCompletion = false
    keptAnimation.fillMode = .forwards
    layer.add(keptAnimation, forKey: "kept")

    // when: retargeting the corner radius to 5
    layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))

    // then: the kept animation is removed, so the new value shows
    expect(layer.animationKeys()) == nil
    expect(layer.cornerRadius) == 5
  }

  #if canImport(UIKit)
  func test_retarget_duringAPropertyAnimator_glidesFromTheShownValue() throws {
    // given: a hosted view whose corner radius a property animator animates from 0 to 20, which keeps its animation
    let testWindow = TestWindow()
    let view = UIView(frame: CGRect(x: 0, y: 0, width: 50, height: 50))
    testWindow.addSubview(view)
    CATransaction.flush()
    let animator = UIViewPropertyAnimator(duration: 20, curve: .linear) {
      view.layer.cornerRadius = 20
    }
    animator.startAnimation()
    defer {
      animator.stopAnimation(true)
    }
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
    let layer = view.layer
    expect(try layer.propertyAnimations(forKeyPath: "cornerRadius").first.unwrap().isRemovedOnCompletion) == false

    // when: retargeting the corner radius to 5
    let shownBefore = try (layer.shownValue(forKeyPath: "cornerRadius") as? CGFloat).unwrap()
    layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))

    // then: one glide to 5 from the shown value replaces the animator's animation
    let animations = layer.propertyAnimations(forKeyPath: "cornerRadius")
    expect(animations.count) == 1
    expect(try animations.first.unwrap().isRemovedOnCompletion) == true
    expect(layer.cornerRadius) == 5
    let shownAfter = try (layer.shownValue(forKeyPath: "cornerRadius") as? CGFloat).unwrap()
    expect(shownAfter).to(beApproximatelyEqual(to: shownBefore, within: 0.5))
  }

  func test_retarget_duringAPropertyAnimator_keepsTheNewValueWhenTheAnimatorCompletes() {
    // given: a hosted view whose corner radius a property animator starts to animate from 0 to 20
    let testWindow = TestWindow()
    let view = UIView(frame: CGRect(x: 0, y: 0, width: 50, height: 50))
    testWindow.addSubview(view)
    CATransaction.flush()
    var endPosition: UIViewAnimatingPosition?
    let animator = UIViewPropertyAnimator(duration: 0.2, curve: .linear) {
      view.layer.cornerRadius = 20
    }
    animator.addCompletion { endPosition = $0 }
    animator.startAnimation()

    // when: retargeting the corner radius to 5
    view.layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))

    // then: the animator still completes at its end, and the new value stays
    expect(endPosition).toEventually(beEqual(to: .end))
    expect(view.layer.cornerRadius) == 5
    expect(view.layer.animationKeys()).toEventually(beNil())
  }
  #endif

  func test_retarget_unchangedValue_leavesKeptAnimationsAlone() {
    for isEnded in [false, true] {
      let scenario = isEnded ? "ended" : "in flight"

      // given: a layer whose corner radius has an animation to 20 kept with isRemovedOnCompletion off, in flight or
      // ended, with the model at 20
      let layer = CALayer()
      layer.cornerRadius = 20
      let keptAnimation = CABasicAnimation(keyPath: "cornerRadius")
      keptAnimation.fromValue = CGFloat(0)
      keptAnimation.toValue = CGFloat(20)
      keptAnimation.duration = 10
      keptAnimation.isRemovedOnCompletion = false
      keptAnimation.fillMode = .forwards
      if isEnded {
        keptAnimation.beginTime = layer.currentTime - 20
      }
      layer.add(keptAnimation, forKey: "kept")

      // when: retargeting the corner radius to the value the model has
      layer.retarget(keyPath: "cornerRadius", to: CGFloat(20))

      // then: there is nothing to change, so the kept animation is left alone
      expect(layer.animationKeys(), scenario) == ["kept"]
      expect(layer.cornerRadius, scenario) == 20
    }
  }

  func test_retarget_additiveSpringThatNeverSettles_keepsBouncingAroundTheNewValue() throws {
    // given: a hosted layer on a paused timeline, whose border width springs additively to 20 without damping, so it
    // bounces between 0 and 40 every half second forever, 0.3s in. the timeline is paused at a time that isn't zero, as a
    // zero begin time means an unset one
    let testWindow = TestWindow()
    let timeline = CALayer()
    timeline.speed = 0
    timeline.timeOffset = 1000
    testWindow.layer.addSublayer(timeline)
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    timeline.addSublayer(layer)
    CATransaction.flush()

    layer.animate(keyPath: "borderWidth", to: CGFloat(20), timing: .spring(dampingRatio: 0, response: 0.5))
    CATransaction.flush()
    let beginTime = try layer.animation(forKey: "borderWidth").unwrap().beginTime
    func shownWidth(at time: TimeInterval) throws -> CGFloat {
      timeline.timeOffset = beginTime + time
      CATransaction.flush()
      return try layer.presentation().unwrap().borderWidth
    }
    _ = try shownWidth(at: 0.3)

    // when: retargeting the border width to 5
    layer.retarget(keyPath: "borderWidth", to: CGFloat(5))
    CATransaction.flush()

    // then: the glide to 5 takes the default duration instead of forever, and the spring keeps bouncing, now around 5:
    // at 5 where its own offset is zero, and 20 away at its turning points
    expect(try shownWidth(at: 0.625)).to(beApproximatelyEqual(to: 5, within: 1e-4))
    expect(try shownWidth(at: 10.125)).to(beApproximatelyEqual(to: 5, within: 1e-4))
    expect(try shownWidth(at: 10.25)).to(beApproximatelyEqual(to: 25, within: 1e-4))
    expect(try shownWidth(at: 10.5)).to(beApproximatelyEqual(to: -15, within: 1e-4))
  }

  func test_retarget_nonAdditiveSpringThatNeverSettles_easesToTheNewValue() throws {
    for speed in [CGFloat(1), 2] {
      // given: a hosted layer on a paused timeline, whose corner radius springs non-additively from 0 to 20 without
      // damping at the speed, 0.3s in
      let testWindow = TestWindow()
      let timeline = CALayer()
      timeline.speed = 0
      timeline.timeOffset = 1000
      testWindow.layer.addSublayer(timeline)
      let layer = CALayer()
      layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
      timeline.addSublayer(layer)
      CATransaction.flush()

      let timing = AnimationTiming.spring(dampingRatio: 0, response: 0.5, speed: speed)
      layer.animate(keyPath: "cornerRadius", timing: timing, from: { _ in CGFloat(0) }, to: { _ in CGFloat(20) })
      CATransaction.flush()
      let beginTime = try layer.animation(forKey: "cornerRadius").unwrap().beginTime
      func shownRadius(at time: TimeInterval) throws -> CGFloat {
        timeline.timeOffset = beginTime + time
        CATransaction.flush()
        return try layer.presentation().unwrap().cornerRadius
      }
      _ = try shownRadius(at: 0.3)

      // when: retargeting the corner radius to 5
      layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))
      CATransaction.flush()

      // then: the spring is replaced by an ease to 5 over the default duration instead of forever, also at double speed,
      // where the time the spring has left falls below Core Animation's forever, and the radius stays at 5
      expect(try shownRadius(at: 0.6)).to(beApproximatelyEqual(to: 5, within: 1e-4))
      expect(try shownRadius(at: 10)).to(beApproximatelyEqual(to: 5, within: 1e-4))
    }
  }

  func test_retarget_scheduledAdditiveSpring_isFoldedIntoTheGlide() throws {
    // given: a hosted layer on a paused timeline, whose corner radius springs additively to 20, scheduled a second
    // ahead, 0.2s into the delay, where the spring still holds its from offset, so it shows 0
    let testWindow = TestWindow()
    let timeline = CALayer()
    timeline.speed = 0
    timeline.timeOffset = 1000
    testWindow.layer.addSublayer(timeline)
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    timeline.addSublayer(layer)
    CATransaction.flush()

    layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .spring(dampingRatio: 1, response: 0.5, delay: 1))
    CATransaction.flush()
    func shownRadius(at time: TimeInterval) throws -> CGFloat {
      timeline.timeOffset = 1000 + time
      CATransaction.flush()
      return try layer.presentation().unwrap().cornerRadius
    }
    expect(try shownRadius(at: 0.2)) == 0

    // when: retargeting the corner radius to 5
    layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))
    CATransaction.flush()

    // then: the scheduled spring, which has no momentum yet, is folded into the glide, so the radius rises from 0 to 5
    // without dipping below where it was, and lands when the spring would have
    var previousRadius: CGFloat = 0
    for time in [0.35, 0.7, 0.99, 1.3] {
      let radius = try shownRadius(at: time)
      expect(radius) > previousRadius
      expect(radius) < 5
      previousRadius = radius
    }
    expect(try shownRadius(at: 1.6)).to(beApproximatelyEqual(to: 5, within: 1e-4))
  }

  func test_retarget_scheduledAdditiveSpringThatNeverSettles_isFoldedIntoTheGlide() throws {
    // given: a hosted layer on a paused timeline, whose corner radius springs additively to 20 without damping,
    // scheduled a second ahead, 0.2s into the delay, where the spring still holds its from offset, so it shows 0
    let testWindow = TestWindow()
    let timeline = CALayer()
    timeline.speed = 0
    timeline.timeOffset = 1000
    testWindow.layer.addSublayer(timeline)
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    timeline.addSublayer(layer)
    CATransaction.flush()

    layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .spring(dampingRatio: 0, response: 0.5, delay: 1))
    CATransaction.flush()
    func shownRadius(at time: TimeInterval) throws -> CGFloat {
      timeline.timeOffset = 1000 + time
      CATransaction.flush()
      return try layer.presentation().unwrap().cornerRadius
    }
    expect(try shownRadius(at: 0.2)) == 0

    // when: retargeting the corner radius to 5
    layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))
    CATransaction.flush()

    // then: the scheduled spring is folded, so the radius glides from 0 to 5 over the default duration and stays at 5,
    // without the bounce the spring would have begun at 1s
    let midGlideRadius = try shownRadius(at: 0.35)
    expect(midGlideRadius) > 0
    expect(midGlideRadius) < 5
    for time in [0.5, 0.99, 1.125, 1.25, 10.25] {
      expect(try shownRadius(at: time)).to(beApproximatelyEqual(to: 5, within: 1e-4))
    }
  }

  func test_retarget_endedAnimation_isSkippedNextToAReplacedOne() throws {
    // given: a layer whose border width has an ended animation, still on the layer as nothing has committed since, and
    // a non-additive one in flight
    let layer = CALayer()
    let endedAnimation = CABasicAnimation(keyPath: "borderWidth")
    endedAnimation.fromValue = CGFloat(0)
    endedAnimation.toValue = CGFloat(20)
    endedAnimation.duration = 10
    endedAnimation.beginTime = layer.currentTime - 20
    layer.add(endedAnimation, forKey: "ended")
    layer.animate(keyPath: "borderWidth", timing: .linear(duration: 10), from: { _ in CGFloat(0) }, to: { _ in CGFloat(20) })

    // when: retargeting the border width to 5
    layer.retarget(keyPath: "borderWidth", to: CGFloat(5))

    // then: the in-flight animation is replaced by one heading to 5, and the ended one is left for Core Animation to
    // remove
    expect(Set(layer.animationKeys() ?? [])) == ["ended", "borderWidth"]
    let animation = try (layer.animation(forKey: "borderWidth") as? CABasicAnimation).unwrap()
    expect(animation.isAdditive) == false
    expect(animation.toValue as? CGFloat) == 5
    expect(layer.borderWidth) == 5
  }

  func test_retarget_endedAnimation_isSkippedNextToAnInFlightOne() {
    // given: a layer whose corner radius has an ended animation, still on the layer as nothing has committed since, and
    // an additive one in flight
    let layer = CALayer()
    let endedAnimation = CABasicAnimation(keyPath: "cornerRadius")
    endedAnimation.fromValue = CGFloat(0)
    endedAnimation.toValue = CGFloat(20)
    endedAnimation.duration = 10
    endedAnimation.beginTime = layer.currentTime - 20
    layer.add(endedAnimation, forKey: "ended")
    layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .linear(duration: 10))

    // when: retargeting the corner radius to 5
    layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))

    // then: the in-flight animation is folded into a glide as if it were alone, and the ended one is left for Core
    // Animation to remove
    expect(Set(layer.animationKeys() ?? [])) == ["ended", "cornerRadius"]
    expect((layer.animation(forKey: "cornerRadius") as? CABasicAnimation)?.fromValue as? CGFloat) == -5
    expect(layer.cornerRadius) == 5
  }

  func test_retarget_inFlightAnimationToSameValue_isKept() throws {
    // given: a layer with a linear background color animation heading to the model color
    let layer = CALayer()
    layer.backgroundColor = Color.red.cgColor
    layer.animate(
      keyPath: "backgroundColor",
      timing: .linear(duration: 10),
      from: { _ in Color.red.cgColor },
      to: { _ in Color.blue.cgColor }
    )
    expect(layer.backgroundColor) == Color.blue.cgColor

    // when: retargeting the background color to the color the animation heads to
    layer.retarget(keyPath: "backgroundColor", to: Color.blue.cgColor)

    // then: the animation keeps its easing instead of being replaced by one to the same color
    let animation = try (layer.animation(forKey: "backgroundColor") as? CABasicAnimation).unwrap()
    expect(animation.duration) == 10
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .linear)
    expect(layer.animationKeys()) == ["backgroundColor"]
    expect(layer.backgroundColor) == Color.blue.cgColor
  }

  func test_retarget_scale_rotatedLayer_inFlightAnimationToSameValue_isKept() throws {
    // given: a rotated layer, whose scale is read with a rounding error, with an animation to a scale
    let layer = CALayer()
    layer.transform = CATransform3DMakeRotation(0.11, 0, 0, 1)
    layer.animate(keyPath: "transform.scale", to: CGFloat(2), timing: .linear(duration: 10))
    let animation = try unwrap(layer.animation(forKey: "transform.scale"))
    expect(layer.value(forKeyPath: "transform.scale.x") as? CGFloat) != 2

    // when: retargeting to the same scale
    layer.retarget(keyPath: "transform.scale", to: CGFloat(2))

    // then: the animation is kept
    expect(layer.animationKeys()) == ["transform.scale"]
    expect(layer.animation(forKey: "transform.scale")) === animation
  }

  func test_retarget_rotation_toAnotherAngle_turnsByTheDifference() throws {
    let turn = 2 * CGFloat.pi
    let betweens: [(name: String, change: (CALayer) -> Void)] = [
      ("nothing", { _ in }),
      ("a scale", { $0.retarget(keyPath: "transform.scale", to: CGFloat(2)) }),
      ("a move", { $0.retarget(keyPath: "transform.translation.x", to: CGFloat(30)) }),
      ("a move and a scale of 0", {
        $0.retarget(keyPath: "transform.translation.x", to: CGFloat(30))
        $0.retarget(keyPath: "transform.scale", to: CGFloat(0))
      }),
    ]
    // past a half turn, to a full turn, back to 0 from a full turn, and by one more turn
    for (angle, newAngle) in [(4, 4.1), (4, turn), (turn, 0), (4, 4 + turn)] as [(CGFloat, CGFloat)] {
      for (name, change) in betweens {
        // given: a layer that turns to an angle, and changes in another way
        let layer = CALayer()
        layer.animate(keyPath: "transform.rotation", to: angle, timing: .linear(duration: 1000))
        change(layer)

        // when: retargeting to another angle
        layer.retarget(keyPath: "transform.rotation", to: newAngle)

        // then: the layer turns from 0 to the new angle
        try expect(rotationToGo(of: layer), "\(angle) to \(newAngle), \(name)").to(beApproximatelyEqual(to: newAngle, within: 1e-2))
      }
    }
  }

  func test_animate_rotation_atRest_turnsByTheDifference() throws {
    let turn = 2 * CGFloat.pi
    // past a half turn, to the same full turn, by one more turn, and back
    for (angle, newAngle) in [(4, 4.1), (turn, turn), (turn, 2 * turn), (turn, 0)] as [(CGFloat, CGFloat)] {
      // given: a layer that has turned to an angle
      let layer = CALayer()
      layer.animate(keyPath: "transform.rotation", to: angle, timing: .linear(duration: 10))
      layer.removeAllAnimations()

      // when:
      layer.animate(keyPath: "transform.rotation", to: newAngle, timing: .linear(duration: 10))

      // then:
      try expect(rotationToGo(of: layer), "\(angle) to \(newAngle)").to(beApproximatelyEqual(to: newAngle - angle, within: 1e-9))
    }
  }

  func test_retarget_rotationToSameValue_whileOtherValuesChange_isKept() throws {
    for isRotationFirst in [true, false] {
      for keyPath in ["transform.scale", "transform.scale.x", "transform.translation.x"] {
        // given: a layer that turns
        let layer = CALayer()
        layer.animate(keyPath: "transform.rotation", to: CGFloat(4), timing: .linear(duration: 1000))
        let animation = try unwrap(layer.animation(forKey: "transform.rotation"))

        // when: setting the same angle and another value again and again, like in layout updates, down to 0
        for i in 0 ... 20 {
          if isRotationFirst {
            layer.retarget(keyPath: "transform.rotation", to: CGFloat(4))
          }
          layer.retarget(keyPath: keyPath, to: 2 - CGFloat(i) * 0.1)
          if !isRotationFirst {
            layer.retarget(keyPath: "transform.rotation", to: CGFloat(4))
          }
        }

        // then:
        expect(layer.animation(forKey: "transform.rotation"), "\(keyPath), rotation first: \(isRotationFirst)") === animation
        try expect(rotationToGo(of: layer)) == 4
      }
    }
  }

  /// The angle that the layer turns by, from the start of its rotation animations.
  private func rotationToGo(of layer: CALayer) throws -> CGFloat {
    try (layer.animationKeys() ?? []).filter { $0.hasPrefix("transform.rotation") }.reduce(0) { angle, key in
      try angle - unwrap((layer.animation(forKey: key) as? CABasicAnimation)?.fromValue as? CGFloat)
    }
  }

  func test_retarget_rotationOfATiltedLayer_toSameValue_isKept() throws {
    // given: a tilted layer that turns past a quarter turn, which Core Animation reads as three other angles
    let layer = CALayer()
    layer.setValue(CGFloat(0.3), forKeyPath: "transform.rotation.x")
    layer.animate(keyPath: "transform.rotation.y", to: CGFloat(2), timing: .linear(duration: 10))
    let animation = try unwrap(layer.animation(forKey: "transform.rotation.y"))
    let transform = layer.transform

    // when: retargeting to the same angle
    layer.retarget(keyPath: "transform.rotation.y", to: CGFloat(2))

    // then: the animation and the transform are kept
    expect(layer.animation(forKey: "transform.rotation.y")) === animation
    expect(CATransform3DEqualToTransform(layer.transform, transform)) == true
  }

  func test_retarget_rotation_inFlightAnimationToSameValue_isKept() throws {
    // given: angles that are read with a rounding error, and as another angle past a half turn
    for angle in [0.11, 4, 2 * .pi] as [CGFloat] {
      let layer = CALayer()
      layer.animate(keyPath: "transform.rotation", to: angle, timing: .linear(duration: 10))
      let animation = try unwrap(layer.animation(forKey: "transform.rotation"))
      expect(layer.value(forKeyPath: "transform.rotation") as? CGFloat, "\(angle)") != angle

      // when: retargeting to the same angle
      layer.retarget(keyPath: "transform.rotation", to: angle)

      // then: the animation is kept
      expect(layer.animationKeys(), "\(angle)") == ["transform.rotation"]
      expect(layer.animation(forKey: "transform.rotation"), "\(angle)") === animation
    }
  }

  func test_retarget_scale_toTheAverageOfTheAxes_setsEveryAxis() {
    // given: a layer scaled in 2D, whose average scale over the three axes is 3
    let layer = CALayer()
    layer.transform = CATransform3DMakeScale(4, 4, 1)

    // when:
    layer.retarget(keyPath: "transform.scale", to: CGFloat(3))

    // then:
    expect(CATransform3DEqualToTransform(layer.transform, CATransform3DMakeScale(3, 3, 3))) == true
  }

  func test_retarget_inFlightAnimationToNil_nilValue_isKept() throws {
    // given: a layer with a linear background color animation heading to a nil model color
    let layer = CALayer()
    layer.backgroundColor = Color.red.cgColor
    layer.animate(
      keyPath: "backgroundColor",
      timing: .linear(duration: 10),
      from: { _ -> CGColor? in Color.red.cgColor },
      to: { _ -> CGColor? in nil }
    )
    expect(layer.backgroundColor) == nil

    // when: retargeting the background color to nil
    layer.retarget(keyPath: "backgroundColor", to: CGColor?.none as Any)

    // then: the model already is nil, so the animation keeps its easing instead of being replaced by one to nil
    let animation = try (layer.animation(forKey: "backgroundColor") as? CABasicAnimation).unwrap()
    expect(animation.duration) == 10
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .linear)
    expect(layer.animationKeys()) == ["backgroundColor"]
    expect(layer.backgroundColor) == nil
  }

  func test_retarget_withoutInFlightAnimation_readsAndSetsWithoutKVC() {
    // given: a layer that counts KVC reads and writes, with a corner radius and a background color
    let layer = KVCCountingLayer()
    layer.cornerRadius = 4
    layer.backgroundColor = Color.red.cgColor

    // when: retargeting them to the values the model has
    layer.retarget(keyPath: "cornerRadius", to: CGFloat(4))
    layer.retarget(keyPath: "backgroundColor", to: Color.red.cgColor)

    // then: the values are compared without KVC
    expect(layer.kvcReadCount) == 0

    // when: retargeting them to new values, with nothing animating
    layer.retarget(keyPath: "cornerRadius", to: CGFloat(8))
    layer.retarget(keyPath: "backgroundColor", to: Color.blue.cgColor)

    // then: the values are compared and set without KVC, and without an animation
    expect(layer.cornerRadius) == 8
    expect(layer.backgroundColor) == Color.blue.cgColor
    expect(layer.animationKeys()) == nil
    expect(layer.kvcReadCount) == 0
    expect(layer.kvcWriteCount) == 0
  }

  func test_retarget_inFlightAnimation_replacesWithEaseOutOverRemainingTime() throws {
    // given: a layer with two uncommitted background color animations of different durations, and an animation of
    // another key path
    let layer = CALayer()
    layer.backgroundColor = Color.blue.cgColor

    let shortAnimation = CABasicAnimation(keyPath: "backgroundColor")
    shortAnimation.duration = 3
    layer.add(shortAnimation, forKey: "short")
    let longAnimation = CABasicAnimation(keyPath: "backgroundColor")
    longAnimation.duration = 10
    layer.add(longAnimation, forKey: "long")

    let spinAnimation = CABasicAnimation(keyPath: "transform.rotation.z")
    spinAnimation.duration = 60
    layer.add(spinAnimation, forKey: "spin")

    // when: retargeting the background color to a new color
    layer.retarget(keyPath: "backgroundColor", to: Color.green.cgColor)

    // then: the color animations are replaced by one easing out to the new color over the longest one's remaining
    // time, the model has the new color, and the other animation is left alone
    expect(layer.animationKeys()) == ["spin", "backgroundColor"]
    let animation = try (layer.animation(forKey: "backgroundColor") as? CABasicAnimation).unwrap()
    expect(animation.duration) == 10
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .easeOut)
    expect(animation.isAdditive) == false
    expect(animation.fillMode) == .backwards
    expect(animation.isRemovedOnCompletion) == true
    // a Core Foundation type can't be checked at runtime, so the cast is forced
    expect(animation.toValue as! CGColor) == Color.green.cgColor // swiftlint:disable:this force_cast
    expect(layer.backgroundColor) == Color.green.cgColor
  }

  func test_retarget_hosted_continuesFromShownValue() throws {
    // given: a hosted layer on a paused timeline, whose background color animates from red to blue over a second, with
    // the timeline a fifth of the way in. the timeline moves only when the test moves it, so the layer shows the colors
    // for the times the test sets, however late a busy main thread gets to read them. the colors are sRGB ones, which
    // Core Animation's interpolation in extended sRGB keeps in the sRGB gamut
    let testWindow = TestWindow()
    let timeline = CALayer()
    timeline.speed = 0
    timeline.timeOffset = 10
    testWindow.layer.addSublayer(timeline)
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
    let blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    layer.backgroundColor = red
    timeline.addSublayer(layer)
    CATransaction.flush()

    // Core Animation solves a timing function's curve to within 1e-5 of the change, see `AnimationCurve`
    func expectShown(_ expected: [CGFloat], line: UInt = #line) throws {
      try expectExtendedSRGBComponents(of: layer.presentation().unwrap().backgroundColor.unwrap(), toBe: expected, within: 1e-4, line: line)
    }

    layer.animate(keyPath: "backgroundColor", timing: .linear(duration: 1), from: { _ in red }, to: { _ in blue })
    timeline.timeOffset = 10.2
    CATransaction.flush()
    try expectShown([0.8, 0, 0.2, 1])

    // when: retargeting the background color back to red
    layer.retarget(keyPath: "backgroundColor", to: red)

    // then: the retargeting animation starts from the color shown at the timeline's time, and lands when the interrupted
    // one would have
    let animation = try (layer.animation(forKey: "backgroundColor") as? CABasicAnimation).unwrap()
    expect(animation.beginTime) == 10.2
    try expectExtendedSRGBComponents(of: colorValue(animation.fromValue), toBe: [0.8, 0, 0.2, 1])
    expect(animation.duration).to(beApproximatelyEqual(to: 0.8, within: 1e-9))
    expect(layer.backgroundColor) == red

    // then: as the timeline moves, the layer shows the colors the retargeting animation gives, on its way to red instead
    // of snapping or heading on to blue, until it lands on red
    for time in [10.4, 10.6, 10.8, 11, 11.2] {
      timeline.timeOffset = time
      CATransaction.flush()
      let progress = CGFloat(animation.progress(forElapsedTime: min(time - animation.beginTime, animation.duration)))
      try expectShown(interpolatedExtendedSRGBComponents(from: colorValue(animation.fromValue), to: red, progress: progress))
    }
  }

  #if canImport(AppKit)
  func test_retarget_translucentColor_continuesFromTheRenderedColor() throws {
    // given: a rendered layer whose background color goes from a faint blue to a red, over 1 s from 10
    let renderer = try PausedLayerRenderer(time: 10)
    let layer = renderer.layer
    let faintBlue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 0.2)
    CATransaction.disableAnimations {
      layer.backgroundColor = Color.red.cgColor
    }
    let animation = CABasicAnimation(keyPath: "backgroundColor")
    animation.fromValue = faintBlue
    animation.toValue = Color.red.cgColor
    animation.beginTime = 10
    animation.duration = 1
    layer.add(animation, forKey: "backgroundColor")
    renderer.move(to: 10.4)
    let interruptedColor = renderer.renderedColor()

    // when: retargeting it back in the middle of the animation
    layer.retarget(keyPath: "backgroundColor", to: faintBlue)

    // then: the rendered color doesn't jump
    for (component, interruptedComponent) in zip(renderer.renderedColor(), interruptedColor) {
      expect(component).to(beApproximatelyEqual(to: interruptedComponent, within: 0.005))
    }
    expect(interruptedColor[0]).to(beApproximatelyEqual(to: 0.4, within: 0.02))
    expect(interruptedColor[2]).to(beApproximatelyEqual(to: 0.12, within: 0.02))
  }
  #endif

  func test_retarget_hosted_stackedAnimations_continueFromComposedValue() throws {
    // given: a hosted layer with two background color animations in flight, a long one towards blue and a short one
    // towards green added on top of it, so the layer shows the later one
    let testWindow = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    layer.backgroundColor = Color.red.cgColor
    testWindow.layer.addSublayer(layer)
    CATransaction.flush()
    expect(layer.presentation()).toEventuallyNot(beNil())

    func shownColor() throws -> (blue: CGFloat, green: CGFloat) {
      let color = try layer.presentation().unwrap().backgroundColor.unwrap()
      let components = try color.sRGBComponents()
      return (blue: components[2], green: components[1])
    }

    let toBlue = CABasicAnimation(keyPath: "backgroundColor")
    toBlue.fromValue = Color.red.cgColor
    toBlue.toValue = Color.blue.cgColor
    toBlue.duration = 1
    layer.add(toBlue, forKey: "to-blue")

    let toGreen = CABasicAnimation(keyPath: "backgroundColor")
    toGreen.fromValue = Color.red.cgColor
    toGreen.toValue = Color.green.cgColor
    toGreen.duration = 0.5
    layer.add(toGreen, forKey: "to-green")

    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))

    let shownBeforeRetarget = try shownColor()
    expect(shownBeforeRetarget.green) > 0.1
    expect(shownBeforeRetarget.blue) < 0.1
    let toBlueBeginTime = try layer.animation(forKey: "to-blue").unwrap().beginTime

    // when: retargeting the background color to yellow
    layer.retarget(keyPath: "backgroundColor", to: Color.yellow.cgColor)
    let retargetTime = layer.currentTime

    // then: both animations are replaced by one starting from the composed shown color, the later animation's, and
    // landing when the longer one would have
    expect(layer.animationKeys()) == ["backgroundColor"]
    let animation = try (layer.animation(forKey: "backgroundColor") as? CABasicAnimation).unwrap()
    let fromComponents = try colorValue(animation.fromValue).sRGBComponents()
    expect(fromComponents[1]).to(beApproximatelyEqual(to: shownBeforeRetarget.green, within: 0.1))
    expect(fromComponents[2]) < 0.1
    expect(animation.duration).to(beApproximatelyEqual(to: toBlueBeginTime + 1 - retargetTime, within: 0.02))
    expect(animation.toValue as! CGColor) == Color.yellow.cgColor // swiftlint:disable:this force_cast
    expect(layer.backgroundColor) == Color.yellow.cgColor
  }

  func test_retarget_replacingAnimation_startsFromTheValueAtTheClocksTime() throws {
    // given: a layer whose background color animates from red to blue, and shadow opacity from 0 to 1, over two seconds
    // from 1000
    let layer = CALayer()
    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
    let blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    AnimationClock.sharingTime(at: 1000) {
      layer.animate(keyPath: "backgroundColor", timing: .linear(duration: 2), from: { _ in red }, to: { _ in blue })
      layer.animate(keyPath: "shadowOpacity", timing: .linear(duration: 2), from: { _ in Float(0) }, to: { _ in Float(1) })
    }

    // when: retargeting both a quarter of the way, where the layer has no presentation layer to read
    AnimationClock.sharingTime(at: 1000.5) {
      layer.retarget(keyPath: "backgroundColor", to: Color.green.cgColor)
      layer.retarget(keyPath: "shadowOpacity", to: Float(0.5))
    }

    // then: the replacing animations begin at the clock's time and start from what the layer shows then
    let colorAnimation = try (layer.animation(forKey: "backgroundColor") as? CABasicAnimation).unwrap()
    expect(colorAnimation.beginTime) == 1000.5
    try expectExtendedSRGBComponents(of: colorValue(colorAnimation.fromValue), toBe: [0.75, 0, 0.25, 1])
    let opacityAnimation = try (layer.animation(forKey: "shadowOpacity") as? CABasicAnimation).unwrap()
    expect(opacityAnimation.beginTime) == 1000.5
    expect(opacityAnimation.isAdditive) == true
    expect(try AdditiveValue(opacityAnimation.fromValue.unwrap()).unwrap().components.x) == 0.25 - 0.5
  }

  func test_retarget_keyframeAnimationInFlight_startsFromTheValueItsKeyframesShow() throws {
    // given: a layer whose opacity holds 0.2 for a second, then fades to 1 over a second, from 1000
    let layer = CALayer()
    let fade = CAKeyframeAnimation(keyPath: "opacity")
    fade.values = [0.2, 0.2, 1.0]
    fade.keyTimes = [0, 0.5, 1]
    fade.beginTime = 1000
    fade.duration = 2
    layer.add(fade, forKey: "fade")

    // when: retargeting the opacity halfway through the fade, where the layer has no presentation layer to read
    AnimationClock.sharingTime(at: 1001.5) {
      layer.retarget(keyPath: "opacity", to: Float(0))
    }

    // then: the fade is replaced by an animation that begins at the clock's time, from the opacity that its keyframes
    // show then
    expect(layer.animation(forKey: "fade")) == nil
    let animation = try (layer.animation(forKey: "opacity") as? CABasicAnimation).unwrap()
    expect(animation.beginTime) == 1001.5
    expect(animation.fromValue as? Float) == 0.6
    expect(animation.toValue as? Float) == 0
  }

  func test_retarget_hosted_startsFromTheValueAtTheClocksTime() throws {
    // given: a hosted layer whose background color animates from red to blue over two seconds, and shows it
    let testWindow = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
    let blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    layer.backgroundColor = red
    testWindow.layer.addSublayer(layer)
    CATransaction.flush()
    expect(layer.presentation()).toEventuallyNot(beNil())
    layer.animate(keyPath: "backgroundColor", timing: .linear(duration: 2), from: { _ in red }, to: { _ in blue })
    let beginTime = try layer.animation(forKey: "backgroundColor").unwrap().beginTime
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    expect(layer.presentation()?.backgroundColor) != red

    // when: retargeting with the clock half a second into the animation, while Core Animation evaluates the
    // presentation layer at its own time
    AnimationClock.sharingTime(at: layer.convertTime(beginTime + 0.5, to: nil)) {
      layer.retarget(keyPath: "backgroundColor", to: Color.green.cgColor)
    }

    // then: the replacing animation starts from the color at the clock's time, a quarter of the way, instead of the
    // color the presentation layer shows
    let animation = try (layer.animation(forKey: "backgroundColor") as? CABasicAnimation).unwrap()
    try expectExtendedSRGBComponents(of: colorValue(animation.fromValue), toBe: [0.75, 0, 0.25, 1])
  }

  func test_retarget_valueFunctionAnimationInFlight_startsFromTheShownTransform() throws {
    // given: a hosted layer spinning with a rotation that a value function turns into its transform, and shows it
    let testWindow = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    testWindow.layer.addSublayer(layer)
    CATransaction.flush()
    expect(layer.presentation()).toEventuallyNot(beNil())
    let spinAnimation = CABasicAnimation(keyPath: "transform")
    spinAnimation.valueFunction = CAValueFunction(name: .rotateZ)
    spinAnimation.fromValue = 0.0
    spinAnimation.toValue = Double.pi
    spinAnimation.duration = 60
    layer.add(spinAnimation, forKey: "spin")
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    let shownTransform = try (layer.presentation()?.value(forKeyPath: "transform") as? NSValue).unwrap().caTransform3DValue
    expect(CATransform3DIsIdentity(shownTransform)) == false

    // when: retargeting the transform to a scale
    layer.retarget(keyPath: "transform", to: CATransform3DMakeScale(2, 2, 1))

    // then: the spin is replaced by an animation from the transform the layer shows, read from the presentation layer
    // since the value function isn't evaluated
    expect(layer.animation(forKey: "spin")) == nil
    let animation = try (layer.animation(forKey: "transform") as? CABasicAnimation).unwrap()
    let fromTransform = try (animation.fromValue as? NSValue).unwrap().caTransform3DValue
    expect(CATransform3DEqualToTransform(fromTransform, shownTransform)) == true

    // when: committing the replacement
    CATransaction.flush()

    // then: Core Animation evaluates it into the transform the layer shows, still rotated as it starts
    let replacementTransform = try (layer.presentation()?.value(forKeyPath: "transform") as? NSValue).unwrap().caTransform3DValue
    expect(CATransform3DIsIdentity(replacementTransform)) == false
  }

  func test_retarget_groupAnimatingTheKeyPath_startsFromTheShownValueAndKeepsTheGroup() throws {
    // given: a red layer whose background color animates to blue, and a group that begins later and animates it from
    // green, so the group's color shows
    let layer = CALayer()
    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
    let green = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)
    let blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    layer.backgroundColor = red
    let colorAnimation = CABasicAnimation(keyPath: "backgroundColor")
    colorAnimation.fromValue = red
    colorAnimation.toValue = blue
    colorAnimation.beginTime = 1000
    colorAnimation.duration = 60
    layer.add(colorAnimation, forKey: "backgroundColor")
    let group = colorGroup(from: green, to: blue)
    group.beginTime = 1001
    layer.add(group, forKey: "tint")

    // when: retargeting the background color to yellow, halfway through the group
    AnimationClock.sharingTime(at: 1031) {
      layer.retarget(keyPath: "backgroundColor", to: CGColor(srgbRed: 1, green: 1, blue: 0, alpha: 1))
    }

    // then: the first animation is replaced by one from the group's color, and the group keeps running
    let animation = try (layer.animation(forKey: "backgroundColor") as? CABasicAnimation).unwrap()
    try expectExtendedSRGBComponents(of: colorValue(animation.fromValue), toBe: [0, 0.5, 0.5, 1])
    expect(layer.animation(forKey: "tint")) != nil
  }

  func test_retarget_onlyAGroupAnimatingTheKeyPath_setsTheValueAndKeepsTheGroup() {
    // given: a red layer whose background color only a group animates
    let layer = CALayer()
    layer.backgroundColor = Color.red.cgColor
    layer.add(colorGroup(from: Color.green.cgColor, to: Color.blue.cgColor), forKey: "tint")

    // when: retargeting the background color to blue
    layer.retarget(keyPath: "backgroundColor", to: Color.blue.cgColor)

    // then: the color is set directly, as the group isn't an in-flight animation to retarget, and the group keeps running
    expect(layer.backgroundColor) == Color.blue.cgColor
    expect(layer.animationKeys()) == ["tint"]
  }

  func test_retarget_relatedKeyPathAnimating_startsFromTheShownValueAndKeepsItsAnimation() throws {
    // given: a layer whose position animates, and whose x component animates too, which begins later so it shows
    let layer = CALayer()
    let moveAnimation = CABasicAnimation(keyPath: "position")
    moveAnimation.fromValue = CGPoint(x: 0, y: 0)
    moveAnimation.toValue = CGPoint(x: 100, y: 100)
    moveAnimation.beginTime = 1000
    moveAnimation.duration = 60
    layer.add(moveAnimation, forKey: "position")
    let moveXAnimation = CABasicAnimation(keyPath: "position.x")
    moveXAnimation.fromValue = 300.0
    moveXAnimation.toValue = 400.0
    moveXAnimation.beginTime = 1015
    moveXAnimation.duration = 60
    layer.add(moveXAnimation, forKey: "move-x")

    // when: retargeting the position halfway through its animation
    AnimationClock.sharingTime(at: 1030) {
      layer.retarget(keyPath: "position", to: CGPoint(x: 200, y: 200))
    }

    // then: the position's animation is replaced by one from both animations' position, and the component's animation
    // keeps running
    let animation = try (layer.animation(forKey: "position") as? CABasicAnimation).unwrap()
    let fromPosition = try (animation.fromValue as? CGPoint).unwrap()
    expect(fromPosition.x).to(beApproximatelyEqual(to: 325, within: 1e-6))
    expect(fromPosition.y).to(beApproximatelyEqual(to: 50, within: 1e-6))
    expect(layer.animation(forKey: "move-x")) != nil
  }

  func test_retarget_relatedKeyPathAnimating_beginningTogether_startsFromTheShownValue() throws {
    // given: a layer whose position and x component are animated at the same time, the component last, so it shows
    let layer = CALayer()
    let moveAnimation = CABasicAnimation(keyPath: "position")
    moveAnimation.fromValue = CGPoint(x: 0, y: 0)
    moveAnimation.toValue = CGPoint(x: 100, y: 100)
    let moveXAnimation = CABasicAnimation(keyPath: "position.x")
    moveXAnimation.fromValue = 300.0
    moveXAnimation.toValue = 400.0
    for animation in [moveAnimation, moveXAnimation] {
      animation.beginTime = 1000
      animation.duration = 60
      layer.add(animation, forKey: animation.keyPath)
    }

    // when: retargeting the position halfway through both
    AnimationClock.sharingTime(at: 1030) {
      layer.retarget(keyPath: "position", to: CGPoint(x: 200, y: 200))
    }

    // then: the replacement starts from the component's x
    let animation = try (layer.animation(forKey: "position") as? CABasicAnimation).unwrap()
    let fromPosition = try (animation.fromValue as? CGPoint).unwrap()
    expect(fromPosition.x).to(beApproximatelyEqual(to: 350, within: 1e-6))
    expect(fromPosition.y).to(beApproximatelyEqual(to: 50, within: 1e-6))
  }

  // MARK: - Retarget, additive animations in flight

  func test_retarget_additiveAnimationInFlight_number_foldsIntoOneGlideFromTheShownValue() throws {
    // given: a layer whose border width is animating additively from 0 to 20, which hasn't begun, so it shows 0
    let layer = CALayer()
    layer.animate(keyPath: "borderWidth", to: CGFloat(20), timing: .linear(duration: 10))
    expect(layer.borderWidth) == 20
    expect(layer.animationKeys()) == ["borderWidth"]

    // when: retargeting the border width to 5
    layer.retarget(keyPath: "borderWidth", to: CGFloat(5))

    // then: the model has the new value, and the animation is replaced by one additive ease-out from the shown width,
    // 5 below the new one, over the animation's remaining time, beginning at the current time
    expect(layer.borderWidth) == 5
    expect(layer.animationKeys()) == ["borderWidth"]
    let glide = try (layer.animation(forKey: "borderWidth") as? CABasicAnimation).unwrap()
    expect(glide.isAdditive) == true
    expect(glide.fromValue as? CGFloat) == -5
    expect(glide.toValue as? CGFloat) == 0
    expect(glide.duration) == 10
    expect(glide.beginTime) == layer.currentTime
    expect(glide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
    expect(glide.fillMode) == .backwards
    expect(glide.isRemovedOnCompletion) == true
  }

  func test_retarget_additiveAnimationInFlight_size_foldsEachComponent() throws {
    // given: a layer whose shadow offset is animating additively from zero to (10, 10), which hasn't begun
    let layer = CALayer()
    layer.shadowOffset = .zero
    layer.animate(keyPath: "shadowOffset", to: CGSize(width: 10, height: 10), timing: .linear(duration: 10))

    // when: retargeting the shadow offset to (4, 2)
    layer.retarget(keyPath: "shadowOffset", to: CGSize(width: 4, height: 2))

    // then: the glide starts from the shown offset, zero, which is (-4, -2) from the new one
    expect(layer.shadowOffset) == CGSize(width: 4, height: 2)
    expect(layer.animationKeys()) == ["shadowOffset"]
    let glide = try (layer.animation(forKey: "shadowOffset") as? CABasicAnimation).unwrap()
    expect(glide.isAdditive) == true
    expect(glide.fromValue as? CGSize) == CGSize(width: -4, height: -2)
    expect(glide.toValue as? CGSize) == .zero
    expect(glide.duration) == 10
  }

  func test_retarget_additiveAnimationInFlight_point_foldsEachComponent() throws {
    // given: a layer at (10, 20) whose position is animating additively to (100, 100), which hasn't begun
    let layer = CALayer()
    layer.position = CGPoint(x: 10, y: 20)
    layer.animate(keyPath: "position", to: CGPoint(x: 100, y: 100), timing: .linear(duration: 10))

    // when: retargeting the position to (40, 60)
    layer.retarget(keyPath: "position", to: CGPoint(x: 40, y: 60))

    // then: the glide starts from the shown position, (10, 20), which is (-30, -40) from the new one
    expect(layer.position) == CGPoint(x: 40, y: 60)
    expect(layer.animationKeys()) == ["position"]
    let glide = try (layer.animation(forKey: "position") as? CABasicAnimation).unwrap()
    expect(glide.isAdditive) == true
    expect(glide.fromValue as? CGPoint) == CGPoint(x: -30, y: -40)
    expect(glide.toValue as? CGPoint) == .zero
    expect(glide.duration) == 10
  }

  func test_retarget_componentKeyPath_viewBackedLayer() throws {
    // given: a view-backed layer in a test window, whose position's x is animating additively to 250, which hasn't begun
    let testWindow = TestWindow()
    let view = View(frame: CGRect(x: 100, y: 200, width: 100, height: 50))
    #if os(macOS)
    view.wantsLayer = true
    #endif
    testWindow.contentView().addSubview(view)
    let layer = view.layer()
    let shownX = layer.position.x
    layer.animate(keyPath: "position.x", to: CGFloat(250), timing: .linear(duration: 10))

    // when: retargeting the position's x to 180
    layer.retarget(keyPath: "position.x", to: CGFloat(180))

    // then: the component is set, the view's frame follows the layer's, and the animation folds into one glide from the
    // shown x
    expect(layer.position.x) == 180
    expect(view.frame) == layer.frame
    expect(layer.animationKeys()) == ["position.x"]
    let glide = try (layer.animation(forKey: "position.x") as? CABasicAnimation).unwrap()
    expect(glide.isAdditive) == true
    expect(glide.fromValue as? CGFloat) == shownX - 180
    expect(glide.toValue as? CGFloat) == 0
  }

  func test_retarget_additiveAnimationInFlight_committedAnimation_foldsTheValueItAddsNow() throws {
    // given: a layer whose border width has animated additively from 0 to 20 for 3 of 10 seconds, so it shows 6
    let layer = CALayer()
    layer.borderWidth = 20
    let inFlightAnimation = CABasicAnimation(keyPath: "borderWidth")
    inFlightAnimation.fromValue = CGFloat(-20)
    inFlightAnimation.toValue = CGFloat(0)
    inFlightAnimation.isAdditive = true
    inFlightAnimation.duration = 10
    inFlightAnimation.timingFunction = CAMediaTimingFunction(name: .linear)
    inFlightAnimation.beginTime = layer.currentTime - 3
    layer.add(inFlightAnimation, forKey: "in-flight")

    // when: retargeting the border width to 5
    layer.retarget(keyPath: "borderWidth", to: CGFloat(5))
    let retargetTime = layer.currentTime

    // then: the animation is replaced by a glide from the shown width, 1 above the new one, so the layer still shows 6,
    // and the glide lands when the animation would have, 7 seconds later
    expect(layer.animationKeys()) == ["borderWidth"]
    let glide = try (layer.animation(forKey: "borderWidth") as? CABasicAnimation).unwrap()
    expect(try (glide.fromValue as? CGFloat).unwrap()).to(beApproximatelyEqual(to: 1, within: 0.01))
    expect(glide.toValue as? CGFloat) == 0
    expect(glide.duration).to(beApproximatelyEqual(to: inFlightAnimation.beginTime + 10 - retargetTime, within: 0.01))
    expect(glide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
    expect(try layer.predictedValue(forKeyPath: "borderWidth", at: retargetTime, scalar: numberScalar))
      .to(beApproximatelyEqual(to: 6, within: 0.01))
  }

  func test_retarget_additiveAnimationInFlight_scheduledWithBackwardsFill_foldsTheOffsetItHolds() throws {
    // given: a layer whose border width has an additive animation scheduled a second ahead, holding its offset of -20
    // until then with a backwards fill, so it shows 0
    let layer = CALayer()
    layer.borderWidth = 20
    let inFlightAnimation = CABasicAnimation(keyPath: "borderWidth")
    inFlightAnimation.fromValue = CGFloat(-20)
    inFlightAnimation.toValue = CGFloat(0)
    inFlightAnimation.isAdditive = true
    inFlightAnimation.duration = 10
    inFlightAnimation.beginTime = layer.currentTime + 1
    inFlightAnimation.fillMode = .backwards
    layer.add(inFlightAnimation, forKey: "in-flight")

    // when: retargeting the border width to 5
    layer.retarget(keyPath: "borderWidth", to: CGFloat(5))
    let retargetTime = layer.currentTime

    // then: the glide starts from the shown width, 5 below the new one, and lands when the scheduled animation would
    // have, after its delay and duration
    expect(layer.animationKeys()) == ["borderWidth"]
    let glide = try (layer.animation(forKey: "borderWidth") as? CABasicAnimation).unwrap()
    expect(glide.fromValue as? CGFloat) == -5
    expect(glide.duration).to(beApproximatelyEqual(to: inFlightAnimation.beginTime + 10 - retargetTime, within: 0.01))
  }

  func test_retarget_additiveAnimationsInFlight_foldIntoOneGlide() throws {
    // given: a layer whose border width has two additive animations in flight on different timelines, pulling opposite
    // ways: one half way through -20 to 0 over 10 seconds, adding -10, and one a quarter through 8 to 0 over 4 seconds,
    // adding 6. the layer shows 20 - 10 + 6 = 16
    let layer = CALayer()
    layer.borderWidth = 20
    for (offset, duration, elapsed) in [(CGFloat(-20), 10.0, 5.0), (CGFloat(8), 4.0, 1.0)] {
      let inFlightAnimation = CABasicAnimation(keyPath: "borderWidth")
      inFlightAnimation.fromValue = offset
      inFlightAnimation.toValue = CGFloat(0)
      inFlightAnimation.isAdditive = true
      inFlightAnimation.duration = duration
      inFlightAnimation.beginTime = layer.currentTime - elapsed
      layer.add(inFlightAnimation, forKey: "in-flight-\(offset)")
    }

    // when: retargeting the border width to 5
    layer.retarget(keyPath: "borderWidth", to: CGFloat(5))

    // then: both animations are folded into one glide from the shown width, 11 above the new one, over the longer
    // remaining time
    expect(layer.animationKeys()) == ["borderWidth"]
    let glide = try (layer.animation(forKey: "borderWidth") as? CABasicAnimation).unwrap()
    expect(try (glide.fromValue as? CGFloat).unwrap()).to(beApproximatelyEqual(to: 11, within: 0.01))
    expect(glide.duration).to(beApproximatelyEqual(to: 5, within: 0.01))
    expect(layer.borderWidth) == 5
  }

  func test_retarget_additiveAnimationInFlight_repeatedly_keepsOneGlide() throws {
    // given: a layer whose border width is animating additively from 0 to 20, which hasn't begun
    let layer = CALayer()
    layer.animate(keyPath: "borderWidth", to: CGFloat(20), timing: .linear(duration: 10))

    // when: retargeting the border width to a new value ten times while the animation is in flight
    for width in [5, 12, 3, 18, 7, 1, 14, 9, 16, 2] {
      let shownBefore = try layer.predictedValue(forKeyPath: "borderWidth", at: layer.currentTime, scalar: numberScalar)
      layer.retarget(keyPath: "borderWidth", to: CGFloat(width))

      // then: the earlier glide is folded into the new one, so one glide is all there is, and the shown width is unchanged
      expect(layer.animationKeys()) == ["borderWidth"]
      expect(try layer.predictedValue(forKeyPath: "borderWidth", at: layer.currentTime, scalar: numberScalar))
        .to(beApproximatelyEqual(to: shownBefore, within: 1e-9))
    }

    // then: nothing has begun, so the glide starts from the radius shown all along, 0, 2 below the last value
    let glide = try (layer.animation(forKey: "borderWidth") as? CABasicAnimation).unwrap()
    expect(glide.fromValue as? CGFloat) == -2
    expect(glide.duration) == 10
    expect(layer.borderWidth) == 2
  }

  func test_retarget_additiveAnimationInFlight_toTheShownValue_setsItDirectly() throws {
    // given: a layer whose border width is animating additively from 0 to 20, which hasn't begun, so it shows 0
    let layer = CALayer()
    layer.animate(keyPath: "borderWidth", to: CGFloat(20), timing: .linear(duration: 10))

    // when: retargeting the border width back to 0
    layer.retarget(keyPath: "borderWidth", to: CGFloat(0))

    // then: the layer already shows the new value, so the animation is removed and nothing glides
    expect(layer.animationKeys()) == nil
    expect(layer.borderWidth) == 0
  }

  func test_retarget_additiveSpringAnimationInFlight_keepsItAndGlidesTheJump() throws {
    // given: a layer whose border width is springing additively to 20, with a delegate on the spring
    let layer = CALayer()
    let delegate = AnimationDelegate()
    layer.animate(keyPath: "borderWidth", to: CGFloat(20), timing: .spring(dampingRatio: 0.5, response: 0.5)) { $0.delegate = delegate }
    let spring = try (layer.animation(forKey: "borderWidth") as? CASpringAnimation).unwrap()

    // when: retargeting the border width to 5
    layer.retarget(keyPath: "borderWidth", to: CGFloat(5))

    // then: the spring keeps going as it is, delegate included, so its momentum carries on and it lands on the new model
    // value on its own. a glide stacked on it covers the jump the model change would show, 20 - 5, over its remaining time
    expect(layer.borderWidth) == 5
    expect(layer.animationKeys()) == ["borderWidth", "borderWidth-1"]
    let keptSpring = try (layer.animation(forKey: "borderWidth") as? CASpringAnimation).unwrap()
    expect(keptSpring.fromValue as? CGFloat) == -20
    expect(keptSpring.damping) == spring.damping
    expect(keptSpring.delegate) === delegate

    let glide = try (layer.animation(forKey: "borderWidth-1") as? CABasicAnimation).unwrap()
    expect(glide is CASpringAnimation) == false
    expect(glide.isAdditive) == true
    expect(glide.fromValue as? CGFloat) == 15
    expect(glide.toValue as? CGFloat) == 0
    expect(glide.duration) == spring.duration
    expect(glide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
    expect(glide.delegate).to(beNil())
  }

  func test_retarget_additiveSpringAnimationInFlight_notLandingOnTheModel_isFolded() throws {
    // given: a layer whose border width has an additive spring from -20 to 2, which ends 2 above the model value
    let layer = CALayer()
    layer.borderWidth = 20
    let spring = CASpringAnimation(keyPath: "borderWidth")
    spring.fromValue = CGFloat(-20)
    spring.toValue = CGFloat(2)
    spring.isAdditive = true
    spring.duration = 10
    layer.add(spring, forKey: "spring")

    // when: retargeting the border width to 5
    layer.retarget(keyPath: "borderWidth", to: CGFloat(5))

    // then: the spring wouldn't land on the new model value on its own, so it is folded like any other animation, into a
    // glide from the shown width, 0, 5 below the new one
    expect(layer.animationKeys()) == ["borderWidth"]
    let glide = try (layer.animation(forKey: "borderWidth") as? CABasicAnimation).unwrap()
    expect(glide is CASpringAnimation) == false
    expect(glide.fromValue as? CGFloat) == -5
  }

  func test_retarget_additiveSpringAnimationInFlight_repeatedly_keepsTheSpringAndOneGlide() throws {
    // given: a layer whose border width is springing additively to 20 on a lightly damped spring
    let layer = CALayer()
    layer.borderWidth = 20
    let spring = CASpringAnimation(keyPath: "borderWidth")
    spring.fromValue = CGFloat(-20)
    spring.toValue = CGFloat(0)
    spring.isAdditive = true
    spring.mass = 1
    spring.stiffness = 100
    spring.damping = 2
    spring.duration = 3
    spring.beginTime = layer.currentTime - 0.14
    layer.add(spring, forKey: "spring")

    // when: retargeting the border width 60 times while the spring swings, back and forth between 12 and 16, as a
    // non-animated update every frame would
    for step in 1 ... 60 {
      layer.retarget(keyPath: "borderWidth", to: CGFloat(step.isMultiple(of: 2) ? 12 : 16))

      // then: the spring and one glide are all there is, each glide folded into the next
      expect(Set(layer.animationKeys() ?? []), "\(step)") == ["spring", "borderWidth"]
    }
  }

  func test_retarget_pausedAdditiveAnimationInFlight_foldsItIntoARunningGlide() throws {
    // given: layers whose border width has a paused additive animation, a basic one or a spring, frozen at its offset
    // of -20, so it shows 0
    let kinds: [(String, () -> CABasicAnimation)] = [
      ("basic", { CABasicAnimation(keyPath: "borderWidth") }),
      ("spring", { CASpringAnimation(keyPath: "borderWidth") }),
    ]
    for (kind, makeAnimation) in kinds {
      let layer = CALayer()
      layer.borderWidth = 20
      let pausedAnimation = makeAnimation()
      pausedAnimation.fromValue = CGFloat(-20)
      pausedAnimation.toValue = CGFloat(0)
      pausedAnimation.isAdditive = true
      pausedAnimation.duration = 10
      pausedAnimation.speed = 0
      layer.add(pausedAnimation, forKey: "paused")

      // when: retargeting the border width to 5
      layer.retarget(keyPath: "borderWidth", to: CGFloat(5))

      // then: the paused animation is folded like any other, as a paused non-additive one is replaced, and a paused
      // spring has no momentum to keep: a running glide starts from the shown width, 5 below the new one, and lands on
      // it over the paused animation's duration
      expect(layer.animationKeys(), kind) == ["borderWidth"]
      let glide = try (layer.animation(forKey: "borderWidth") as? CABasicAnimation).unwrap()
      expect(glide is CASpringAnimation, kind) == false
      expect(glide.speed, kind) == 1
      expect(glide.fromValue as? CGFloat, kind) == -5
      expect(glide.toValue as? CGFloat, kind) == 0
      expect(glide.duration, kind) == 10
      expect(layer.borderWidth, kind) == 5
    }
  }

  func test_retarget_additiveAnimationInFlight_unevaluableShape_replaces() throws {
    // given: additive animations whose value at a time can't be computed
    let shapes: [(String, (CALayer) -> CAPropertyAnimation)] = [
      ("keyframe", { _ in CAKeyframeAnimation(keyPath: "borderWidth") }),
      ("by value", { _ in
        let animation = CABasicAnimation(keyPath: "borderWidth")
        animation.byValue = CGFloat(-20)
        return animation
      }),
      ("time offset", { _ in
        let animation = CABasicAnimation(keyPath: "borderWidth")
        animation.fromValue = CGFloat(-20)
        animation.toValue = CGFloat(0)
        animation.timeOffset = 1
        return animation
      }),
      ("scheduled without a backwards fill", { layer in
        let animation = CABasicAnimation(keyPath: "borderWidth")
        animation.fromValue = CGFloat(-20)
        animation.toValue = CGFloat(0)
        animation.beginTime = layer.currentTime + 1
        return animation
      }),
      ("no from value", { _ in
        let animation = CABasicAnimation(keyPath: "borderWidth")
        animation.toValue = CGFloat(0)
        return animation
      }),
      ("from value of another kind", { _ in
        let animation = CABasicAnimation(keyPath: "borderWidth")
        animation.fromValue = CGSize(width: -20, height: 0)
        animation.toValue = CGFloat(0)
        return animation
      }),
      ("no to value", { _ in
        let animation = CABasicAnimation(keyPath: "borderWidth")
        animation.fromValue = CGFloat(-20)
        return animation
      }),
      ("to value of another kind", { _ in
        let animation = CABasicAnimation(keyPath: "borderWidth")
        animation.fromValue = CGFloat(-20)
        animation.toValue = CGSize.zero
        return animation
      }),
    ]

    for (shape, makeAnimation) in shapes {
      let layer = CALayer()
      layer.borderWidth = 20
      let inFlightAnimation = makeAnimation(layer)
      inFlightAnimation.isAdditive = true
      inFlightAnimation.duration = 10
      layer.add(inFlightAnimation, forKey: "in-flight")

      // when: retargeting the border width to 5
      layer.retarget(keyPath: "borderWidth", to: CGFloat(5))

      // then: the value the animation shows can't be computed to glide from, so it is replaced by one non-additive
      // animation from the shown value to the new one, as a mix with non-additive animations is
      expect(layer.animationKeys(), shape) == ["borderWidth"]
      let animation = try (layer.animation(forKey: "borderWidth") as? CABasicAnimation).unwrap()
      expect(animation.isAdditive, shape) == false
      expect(animation.toValue as? CGFloat, shape) == 5
      expect(animation.timingFunction, shape) == CAMediaTimingFunction(name: .easeOut)
      expect(layer.borderWidth, shape) == 5
    }
  }

  func test_retarget_additiveAnimationInFlight_toSameValue_isKept() throws {
    // given: a layer whose border width is animating additively to 20
    let layer = CALayer()
    layer.animate(keyPath: "borderWidth", to: CGFloat(20), timing: .linear(duration: 10))

    // when: retargeting the border width to the value the animation lands on
    layer.retarget(keyPath: "borderWidth", to: CGFloat(20))

    // then: the animation already lands on the value, so it is left as it is
    expect(layer.animationKeys()) == ["borderWidth"]
    expect(layer.borderWidth) == 20
  }

  func test_retarget_additiveAnimationInFlight_unsupportedKind_replaces() throws {
    // given: a layer with an additive animation of a color, a kind without an additive delta
    let layer = CALayer()
    layer.backgroundColor = Color.blue.cgColor
    let colorAnimation = CABasicAnimation(keyPath: "backgroundColor")
    colorAnimation.duration = 10
    colorAnimation.isAdditive = true
    layer.add(colorAnimation, forKey: "additive-color")

    // when: retargeting the background color
    layer.retarget(keyPath: "backgroundColor", to: Color.green.cgColor)

    // then: the additive animation is replaced by a non-additive one to the new color, as a non-additive one would be
    expect(layer.animationKeys()) == ["backgroundColor"]
    let animation = try (layer.animation(forKey: "backgroundColor") as? CABasicAnimation).unwrap()
    expect(animation.isAdditive) == false
    expect(animation.duration) == 10
    // a Core Foundation type can't be checked at runtime, so the cast is forced
    expect(animation.toValue as! CGColor) == Color.green.cgColor // swiftlint:disable:this force_cast
    expect(layer.backgroundColor) == Color.green.cgColor
  }

  func test_retarget_additiveAnimationInFlight_rect_replaces() throws {
    // given: a layer whose bounds shrink to 100 wide, additively from 20 more
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    let animation = CABasicAnimation(keyPath: "bounds")
    animation.fromValue = CGRect(x: 0, y: 0, width: 20, height: 0)
    animation.toValue = CGRect.zero
    animation.isAdditive = true
    animation.duration = 100
    layer.add(animation, forKey: "bounds")

    // when: retargeting the bounds to a larger size
    layer.retarget(keyPath: "bounds", to: CGRect(x: 0, y: 0, width: 200, height: 100))

    // then: the animation is replaced by one from the shown bounds. an additive one would start from a negative width,
    // which Core Animation shows as a positive one
    let replacement = try (layer.animation(forKey: "bounds") as? CABasicAnimation).unwrap()
    expect(layer.animationKeys()?.count) == 1
    expect(replacement.isAdditive) == false
    try expect((replacement.fromValue as? CGRect).unwrap().width).to(beApproximatelyEqual(to: 120, within: 0.1))
    expect(replacement.toValue as? CGRect) == CGRect(x: 0, y: 0, width: 200, height: 100)
  }

  func test_retarget_additiveAnimationInFlight_opacity_glides() throws {
    // given: layers whose opacity and shadow opacity are fading in additively, as an opacity transition does
    for keyPath in ["opacity", "shadowOpacity"] {
      let layer = CALayer()
      layer.setValue(Float(1), forKeyPath: keyPath)
      let inFlightAnimation = CABasicAnimation(keyPath: keyPath)
      inFlightAnimation.fromValue = Float(-1)
      inFlightAnimation.toValue = Float(0)
      inFlightAnimation.isAdditive = true
      inFlightAnimation.duration = 10
      inFlightAnimation.beginTime = layer.currentTime - 5
      layer.add(inFlightAnimation, forKey: "fade")

      // when: retargeting the opacity back to zero
      layer.retarget(keyPath: keyPath, to: Float(0))

      // then: one additive glide from the shown opacity replaces the fade, landing when it would have
      expect(layer.animationKeys(), keyPath) == [keyPath]
      let animation = try (layer.animation(forKey: keyPath) as? CABasicAnimation).unwrap()
      expect(animation.isAdditive, keyPath) == true
      expect(try AdditiveValue(animation.fromValue.unwrap()).unwrap().components.x, keyPath).to(beApproximatelyEqual(to: 0.5, within: 0.01))
      expect(animation.duration, keyPath).to(beApproximatelyEqual(to: 5, within: 0.05))
      expect(layer.value(forKeyPath: keyPath) as? Float, keyPath) == 0
    }
  }

  func test_retarget_mixedAnimationsInFlight_replaces() throws {
    // given: a layer whose border width has an additive and a non-additive animation in flight
    let layer = CALayer()
    layer.borderWidth = 20
    let additiveAnimation = CABasicAnimation(keyPath: "borderWidth")
    additiveAnimation.duration = 10
    additiveAnimation.isAdditive = true
    layer.add(additiveAnimation, forKey: "additive")
    let replacingAnimation = CABasicAnimation(keyPath: "borderWidth")
    replacingAnimation.duration = 3
    layer.add(replacingAnimation, forKey: "replacing")

    // when: retargeting the border width
    layer.retarget(keyPath: "borderWidth", to: CGFloat(5))

    // then: the mix is replaced by a single non-additive animation to the new value over the longest remaining time
    expect(layer.animationKeys()) == ["borderWidth"]
    let animation = try (layer.animation(forKey: "borderWidth") as? CABasicAnimation).unwrap()
    expect(animation.isAdditive) == false
    expect(animation.toValue as? CGFloat) == 5
    expect(animation.duration) == 10
    expect(layer.borderWidth) == 5
  }

  func test_retarget_hosted_additiveAnimationInFlight_showsNoJump() throws {
    // given: a hosted layer whose corner radius is animating additively from 0 to 20, showing what its animation gives
    let testWindow = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    testWindow.layer.addSublayer(layer)
    CATransaction.flush()
    expect(layer.presentation()).toEventuallyNot(beNil())

    layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .linear(duration: 0.5))
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))
    let (radiusBeforeRetarget, timesBeforeRetarget) = try layer.readPresentation { $0.cornerRadius }
    try layer.expectShown(radiusBeforeRetarget, forKeyPath: "cornerRadius", between: timesBeforeRetarget, scalar: numberScalar, within: 0.5)
    expect(radiusBeforeRetarget) > 2

    // when: retargeting the corner radius back to zero. the retarget begins its glide at the clock's time for this
    // turn, which the test reads first, see `AnimationClock`
    let retargetTime = layer.currentTime
    let radiusAtRetarget = try layer.predictedValue(forKeyPath: "cornerRadius", at: retargetTime, scalar: numberScalar)
    layer.retarget(keyPath: "cornerRadius", to: CGFloat(0))

    // then: the model is zero, and the glide starts from the radius at the retarget's time: no jump
    expect(layer.cornerRadius) == 0
    expect(try layer.predictedValue(forKeyPath: "cornerRadius", at: retargetTime, scalar: numberScalar))
      .to(beApproximatelyEqual(to: radiusAtRetarget, within: 1e-6))

    // then: whenever the run loop lets the test look, the shown radius is where the animations put it, below where it
    // was and not below zero, until it lands on zero when the interrupted animation would have. the run loop's timing
    // isn't reliable, so the test checks each look against the animations' own values for the times just before and
    // after it, instead of expecting a value at a fixed delay
    var landed = false
    for _ in 0 ..< 40 where !landed {
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
      let (shown, times) = try layer.readPresentation { $0.cornerRadius }
      try layer.expectShown(shown, forKeyPath: "cornerRadius", between: times, scalar: numberScalar, within: 0.5)
      expect(shown).to(beBetween(0, and: radiusAtRetarget, within: 0.5))
      landed = shown < 0.1
    }
    expect(landed) == true
  }

  func test_retarget_hosted_additiveSpringAnimationInFlight_lateInItsMotion_landsWithoutOvershoot() throws {
    // given: a hosted layer whose corner radius has been springing additively from 0 to 20 for 0.4 seconds, so it is
    // close to 20, with a small swing past it still to come
    let testWindow = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    testWindow.layer.addSublayer(layer)
    CATransaction.flush()
    expect(layer.presentation()).toEventuallyNot(beNil())

    func shownRadius() throws -> CGFloat {
      try layer.presentation().unwrap().cornerRadius
    }

    layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .spring())
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.4))
    expect(try shownRadius()) > 15

    // when: retargeting the corner radius to -20
    layer.retarget(keyPath: "cornerRadius", to: CGFloat(-20))

    // then: whenever the run loop lets the test look, the shown radius isn't past -20: the spring keeps its small swing,
    // which isn't magnified into an overshoot of the new value, and the radius lands on -20
    var landed = false
    for _ in 0 ..< 100 where !landed {
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
      let shown = try shownRadius()
      expect(shown) >= -20.5
      landed = abs(shown + 20) < 0.01
    }
    expect(landed) == true
  }

  // MARK: - Helpers

  /// A group that animates the background color from a color to a color over 60 seconds.
  private func colorGroup(from: CGColor, to: CGColor) -> CAAnimationGroup {
    let tint = CABasicAnimation(keyPath: "backgroundColor")
    tint.fromValue = from
    tint.toValue = to
    tint.duration = 60
    let group = CAAnimationGroup()
    group.animations = [tint]
    group.duration = 60
    return group
  }
}

/// An animation delegate, to check that a kept animation keeps it and a new one doesn't get it.
private final class AnimationDelegate: NSObject, CAAnimationDelegate {}
