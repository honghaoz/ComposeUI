//
//  CALayer+AddWithOwnTimingTests.swift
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

class CALayer_AddWithOwnTimingTests: XCTestCase {

  func test_addWithOwnTiming_transactionWithATimingFunction() throws {
    // given: a transaction with a timing function
    beginEaseInTransaction()

    for timingFunction in [nil, CAMediaTimingFunction(name: .easeOut)] {
      let animation = CABasicAnimation(keyPath: "opacity")
      animation.duration = 1
      animation.timingFunction = timingFunction

      // when: adding an animation with its own timing, and with Core Animation's function
      let layer = CALayer()
      layer.addWithOwnTiming(animation, forKey: "own")
      layer.add(animation, forKey: "transaction")

      // then: it keeps its timing function, which it otherwise doesn't
      expect(try layer.animation(forKey: "own").unwrap().timingFunction) == timingFunction
      expect(try layer.animation(forKey: "transaction").unwrap().timingFunction) == CAMediaTimingFunction(name: .easeIn)
    }
  }

  func test_addWithOwnTiming_noTransaction_doesNotCommit() throws {
    // given: a layer outside a layer tree, whose animations a commit drops, and no open transaction
    let layer = CALayer()
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.duration = 1
    animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
    CATransaction.flush()

    // when: adding the animation
    layer.addWithOwnTiming(animation, forKey: "own")

    // then: the animation is there with its timing function, so nothing committed the change on its own
    expect(try layer.animation(forKey: "own").unwrap().timingFunction) == CAMediaTimingFunction(name: .easeOut)
  }

  // MARK: - ComposeUI's animations

  func test_animate_keepsItsTimingFunction() throws {
    // given: a layer
    let layer = CALayer()

    // when: animating a property in a transaction with a timing function
    beginEaseInTransaction()
    layer.animate(keyPath: "opacity", timing: .linear(duration: 1), from: { _ in Float(0) }, to: { _ in Float(1) })

    // then: the animation has its own timing function
    expect(try layer.animation(forKey: "opacity").unwrap().timingFunction) == CAMediaTimingFunction(name: .linear)
  }

  func test_animate_spring_keepsNoTimingFunction() throws {
    // given: a layer
    let layer = CALayer()

    // when: animating a property with a spring in a transaction with a timing function
    beginEaseInTransaction()
    layer.animate(keyPath: "opacity", timing: .spring(), from: { _ in Float(0) }, to: { _ in Float(1) })

    // then: the spring has no timing function on top of its own motion
    let animation = try (layer.animation(forKey: "opacity") as? CASpringAnimation).unwrap()
    expect(animation.timingFunction) == nil
  }

  func test_animate_overlappingChanges_keepTheirTiming() throws {
    // given: an opacity that fades in
    let layer = CALayer()
    layer.disableActions(for: "opacity") {
      layer.opacity = 0
    }
    try AnimationClock.sharingTime(at: 1000) {
      layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 1))

