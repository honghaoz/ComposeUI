//
//  CALayer+Retarget.swift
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

public extension CALayer {

  /// Sets a key path's value and retargets its in-flight animations to it, so the shown value glides from where it is
  /// to the new value and lands when the in-flight animations would have. With an in-flight animation that never
  /// finishes, such as a spring without damping, the glide takes `Animations.defaultAnimationDuration` instead.
  ///
  /// - A value the model already has leaves the layer alone, as its in-flight animations already head to it. Without
  ///   in-flight animations, the value is set directly. An ended animation is skipped, as Core Animation removes it.
  /// - Additive animations of numbers, `CGSize` and `CGPoint` are folded into one additive ease-out from the value they
  ///   show, so later additive animations keep stacking on it. A running spring keeps going instead, so its momentum
  ///   carries on, with the ease-out stacked on it. For `opacity`, `shadowOpacity` and `cornerRadius`, whose additive
  ///   animations don't add up on screen, the spring and the ease-out play as one animation of the sum, see
  ///   `animate(keyPath:to:timing:)`.
  /// - Other animations are replaced by one ease-out animation from the shown value.
  ///
  /// An additive animation that repeats or reverses keeps running on top of the value.
  ///
  /// A folded or replaced animation is removed, and so is a spring that plays on in such a sum, so its delegate is told it
  /// stopped before finishing.
  ///
  /// For animations that you add yourself, see `RenderableUpdateContext.animationTiming`.
  ///
  /// - Important: The value's type must match the key path's, or Core Animation crashes.
  ///
  /// - Parameters:
  ///   - keyPath: The key path to set.
  ///   - value: The value to set.
  func retarget(keyPath: String, to value: Any) {
    // the model already has the value, so the in-flight animations already head to it, nothing to change
    if hasModelValue(value, forKeyPath: keyPath) {
      takeOverChanges(ofKeyPaths: [keyPath])
      return
    }
    retargetToChangedValue(keyPath: keyPath, to: value)
  }

  /// Retargets the animations of a key path to a value that the model doesn't have, see `retarget(keyPath:to:)`.
  @inline(__always)
  internal func retargetToChangedValue(keyPath: String, to value: Any) {
    guard let animationKeys = unbridgedAnimationKeys else {
      // nothing animates the layer, set the value directly
      setKeyPathValue(keyPath, value)
      return
    }
    retarget(keyPath: keyPath, to: value, animationKeys: animationKeys)
  }

