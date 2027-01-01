//
//  PausedTimeline+Property.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/31/26.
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

/// Changes of a layer's property, and what the layer shows of them.
extension PausedTimeline {

  /// Properties that Core Animation adds up on its own, and ones that it keeps in a range, with a start and a distance.
  static let changes: [(keyPath: String, start: AdditiveValue, distance: AdditiveValue)] = [
    ("position", .point(10, 20), .point(100, -40)),
    ("bounds.size", .size(50, 60), .size(-20, 40)),
    ("borderWidth", .number(2), .number(8)),
    ("opacity", .number(0), .number(1)),
    ("shadowOpacity", .number(1), .number(-1)),
    ("cornerRadius", .number(0), .number(20)),
    ("transform.scale", .number(1), .number(-2)),
  ]

  /// Creates a small layer whose property has a value.
  convenience init(_ keyPath: String, _ value: AdditiveValue) {
    self.init(frame: CGRect(x: 0, y: 0, width: 10, height: 10), anchorPoint: CGPoint(x: 0.5, y: 0.5))
    layer.setKeyPathValue(keyPath, AnimatedValueRange(keyPath: keyPath).value(of: value))
    CATransaction.flush()
  }

  /// Animates a property by a distance, within its range.
  ///
  /// - Parameters:
  ///   - keyPath: The key path of the property.
  ///   - distance: The distance.
  ///   - timing: The timing.
  ///   - time: The time that the delay counts from. `nil` is now.
  func animate(_ keyPath: String, by distance: AdditiveValue, timing: AnimationTiming, at time: TimeInterval? = nil) throws {
    let now = layer.currentTime
    let value = try AnimatedValueRange(keyPath: keyPath).limiting(AdditiveValue(layer.modelValue(forKeyPath: keyPath).unwrap()).unwrap() + distance)
    let timing = AnimationTiming(timing: timing.timing, delay: (time ?? now) + timing.delay - now, speed: timing.speed)
    let updateAnimation = time.map { _ in { (animation: CABasicAnimation) in animation.beginTime = now + timing.delay } }

    switch value.value {
    case let point as CGPoint:
      layer.animate(keyPath: keyPath, to: point, timing: timing, updateAnimation: updateAnimation)
    case let size as CGSize:
      layer.animate(keyPath: keyPath, to: size, timing: timing, updateAnimation: updateAnimation)
    default:
      if AnimatedValueRange(keyPath: keyPath) == .unit {
        layer.animate(keyPath: keyPath, to: Float(value.components.x), timing: timing, updateAnimation: updateAnimation)
      } else {
        layer.animate(keyPath: keyPath, to: CGFloat(value.components.x), timing: timing, updateAnimation: updateAnimation)
      }
    }
  }

  /// What Core Animation shows, after checking that ComposeUI computes the same.
  func shown(_ keyPath: String, at time: TimeInterval? = nil, within tolerance: Double = 1e-3) throws -> AdditiveValue {
    if let time {
      show(at: time)
    }
    let shown = try AdditiveValue(layer.presentation().unwrap().value(forKeyPath: keyPath).unwrap()).unwrap()
    let computed = try AdditiveValue(layer.shownValue(forKeyPath: keyPath, at: layer.currentTime).unwrap()).unwrap()
    // `presentation()` doesn't limit a value to its range, unlike the screen
    let limited = AnimatedValueRange(keyPath: keyPath).limiting(shown)
    expect(computed.components.x, keyPath).to(beApproximatelyEqual(to: limited.components.x, within: tolerance))
    expect(computed.components.y, keyPath).to(beApproximatelyEqual(to: limited.components.y, within: tolerance))
    return limited
  }

  /// Expects Core Animation to show a value.
  func expectShown(_ keyPath: String, _ value: AdditiveValue, at time: TimeInterval, within tolerance: Double = 1e-4) throws {
    let shown = try shown(keyPath, at: time, within: max(tolerance, 1e-3))
    expect(shown.components.x, "\(keyPath) at \(time)").to(beApproximatelyEqual(to: value.components.x, within: tolerance))
    expect(shown.components.y, "\(keyPath) at \(time)").to(beApproximatelyEqual(to: value.components.y, within: tolerance))
  }

  /// Expects the property's model value.
  func expectModelValue(_ keyPath: String, _ value: AdditiveValue) throws {
    let modelValue = try AdditiveValue(layer.modelValue(forKeyPath: keyPath).unwrap()).unwrap()
    expect(modelValue.components.x, keyPath).to(beApproximatelyEqual(to: value.components.x, within: 1e-6))
    expect(modelValue.components.y, keyPath).to(beApproximatelyEqual(to: value.components.y, within: 1e-6))
  }
}

extension AdditiveValue {

  static func number(_ value: Double) -> AdditiveValue {
    AdditiveValue(kind: .number, components: SIMD4(value, 0, 0, 0))
  }

  static func point(_ x: Double, _ y: Double) -> AdditiveValue {
    AdditiveValue(kind: .point, components: SIMD4(x, y, 0, 0))
  }

  static func size(_ width: Double, _ height: Double) -> AdditiveValue {
    AdditiveValue(kind: .size, components: SIMD4(width, height, 0, 0))
  }
}
