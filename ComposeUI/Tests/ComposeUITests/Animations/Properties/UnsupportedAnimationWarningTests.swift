//
//  UnsupportedAnimationWarningTests.swift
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

#if DEBUG && !COMPOSEUI_BENCHMARK

import QuartzCore

import ChouTiTest

@_spi(Private) @testable import ComposeUI

class UnsupportedAnimationWarningTests: XCTestCase {

  private var warnings: [String] = []

  override func setUp() {
    super.setUp()
    warnings = []
    UnsupportedAnimationWarning.printWarning = { [weak self] in self?.warnings.append($0) }
  }

  override func tearDown() {
    UnsupportedAnimationWarning.printWarning = { print($0) }
    super.tearDown()
  }

  func test_animationThatIsNotAdditive_warnsOncePerKeyPath() {
    // given: a layer with an app's animation of two properties
    let layer = CALayer()
    layer.add(makeAnimation("borderWidth"), forKey: "app")
    layer.add(makeAnimation("zPosition"), forKey: "app2")

    // when: ComposeUI animates one of them
    layer.animate(keyPath: "borderWidth", to: CGFloat(2), timing: .linear(duration: 1))

    // then: it warns with the layer, the key path and the animation's key
    expect(warnings) == ["[ComposeUI] The animation \"app\" of \(layer) isn't additive and runs while ComposeUI changes \"borderWidth\", which isn't supported and can make the layer jump. Make the animation additive, or animate another layer or property."]

    // when: ComposeUI animates it again
    layer.animate(keyPath: "borderWidth", to: CGFloat(3), timing: .linear(duration: 1))

    // then: it doesn't warn again
    expect(warnings.count) == 1

    // when: ComposeUI animates the other property
    layer.animate(keyPath: "zPosition", to: CGFloat(3), timing: .linear(duration: 1))

    // then: it warns about that one
    expect(warnings.count) == 2
  }

  func test_changesThatReplaceTheAnimation_warn() {
    let timing = AnimationTiming.linear(duration: 1)
    let changes: [(String, (CALayer) -> Void)] = [
      ("borderWidth", { $0.retarget(keyPath: "borderWidth", to: CGFloat(2)) }),
      ("backgroundColor", { $0.retarget(keyPath: "backgroundColor", to: Color.red.cgColor) }),
      ("cornerRadius", { $0.animate(keyPath: "cornerRadius", to: CGFloat(2), timing: timing) }),
      ("cornerRadius", { $0.retarget(keyPath: "cornerRadius", to: CGFloat(2)) }),
      ("opacity", { $0.animateOpacity(to: 0.5, timing: timing) }),
      ("opacity", { $0.retargetOpacity(to: 0.5) }),
      ("transform", { $0.updateTransform(CATransform3DMakeScale(2, 2, 1), animationTiming: timing) }),
      ("transform", { $0.updateTransform(CATransform3DMakeScale(2, 2, 1), animationTiming: nil) }),
    ]
    for (index, (keyPath, change)) in changes.enumerated() {
      // given: a layer with an app's animation
      warnings = []
      let layer = CALayer()
      let animation = makeAnimation(keyPath)
      animation.fromValue = layer.value(forKeyPath: keyPath)
      layer.add(animation, forKey: "app")

      // when: ComposeUI changes the property
      change(layer)

      // then: it warns once
      expect(warnings.count, "\(index) \(keyPath)") == 1
    }
  }

  func test_animationsThatSetThePropertyIndirectly_warn() {
    let group = CAAnimationGroup()
    group.animations = [makeAnimation("opacity"), makeAnimation("position")]
    group.duration = 10

    let kept = makeAnimation("position")
    kept.beginTime = 1
    kept.duration = 1
    kept.fillMode = .forwards
    kept.isRemovedOnCompletion = false

    for (name, animation) in [("group", group), ("component", makeAnimation("position.x")), ("ended and kept", kept)] {
      // given: a layer with an app's animation that sets the position
      warnings = []
      let layer = CALayer()
      layer.add(animation, forKey: "app")

      // when: ComposeUI animates the frame
      layer.animateFrame(to: CGRect(x: 10, y: 10, width: 20, height: 20), timing: .linear(duration: 1))

      // then: it warns about the position
      expect(warnings.count, name) == 1
      expect(warnings.first?.contains("\"position\""), name) == true
    }
  }

