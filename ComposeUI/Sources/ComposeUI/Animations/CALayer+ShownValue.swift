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
  /// - Important: An animation added without a key isn't included, since Core Animation doesn't list it, see
  ///   `animationSequence(forKeyPath:)`.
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
  /// An animation that hasn't been committed yet and has no begin time shows its start. When an animation that shows
  /// can't be computed, such as a group, one that repeats, or a keyframe animation along a path or in a paced or cubic
  /// mode, the value is read from `presentation()` instead, which is for the time of the transaction's first
  /// presentation read, and is `nil` before the layer is first committed.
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
  /// The animations that show at the time are evaluated and composed the way Core Animation composes them on screen: in
  /// the order they begin, see `inBeginOrder(at:)`, an additive animation's value adds to the value below it, and
  /// another animation's value replaces it. An animation that doesn't show, one that hasn't begun without a backwards
  /// fill or has ended, has no effect, whatever its values. The properties the render server clamps after each
  /// animation are clamped the same way: `opacity` and `shadowOpacity` to [0, 1], and `cornerRadius` at 0, see
  /// `animate(keyPath:to:timing:updateAnimation:)`. The values interpolate as Core Animation interpolates them, see
  /// `AnimationInterpolation`, a keyframe animation's between the two keyframes that it's between at the time.
  ///
  /// - Important: A timing function with control points that aren't finite isn't supported. The value isn't defined
  ///   then, and can be no number.
  ///
  /// - Parameters:
  ///   - keyPath: The key path.
  ///   - animations: The layer's animations that change the key path, see `animationSequence(forKeyPath:)`.
  ///   - time: The time in the layer's time space, see `currentTime`.
  /// - Returns: The value. When an animation can't be evaluated, it's the presentation value instead: one that has begun
  ///   or fills backwards, and has a time offset, repeats or autoreverses, see `hasEvaluableTiming`, or a negative speed,
  ///   or one that shows and changes the key path through another key path, see `KeyPathAnimation.indirect`, is
  ///   neither a basic animation from a value to a value nor a keyframe animation of values in the linear or discrete
  ///   mode, whose key times, if any, are as many as the mode takes, from 0 to 1, with one keyframe at 1 once it's at
  ///   its end, has values that don't interpolate, see `AnimationInterpolation`, or has a value function, which only
  ///   applies to a transform.
  func shownValue(forKeyPath keyPath: String, animations: some Sequence<KeyPathAnimation>, at time: TimeInterval) -> Any? {
    switch keyPath {
    case "opacity":
      if let opacity = composedOpacity(animations: animations, at: time, rateSamplingInterval: nil) {
        return Float(opacity.value)
      }
    case "shadowOpacity":
      if let opacity = composedNumber(model: Double(shadowOpacity), clampedTo: 0 ... 1, animations: animations, at: time, rateSamplingInterval: nil) {
        return Float(opacity.value)
      }
    case "cornerRadius":
      if let radius = composedNumber(model: Double(cornerRadius), clampedTo: 0 ... .infinity, animations: animations, at: time, rateSamplingInterval: nil) {
        return CGFloat(radius.value)
      }
    default:
      switch composedValue(model: modelValue(forKeyPath: keyPath), animations: animations, at: time) {
      case .value(let value):
        return value
      case .unevaluable:
        break
      }
    }
    // an animation that can't be evaluated, so Core Animation's own evaluation, which is for another time
    return presentation()?.value(forKeyPath: keyPath)
  }

  /// The opacity the layer shows at a time, given its opacity animations, and its rate of change per second when a
  /// sampling interval is given, see `shownValue(forKeyPath:animations:at:)`.
  ///
  /// The rate is composed as the opacity is, from each animation's own rate: an additive animation's rate adds to the
  /// rate below it, another animation's rate replaces it, and an opacity held at 0 or 1 is at rest. Only a basic
  /// animation that is in flight has a rate, see `KeyPathAnimation.effect(at:rateSamplingInterval:)`, so what another
  /// animation does within the sampling interval, such as beginning, ending or stepping, isn't part of it.
  ///
  /// - Parameters:
  ///   - animations: The layer's animations that change the opacity.
  ///   - time: The time in the layer's time space, see `currentTime`.
  ///   - rateSamplingInterval: The interval back from the time that an animation's rate is measured over, or `nil` to
  ///     leave the rate at zero.
  /// - Returns: The opacity and its rate, or `nil` when an animation can't be evaluated.
  func composedOpacity(animations: some Sequence<KeyPathAnimation>, at time: TimeInterval, rateSamplingInterval: TimeInterval?) -> (value: Double, rate: Double)? {
    composedNumber(model: Double(opacity), clampedTo: 0 ... 1, animations: animations, at: time, rateSamplingInterval: rateSamplingInterval)
  }

  /// The number the animations show over the model value, clamped after each animation, and its rate of change per
  /// second, see `composedOpacity(animations:at:rateSamplingInterval:)`.
  ///
  /// - Returns: The number and its rate, or `nil` when an animation can't be evaluated.
  private func composedNumber(model: Double,
                              clampedTo range: ClosedRange<Double>,
                              animations: some Sequence<KeyPathAnimation>,
                              at time: TimeInterval,
                              rateSamplingInterval: TimeInterval?) -> (value: Double, rate: Double)?
  {
    var value = model
    var rate = 0.0
    for keyPathAnimation in animations.inBeginOrder(at: time) {
      switch keyPathAnimation.effect(at: time, rateSamplingInterval: rateSamplingInterval) {
      case .noEffect:
        continue
      case .unevaluable:
        return nil
      case .shows(let animation, let from, let to, let progress, let progressRate):
        guard let from = (from as? NSNumber)?.doubleValue, let to = (to as? NSNumber)?.doubleValue else {
          return nil
        }
        let animatedValue = from + (to - from) * progress
        let animatedRate = (to - from) * progressRate
        if animation.isAdditive {
          value += animatedValue
          rate += animatedRate
        } else {
          value = animatedValue
          rate = animatedRate
        }
        // the render server clamps the value after each animation. a value that is past a bound, or at it with a rate
        // that takes it past, is held at the bound, at rest
        if value < range.lowerBound || (value == range.lowerBound && rate < 0) {
          value = range.lowerBound
          rate = 0
        } else if value > range.upperBound || (value == range.upperBound && rate > 0) {
          value = range.upperBound
          rate = 0
        }
      }
    }
    return (value, rate)
  }

  /// The value the animations show over the model value.
  private func composedValue(model: Any?, animations: some Sequence<KeyPathAnimation>, at time: TimeInterval) -> ComposedValue {
    var value = model
    for keyPathAnimation in animations.inBeginOrder(at: time) {
      switch keyPathAnimation.effect(at: time, rateSamplingInterval: nil) {
      case .noEffect:
        continue
      case .unevaluable:
        return .unevaluable
      case .shows(let animation, let from, let to, let progress, _):
        // a value function, which only applies to a transform, shows its output instead of the interpolated value. the
        // values are read as objects, as Core Animation keeps them, and told apart by their type IDs, since casting an
        // `Any` costs far more
        guard animation.valueFunction == nil,
              let from = from.map({ $0 as AnyObject }), CFGetTypeID(from) != CFNullGetTypeID(),
              let to = to.map({ $0 as AnyObject }), CFGetTypeID(to) != CFNullGetTypeID(),
              let animatedValue = AnimationInterpolation.value(from: from, to: to, progress: progress)
        else {
          return .unevaluable
        }
        if animation.isAdditive {
          guard let base = value.flatMap({ AdditiveValue($0) }), let addend = AdditiveValue(animatedValue), base.isSameKind(as: addend) else {
            return .unevaluable
          }
          value = (base + addend).value
        } else {
          value = animatedValue
        }
      }
    }
    return .value(value)
  }

  /// The value as an object of a Core Foundation type, or `nil` for a value of another type or no value.
  private static func object(_ value: Any?, withTypeID typeID: CFTypeID) -> AnyObject? {
    guard let object = value.map({ $0 as AnyObject }), CFGetTypeID(object) == typeID else {
      return nil
    }
    return object
  }
}

