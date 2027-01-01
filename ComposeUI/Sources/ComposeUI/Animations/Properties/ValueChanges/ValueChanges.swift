//
//  ValueChanges.swift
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

/// The additive changes in flight of a property that Core Animation keeps in a range after each animation, such as an
/// opacity, so that additive animations of it don't add up on screen.
@_spi(Private)
public struct ValueChanges {

  /// A change of the property.
  public struct Change {

    /// The old value minus the new one.
    public internal(set) var offset: AdditiveValue

    /// The timing of the change.
    public internal(set) var timing: ChangeTiming

    /// Whether the changes before this one land with it, instead of going on for longer.
    var endsOthers: Bool

    /// Whether the change begins at the commit, see `CAAnimation.beginsAtCommit`.
    var beginsAtCommit: Bool

    /// Whether the change was made just now, when the animation that keeps it was made, so that the layer hasn't shown it.
    var isNew = false

    /// What stops the change, or `nil` for a change that nothing stops.
    let source: AnimatedChange?

    /// Creates a change.
    ///
    /// - Parameters:
    ///   - offset: The old value minus the new one.
    ///   - timing: The timing of the change.
    public init(offset: AdditiveValue, timing: ChangeTiming) {
      self.init(offset: offset, timing: timing, endsOthers: false)
    }

    init(offset: AdditiveValue, timing: ChangeTiming, endsOthers: Bool, beginsAtCommit: Bool = false, source: AnimatedChange? = nil) {
      self.offset = offset
      self.timing = timing
      self.endsOthers = endsOthers
      self.beginsAtCommit = beginsAtCommit
      self.source = source
    }
  }

  /// The changes.
  public private(set) var changes: [Change]

  /// Creates the changes.
  ///
  /// - Parameter changes: The changes, each of which finishes.
  public init(_ changes: [Change]) {
    self.changes = changes
  }

  /// Reads the changes that a property's animations show, without the ones that have landed.
  ///
  /// - Parameters:
  ///   - animations: The animations that change the property.
  ///   - modelValue: The property's model value.
  ///   - now: The layer's current time.
  /// - Returns: `nil` when an animation shows something else than changes that finish at the model value.
  init?(_ animations: some Sequence<KeyPathAnimation>, modelValue: AdditiveValue, at now: TimeInterval) {
    changes = []
    for keyPathAnimation in animations.inBeginOrder(at: now) {
      if AnimationPlayback(keyPathAnimation.animation, commitTime: now).isOver(at: now) {
        continue
      }
      guard let animation = keyPathAnimation.directAnimation, let shown = ValueChanges(animation, modelValue: modelValue, at: now) else {
        return nil
      }
      if !animation.isAdditive, !shown.changes.isEmpty {
        // the animation covers the ones that began before it
        changes.removeAll()
      }
      changes += shown.changes
    }
  }

  /// Reads the changes that an animation shows, see `init(_:modelValue:at:)` for several animations.
  public init?(_ animation: CAPropertyAnimation, modelValue: AdditiveValue, at now: TimeInterval) {
    self.init(animation, modelValue: modelValue, at: now, canBeEndless: false)
  }

  /// Reads the changes that an animation shows.
  ///
  /// - Parameter canBeEndless: Whether to read a change that never finishes too, which has no keyframes.
  init?(_ animation: CAPropertyAnimation, modelValue: AdditiveValue, at now: TimeInterval, canBeEndless: Bool) {
    let beginTime = animation.beginTime(committedAt: now)
    if let animation = animation as? ValueChangesAnimation {
      let isMadeNow = animation.isMade(at: now)
      // an animation that begins at the commit moves its changes with it
      changes = animation.changes.changes.map {
        var change = $0
        change.isNew = change.isNew && isMadeNow
        change.timing = change.timing.delayed(by: beginTime - animation.recordedAt)
        change.beginsAtCommit = animation.beginsAtCommit
        return change
      }
      if animation.canRedirectLast(at: now) {
        // the layer hasn't shown the animation yet, so a value that was set directly since then doesn't show either
        redirectLast(by: animation.landingValue - modelValue)
      }
      if let index = changes.lastIndex(where: { $0.endsOthers && $0.timing.remainingTime(at: now) == nil }) {
        changes.removeSubrange(...index)
      }
    } else if let animation = animation as? CABasicAnimation {
      let timing = ChangeTiming(animation, beginTime: beginTime)
      guard animation.hasEvaluableTiming, timing.speed > 0, canBeEndless || !timing.neverFinishes,
            let (from, to) = animation.additiveValues(over: modelValue, at: now)
      else {
        return nil
      }
      let end = animation.isAdditive ? modelValue.zero : modelValue
      // a value can be a `Double` where the property is a `Float`
      guard SIMD4<Float>(to.components) == SIMD4<Float>(end.components) else {
        return nil
      }
      changes = [Change(offset: from - end, timing: timing, endsOthers: false, beginsAtCommit: animation.beginsAtCommit, source: animation.animatedChange)]
    } else {
      return nil
    }
    changes.removeAll { $0.timing.remainingTime(at: now) == nil }
  }

