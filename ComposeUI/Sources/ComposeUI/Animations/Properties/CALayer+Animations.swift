//
//  CALayer+Animations.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 3/25/22.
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

public extension CALayer {

  /// Animate the layer's value additively.
  ///
  /// - Important: You must make sure the value type matches the key path type. Otherwise, a crash will occur.
  ///
  /// A change made during others adds to them. Core Animation keeps `opacity`, `shadowOpacity` and `cornerRadius` in a
  /// range after each animation, so additive animations of these don't add up on screen, and their changes that overlap
  /// play as one keyframe animation of the sum instead.
  ///
  /// - Parameters:
  ///   - keyPath: The key path to animate.
  ///   - to: The value to animate to.
  ///   - timing: The animation timing.
  ///   - updateAnimation: An optional closure to update the animation. It can't set a duration of zero or turn off
  ///     `isRemovedOnCompletion`. The keyframe animation of changes that overlap takes only the timing and the delegate
  ///     from it. A later change replaces that animation, so its delegate is told that it stopped before the change has
  ///     landed.
  @_spi(Private)
  func animate(keyPath: String, to: some FloatingPoint, timing: AnimationTiming, updateAnimation: ((CABasicAnimation) -> Void)? = nil) {
    animate(keyPath: keyPath, to: to, timing: timing, takesOver: false, updateAnimation: updateAnimation)
  }

  /// Animate the layer's value additively, see `animate(keyPath:to:timing:updateAnimation:)`.
  ///
  /// - Parameter takesOver: Whether the change takes over from the ones it overlaps, see `animateOverlapping`.
  internal func animate(keyPath: String, to: some FloatingPoint, timing: AnimationTiming, takesOver: Bool, updateAnimation: ((CABasicAnimation) -> Void)?) {
    guard !animateOverlapping(keyPath: keyPath, to: to, timing: timing, takesOver: takesOver, updateAnimation: updateAnimation) else {
      setKeyPathValue(keyPath, to)
      return
    }
    animate(
      keyPath: keyPath,
      timing: timing,
      from: { $0.floatingPointValue(forKeyPath: keyPath) - to },
      to: { _ in 0 },
      model: { _ in to },
      updateAnimation: {
        $0.isAdditive = true
        updateAnimation?($0)
      }
    )
  }

  /// Animate the layer's value additively.
  ///
  /// - Important: You must make sure the value type matches the key path type. Otherwise, a crash will occur.
  ///
  /// - Parameters:
  ///   - keyPath: The key path to animate.
  ///   - to: The value to animate to.
  ///   - timing: The animation timing.
  ///   - updateAnimation: An optional closure to update the animation.
  @_spi(Private)
  func animate(keyPath: String, to: CGSize, timing: AnimationTiming, updateAnimation: ((CABasicAnimation) -> Void)? = nil) {
    animate(
      keyPath: keyPath,
      timing: timing,
      from: { $0.sizeValue(forKeyPath: keyPath) - to },
      to: { _ in .zero },
      model: { _ in to },
      updateAnimation: {
        $0.isAdditive = true
        updateAnimation?($0)
      }
    )
  }

  /// Animate the layer's value additively.
  ///
  /// - Important: You must make sure the value type matches the key path type. Otherwise, a crash will occur.
  ///
  /// - Parameters:
  ///   - keyPath: The key path to animate.
  ///   - to: The value to animate to.
  ///   - timing: The animation timing.
  ///   - updateAnimation: An optional closure to update the animation.
  @_spi(Private)
  func animate(keyPath: String, to: CGPoint, timing: AnimationTiming, updateAnimation: ((CABasicAnimation) -> Void)? = nil) {
    animate(
      keyPath: keyPath,
      timing: timing,
      from: { $0.pointValue(forKeyPath: keyPath) - to },
      to: { _ in .zero },
      model: { _ in to },
      updateAnimation: {
        $0.isAdditive = true
        updateAnimation?($0)
      }
    )
  }