private extension CAAnimation {

  /// Whether the animation shows its start before it begins.
  var fillsBackwards: Bool {
    fillMode == .backwards || fillMode == .both
  }

  /// Whether the animation shows its end once it has ended: only when it's kept with a forwards fill, as Core Animation
  /// removes it on completion otherwise.
  var showsOnceEnded: Bool {
    !isRemovedOnCompletion && (fillMode == .forwards || fillMode == .both)
  }
}

private extension KeyPathAnimation {

  /// How the animation affects the value its key path shows at a time.
  ///
  /// Whether the animation has begun is decided first, since one that hasn't begun shows nothing without a backwards
  /// fill, whatever its timing or kind. Whether it has ended depends on its timing, so that's decided once its timing is
  /// known to be evaluated.
  ///
  /// With a sampling interval, the effect of a basic animation that is in flight has the rate of its progress: the
  /// change of the progress over the interval back from the time, or since the animation began when that's later,
  /// which is the animation's own motion and nothing else. An animation that holds its start or its end is at rest,
  /// and so is one that began less than the shortest interval ago, see `ShownValueConstants`. A keyframe animation has
  /// no rate, since its rate changes at each keyframe, which a change over an interval gets wrong around every one.
  ///
  /// - Parameters:
  ///   - time: The time in the layer's time space, see `CALayer.currentTime`.
  ///   - rateSamplingInterval: The interval that the rate of the progress is measured over, or `nil` to leave the rate
  ///     at zero.
  /// - Returns: The effect.
  func effect(at time: TimeInterval, rateSamplingInterval: TimeInterval?) -> AnimationEffect {
    let animation = animation
    // the begin time and the speed are read once, since each read is a message to the animation. an unset (zero) begin
    // time becomes the time of the commit, so the animation has begun
    let beginTime = animation.beginTime
    let hasBegun = beginTime == 0 || time >= beginTime
    // an animation that hasn't begun shows only with a backwards fill, whatever its timing or its speed, which only
    // sets how it runs once it begins
    if !hasBegun, !animation.fillsBackwards {
      return .noEffect
    }
    // a negative speed runs the animation backwards from its end once it begins, which isn't evaluated
    let speed = TimeInterval(animation.speed)
    guard animation.hasEvaluableTiming, speed >= 0 else {
      return .unevaluable
    }
    // an animation that has ended shows only when it's kept with a forwards fill
    let hasEnded = CAAnimation.remainingTime(beginTime: beginTime, duration: animation.duration, speed: speed, at: time) == nil
    if hasEnded, !animation.showsOnceEnded {
      return .noEffect
    }
    let elapsed = CAAnimation.timeSinceBegin(beginTime: beginTime, speed: speed, at: time)
    if let basicAnimation = directAnimation as? CABasicAnimation {
      guard basicAnimation.byValue == nil else {
        return .unevaluable
      }
      let curve = AnimationCurve(basicAnimation)
      let progress = curve.progress(forElapsedTime: elapsed)
      var progressRate = 0.0
      if let rateSamplingInterval, !hasEnded {
        // the interval doesn't reach back before the animation began, when it held its start or didn't show, which
        // isn't its motion. an animation that hasn't begun has no interval, and one that waits for the commit, with an
        // unset begin time, has run for no time at either end of it, so both are at rest
        let interval = min(rateSamplingInterval, time - beginTime)
        if interval >= ShownValueConstants.minimumRateSamplingInterval {
          progressRate = (progress - curve.progress(forElapsedTime: elapsed - interval * speed)) / interval
        }
      }
      return .shows(basicAnimation, from: basicAnimation.fromValue, to: basicAnimation.toValue, progress: progress, progressRate: progressRate)
    } else if let keyframeAnimation = directAnimation as? CAKeyframeAnimation {
      return keyframeAnimation.effect(forElapsedTime: elapsed)
    } else {
      return .unevaluable
    }
  }
}