  /// Folds the changes, besides the running springs, which keep going so that their momentum carries on.
  ///
  /// - Parameters:
  ///   - now: The layer's current time.
  ///   - zero: The zero of the property's kind of value.
  /// - Returns: The sum of what the folded changes have left.
  mutating func foldAllButRunningSprings(at now: TimeInterval, zero: AdditiveValue) -> AdditiveValue {
    // the springs that a folded change ends fold with it, or they would go on for longer
    fold(at: now, zero: zero, foldsEndedChanges: true) { !$0.timing.curve.isSpring || $0.timing.beginTime > now }
  }

  /// Folds the changes that haven't begun to move.
  ///
  /// - Parameters:
  ///   - now: The layer's current time.
  ///   - zero: The zero of the property's kind of value.
  /// - Returns: The sum of the folded changes.
  mutating func foldWaiting(at now: TimeInterval, zero: AdditiveValue) -> AdditiveValue {
    // the change that takes their place ends the others instead
    fold(at: now, zero: zero, foldsEndedChanges: false) { $0.timing.beginTime >= now }
  }

  /// Folds changes.
  ///
  /// - Parameters:
  ///   - now: The layer's current time.
  ///   - zero: The zero of the property's kind of value.
  ///   - foldsEndedChanges: Whether the changes that a folded one ends fold with it.
  ///   - isFolded: Whether a change is folded.
  /// - Returns: The sum of what the folded changes have left.
  private mutating func fold(at now: TimeInterval, zero: AdditiveValue, foldsEndedChanges: Bool, where isFolded: (Change) -> Bool) -> AdditiveValue {
    var offset = zero
    // what the later changes leave of a change
    var factor = 1.0
    var foldsOthers = false
    for (index, change) in changes.enumerated().reversed() {
      let remainingFactor = change.timing.remainingFactor(at: 0, now: now)
      if foldsOthers || isFolded(change) {
        offset += change.offset.scaled(by: remainingFactor * factor)
        changes.remove(at: index)
        foldsOthers = foldsOthers || foldsEndedChanges && change.endsOthers
      }
      if change.endsOthers {
        factor *= remainingFactor
      }
    }
    return offset
  }

  /// Takes a change out, so that the property stays where the change has taken it.
  ///
  /// - Parameters:
  ///   - source: The change.
  ///   - now: The layer's current time.
  /// - Returns: The part of the offset that the change leaves out, or `nil` when the changes stay as they are: the change
  ///   isn't one of them, or lands with a later one, see `Change.endsOthers`.
  mutating func stop(_ source: AnimatedChange, at now: TimeInterval) -> AdditiveValue? {
    guard let index = changes.firstIndex(where: { $0.source === source }), !changes[(index + 1)...].contains(where: \.endsOthers) else {
      return nil
    }
    let change = changes.remove(at: index)
    return change.offset.scaled(by: change.timing.remainingFactor(at: 0, now: now))
  }

  /// Adds a change that takes the property from the value it shows now to another one than it would land on.
  ///
  /// - Parameters:
  ///   - offset: The value that the property would land on minus the other one.
  ///   - duration: The duration.
  ///   - now: The layer's current time.
  ///   - beginsAtCommit: Whether it begins at the commit, see `Change.beginsAtCommit`.
  mutating func glide(by offset: AdditiveValue, over duration: TimeInterval, at now: TimeInterval, beginsAtCommit: Bool) {
    var change = Change(offset: offset, timing: ChangeTiming(.easeOut(duration: duration), at: now), endsOthers: false, beginsAtCommit: beginsAtCommit)
    change.isNew = true
    changes.append(change)
  }

  /// Moves the value that the last change starts from, relative to the one that it lands on.
  mutating func redirectLast(by offset: AdditiveValue) {
    if let last = changes.indices.last {
      changes[last].offset += offset
    }
  }

