//
//  AnimatedValue.swift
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

/// What a key path of a layer shows over time, computed from its model value and its animations the way Core Animation
/// composes them on screen, without the layer or its `presentation()`.
///
/// The animations are read once, so make a new one when they change. They apply in the order they begin, see
/// `inBeginOrder(at:)`: an additive animation's value adds to the value below it, and another animation's value replaces
/// it. An animation that doesn't show has no effect, whatever its values, see `AnimationPlayback`. The values interpolate
/// as Core Animation interpolates them, see `AnimationInterpolation`, and stay in the range that Core Animation keeps them
/// in after each animation: `opacity` and `shadowOpacity` from 0 to 1, and `cornerRadius` from 0.
///
/// - Important: A timing function with control points that aren't finite isn't supported. The value isn't defined then,
///   and can be no number.
@_spi(Private)
public struct AnimatedValue {

  /// What the key path shows at a time.
  public enum Value {

    /// The value, `nil` for a key path without a value, such as a layer without a background color.
    case value(Any?)

    /// An animation that shows can't be evaluated:
    /// - a keyframe animation along a path, in a paced or cubic mode, or with key times that don't fit, see
    ///   `KeyframeValues`
    /// - a cumulative animation that repeats, an animation with a value function, or a basic animation without values
    /// - an animation with values that don't interpolate, see `AnimationInterpolation`
    /// - an animation of a component of the key path, or of a key path that it's a component of, except for the
    ///   components of `position` and `bounds`
    case unevaluable
  }

  private let modelValue: Any?
  private let range: AnimatedValueRange
  private let geometryPart: GeometryPart?
  private let effects: InlineFirstArray<AnimationEffect>

  /// Reads the animations of a key path.
  ///
  /// - Parameters:
  ///   - keyPath: The key path.
  ///   - modelValue: The key path's value without animations.
  ///   - animations: The layer's animations. The ones that don't change the key path are left out.
  ///   - commitTime: The time of the commit, in the layer's time space, for the animations that aren't committed yet.
  public init(keyPath: String, modelValue: Any?, animations: some Sequence<CAAnimation>, commitTime: TimeInterval) {
    self.init(
      keyPath: keyPath,
      modelValue: modelValue,
      keyPathAnimations: animations.lazy.compactMap { KeyPathAnimation($0, keyPath: keyPath) },
      commitTime: commitTime
    )
  }

  /// Reads the animations of a key path, see `init(keyPath:modelValue:animations:commitTime:)`.
  ///
  /// - Parameters:
  ///   - keyPath: The key path.
  ///   - modelValue: The key path's value without animations.
  ///   - keyPathAnimations: The animations that change the key path, see `CALayer.animationSequence(forKeyPath:)`.
  ///   - commitTime: The time of the commit.
  init(keyPath: String, modelValue: Any?, keyPathAnimations: some Sequence<KeyPathAnimation>, commitTime: TimeInterval) {
    self.modelValue = modelValue
    range = AnimatedValueRange(keyPath: keyPath)
    let geometryPart = GeometryPart(keyPath: keyPath)
    self.geometryPart = geometryPart
    var effects = InlineFirstArray<AnimationEffect>()
    for animation in keyPathAnimations.inBeginOrder(at: commitTime) {
      let playback = AnimationPlayback(animation.animation, commitTime: commitTime)
      effects.append(AnimationEffect(animation, playback: playback, keyPath: keyPath, geometryPart: geometryPart))
    }
    self.effects = effects
  }

  /// The value at a time.
  ///
  /// - Parameter time: The time, in the layer's time space.
  /// - Returns: The value, as the key path's property has it, or that it can't be evaluated.
  public func value(at time: TimeInterval) -> Value {
    var state = AnimatedState(modelValue: modelValue, geometryPart: geometryPart, range: range)
    for effect in effects {
      guard effect.apply(to: &state, at: time, rateSamplingInterval: nil) else {
        return .unevaluable
      }
    }
    return .value(state.value)
  }