  /// Retargets the animations of a key path to a value that the model doesn't have, on a layer with animations, see
  /// `retarget(keyPath:to:)`.
  ///
  /// It's never inlined, since most retargets return before reaching it, while its body, with what the optimizer
  /// inlines into it, would make every retarget save and restore more registers. It takes the layer's animation keys
  /// instead of its key path's animations, which a call would copy, while the keys pass in registers.
  ///
  /// - Parameters:
  ///   - keyPath: The key path to set.
  ///   - value: The value to set.
  ///   - animationKeys: The layer's animation keys.
  @inline(never)
  private func retarget(keyPath: String, to value: Any, animationKeys: AnimationKeys) {
    guard let animations = inFlightAnimations(forKeyPath: keyPath, animationKeys: animationKeys) else {
      // nothing animates the key path, set the value directly
      setKeyPathValue(keyPath, value)
      return
    }
    #if DEBUG && !COMPOSEUI_BENCHMARK
    warnOfUnsupportedAnimation(ofKeyPath: keyPath)
    #endif
    let (inFlightAnimations, hasIndirectAnimations, hasLoops, endedKeptKeys, now) = animations

    // a kept animation that has ended would cover the new value
    for key in endedKeptKeys {
      removeAnimation(forKey: key)
    }

    guard let remainingTime = inFlightAnimations.max(by: { $0.remainingTime < $1.remainingTime })?.remainingTime else {
      // no in-flight animations, set the value directly
      setKeyPathValue(keyPath, value)
      return
    }

    // an animation that never finishes has no landing to glide to, so the glide takes the default duration instead of forever.
    // uses the basic easing curve for simplicity, no interrupted velocity to carry
    let timing = AnimationTiming.easeOut(duration: remainingTime.isFinite ? remainingTime : Animations.defaultAnimationDuration)

    let range = AnimatedValueRange(keyPath: keyPath)
    if range != .any, !hasIndirectAnimations {
      let animations = inFlightAnimations.lazy.map { (key: $0.key, animation: $0.animation) }
      if retargetOverlapping(keyPath: keyPath, to: value, timing: timing, animations: animations, hasLoops: hasLoops, at: now) {
        setKeyPathValue(keyPath, value)
        return
      }
    }

    if range == .any, let fold = additiveFold(of: inFlightAnimations, keyPath: keyPath, to: value, at: now) {
      for key in fold.keys {
        removeAnimation(forKey: key)
      }

      guard !fold.offset.isZero else {
        // the shown value already is the new value, so there is nothing to glide
        setKeyPathValue(keyPath, value)
        return
      }

      // the glide is additive, so the animations kept alongside it and later animated updates stack on it
      animate(
        keyPath: keyPath,
        timing: timing,
        from: { _ in fold.offset.value },
        to: { _ in fold.offset.zero.value },
        model: { _ in value },
        updateAnimation: { $0.isAdditive = true }
      )
    } else {
      // replace the in-flight animations with a new one from the value they show to the new value, which adds to the ones
      // that loop instead of covering them.
      // an animation that changes the key path through another key path keeps running and is part of the start value,
      // which only then reads the layer's animations again, for the order of the ones that begin together
      let offsetOverLoops = hasLoops ? offsetOverLoops(forKeyPath: keyPath, to: value, at: now) : nil
      let startValue = hasIndirectAnimations
        ? shownValue(forKeyPath: keyPath, at: now)
        : shownValue(forKeyPath: keyPath, animations: inFlightAnimations.lazy.map { KeyPathAnimation.direct($0.animation) }, at: now)
      for inFlightAnimation in inFlightAnimations {
        removeAnimation(forKey: inFlightAnimation.key)
      }
      // the values are passed as `Any` instead of an optional, so `animate` passes them on without boxing them, see
      // `CALayer.anyValue(_:)`. a missing start value is passed as `NSNull`, which a `nil` optional bridges to, and Core
      // Animation leaves unresolved
      animate(
        keyPath: keyPath,
        timing: timing,
        from: { _ in offsetOverLoops?.value ?? startValue ?? NSNull() },
        to: { _ in offsetOverLoops?.zero.value ?? value },
        model: { _ in value },
        updateAnimation: offsetOverLoops == nil ? nil : { $0.isAdditive = true }
      )
    }
  }

  /// The layer's property animations of the given key path that haven't ended at `now`, whether animations change the
  /// key path through another key path, whether additive ones loop, the keys of the kept property animations that have
  /// ended, and `now`, the layer's current time.
  ///
  /// An animation that changes the key path through another key path, see `KeyPathAnimation.indirect`, isn't one of the
  /// in-flight animations, since it's there for the other key path, so the retarget neither folds nor removes it.
  ///
  /// Returns `nil` when no animation changes the key path, without reading the current time, since reading it converts
  /// the time through the layer tree, and a layer usually has nothing animating.
  private func inFlightAnimations(forKeyPath keyPath: String, animationKeys: AnimationKeys) -> (animations: InlineFirstArray<InFlightAnimation>, hasIndirectAnimations: Bool, hasLoops: Bool, endedKeptKeys: [String], now: TimeInterval)? {
    guard let animations = animationSequence(forKeyPath: keyPath, keys: animationKeys) else {
      return nil
    }

    let now = currentTime
    var inFlightAnimations = InlineFirstArray<InFlightAnimation>()
    var hasIndirectAnimations = false
    var hasLoops = false
    var endedKeptKeys: [String] = []
    for (key, keyPathAnimation) in animations {
      guard let animation = keyPathAnimation.directAnimation else {
        if keyPathAnimation.isLooping {
          hasLoops = true
        } else {
          hasIndirectAnimations = true
        }
        continue
      }
      if let remainingTime = animation.remainingTime(at: now) {
        inFlightAnimations.append(InFlightAnimation(key: key, animation: animation, remainingTime: remainingTime))
      } else if !animation.isRemovedOnCompletion {
        endedKeptKeys.append(key)
      }
    }
    return (inFlightAnimations, hasIndirectAnimations, hasLoops, endedKeptKeys, now)
  }

