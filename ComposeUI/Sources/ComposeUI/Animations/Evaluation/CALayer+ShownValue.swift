//
//  CALayer+ShownValue.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/29/26.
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

extension CALayer {

  /// The value a key path shows at the animation clock's current time, which an animation that begins now starts from.
  ///
  /// The value is computed from the model value and the key path's animations, see
  /// `shownValue(forKeyPath:animations:at:)`, instead of read from `presentation()`: Core Animation evaluates the
  /// presentation layers of a transaction at the time of its first presentation read of a layer with animations, which
  /// can be up to a run loop turn away from the clock's time in either direction, and a layer has no presentation layer
  /// before it is committed.
  ///
  /// - Parameter keyPath: The key path.
  /// - Returns: The value.
  func shownValue(forKeyPath keyPath: String) -> Any? {
    // a key path usually has nothing animating, so its model value is returned without reading the clock, which
    // converts the time through every layer up the tree
    guard let animations = animationSequence(forKeyPath: keyPath) else {
      return modelValue(forKeyPath: keyPath)
    }
    return shownValue(forKeyPath: keyPath, animations: animations.lazy.map(\.animation), at: currentTime)
  }

  /// The value a key path shows at a time, computed from the model value and the key path's keyed animations, see
  /// `shownValue(forKeyPath:)`.
  ///
  /// An animation that hasn't been committed yet begins at the time, or after its delay. When an animation that shows
  /// can't be computed, such as one with a value function, or a keyframe animation along a path or in a paced or cubic
  /// mode, see `AnimatedValue.Value.unevaluable`, the value is read from `presentation()` instead, which is for the time
  /// of the transaction's first presentation read, and is `nil` before the layer is first committed.
  ///
  /// - Important: A timing function with control points that aren't finite isn't supported. The value isn't defined
  ///   then, and can be no number.
  ///
  /// - Parameters:
  ///   - keyPath: The key path.
  ///   - time: The time in the layer's time space, such as `convertTime(CACurrentMediaTime(), from: nil)`.
  /// - Returns: The value.
  @_spi(Private)
  public func shownValue(forKeyPath keyPath: String, at time: TimeInterval) -> Any? {
    guard let animations = animationSequence(forKeyPath: keyPath) else {
      return modelValue(forKeyPath: keyPath)
    }
    return shownValue(forKeyPath: keyPath, animations: animations.lazy.map(\.animation), at: time)
  }

  /// The color a color key path shows, see `shownValue(forKeyPath:)`.
  ///
  /// - Parameter keyPath: The key path.
  /// - Returns: The color, or `nil` without one.
  func shownColor(forKeyPath keyPath: String) -> CGColor? {
    Self.object(shownValue(forKeyPath: keyPath), withTypeID: CGColor.typeID).map { unsafeDowncast($0, to: CGColor.self) }
  }

  /// The path a path key path shows, see `shownValue(forKeyPath:)`.
  ///
  /// - Parameter keyPath: The key path.
  /// - Returns: The path, or `nil` without one.
  func shownPath(forKeyPath keyPath: String) -> CGPath? {
    Self.object(shownValue(forKeyPath: keyPath), withTypeID: CGPath.typeID).map { unsafeDowncast($0, to: CGPath.self) }
  }

  /// The opacity `opacity` or `shadowOpacity` shows, see `shownValue(forKeyPath:)`.
  ///
  /// - Parameter keyPath: The key path.
  /// - Returns: The opacity, or `nil` for another key path.
  func shownOpacity(forKeyPath keyPath: String) -> Float? {
    shownValue(forKeyPath: keyPath) as? Float
  }

  /// The value a key path shows at a time, given its animations.
  ///
  /// The animations are evaluated and composed the way Core Animation composes them on screen, see `AnimatedValue`.
  ///
  /// - Important: A timing function with control points that aren't finite isn't supported. The value isn't defined
  ///   then, and can be no number.
  ///
  /// - Parameters:
  ///   - keyPath: The key path.
  ///   - animations: The layer's animations that change the key path, see `animationSequence(forKeyPath:)`.
  ///   - time: The time in the layer's time space, see `currentTime`.
  /// - Returns: The value, or the presentation value when an animation that shows can't be evaluated, see
  ///   `AnimatedValue.Value.unevaluable`.
  func shownValue(forKeyPath keyPath: String, animations: some Sequence<KeyPathAnimation>, at time: TimeInterval) -> Any? {
    let modelValue = modelValue(forKeyPath: keyPath)
    switch AnimatedValue.value(keyPath: keyPath, modelValue: modelValue, keyPathAnimations: animations, at: time) {
    case .value(let value):
      return value
    case .unevaluable:
      break
    }
    // an animation that can't be evaluated, so Core Animation's own evaluation, which is for another time
    return presentation()?.kvcValue(forKeyPath: keyPath)
  }

  /// The offset that an additive animation to a new value starts from, so that the layer goes on from the value it shows
  /// while its looping animations keep running, see `KeyPathAnimation.looping`, and the ones of other key paths.
  ///
  /// It's from what they show over the new value, not from the new value, so they aren't counted twice. That also leaves
  /// no jump where Core Animation keeps the value in a range after a loop, which takes a part of the loop.
  ///
  /// - Returns: `nil` when the values can't be added up.
  func offsetOverLoops(forKeyPath keyPath: String, to newValue: Any, at now: TimeInterval) -> AdditiveValue? {
    guard let animations = animationSequence(forKeyPath: keyPath)?.lazy.map(\.animation),
          let shown = shownValue(forKeyPath: keyPath, animations: animations, at: now).flatMap({ AdditiveValue($0) }),
          case .value(let value?) = AnimatedValue.value(keyPath: keyPath, modelValue: newValue, keyPathAnimations: animations.filter { $0.directAnimation == nil }, at: now),
          let landing = AdditiveValue(value), landing.kind != .rect
    else {
      return nil
    }
    return shown - landing
  }

  /// The value as an object of a Core Foundation type, or `nil` for a value of another type or no value.
  private static func object(_ value: Any?, withTypeID typeID: CFTypeID) -> AnyObject? {
    guard let object = value.map({ $0 as AnyObject }), CFGetTypeID(object) == typeID else {
      return nil
    }
    return object
  }
}