  /// The value at the time of the commit, the same as `value(at:)` of an animated value.
  ///
  /// It's for a key path that is read once, as when an animation starts from what shows: each animation is applied as
  /// it's read, without storing what the others need.
  ///
  /// - Parameters:
  ///   - keyPath: The key path.
  ///   - modelValue: The key path's value without animations.
  ///   - keyPathAnimations: The animations that change the key path, see `CALayer.animationSequence(forKeyPath:)`.
  ///   - commitTime: The time of the commit.
  /// - Returns: The value.
  static func value(keyPath: String, modelValue: Any?, keyPathAnimations: some Sequence<KeyPathAnimation>, at commitTime: TimeInterval) -> Value {
    guard let state = state(keyPath: keyPath, modelValue: modelValue, keyPathAnimations: keyPathAnimations, at: commitTime, rateSamplingInterval: nil) else {
      return .unevaluable
    }
    return .value(state.value)
  }

  /// The number at the time of the commit, for a key path of a number that isn't a part of `position` or `bounds`, and
  /// its rate of change per second.
  ///
  /// The rate is composed as the number is, from each animation's own rate: an additive animation's rate adds to the
  /// rate below it, another animation's rate replaces it, and a number held at a bound of its range is at rest. Only a
  /// basic animation that is in flight has a rate: the change of its progress over the interval back from the time, or
  /// since the animation began when that's later, which is the animation's own motion and nothing else. An animation that
  /// holds its start or its end is at rest, and so is one that began less than the shortest interval ago, see
  /// `AnimationPlayback.progressRate(at:progress:samplingInterval:)`. A keyframe animation has no rate, since its rate
  /// changes at each keyframe, which a change over an interval gets wrong around every one, and neither does an animation
  /// that repeats, whose progress jumps at each repeat.
  ///
  /// - Parameters:
  ///   - keyPath: The key path.
  ///   - modelValue: The key path's value without animations.
  ///   - keyPathAnimations: The animations that change the key path, see `CALayer.animationSequence(forKeyPath:)`.
  ///   - commitTime: The time of the commit.
  ///   - rateSamplingInterval: The interval back from the time that an animation's rate is measured over.
  /// - Returns: The number and its rate, or `nil` when it can't be evaluated or isn't a number.
  static func number(keyPath: String,
                     modelValue: Any?,
                     keyPathAnimations: some Sequence<KeyPathAnimation>,
                     at commitTime: TimeInterval,
                     rateSamplingInterval: TimeInterval) -> (value: Double, rate: Double)?
  {
    guard let state = state(keyPath: keyPath, modelValue: modelValue, keyPathAnimations: keyPathAnimations, at: commitTime, rateSamplingInterval: rateSamplingInterval),
          let number = state.current?.numbers, number.kind == .number
    else {
      return nil
    }
    return (number.components.x, state.rate)
  }

  /// What the key path shows at the time of the commit, or `nil` when it can't be evaluated.
  private static func state(keyPath: String,
                            modelValue: Any?,
                            keyPathAnimations: some Sequence<KeyPathAnimation>,
                            at commitTime: TimeInterval,
                            rateSamplingInterval: TimeInterval?) -> AnimatedState?
  {
    let geometryPart = GeometryPart(keyPath: keyPath)
    var state = AnimatedState(modelValue: modelValue, geometryPart: geometryPart, range: AnimatedValueRange(keyPath: keyPath))
    for animation in keyPathAnimations.inBeginOrder(at: commitTime) {
      let playback = AnimationPlayback(animation.animation, commitTime: commitTime)
      let effect = AnimationEffect(animation, playback: playback, keyPath: keyPath, geometryPart: geometryPart)
      guard effect.apply(to: &state, at: commitTime, rateSamplingInterval: rateSamplingInterval) else {
        return nil
      }
    }
    return state
  }
}

