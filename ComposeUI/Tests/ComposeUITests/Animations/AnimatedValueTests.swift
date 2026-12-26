//
//  AnimatedValueTests.swift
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

@_spi(Private) @testable import ComposeUI

class AnimatedValueTests: XCTestCase {

  // MARK: - Rendering

  #if canImport(AppKit)
  func test_value_opacity_matchesWhatRenders() throws {
    let cases: [(name: String, animations: [CAAnimation])] = [
      ("a by value from a value", [basic("opacity", from: 0.2, by: 0.6)]),
      ("a by value to a value", [basic("opacity", to: 0.8, by: 0.6)]),
      ("a by value alone", [basic("opacity", by: 0.4)]),
      ("only a from value", [basic("opacity", from: 0.1)]),
      ("only a to value", [basic("opacity", to: 0.9)]),
      ("only a from value over another animation", [basic("opacity", from: 0.9, to: 0.9), basic("opacity", from: 0.1)]),
      ("only a to value over another animation", [basic("opacity", from: 0.1, to: 0.1), basic("opacity", to: 0.9)]),
      ("a by value alone over another animation", [basic("opacity", from: 0.1, to: 0.1), basic("opacity", by: 0.4)]),
      ("an additive by value", [basic("opacity", by: 0.4) { $0.isAdditive = true }]),
      ("an additive animation over another", [basic("opacity", from: 0.2, to: 0.4), basic("opacity", from: 0.4, to: 0) { $0.isAdditive = true }]),
      ("a group", [group([basic("opacity", from: 0, to: 1, beginTime: 0)])]),
      ("a group of an animation that begins later", [group([basic("opacity", from: 0, to: 1, beginTime: 0.5)])]),
      ("a group of an animation that ends earlier", [group([basic("opacity", from: 0, to: 1, beginTime: 0) { $0.duration = 1 }])]),
      ("a group of two animations", [group([basic("opacity", from: 0, to: 0.4, beginTime: 0), basic("opacity", from: 0.5, to: 0, beginTime: 0) { $0.isAdditive = true }])]),
      ("a group of animations out of the order they begin", [group([basic("opacity", from: 0.9, to: 0.9, beginTime: 0.6), basic("opacity", from: 0.1, to: 0.1, beginTime: 0)])]),
      ("a group in a group", [group([group([basic("opacity", from: 0, to: 1, beginTime: 0)]) { $0.beginTime = 0.4 }])]),
      ("a fast group that repeats", [group([basic("opacity", from: 0, to: 1, beginTime: 0)]) {
        $0.speed = 2
        $0.repeatCount = 1.5
      }]),
      ("a group that is kept", [group([basic("opacity", from: 0, to: 0.8, beginTime: 0)]) {
        $0.fillMode = .both
        $0.isRemovedOnCompletion = false
      }]),
      ("a group whose timing goes past both ends, of an animation that doesn't fill", [group([basic("opacity", from: 0, to: 0.8, beginTime: 0)]) {
        $0.timingFunction = CAMediaTimingFunction(controlPoints: 0.5, -1, 0.5, 2)
      }]),
      ("a group whose timing goes past its end, of a longer animation", [group([basic("opacity", from: 0, to: 0.8, beginTime: 0) { $0.duration = 4 }]) {
        $0.timingFunction = CAMediaTimingFunction(controlPoints: 0.5, 1, 0.5, 2)
      }]),
      ("one linear keyframe", [keyframes([0.2])]),
      ("one linear keyframe with a key time", [keyframes([0.2]) { $0.keyTimes = [0] }]),
      ("one discrete keyframe", [keyframes([0.2]) { $0.calculationMode = .discrete }]),
      ("one additive keyframe", [keyframes([0.2]) { $0.isAdditive = true }]),
      ("no keyframes", [keyframes([])]),
      ("an endless group", [group([basic("opacity", from: 0, to: 1, beginTime: 0)]) { $0.duration = .infinity }]),
    ]
    for testCase in cases {
      // given: a rendered white layer at 0.5, with animations over two seconds from 10
      let renderer = try PausedLayerRenderer(time: 9)
      renderer.layer.disableActions(for: "opacity") {
        renderer.layer.opacity = 0.5
      }
      for (index, animation) in testCase.animations.enumerated() {
        renderer.layer.add(animation, forKey: "\(index)")
      }
      let value = AnimatedValue(keyPath: "opacity", modelValue: Float(0.5), animations: testCase.animations, commitTime: 9)

      for time in [9.5, 10.1, 10.7, 11.3, 11.9, 12.5] {
        // when: moving the timeline
        renderer.move(to: time)

        // then: the opacity is the one that renders
        let description = "\(testCase.name) at \(time)"
        let opacity = try unwrap(shown(value.value(at: time), description) as? Float, description)
        expect(renderer.renderedOpacity(), description).to(beApproximatelyEqual(to: Double(opacity), within: 0.01))
      }
    }
  }