private extension CAKeyframeAnimation {

  /// How the animation affects the value its key path shows after an elapsed time at which it shows, see
  /// `KeyPathAnimation.effect(at:)`.
  ///
  /// The keyframes are looked up as Core Animation looks them up. The linear mode shows between two values, each at its
  /// key time, and the discrete mode shows each value from its key time to the next one, which takes one more key time
  /// than values. Without key times, the values are spread evenly. Fewer than two values show nothing.
  ///
  /// A timing function with control points that aren't finite isn't supported, for the animation or for a keyframe: as
  /// for a basic animation, what it shows isn't defined and can be no number, and the lookup only makes sure not to trap.
  ///
  /// It's never inlined, so that the effect of a basic animation, as most animations are, doesn't carry its body.
  ///
  /// - Parameter elapsed: The animation's elapsed time, see `timeSinceBegin(at:)`.
  /// - Returns: The effect. It's unevaluable for a path, which replaces the values, for the paced and cubic modes, for
  ///   key times that aren't as many as the mode takes, from 0 to 1, and from the end on with several keyframes there.
  @inline(never)
  func effect(forElapsedTime elapsed: TimeInterval) -> AnimationEffect {
    let isDiscrete: Bool
    switch calculationMode {
    case .linear:
      isDiscrete = false
    case .discrete:
      isDiscrete = true
    default:
      return .unevaluable
    }
    guard path == nil else {
      return .unevaluable
    }
    guard let values, values.count > 1 else {
      return .noEffect
    }

    // the animation's own timing function maps the time before the keyframes are looked up. where its output is below 0
    // or above 1, the animation shows its first or its last value, unlike a basic animation, which goes past its values
    let time = AnimationCurve(timingFunction: timingFunction, duration: duration).progress(forElapsedTime: elapsed)

    let intervalCount = isDiscrete ? values.count : values.count - 1
    var index: Int
    var progress: Double
    if let keyTimes {
      guard keyTimes.count == intervalCount + 1, keyTimes[0].doubleValue == 0, keyTimes[intervalCount].doubleValue == 1 else {
        return .unevaluable
      }
      // with several keyframes at 1, what Core Animation shows from 1 on depends on the timing function and on whether
      // the animation has ended: the first of them, the last of them, or no number at all
      guard time < 1 || keyTimes[intervalCount - 1].doubleValue < 1 else {
        return .unevaluable
      }
      // the interval is the first one that ends after the time, or the last one, so keyframes with the same key time
      // jump from one value to the next, and the last of them shows at that time. the key times are taken to be in
      // order, as Core Animation requires, since checking that takes a pass over them all on every read, and they're
      // searched from the first instead of by halves, since an animation usually has a few
      index = 0
      while index < intervalCount - 1, time >= keyTimes[index + 1].doubleValue {
        index += 1
      }
      let start = keyTimes[index].doubleValue
      let end = keyTimes[index + 1].doubleValue
      // only a time below 0 finds an interval with no length, the first one with several keyframes at 0, where the
      // division gives negative infinity, which shows the first value
      progress = min(max((time - start) / (end - start), 0), 1)
    } else {
      // the time is brought within 0 to 1 before it's scaled, since a timing function can put it beyond what an index
      // can hold, or give no number, which isn't above 0, and converting either to an index would trap
      let position = (time > 0 ? min(time, 1) : 0) * Double(intervalCount)
      index = min(Int(position), intervalCount - 1)
      progress = position - Double(index)
    }

    if isDiscrete {
      let value = values[index]
      return .shows(self, from: value, to: value, progress: 0, progressRate: 0)
    } else {
      // a keyframe's timing function paces the interval to the next keyframe, and goes past the two values where it
      // goes past 0 or 1. an interval without one is linear
      if let timingFunctions, index < timingFunctions.count {
        progress = AnimationCurve(timingFunction: timingFunctions[index]).progress(atFraction: progress)
      }
      return .shows(self, from: values[index], to: values[index + 1], progress: progress, progressRate: 0)
    }
  }
}