/// The values that Core Animation keeps a key path in, after each of its animations.
enum AnimatedValueRange {

  /// Any value.
  case any

  /// A `Float` from 0 to 1.
  case unit

  /// A `CGFloat` from 0.
  case positive

  init(keyPath: String) {
    switch keyPath {
    case "opacity",
         "shadowOpacity":
      self = .unit
    case "cornerRadius":
      self = .positive
    default:
      self = .any
    }
  }
}

/// The place of a key path's numbers in the property that it's a part of, `position` or `bounds`.
private struct GeometryPart: Equatable {

  /// The kind of the property, a point for `position` and a rect for `bounds`.
  private let propertyKind: AdditiveValue.Kind

  /// The kind of the key path's own value.
  private let kind: AdditiveValue.Kind

  // the place is kept as two small numbers instead of a mask, since an effect holds a part and is copied

  private let offset: Int8
  private let count: Int8

  /// The components that are the key path's own.
  var mask: SIMDMask<SIMD4<Double.SIMDMaskScalar>> {
    let index = SIMD4<Int64>(0, 1, 2, 3)
    return (index .>= Int64(offset)) .& (index .< Int64(offset + count))
  }

  init?(keyPath: String) {
    // most key paths are of other properties, which the first character tells for most of them
    guard let first = keyPath.utf8.first, first == UInt8(ascii: "b") || first == UInt8(ascii: "p") else {
      return nil
    }
    switch keyPath {
    case "bounds.size":
      self.init(propertyKind: .rect, kind: .size, offset: 2, count: 2)
    case "position":
      self.init(propertyKind: .point, kind: .point, offset: 0, count: 2)
    case "position.x":
      self.init(propertyKind: .point, kind: .number, offset: 0, count: 1)
    case "position.y":
      self.init(propertyKind: .point, kind: .number, offset: 1, count: 1)
    case "bounds":
      self.init(propertyKind: .rect, kind: .rect, offset: 0, count: 4)
    case "bounds.origin":
      self.init(propertyKind: .rect, kind: .point, offset: 0, count: 2)
    case "bounds.origin.x":
      self.init(propertyKind: .rect, kind: .number, offset: 0, count: 1)
    case "bounds.origin.y":
      self.init(propertyKind: .rect, kind: .number, offset: 1, count: 1)
    case "bounds.size.width":
      self.init(propertyKind: .rect, kind: .number, offset: 2, count: 1)
    case "bounds.size.height":
      self.init(propertyKind: .rect, kind: .number, offset: 3, count: 1)
    default:
      return nil
    }
  }

  private init(propertyKind: AdditiveValue.Kind, kind: AdditiveValue.Kind, offset: Int8, count: Int8) {
    self.propertyKind = propertyKind
    self.kind = kind
    self.offset = offset
    self.count = count
  }

  /// Places a value of the key path in the property, whose other components are zero.
  ///
  /// - Parameter value: The value.
  /// - Returns: The property's value, or `nil` for a value of another kind.
  func property(with value: AdditiveValue) -> AdditiveValue? {
    guard value.kind == kind else {
      return nil
    }
    var components = value.components
    if offset > 0 {
      let offset = Int(offset)
      components = .zero
      for index in offset ..< 4 {
        components[index] = value.components[index - offset]
      }
    }
    return AdditiveValue(kind: propertyKind, components: components)
  }

  /// Takes the key path's value out of the property.
  ///
  /// - Parameter property: The property's value.
  /// - Returns: The value.
  func value(of property: AdditiveValue) -> AdditiveValue {
    let offset = Int(offset)
    var components = SIMD4<Double>.zero
    for index in offset ..< offset + Int(count) {
      components[index - offset] = property.components[index]
    }
    return AdditiveValue(kind: kind, components: components)
  }
}

/// A value to interpolate from or to.
private enum Operand {

  /// Numbers, placed in `position` or `bounds` when the key path is a part of one.
  case numbers(AdditiveValue)