  func test_value_positionAndSize_matchWhatRenders() throws {
    let bounds = CGRect(x: 0, y: 0, width: 4, height: 4)
    let cases: [(name: String, animations: [CAAnimation])] = [
      ("the position", [basic("position", from: CGPoint(x: 2, y: 2), to: CGPoint(x: 6, y: 2))]),
      ("the horizontal position", [basic("position.x", from: 2, to: 6)]),
      ("the vertical position over the position", [
        basic("position", from: CGPoint(x: 2, y: 2), to: CGPoint(x: 6, y: 2)),
        basic("position.y", from: 2, to: 2),
      ]),
      ("an additive horizontal position", [basic("position.x", from: 0, to: 4) { $0.isAdditive = true }]),
      ("a group of the horizontal position", [group([basic("position.x", from: 2, to: 6, beginTime: 0)])]),
      ("the size", [basic("bounds.size", from: CGSize(width: 4, height: 4), to: CGSize(width: 0, height: 4))]),
      ("the width", [basic("bounds.size.width", from: 4, to: 0)]),
      ("the bounds", [basic("bounds", from: bounds, to: CGRect(x: 0, y: 0, width: 0, height: 4))]),
      ("the width over the bounds", [basic("bounds", from: bounds, to: bounds), basic("bounds.size.width", from: 4, to: 0)]),
      ("the size to a negative one", [basic("bounds.size", from: CGSize(width: 4, height: 4), to: CGSize(width: -4, height: 4))]),
    ]
    for testCase in cases {
      // given: a rendered white layer that fills 4 by 4 pixels, with animations over two seconds from 10
      let renderer = try PausedLayerRenderer(time: 9)
      for (index, animation) in testCase.animations.enumerated() {
        renderer.layer.add(animation, forKey: "\(index)")
      }
      let position = AnimatedValue(keyPath: "position", modelValue: CGPoint(x: 2, y: 2), animations: testCase.animations, commitTime: 9)
      let size = AnimatedValue(keyPath: "bounds.size", modelValue: bounds.size, animations: testCase.animations, commitTime: 9)

      // the times at which the edges are at whole pixels, or outside of them
      for time in [9.5, 10, 10.5, 11, 11.5, 12.5] {
        // when: moving the timeline
        renderer.move(to: time)

        // then: the pixels that the computed frame covers are white, and the others are black
        let description = "\(testCase.name) at \(time)"
        let center = try unwrap(shown(position.value(at: time), description) as? CGPoint, description).x
        let width = try unwrap(shown(size.value(at: time), description) as? CGSize, description).width
        for x in 0 ..< 4 {
          let pixel = CGFloat(x) + 0.5
          let coverage = width / 2 - abs(pixel - center)
          if abs(coverage) >= 0.5 {
            expect(renderer.renderedOpacity(x: x), "\(description), pixel \(x)").to(beApproximatelyEqual(to: coverage > 0 ? 1 : 0, within: 0.01))
          }
        }
      }
    }
  }
  #endif

  // MARK: - Values

  func test_value_partsOfAProperty() throws {
    // given: a bounds animation, and one of its width over it
    let animations = [
      basic("bounds", from: CGRect(x: 0, y: 0, width: 10, height: 20), to: CGRect(x: 4, y: 8, width: 30, height: 40)),
      basic("bounds.size.width", from: 100, to: 200),
    ]
    let model = CGRect(x: 1, y: 2, width: 3, height: 4)
    func value(_ keyPath: String, _ modelValue: Any) throws -> Any? {
      try shown(AnimatedValue(keyPath: keyPath, modelValue: modelValue, animations: animations, commitTime: 9).value(at: 11), keyPath)
    }

    // then: each part of the bounds has its share of both, halfway
    expect(try value("bounds", model) as? CGRect) == CGRect(x: 2, y: 4, width: 150, height: 30)
    expect(try value("bounds.origin", model.origin) as? CGPoint) == CGPoint(x: 2, y: 4)
    expect(try value("bounds.origin.x", model.minX) as? Double) == 2
    expect(try value("bounds.origin.y", model.minY) as? Double) == 4
    expect(try value("bounds.size", model.size) as? CGSize) == CGSize(width: 150, height: 30)
    expect(try value("bounds.size.width", model.width) as? Double) == 150
    expect(try value("bounds.size.height", model.height) as? Double) == 30

    // then: another property isn't changed
    expect(try value("position", CGPoint(x: 1, y: 2)) as? CGPoint) == CGPoint(x: 1, y: 2)
    expect(try value("position.y", CGFloat(2)) as? CGFloat) == 2
  }