      // when: fading it out during the fade in, in a transaction with a timing function
      beginEaseInTransaction()
      layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 2))

      // then: the keyframes of both changes, which already follow the changes' timing, have no timing function
      let keyframes = try (layer.animation(forKey: "opacity") as? CAKeyframeAnimation).unwrap()
      expect(keyframes.timingFunction) == nil
      expect(try layer.shownValue(forKeyPath: "opacity", at: 1000.5).unwrap() as? Float).to(beApproximatelyEqual(to: 0.25, within: 1e-6))
    }
  }

  func test_animate_overAnAnimationThatIsNoChange_keepsItsTimingFunction() throws {
    // given: an opacity that a repeating animation changes
    let layer = CALayer()
    let repeating = CABasicAnimation(keyPath: "opacity")
    repeating.fromValue = 0.0
    repeating.toValue = 0.8
    repeating.duration = 1
    repeating.repeatCount = .infinity
    layer.add(repeating, forKey: "opacity")

    // when: animating it in a transaction with a timing function
    beginEaseInTransaction()
    layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 1))

    // then: the animation that replaces the repeating one has its own timing function
    let animation = try (layer.animation(forKey: "opacity") as? CABasicAnimation).unwrap()
    expect(animation.repeatCount) == 0
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .linear)
  }

  func test_animateFrame_keepsItsTimingFunction() throws {
    // given: a layer
    let layer = CALayer()
    layer.frame = CGRect(x: 20, y: 20, width: 30, height: 60)

    // when: animating the frame in a transaction with a timing function
    beginEaseInTransaction()
    layer.animateFrame(to: CGRect(x: 40, y: 40, width: 300, height: 200), timing: .linear(duration: 4))

    // then: the animations of the position and the size have their own timing function
    for key in ["position", "bounds.size"] {
      expect(try layer.animation(forKey: key).unwrap().timingFunction, key) == CAMediaTimingFunction(name: .linear)
    }
  }

  func test_retargetFrame_keepsTheTimingFunctions() throws {
    // given: a layer growing in both axes
    let layer = CALayer()
    layer.frame = CGRect(x: 20, y: 20, width: 30, height: 60)
    AnimationClock.sharingTime(at: 1000) {
      layer.animateFrame(to: CGRect(x: 20, y: 20, width: 300, height: 200), timing: .linear(duration: 4))
    }

    // when: retargeting the width alone in a transaction with a timing function, which replaces the animations in
    // flight with copies that keep the height's motion, and adds a glide of the width
    beginEaseInTransaction()
    AnimationClock.sharingTime(at: 1001) {
      layer.retargetFrame(to: CGRect(x: 20, y: 20, width: 30, height: 200))
    }

    // then: the copies keep the timing function of the animations that they replace
    for key in ["position", "bounds.size"] {
      expect(try layer.animation(forKey: key).unwrap().timingFunction, key) == CAMediaTimingFunction(name: .linear)
    }

    // then: the glides have their own
    for key in ["position-1", "bounds.size-1"] {
      expect(try layer.animation(forKey: key).unwrap().timingFunction, key) == CAMediaTimingFunction(name: .easeOut)
    }
  }

  func test_animatePath_keepsItsTimingFunction() throws {
    // given: a shape layer with a path
    let layer = CAShapeLayer()
    layer.path = CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 100), transform: nil)

    // when: animating the path in a transaction with a timing function
    beginEaseInTransaction()
    layer.animatePath(keyPath: "path", to: CGPath(rect: CGRect(x: 0, y: 0, width: 80, height: 80), transform: nil), timing: .linear(duration: 2))

    // then: the animation between the two paths has its own timing function
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .linear)

    // when: animating the path again during the change
    layer.animatePath(keyPath: "path", to: CGPath(rect: CGRect(x: 0, y: 0, width: 60, height: 60), transform: nil), timing: .linear(duration: 2))

    // then: the keyframes of both changes, which already follow the changes' timing, have no timing function
    let keyframes = try (layer.animation(forKey: "path") as? CAKeyframeAnimation).unwrap()
    expect(keyframes.timingFunction) == nil
  }

  func test_updateTransform_keepsItsTimingFunction() throws {
    // given: a layer
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

    // when: scaling the layer about its center in a transaction with a timing function
    beginEaseInTransaction()
    layer.updateTransform(CATransform3DMakeScale(2, 2, 1), animationTiming: .linear(duration: 1))

    // then: the animation of the transform has its own timing function
    let animation = try (layer.animation(forKey: "transform") as? CABasicAnimation).unwrap()
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .linear)
  }

  func test_updateTransform_keyframes_keepNoTimingFunction() throws {
    // given: a layer
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

    // when: turning the layer about its corner in a transaction with a timing function
    beginEaseInTransaction()
    layer.updateTransform(CATransform3DMakeRotation(.pi / 2, 0, 0, 1), anchor: .topLeft, animationTiming: .linear(duration: 1))

    // then: the keyframes, which already follow the change's timing, have no timing function
    let keyframes = try (layer.animation(forKey: "transform") as? CAKeyframeAnimation).unwrap()
    expect(keyframes.timingFunction) == nil
  }

  func test_animateCrossfade_keepsItsTimingFunction() throws {
    // given: a layer
    let layer = CALayer()

    // when: crossfading the layer in a transaction with a timing function
    beginEaseInTransaction()
    layer.animateCrossfade(timing: .linear(duration: 1))

    // then: the crossfade has its own timing function
    expect(try layer.animation(forKey: kCATransition).unwrap().timingFunction) == CAMediaTimingFunction(name: .linear)
  }

  // MARK: - Helpers

  /// Begins a transaction with an ease in timing function, which ends with the test, since a commit drops the animations
  /// of a layer outside a layer tree. The end checks that the transaction still has its timing function.
  private func beginEaseInTransaction() {
    let timingFunction = CAMediaTimingFunction(name: .easeIn)
    CATransaction.begin()
    CATransaction.setAnimationTimingFunction(timingFunction)

    addTeardownBlock {
      expect(CATransaction.animationTimingFunction()) == timingFunction
      CATransaction.commit()
    }
  }
}