  /// Another value, such as a color, as Core Animation keeps it.
  case object(AnyObject)

  /// Reads a value.
  ///
  /// - Parameters:
  ///   - value: The value.
  ///   - geometryPart: The part of `position` or `bounds` that it's a value of, if any.
  /// - Returns: `nil` for a null, or a value of another kind than the part.
  init?(_ value: Any, geometryPart: GeometryPart?) {
    let object = value as AnyObject
    // a color or a path is told by its type ID, since the casts of an object to every kind of number take longer
    let typeID = CFGetTypeID(object)
    if typeID != CGColor.typeID, typeID != CGPath.typeID, let numbers = AdditiveValue(object: object) {
      guard let geometryPart else {
        self = .numbers(numbers)
        return
      }
      guard let property = geometryPart.property(with: numbers) else {
        return nil
      }
      self = .numbers(property)
    } else {
      guard geometryPart == nil, typeID != CFNullGetTypeID() else {
        return nil
      }
      self = .object(object)
    }
  }

  /// Reads a model value, see `init(_:geometryPart:)`.
  init?(modelValue: Any, geometryPart: GeometryPart?) {
    // an opacity is read as it is, without the object that a cast makes for it
    if type(of: modelValue) == Float.self, geometryPart == nil, let number = modelValue as? Float {
      self = .numbers(AdditiveValue(kind: .number, components: SIMD4(Double(number), 0, 0, 0)))
    } else {
      self.init(modelValue, geometryPart: geometryPart)
    }
  }

  /// The numbers, or `nil` for another value.
  var numbers: AdditiveValue? {
    switch self {
    case .numbers(let numbers):
      return numbers
    case .object:
      return nil
    }
  }

  /// The value with another one added, or taken away.
  ///
  /// - Parameters:
  ///   - other: The other value.
  ///   - factor: 1 to add it, -1 to take it away.
  /// - Returns: `nil` for values that aren't numbers of one kind.
  func adding(_ other: Operand, factor: Double = 1) -> Operand? {
    guard let numbers, let otherNumbers = other.numbers, numbers.isSameKind(as: otherNumbers) else {
      return nil
    }
    return .numbers(numbers + otherNumbers.scaled(by: factor))
  }
}

/// What a key path shows while its animations apply one after another.
private struct AnimatedState {

  private let modelValue: Any?
  private let geometryPart: GeometryPart?
  private let range: AnimatedValueRange

  /// The value that the animations so far show, `nil` while none shows.
  private var shown: Operand?

  /// The rate of change of a number, per second.
  private(set) var rate: Double = 0

  init(modelValue: Any?, geometryPart: GeometryPart?, range: AnimatedValueRange) {
    self.modelValue = modelValue
    self.geometryPart = geometryPart
    self.range = range
  }

  /// The model value, or `nil` without one. It's read only where an animation needs it, since casting it takes a while.
  var model: Operand? {
    modelValue.flatMap { Operand(modelValue: $0, geometryPart: geometryPart) }
  }

  /// The value that shows, or `nil` without one.
  var current: Operand? {
    shown ?? model
  }

  /// The value that shows, as the key path's property has it.
  var value: Any? {
    switch shown {
    case nil:
      return modelValue
    case .object(let object):
      return object
    case .numbers(let numbers):
      switch range {
      case .unit:
        return Float(numbers.components.x)
      case .positive:
        return CGFloat(numbers.components.x)
      case .any:
        return (geometryPart?.value(of: numbers) ?? numbers).value
      }
    }
  }