  func test_value_negativeSizes() throws {
    // given: a size animation to a negative size, and a bounds animation between rects with negative sizes
    let size = AnimatedValue(
      keyPath: "bounds.size",
      modelValue: CGSize.zero,
      animations: [basic("bounds.size", from: CGSize(width: 10, height: 10), to: CGSize(width: -30, height: 10))],
      commitTime: 9
    )
    let bounds = AnimatedValue(
      keyPath: "bounds",
      modelValue: CGRect.zero,
      animations: [basic("bounds", from: CGRect(x: 0, y: 0, width: -10, height: 10), to: CGRect(x: 0, y: 0, width: -30, height: 10))],
      commitTime: 9
    )

    // then: a size stays negative, and a rect is standardized before it's mixed
    expect(try shown(size.value(at: 11)) as? CGSize) == CGSize(width: -10, height: 10)
    expect(try shown(bounds.value(at: 11)) as? CGRect) == CGRect(x: -20, y: 0, width: 20, height: 10)
  }

  func test_value_withoutAModelValue() throws {
    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)

    // given: a background color animation on a layer without a background color
    let value = AnimatedValue(keyPath: "backgroundColor", modelValue: nil, animations: [basic("backgroundColor", from: red, to: red)], commitTime: 9)

    // then: there's no value before it begins, and its color while it shows
    expect(try shown(value.value(at: 9.5)) == nil) == true
    try expectExtendedSRGBComponents(of: colorValue(shown(value.value(at: 11))), toBe: [1, 0, 0, 1])
  }

  func test_value_animationsThatAreNotCommitted_beginAtTheCommit() throws {
    // given: an animation without a begin time, listed before one that begins at the time of the commit
    let animations = [basic("opacity", from: 0.6, to: 1, beginTime: 0), basic("opacity", from: 0, to: 0.4)]
    let value = AnimatedValue(keyPath: "opacity", modelValue: Float(1), animations: animations, commitTime: 10)

    // then: it begins last, so it covers the other one
    expect(try shown(value.value(at: 10)) as? Float) == 0.6
    expect(try shown(value.value(at: 11)) as? Float) == 0.8
  }

  func test_value_unevaluable() {
    let propertyAnimation = CAPropertyAnimation(keyPath: "opacity")
    propertyAnimation.beginTime = 10
    propertyAnimation.duration = 2
    let cases: [(name: String, keyPath: String, modelValue: Any, animation: CAAnimation)] = [
      ("a cumulative repeat", "opacity", Float(1), basic("opacity", from: 0, to: 0.3) {
        $0.duration = 0.6
        $0.isCumulative = true
        $0.repeatCount = 3
      }),
      ("a cumulative repeat in a group", "opacity", Float(1), group([basic("opacity", from: 0, to: 0.3, beginTime: 0) {
        $0.duration = 0.4
        $0.isCumulative = true
        $0.repeatCount = 5
      }])),
      ("a value function", "transform", CATransform3DIdentity, basic("transform", from: 0, to: 1) { $0.valueFunction = CAValueFunction(name: .rotateZ) }),
      ("a component of a transform", "transform", CATransform3DIdentity, basic("transform.scale", from: 0, to: 1)),
      ("a value of another kind than the part's", "bounds.size", CGSize.zero, basic("bounds.size.width", from: CGSize.zero, to: CGSize.zero)),
      ("a color in place of a position", "position", CGPoint.zero, basic("position", from: CGColor(gray: 0, alpha: 1), to: CGColor(gray: 1, alpha: 1))),
      ("sizes in place of an opacity", "opacity", Float(1), basic("opacity", from: CGSize.zero, to: CGSize.zero)),
      ("a property animation without values", "opacity", Float(1), propertyAnimation),
      ("a basic animation without values", "opacity", Float(1), basic("opacity")),
      ("a by color", "backgroundColor", CGColor(gray: 0, alpha: 1), basic("backgroundColor", from: CGColor(gray: 0, alpha: 1), by: CGColor(gray: 1, alpha: 1))),
      ("a null value in a group", "opacity", Float(1), group([basic("opacity", from: NSNull(), to: 1, beginTime: 0)])),
    ]
    for testCase in cases {
      // given: an animation that can't be evaluated, over two seconds from 10
      let value = AnimatedValue(keyPath: testCase.keyPath, modelValue: testCase.modelValue, animations: [testCase.animation], commitTime: 9)

      // then: that's only told while it shows
      expect(isUnevaluable(value.value(at: 9.5)), testCase.name) == false
      expect(isUnevaluable(value.value(at: 11)), testCase.name) == true
      expect(isUnevaluable(value.value(at: 12.5)), testCase.name) == false
    }
  }

  func test_valueReadOnce_isTheSame() throws {
    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
    let blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    let cases: [(keyPath: String, modelValue: Any?, animations: [CAAnimation])] = [
      ("opacity", Float(0.5), []),
      ("opacity", Float(0.5), [basic("opacity", from: 0.4, to: 0) { $0.isAdditive = true }, basic("opacity", from: 0, to: 0.3, beginTime: 0)]),
      ("cornerRadius", CGFloat(5), [basic("cornerRadius", from: -20, to: 0) { $0.isAdditive = true }]),
      ("backgroundColor", nil, [basic("backgroundColor", from: red, to: blue)]),
      ("bounds.size", CGSize(width: 1, height: 2), [group([basic("bounds.size.width", from: 10, to: 20, beginTime: 0)])]),
      ("transform", CATransform3DIdentity, [basic("transform.scale", from: 0, to: 1)]),
    ]
    for testCase in cases {
      for time in [9.5, 10.5, 11.5, 12.5] {
        // when: reading the value at the commit's time once, and from an animated value
        let animations = testCase.animations.compactMap { KeyPathAnimation($0, keyPath: testCase.keyPath) }
        let once = AnimatedValue.value(keyPath: testCase.keyPath, modelValue: testCase.modelValue, keyPathAnimations: animations, at: time)
        let stored = AnimatedValue(keyPath: testCase.keyPath, modelValue: testCase.modelValue, animations: testCase.animations, commitTime: time).value(at: time)

        // then: they're the same
        let description = "\(testCase.keyPath) at \(time)"
        expect(isUnevaluable(once), description) == isUnevaluable(stored)
        switch (once, stored) {
        case (.value(let once), .value(let stored)):
          expect(once as? NSObject, description) == stored as? NSObject
        case (.value, .unevaluable),
             (.unevaluable, .value),
             (.unevaluable, .unevaluable):
          break
        }
      }
    }
  }

  // MARK: - Helpers

  /// The value, which fails the test when it can't be evaluated.
  private func shown(_ value: AnimatedValue.Value, _ description: String = "") throws -> Any? {
    switch value {
    case .value(let value):
      return value
    case .unevaluable:
      fail("the value can't be evaluated: \(description)")
      return nil
    }
  }

  private func isUnevaluable(_ value: AnimatedValue.Value) -> Bool {
    switch value {
    case .value:
      return false
    case .unevaluable:
      return true
    }
  }

  /// A linear basic animation over two seconds from 10, without a fill.
  private func basic(_ keyPath: String,
                     from: Any? = nil,
                     to: Any? = nil,
                     by: Any? = nil,
                     beginTime: TimeInterval = 10,
                     configure: (CABasicAnimation) -> Void = { _ in }) -> CABasicAnimation
  {
    let animation = CABasicAnimation(keyPath: keyPath)
    animation.fromValue = from
    animation.toValue = to
    animation.byValue = by
    animation.beginTime = beginTime
    animation.duration = 2
    configure(animation)
    return animation
  }

  /// A keyframe animation of the opacity over two seconds from 10, without a fill.
  private func keyframes(_ values: [Any], configure: (CAKeyframeAnimation) -> Void = { _ in }) -> CAKeyframeAnimation {
    let animation = CAKeyframeAnimation(keyPath: "opacity")
    animation.values = values
    animation.beginTime = 10
    animation.duration = 2
    configure(animation)
    return animation
  }

  /// A group over two seconds from 10, without a fill.
  private func group(_ animations: [CAAnimation], configure: (CAAnimationGroup) -> Void = { _ in }) -> CAAnimationGroup {
    let group = CAAnimationGroup()
    group.animations = animations
    group.beginTime = 10
    group.duration = 2
    configure(group)
    return group
  }
}