/// How an animation affects the value a key path shows at a time.
private enum AnimationEffect {

  /// The animation doesn't show at the time.
  case noEffect

  /// The animation may show, but its timing or kind isn't evaluated, see `CALayer.shownValue(forKeyPath:animations:at:)`.
  case unevaluable

  /// The animation shows a value at a progress from one of its values (0) to another (1): a basic animation's from and
  /// to values, or the two keyframes that a keyframe animation is between. A value is `nil` when the animation has none.
  /// The rate of the progress is per second, and zero for an animation that has none or when it isn't asked for, see
  /// `KeyPathAnimation.effect(at:rateSamplingInterval:)`.
  case shows(CAPropertyAnimation, from: Any?, to: Any?, progress: Double, progressRate: Double)
}

/// A key path's composed value, or that an animation of it can't be evaluated.
private enum ComposedValue {

  /// The value, `nil` for a key path without a value, such as a layer without a background color.
  case value(Any?)

  /// An animation of the key path can't be evaluated.
  case unevaluable
}

private enum ShownValueConstants {

  /// The shortest time since an animation began that the rate of its progress is measured over. A microsecond is
  /// hundreds of times the resolution of a media time or more, so the time is told from a rounding error, and less
  /// than a thousandth of a frame, so an animation that began more recently has barely moved, and counts as at its
  /// start.
  static let minimumRateSamplingInterval: TimeInterval = 1e-6
}