  /// Animates a number by a distance, see `animate(keyPath:by:timing:at:)`.
  @_spi(Private)
  @discardableResult
  func animate(keyPath: String, by distance: some BinaryFloatingPoint, timing: AnimationTiming) -> AnimatedChange {
    animate(keyPath: keyPath, by: AdditiveValue(kind: .number, components: SIMD4(Double(distance), 0, 0, 0)), timing: timing)
  }

  /// Animates a size by a distance, see `animate(keyPath:by:timing:at:)`.
  @_spi(Private)
  @discardableResult
  func animate(keyPath: String, by distance: CGSize, timing: AnimationTiming) -> AnimatedChange {
    animate(keyPath: keyPath, by: AdditiveValue(kind: .size, components: SIMD4(distance.width, distance.height, 0, 0)), timing: timing)
  }

  /// Animates a point by a distance, see `animate(keyPath:by:timing:at:)`.
  @_spi(Private)
  @discardableResult
  func animate(keyPath: String, by distance: CGPoint, timing: AnimationTiming) -> AnimatedChange {
    animate(keyPath: keyPath, by: AdditiveValue(kind: .point, components: SIMD4(distance.x, distance.y, 0, 0)), timing: timing)
  }

  /// Animates the layer's value by a distance, additively, see `animate(keyPath:to:timing:updateAnimation:)`.
  ///
  /// A property with a range, such as the opacity, ends in it, so it moves by less when it would go past it.
  ///
  /// - Important: The key path must have a value of the distance's kind, such as a point for `position`, or the layer is
  ///   left alone. The distance can't be a rect, as a rect's size is never negative, so animate `bounds.origin` and
  ///   `bounds.size` instead of `bounds`.
  ///
  /// - Parameters:
  ///   - keyPath: The key path to animate.
  ///   - distance: The distance.
  ///   - timing: The animation timing.
  ///   - time: The time that the change is made at, in the layer's time space, which the timing's delay counts from. `nil`
  ///     is now. The model value changes now either way.
  /// - Returns: The change, which can be stopped.
  @_spi(Private)
  @discardableResult
  func animate(keyPath: String, by distance: AdditiveValue, timing: AnimationTiming, at time: TimeInterval? = nil) -> AnimatedChange {
    let range = AnimatedValueRange(keyPath: keyPath)
    guard let oldValue = modelValue(forKeyPath: keyPath).flatMap({ AdditiveValue($0) }), oldValue.isSameKind(as: distance), distance.kind != .rect else {
      ComposeUI.assertFailure("\(keyPath) can't move by \(distance.value)")
      return AnimatedChange(layer: self, keyPath: keyPath, distance: distance.zero)
    }
    let landingValue = range.limiting(oldValue + distance)
    let newValue = range.value(of: landingValue)
    let change = AnimatedChange(layer: self, keyPath: keyPath, distance: landingValue - oldValue)
    addChange(change)
    if !animateOverlapping(keyPath: keyPath, to: newValue, timing: timing, at: time, takesOver: false, updateAnimation: { $0.animatedChange = change }),
       !isInstant(timing, at: time)
    {
      addAnimation(
        keyPath: keyPath,
        timing: timing,
        at: time,
        from: (oldValue - landingValue).value,
        to: distance.zero.value,
        updateAnimation: {
          $0.isAdditive = true
          $0.animatedChange = change
        }
      )
    }
    setKeyPathValue(keyPath, newValue, isDestination: false)
    return change
  }