  func test_retargetOpacity_overAnimationsThatItDoesNotReplace_warns() {
    let group = CAAnimationGroup()
    group.animations = [makeAnimation("opacity")]
    group.duration = 10

    let kept = makeAnimation("opacity")
    kept.beginTime = 1
    kept.duration = 1
    kept.fillMode = .forwards
    kept.isRemovedOnCompletion = false

    for (name, animation) in [("group", group), ("ended and kept", kept)] {
      // given: a layer with an app's animation that covers the opacity
      warnings = []
      let layer = CALayer()
      layer.add(animation, forKey: "app")

      // when: ComposeUI sets the opacity
      layer.retargetOpacity(to: 0.5)

      // then: it warns
      expect(warnings.count, name) == 1
    }
  }

  func test_supportedAnimations_doNotWarn() {
    let additive = makeAnimation("position")
    additive.isAdditive = true

    let additiveGroup = CAAnimationGroup()
    additiveGroup.animations = [additive, makeAnimation("opacity")]
    additiveGroup.duration = 10

    let emptyGroup = CAAnimationGroup()
    emptyGroup.duration = 10

    let ended = makeAnimation("position")
    ended.beginTime = 1
    ended.duration = 1

    let transition = CATransition()
    transition.duration = 10

    let animations: [(String, CAAnimation)] = [
      ("additive", additive),
      ("additive in a group", additiveGroup),
      ("empty group", emptyGroup),
      ("another property", makeAnimation("opacity")),
      ("ended", ended),
      ("transition", transition),
    ]
    for (name, animation) in animations {
      // given: a layer with an app's animation that doesn't set the frame
      let layer = CALayer()
      layer.add(animation, forKey: "app")

      // when: ComposeUI animates the frame
      layer.animateFrame(to: CGRect(x: 10, y: 10, width: 20, height: 20), timing: .linear(duration: 1))

      // then: it doesn't warn
      expect(warnings, name) == []
    }
  }

  func test_composeUIAnimations_doNotWarn() {
    // given: a shape layer
    let layer = CAShapeLayer()
    layer.path = CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 100), transform: nil)

    for size in [CGFloat(80), 60, 40] {
      // when: ComposeUI animates properties again and again, also with animations that aren't additive
      layer.animate(keyPath: "backgroundColor", timing: .linear(duration: 1), from: { _ in Color.red.cgColor }, to: { _ in Color.blue.cgColor })
      layer.animate(keyPath: "cornerRadius", to: size, timing: .spring())
      layer.animateOpacity(to: Float(size / 100), timing: .linear(duration: 1))
      layer.animatePath(keyPath: "path", to: CGPath(rect: CGRect(x: 0, y: 0, width: size, height: size), transform: nil), timing: .linear(duration: 1))
      layer.animateFrame(to: CGRect(x: 0, y: 0, width: size, height: size), timing: .linear(duration: 1))
      layer.animateCrossfade(timing: .linear(duration: 1))
      layer.updateTransform(CATransform3DMakeScale(size / 100, 1, 1), animationTiming: .linear(duration: 1))
      layer.retarget(keyPath: "backgroundColor", to: Color.green.cgColor)
      layer.retarget(keyPath: "cornerRadius", to: size / 2)
      layer.retargetOpacity(to: Float(size / 200))
    }

    // then: it doesn't warn about its own animations
    expect(warnings) == []
  }

  private func makeAnimation(_ keyPath: String) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: keyPath)
    animation.duration = 10
    return animation
  }
}

#endif