  /// What the changes add at a time from now.
  func sum(at time: TimeInterval, now: TimeInterval, zero: AdditiveValue, beforeLanding: Bool = false) -> AdditiveValue {
    changes.reduce(zero) { sum, change in
      let remainingFactor = change.timing.remainingFactor(at: time, now: now, beforeLanding: beforeLanding)
      // others end by the change's own curve, so that a fade between two values in the range stays in it
      return change.endsOthers ? (sum + change.offset).scaled(by: remainingFactor) : sum + change.offset.scaled(by: remainingFactor)
    }
  }

  /// The time until every change has landed.
  func remainingTime(at now: TimeInterval) -> TimeInterval {
    changes.reduce(0) { remainingTime, change in
      let changeRemainingTime = change.timing.remainingTime(at: now) ?? 0
      return change.endsOthers ? changeRemainingTime : max(remainingTime, changeRemainingTime)
    }
  }

  /// The additive keyframes that show the changes, from now until every change has landed.
  ///
  /// They hold the sum of the changes as it is, since Core Animation keeps the value that they give in the range.
  ///
  /// At least one change must still be in flight.
  ///
  /// - Parameter now: The layer's current time.
  /// - Returns: The keyframes' values, their times as fractions of the duration, and the duration.
  public func keyframes(at now: TimeInterval) -> (values: [Any], keyTimes: [NSNumber], duration: TimeInterval) {
    let duration = remainingTime(at: now)
    var values: [Any] = []
    var keyTimes: [NSNumber] = []
    func addKeyframe(at time: TimeInterval, beforeLanding: Bool = false) {
      values.append(sum(at: time, now: now, zero: changes[0].offset.zero, beforeLanding: beforeLanding).value)
      keyTimes.append(NSNumber(value: time / duration))
    }

    addKeyframe(at: 0)
    var time: TimeInterval = 0
    while time < duration {
      let nextTime = changes.reduce(duration) { min($0, $1.keyframeTime(after: time, now: now) ?? duration) }
      // the last keyframe is exactly at the end, as Core Animation takes the key times only when they end at 1
      time = nextTime < duration - ChangeTiming.timeTolerance ? nextTime : duration
      if changes.contains(where: { $0.jumps(at: time, now: now) }) {
        addKeyframe(at: time, beforeLanding: true)
      }
      addKeyframe(at: time)
    }
    return (values, keyTimes, duration)
  }
}

private extension ValueChanges.Change {

  /// The time of the change's first keyframe after a time: when it begins, when it lands, or in between, a multiple of
  /// the time between its keyframes, which the changes share, so that many of them don't take many more keyframes.
  ///
  /// - Parameters:
  ///   - time: The time from now.
  ///   - now: The layer's current time.
  /// - Returns: The time from now, or `nil` when the change has landed.
  func keyframeTime(after time: TimeInterval, now: TimeInterval) -> TimeInterval? {
    guard let landingTime = timing.remainingTime(at: now), time < landingTime - ChangeTiming.timeTolerance else {
      return nil
    }
    let beginTime = timing.beginTime - now
    guard time >= beginTime - ChangeTiming.timeTolerance else {
      return beginTime
    }
    // the spacing only doubles, so that the keyframes of long changes fall on each other's times too
    let shortestSpacing = max(Constants.keyframeSpacing, (landingTime - max(beginTime, 0)) / Constants.maxKeyframeCount)
    var spacing = Constants.keyframeSpacing
    while spacing < shortestSpacing {
      spacing *= 2
    }
    let index = (time / spacing + Constants.indexTolerance).rounded(.down) + 1
    return min(index * spacing, landingTime)
  }

  /// Whether the change lands at a time with a jump, see `ChangeTiming.landingFactor`.
  func jumps(at time: TimeInterval, now: TimeInterval) -> Bool {
    guard let landingTime = timing.remainingTime(at: now), abs(time - landingTime) <= ChangeTiming.timeTolerance else {
      return false
    }
    return timing.landingFactor != 0
  }

  // MARK: - Constants

  private enum Constants {

    /// The time between two keyframes. Core Animation draws a straight line between them.
    static let keyframeSpacing: TimeInterval = 1 / 120

    /// The most keyframes of a change, which a long one gets further apart.
    static let maxKeyframeCount: Double = 1200

    /// How close to a keyframe a time counts as at it, as a part of the time between two keyframes.
    static let indexTolerance = 1e-6
  }
}