  /// The in-flight additive animations to fold into one glide to the new value, and the offset of the shown value from
  /// the new value, which the glide starts from.
  ///
  /// A running spring that lands on the model value isn't folded: it keeps going, so its momentum carries on, and lands
  /// on the new model value on its own. A spring scheduled to begin later is folded, since it has no momentum yet and
  /// holds its from value until it begins, which would pull the shown value away once the glide lands.
  ///
  /// - Returns: The fold, or `nil` when the animations can't be folded: the values aren't numbers, sizes or points of one
  ///   kind, or an animation isn't an additive basic animation whose value can be computed.
  private func additiveFold(of animations: InlineFirstArray<InFlightAnimation>,
                            keyPath: String,
                            to newValue: Any,
                            at now: TimeInterval) -> (keys: [String], offset: AdditiveValue)?
  {
    // a key path the framework doesn't animate is read through KVC, so the model value is read only once the new value
    // can fold
    guard let newValue = AdditiveValue(newValue),
          let currentValue = modelValue(forKeyPath: keyPath),
          let oldValue = AdditiveValue(currentValue),
          oldValue.isSameKind(as: newValue)
    else {
      return nil
    }

    switch newValue.kind {
    case .number,
         .size,
         .point:
      break
    case .rect:
      // Core Animation makes the size of an offset to a larger rect positive, so the glide would start on the wrong side
      return nil
    }

    // the model change alone would show as a jump of `old - new`, and each folded animation adds its value on top
    var offset = oldValue - newValue
    var keys: [String] = []
    for inFlightAnimation in animations {
      guard let animation = inFlightAnimation.animation as? CABasicAnimation,
            animation.isAdditive,
            let elapsed = animation.elapsedTime(at: now),
            let (from, to) = animation.additiveValues(over: oldValue, at: now)
      else {
        return nil
      }

      if to.isZero, animation is CASpringAnimation, animation.speed > 0, animation.beginTime <= now {
        continue
      }

      offset += from + (to - from).scaled(by: animation.progress(forElapsedTime: elapsed))
      keys.append(inFlightAnimation.key)
    }
    return (keys, offset)
  }
}

/// An in-flight property animation of a layer.
private struct InFlightAnimation {

  /// The key the animation is on the layer.
  let key: String

  /// The animation.
  let animation: CAPropertyAnimation

  /// The time the animation has left, in seconds of the layer's time space.
  let remainingTime: TimeInterval
}

extension CABasicAnimation {

  /// The animation's from and to values, when both are of the model value's kind and the value the animation shows at
  /// `now` interpolates them, otherwise `nil`. The timing, which gives the progress to interpolate by, is checked by
  /// `elapsedTime(at:)`. An animation that isn't additive ends at the model value when it has no to value.
  ///
  /// A by value isn't evaluated, and a scheduled animation without a backwards fill doesn't show its from value until
  /// it begins.
  func additiveValues(over modelValue: AdditiveValue, at now: TimeInterval) -> (from: AdditiveValue, to: AdditiveValue)? {
    guard byValue == nil,
          beginTime <= now || fillMode == .backwards || fillMode == .both,
          let from = fromValue.flatMap({ AdditiveValue($0) }),
          from.isSameKind(as: modelValue),
          let to = toValue.map({ AdditiveValue($0) }) ?? (isAdditive ? nil : modelValue),
          to.isSameKind(as: modelValue)
    else {
      return nil
    }
    return (from, to)
  }
}