  /// Add an animation to the layer.
  ///
  /// See `animate(key:keyPath:timing:from:to:model:updateAnimation:)` for the scheduling behavior of a delayed timing.
  ///
  /// - Important: You must make sure the value type matches the key path type. Otherwise, a crash will occur.
  ///
  /// - Parameters:
  ///   - key: The key to use for the animation. If `nil`, the key path will be used.
  ///   - keyPath: The key path to animate.
  ///   - timing: The animation timing.
  ///   - from: The value to animate from.
  ///   - to: The value to animate to.
  ///   - updateAnimation: An optional closure to update the animation.
  @_spi(Private)
  func animate<T>(key: String? = nil,
                  keyPath: String,
                  timing: AnimationTiming,
                  from: (Self) -> T,
                  to: (Self) -> T,
                  updateAnimation: ((CABasicAnimation) -> Void)? = nil)
  {
    // cast `self` to `Self` so the compiler resolves the called overload's `Self` to the dynamic type rather than `CALayer`
    // otherwise, `(Self) -> T` closures fail to convert to `(CALayer) -> T`.
    let layer = self as! Self // swiftlint:disable:this force_cast
    layer.animate( // swiftlint:disable:this force_cast
      key: key,
      keyPath: keyPath,
      timing: timing,
      from: from,
      to: to,
      model: nil,
      updateAnimation: updateAnimation
    )
  }

  /// Add an animation to the layer.
  ///
  /// The animation is added and the model value is set synchronously. The animation begins at the current time of the
  /// animation clock plus the timing's delay, in the layer's time space, see `AnimationClock` and
  /// `CAAnimation.beginTime(at:delay:)`. The animation's backwards fill, see `CABasicAnimation.makeAnimation(_:)`, holds
  /// the `from` value until the delay elapses, so the layer keeps showing its pre-animation state during the delay window
  /// while the model value is already set. A zero-duration timing applies the model value immediately when there is no
  /// delay. With a delay, the change is scheduled as a snap that applies right after the delay window.
  ///
  /// The animation only survives on a layer that is in a committed layer tree: Core Animation drops animations on
  /// detached layers when the enclosing transaction commits. The begin time is in the layer's time space when the
  /// animation is added, and Core Animation reads it in the layer's time space at the commit, so add the animation after
  /// the layer joins a tree whose timing differs, such as under an ancestor with a `speed` other than 1.
  ///
  /// - Important: You must make sure the value type matches the key path type. Otherwise, a crash will occur.
  ///
  /// - Parameters:
  ///   - key: The key to use for the animation. If `nil`, the key path will be used.
  ///   - keyPath: The key path to animate.
  ///   - timing: The animation timing.
  ///   - time: The time that the timing's delay counts from, in the layer's time space. `nil` is now.
  ///   - from: The value to animate from. Evaluated before the model value is set. A `nil` value on a scheduled
  ///     non-additive animation is resolved at dispatch, from the value the layer shows, see `shownValue(forKeyPath:)`,
  ///     falling back to the model value, because the backwards fill can't hold an unresolved value during the delay
  ///     window.
  ///   - to: The value to animate to. Evaluated before the model value is set.
  ///   - model: The model value to set. If `nil`, the `to` value will be used.
  ///   - updateAnimation: An optional closure to update the animation. It can't set a duration of zero or turn off
  ///     `isRemovedOnCompletion`.
  @_spi(Private)
  func animate<T>(key: String? = nil,
                  keyPath: String,
                  timing: AnimationTiming,
                  at time: TimeInterval? = nil,
                  from: (Self) -> T,
                  to: (Self) -> T,
                  model: ((Self) -> T)?,
                  updateAnimation: ((CABasicAnimation) -> Void)? = nil)
  {
    // cast `self` to `Self` so the closures typed over the extension's `Self` accept it.
    let layer = self as! Self // swiftlint:disable:this force_cast

    guard !isInstant(timing, at: time) else {
      setKeyPathValue(keyPath, CALayer.anyValue(model?(layer) ?? to(layer)))
      return
    }

    let fromValue = from(layer)
    let toValue = to(layer)
    addAnimation(key: key, keyPath: keyPath, timing: timing, at: time, from: fromValue, to: toValue, updateAnimation: updateAnimation)

    setKeyPathValue(keyPath, CALayer.anyValue(model?(layer) ?? toValue))
  }