  /// Shows an animation's value over the value so far.
  ///
  /// - Parameters:
  ///   - value: The animation's value.
  ///   - part: The part of `position` or `bounds` that the animation changes, if any.
  ///   - isAdditive: Whether the value adds to the value so far.
  ///   - rate: The rate of change of the animation's value.
  /// - Returns: Whether the value can be composed.
  mutating func show(_ value: Operand, part: GeometryPart?, isAdditive: Bool, rate: Double) -> Bool {
    guard var numbers = value.numbers else {
      shown = value
      return !isAdditive && range == .any
    }
    guard range == .any || numbers.kind == .number else {
      return false
    }

    if isAdditive || part != geometryPart {
      guard let base = current?.numbers, base.isSameKind(as: numbers) else {
        return false
      }
      if isAdditive {
        numbers += base
        self.rate += rate
      }
      if let part {
        numbers = AdditiveValue(kind: numbers.kind, components: base.components.replacing(with: numbers.components, where: part.mask))
      }
    }
    if !isAdditive {
      self.rate = rate
    }

    switch range {
    case .any:
      break
    case .unit:
      numbers = hold(numbers, in: 0 ... 1)
    case .positive:
      numbers = hold(numbers, in: 0 ... .infinity)
    }
    shown = .numbers(numbers)
    return true
  }

  /// Keeps a number in a range. A number that is past a bound, or at it with a rate that takes it past, is held at the
  /// bound, at rest.
  private mutating func hold(_ number: AdditiveValue, in range: ClosedRange<Double>) -> AdditiveValue {
    let value = number.components.x
    let bound: Double
    if value < range.lowerBound || (value == range.lowerBound && rate < 0) {
      bound = range.lowerBound
    } else if value > range.upperBound || (value == range.upperBound && rate > 0) {
      bound = range.upperBound
    } else {
      return number
    }
    rate = 0
    return AdditiveValue(kind: .number, components: SIMD4(bound, 0, 0, 0))
  }
}

/// What an animation does to the value that a key path shows, read once.
private struct AnimationEffect {

  private enum Values {

    case basic(from: Operand?, to: Operand?, by: Operand?)
    case keyframes(KeyframeValues)

    /// A group's animations that change the key path.
    case group([AnimationEffect])

    /// The values aren't evaluated.
    case unevaluable
  }

  private let playback: AnimationPlayback
  private let values: Values
  private let isAdditive: Bool

  /// The part of `position` or `bounds` that the animation changes, if any.
  private let part: GeometryPart?

  /// Reads an animation.
  ///
  /// - Parameters:
  ///   - keyPathAnimation: The animation.
  ///   - playback: Its playback.
  ///   - keyPath: The key path to evaluate.
  ///   - geometryPart: The part of `position` or `bounds` that the key path is, if any.
  init(_ keyPathAnimation: KeyPathAnimation, playback: AnimationPlayback, keyPath: String, geometryPart: GeometryPart?) {
    self.playback = playback

    if let group = keyPathAnimation.animation as? CAAnimationGroup {
      isAdditive = false
      part = nil
      values = .group((group.animations ?? []).compactMap { animation in
        KeyPathAnimation(animation, keyPath: keyPath).map {
          AnimationEffect($0, playback: AnimationPlayback(inGroup: animation), keyPath: keyPath, geometryPart: geometryPart)
        }
      })
    } else if let animation = keyPathAnimation.animation as? CAPropertyAnimation {
      isAdditive = animation.isAdditive
      switch keyPathAnimation {
      case .direct,
           .looping:
        part = geometryPart
      case .indirect:
        part = animation.keyPath.flatMap { GeometryPart(keyPath: $0) }
      }
      values = Self.values(of: animation, isDirect: keyPathAnimation.directAnimation != nil || keyPathAnimation.isLooping, part: part, playsOnce: playback.playsOnce)
    } else {
      isAdditive = false
      part = nil
      values = .unevaluable
    }
  }