  /// Adds an animation to the layer without setting the model value, see
  /// `animate(key:keyPath:timing:at:from:to:model:updateAnimation:)`.
  private func addAnimation<T>(key: String? = nil,
                               keyPath: String,
                               timing: AnimationTiming,
                               at time: TimeInterval?,
                               from fromValue: T,
                               to toValue: T,
                               updateAnimation: ((CABasicAnimation) -> Void)?)
  {
    let objectiveCKeyPath = LayerKeyPath.objectiveC(keyPath)
    let animation = CABasicAnimation.makeAnimation(timing)
    animation.keyPath = objectiveCKeyPath
    animation.fromValue = fromValue
    animation.toValue = toValue
    let now = currentTime
    animation.beginTime = CAAnimation.addedBeginTime(at: now, setTime: time, delay: timing.delay)

    updateAnimation?(animation)
    #if DEBUG
    animation.assertUpdateIsSupported()
    #endif

    // a nil `T` boxes as `NSNull` when `T` is an optional type, which Core Animation also treats as unresolved
    let isFromValueUnresolved = animation.fromValue == nil || animation.fromValue is NSNull
    if animation.beginTime > now, isFromValueUnresolved, !animation.isAdditive {
      // a scheduled to-only animation can't backwards-fill an unresolved from value (the fill would show the target),
      // so resolve it at dispatch the way Core Animation would at activation
      animation.fromValue = shownValue(forKeyPath: keyPath) ?? kvcValue(forKeyPath: objectiveCKeyPath)
    }

    let rawKey = key ?? objectiveCKeyPath
    let animationKey = animation.isAdditive ? uniqueAnimationKey(key: rawKey) : rawKey
    addWithOwnTiming(animation, forKey: animationKey)
  }

  /// Whether a change shows at once, without an animation.
  ///
  /// - Parameters:
  ///   - timing: The timing of the change.
  ///   - time: The time that the timing's delay counts from, in the layer's time space. `nil` is now.
  internal func isInstant(_ timing: AnimationTiming, at time: TimeInterval?) -> Bool {
    guard timing.timing.duration <= 0 else {
      return false
    }
    guard let time else {
      return timing.delay <= 0
    }
    return time + max(0, timing.delay) <= currentTime
  }

  /// Get a unique animation key.
  ///
  /// This is useful when you want to add multiple animations, such as additive animations, with the same name to a layer.
  ///
  /// For example, if the animation for "position" already exists, the function will return "position-1".
  ///
  /// - Parameters:
  ///   - key: The desired animation key.
  /// - Returns: A unique animation key.
  @_spi(Private)
  func uniqueAnimationKey(key: String) -> String {
    var currentKey = key
    var counter = 1

    while animation(forKey: currentKey) != nil {
      currentKey = "\(key)-\(counter)"
      counter += 1
    }

    return currentKey
  }

  /// The value as an `Any`.
  ///
  /// Converting a generic value to `Any` wraps it in an `Any`, and an `Any` doesn't fit inline in another one, so
  /// converting a value whose type is `Any` allocates a box for it. An `Any` is passed on as it is instead, which is an
  /// identity cast, since `T` is `Any`.
  ///
  /// - Parameter value: The value.
  /// - Returns: The value as an `Any`.
  @inline(__always)
  internal static func anyValue<T>(_ value: T) -> Any {
    if T.self == Any.self {
      return unsafeBitCast(value, to: Any.self)
    }
    return value
  }
}

#if DEBUG
extension CABasicAnimation {

  /// Asserts that the animation, once a caller's `updateAnimation` closure has updated it, still has a duration and is
  /// removed at its end.
  func assertUpdateIsSupported() {
    ComposeUI.assert(duration > 0, "updateAnimation can't set a duration of \(duration), use a timing with a zero duration to set the value at once")
    ComposeUI.assert(isRemovedOnCompletion, "updateAnimation can't turn off isRemovedOnCompletion, the layer keeps the value it's animated to without it")
  }
}
#endif