  /// Reads the values of an animation.
  ///
  /// - Parameters:
  ///   - animation: The animation.
  ///   - isDirect: Whether it's an animation of the key path itself.
  ///   - part: The part of `position` or `bounds` that it changes, if any.
  ///   - playsOnce: Whether it plays once.
  /// - Returns: The values.
  private static func values(of animation: CAPropertyAnimation, isDirect: Bool, part: GeometryPart?, playsOnce: Bool) -> Values {
    // a cumulative animation adds up its repeats, and a value function, which only applies to a transform, shows its
    // output instead of the interpolated value
    guard isDirect || part != nil, playsOnce || !animation.isCumulative, animation.valueFunction == nil else {
      return .unevaluable
    }
    if let animation = animation as? CABasicAnimation {
      let from = animation.fromValue
      let to = animation.toValue
      let by = from != nil && to != nil ? nil : animation.byValue
      guard from != nil || to != nil || by != nil else {
        // it starts from the value that the layer showed before the last change, which isn't known
        return .unevaluable
      }
      let operands = (
        from: from.flatMap { Operand($0, geometryPart: part) },
        to: to.flatMap { Operand($0, geometryPart: part) },
        by: by.flatMap { Operand($0, geometryPart: part) }
      )
      guard (from == nil) == (operands.from == nil), (to == nil) == (operands.to == nil), (by == nil) == (operands.by == nil) else {
        return .unevaluable
      }
      return .basic(from: operands.from, to: operands.to, by: operands.by)
    } else if let animation = animation as? CAKeyframeAnimation {
      return KeyframeValues(animation).map { .keyframes($0) } ?? .unevaluable
    } else {
      return .unevaluable
    }
  }

  /// Applies the animation's value at a time to the value that the key path shows.
  ///
  /// - Parameters:
  ///   - state: What the key path shows with the animations before this one.
  ///   - time: The time, in the layer's time space, or in the group's time for an animation in a group.
  ///   - rateSamplingInterval: The interval that the rate is measured over, or `nil` to leave the rate at zero.
  /// - Returns: Whether the animation can be evaluated.
  func apply(to state: inout AnimatedState, at time: TimeInterval, rateSamplingInterval: TimeInterval?) -> Bool {
    switch values {
    case .group(let effects):
      guard let groupTime = playback.groupTime(at: time) else {
        return true
      }
      return effects.allSatisfy { $0.apply(to: &state, at: groupTime, rateSamplingInterval: nil) }
    case .basic(let from, let to, let by):
      guard let progress = playback.progress(at: time) else {
        return true
      }
      guard let from = from ?? (to.flatMap { to in by.map { to.adding($0, factor: -1) } } ?? state.current),
            let to = to ?? (by.map { from.adding($0) } ?? state.model)
      else {
        return false
      }
      var progressRate = 0.0
      if let rateSamplingInterval {
        progressRate = playback.progressRate(at: time, progress: progress, samplingInterval: rateSamplingInterval)
      }
      return show(from: from, to: to, progress: progress, progressRate: progressRate, in: &state)
    case .keyframes(let keyframes):
      guard let progress = playback.progress(at: time), !keyframes.values.isEmpty else {
        return true
      }
      guard let interval = keyframes.interval(at: progress),
            let from = Operand(interval.from, geometryPart: part),
            let to = Operand(interval.to, geometryPart: part)
      else {
        return false
      }
      return show(from: from, to: to, progress: interval.progress, progressRate: 0, in: &state)
    case .unevaluable:
      return playback.progress(at: time) == nil
    }
  }

  /// Shows a value a progress of the way from one value to another.
  private func show(from: Operand, to: Operand, progress: Double, progressRate: Double, in state: inout AnimatedState) -> Bool {
    switch (from, to) {
    case (.numbers(let from), .numbers(let to)):
      guard from.isSameKind(as: to) else {
        return false
      }
      let change = to - from
      return state.show(.numbers(from + change.scaled(by: progress)), part: part, isAdditive: isAdditive, rate: change.components.x * progressRate)
    case (.object(let from), .object(let to)):
      guard let value = AnimationInterpolation.value(from: from, to: to, progress: progress) else {
        return false
      }
      return state.show(.object(value as AnyObject), part: part, isAdditive: isAdditive, rate: 0)
    default:
      return false
    }
  }
}
