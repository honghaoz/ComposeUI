//
//  CALayer+ValueChanges.swift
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

extension CALayer {

  /// Replaces the animations of a key path that Core Animation keeps in a range with one animation that adds a change to
  /// them, see `ValueChanges`. When the animations can't be added up, the change starts from the value they show instead.
  ///
  /// The caller sets the value.
  ///
  /// - Parameters:
  ///   - keyPath: The key path to animate.
  ///   - value: The value to animate to.
  ///   - timing: The animation timing.
  ///   - time: The time that the timing's delay counts from, in the layer's time space. `nil` is now.
  ///   - takesOver: Whether the change takes the place of the ones that haven't begun, and the running ones land with it
  ///     when they would go on for longer, instead of only adding to them.
  ///   - updateAnimation: A closure to update the animation of the change alone.
  /// - Returns: `false`, with the layer left alone, when the change overlaps nothing, the key path has no range, or setting
  ///   the value is enough.
  func animateOverlapping(keyPath: String,
                          to value: Any,
                          timing: AnimationTiming,
                          at time: TimeInterval? = nil,
                          takesOver: Bool,
                          updateAnimation: ((CABasicAnimation) -> Void)?) -> Bool
  {
    guard AnimatedValueRange(keyPath: keyPath) != .any,
          let animations = animationSequence(forKeyPath: keyPath),
          let oldValue = modelValue(forKeyPath: keyPath).flatMap({ AdditiveValue($0) }),
          let newValue = AdditiveValue(value)
    else {
      return false
    }

    let now = currentTime
    guard !isInstant(timing, at: time) else {
      // changes made just now take a value that is only set for where they go, so they're put in again to land on it
      for (key, animation) in animations {
        if let animation = animation.animation as? ValueChangesAnimation,
           animation.canRedirectLast(at: now),
           let changes = ValueChanges(animation, modelValue: oldValue, at: now)
        {
          let animation = ValueChangesAnimation(changes, ofKeyPath: keyPath, landingValue: newValue, at: now)
          replaceAnimations(withKeys: CollectionOfOne(key), ofKeyPath: keyPath, with: animation)
          return true
        }
      }
      return false
    }

    var changes = ValueChanges(animations.lazy.map(\.animation).filter { !$0.isLooping }, modelValue: oldValue, at: now)
    let (keyedAnimations, hasLoops) = keyedPropertyAnimations(forKeyPath: keyPath)
    guard changes?.changes.isEmpty != true || hasLoops else {
      return false
    }

    var offset = oldValue - newValue
    if takesOver, let waitingOffset = changes?.foldWaiting(at: now, zero: offset.zero) {
      offset += waitingOffset
    }

    // Core Animation removes the ones that are over, and tells their delegates that they finished
    replaceAnimations(
      withKeys: keyedAnimations.lazy.filter { !AnimationPlayback($0.animation, commitTime: now).isOver(at: now) }.map(\.key),
      ofKeyPath: keyPath,
      withChangeTo: value,
      from: offset,
      over: changes,
      hasLoops: hasLoops,
      timing: timing,
      setTime: time,
      landsLast: takesOver,
      at: now,
      updateAnimation: updateAnimation
    )
    return true
  }

  /// Replaces the animations of a key path that Core Animation keeps in a range with one that glides to a new value, see
  /// `retarget(keyPath:to:)`.
  ///
  /// Running springs keep going under the glide, and the other changes fold into it. A change that was made just now and
  /// hasn't moved goes to the new value instead. The caller sets the value.
  ///
  /// - Parameters:
  ///   - keyPath: The key path to retarget.
  ///   - value: The new value.
  ///   - timing: The timing of the glide.
  ///   - animations: The animations to replace, and their keys. Others of the key path keep running.
  ///   - hasLoops: Whether additive animations of the key path loop, see `KeyPathAnimation.looping`.
  ///   - now: The layer's current time.
  /// - Returns: `false`, with the layer left alone, when the animations can't be added up.
  func retargetOverlapping(keyPath: String, to value: Any, timing: AnimationTiming, animations: some Collection<(key: String, animation: CAPropertyAnimation)>, hasLoops: Bool, at now: TimeInterval) -> Bool {
    guard let oldValue = modelValue(forKeyPath: keyPath).flatMap({ AdditiveValue($0) }),
          let newValue = AdditiveValue(value),
          var changes = ValueChanges(animations.lazy.map { KeyPathAnimation.direct($0.animation) }, modelValue: oldValue, at: now)
    else {
      return false
    }

    if let animation = animations.first?.animation as? ValueChangesAnimation, animation.canRedirectLast(at: now) {
      // the last change was made just now and hasn't moved, so it goes to the new value, over the ones still running
      changes.redirectLast(by: oldValue - newValue)
      replaceAnimations(withKeys: animations.lazy.map(\.key), ofKeyPath: keyPath, with: ValueChangesAnimation(changes, ofKeyPath: keyPath, landingValue: newValue, at: now))
      return true
    }

    let offset = oldValue - newValue + changes.foldAllButRunningSprings(at: now, zero: newValue.zero)
    if offset.isZero, changes.changes.isEmpty, !hasLoops {
      // the shown value already is the new value, so there is nothing to glide
      for (key, _) in animations {
        removeAnimation(forKey: key)
      }
    } else {
      replaceAnimations(withKeys: animations.lazy.map(\.key), ofKeyPath: keyPath, withChangeTo: value, from: offset, over: changes, hasLoops: hasLoops, timing: timing, landsLast: false, at: now)
    }
    return true
  }

  /// Stops a change that an animation of the layer shows, see `AnimatedChange.stop()`.
  ///
  /// It also removes the animation of a change that is over, which Core Animation keeps while the layer isn't on screen.
  ///
  /// - Parameters:
  ///   - change: The change.
  ///   - keyPath: The key path that it changes.
  /// - Returns: How far the value that the property ends at moves, or `nil` when the change isn't in flight.
  func stop(_ change: AnimatedChange, ofKeyPath keyPath: String) -> AdditiveValue? {
    guard let animations = animationSequence(forKeyPath: keyPath), let modelValue = modelValue(forKeyPath: keyPath).flatMap({ AdditiveValue($0) }) else {
      return nil
    }

    let now = currentTime
    for (key, animation) in animations {
      if animation.animation.animatedChange === change || animation.animation is ValueChangesAnimation,
         AnimationPlayback(animation.animation, commitTime: now).isOver(at: now)
      {
        removeAnimation(forKey: key)
        continue
      }
      guard let animation = animation.directAnimation,
            // one that covers others ends at its own value, also when another one was set since
            case let endValue = animation.isAdditive ? modelValue : (animation as? CABasicAnimation)?.toValue.flatMap({ AdditiveValue($0) }) ?? modelValue,
            var changes = ValueChanges(animation, modelValue: endValue, at: now, canBeEndless: true),
            case let remainingTime = changes.remainingTime(at: now),
            let stoppedChange = changes.remove(change)
      else {
        continue
      }

      // the change's own distance tells how far the value moves back, as its animation can also start from what a loop or
      // an animation that it covers shows. a value that took the change over stays
      let range = AnimatedValueRange(keyPath: keyPath)
      let remainingFactor = stoppedChange.timing.remainingFactor(at: 0, now: now)
      let landingValue = change.isTakenOver ? modelValue : range.limiting(modelValue - change.distance.scaled(by: remainingFactor))
      let value = range.value(of: landingValue)

      // the others keep their begin, so that they stay below the animations that began since. they're added last, so they
      // begin right before the ones that were added after them and begin at the same time
      var beginTime = min(animation.beginTime(committedAt: now), now)
      if beginTime < now, animations.drop(while: { $0.key != key }).dropFirst().contains(where: { $0.animation.animation.beginTime == beginTime }) {
        beginTime = beginTime.nextDown
      }
      let others = changes.changes.isEmpty ? nil : ValueChangesAnimation(changes, ofKeyPath: keyPath, landingValue: landingValue, at: beginTime)

      // what the property would jump by, also because of animations that don't follow its value, such as a group. an
      // animation that covers it hides the value and the changes below
      var jump = modelValue - landingValue
      for other in animations.map(\.animation).inBeginOrder(at: now) {
        if other.animation === animation {
          jump += stoppedChange.offset.scaled(by: remainingFactor)
        } else if other.covers(keyPath, at: now) {
          jump = jump.zero
        }
      }
      let keptAnimations = animations.filter { $0.key != key }.map(\.animation)
      let newAnimations = keptAnimations + (others.map { [.direct($0)] } ?? [])
      if let shownValue = evaluatedValue(forKeyPath: keyPath, modelValue: modelValue.value, animations: animations.map(\.animation), at: now),
         let keptValue = evaluatedValue(forKeyPath: keyPath, modelValue: value, animations: keptAnimations, at: now),
         let newValue = evaluatedValue(forKeyPath: keyPath, modelValue: value, animations: newAnimations, at: now)
      {
        jump = newValue.isClose(to: shownValue) ? jump.zero : shownValue - keptValue - changes.sum(at: 0, now: now, zero: jump.zero)
      }

      if !jump.isZero {
        let duration = CAAnimation.neverFinishes(duration: remainingTime) ? Animations.defaultAnimationDuration : remainingTime
        replaceAnimations(withKeys: CollectionOfOne(key), ofKeyPath: keyPath, withChangeTo: value, from: jump, over: changes, hasLoops: false, timing: .easeOut(duration: duration), landsLast: false, at: now)
      } else if let others {
        replaceAnimations(withKeys: CollectionOfOne(key), ofKeyPath: keyPath, with: others)
      } else {
        removeAnimation(forKey: key)
      }
      setKeyPathValue(keyPath, value, isDestination: false)
      return landingValue - modelValue
    }
    return nil
  }

  private func evaluatedValue(forKeyPath keyPath: String, modelValue: Any, animations: some Sequence<KeyPathAnimation>, at now: TimeInterval) -> AdditiveValue? {
    switch AnimatedValue.value(keyPath: keyPath, modelValue: modelValue, keyPathAnimations: animations, at: now) {
    case .value(let value):
      return value.flatMap { AdditiveValue($0) }
    case .unevaluable:
      return nil
    }
  }

  /// Replaces animations of a key path with one that adds a change to others.
  ///
  /// - Parameters:
  ///   - keys: The keys of the animations to replace.
  ///   - keyPath: The key path.
  ///   - value: The value that the change ends at.
  ///   - offset: The value that the change starts from, minus the one it ends at.
  ///   - changes: The other changes. When `nil`, the animations can't be added up, so the change starts from the value
  ///     they show instead.
  ///   - hasLoops: Whether additive animations of the key path loop, which the change starts on top of.
  ///   - timing: The timing of the change.
  ///   - landsLast: Whether the others land with the change when they would go on for longer.
  ///   - now: The layer's current time.
  ///   - updateAnimation: A closure to update the animation of the change alone.
  private func replaceAnimations(withKeys keys: some Sequence<String>,
                                 ofKeyPath keyPath: String,
                                 withChangeTo value: Any,
                                 from offset: AdditiveValue,
                                 over changes: ValueChanges?,
                                 hasLoops: Bool,
                                 timing: AnimationTiming,
                                 setTime: TimeInterval? = nil,
                                 landsLast: Bool,
                                 at now: TimeInterval,
                                 updateAnimation: ((CABasicAnimation) -> Void)? = nil)
  {
    let changeAnimation = CABasicAnimation.makeAnimation(timing)
    changeAnimation.keyPath = LayerKeyPath.objectiveC(keyPath)
    changeAnimation.isAdditive = true
    changeAnimation.beginTime = CAAnimation.addedBeginTime(at: now, setTime: setTime, delay: timing.delay)
    updateAnimation?(changeAnimation)
    #if DEBUG
    changeAnimation.assertUpdateIsSupported()
    #endif

    var (offset, changes) = (offset, changes)
    if landsLast {
      // nothing else ends the changes that the fade took over, or its animation, which its delegate waits for
      changes?.forgetSources()
    }
    if hasLoops, let offsetOverLoops = offsetOverLoops(forKeyPath: keyPath, to: value, at: now) {
      offset = offsetOverLoops - (changes?.sum(at: 0, now: now, zero: offset.zero) ?? offset.zero)
      changes = changes ?? ValueChanges([])
    }
    changeAnimation.fromValue = offset.value
    changeAnimation.toValue = offset.zero.value

    let animation: CAPropertyAnimation
    if let changes, changes.changes.isEmpty {
      animation = changeAnimation
    } else if let changes, let newValue = AdditiveValue(value), let change = ValueChanges(changeAnimation, modelValue: newValue, at: now) {
      let endsOthers = landsLast && changes.remainingTime(at: now) > change.remainingTime(at: now) + ChangeTiming.timeTolerance
      let newChanges = change.changes.map { change in
        var change = change
        change.endsOthers = endsOthers
        change.isNew = true
        return change
      }
      animation = ValueChangesAnimation(ValueChanges(changes.changes + newChanges), ofKeyPath: keyPath, landingValue: newValue, at: now)
      animation.delegate = changeAnimation.delegate
    } else {
      // it isn't additive, so that it covers an animation that isn't replaced, such as a group
      changeAnimation.isAdditive = false
      changeAnimation.fromValue = shownValue(forKeyPath: keyPath, at: now) ?? modelValue(forKeyPath: keyPath)
      changeAnimation.toValue = value
      if changeAnimation.beginTime != 0 {
        // the value shown now is the value at the begin, so a change that began earlier begins now instead
        changeAnimation.beginTime = max(changeAnimation.beginTime, CAAnimation.beginTime(at: now))
      }
      animation = changeAnimation
    }

    replaceAnimations(withKeys: keys, ofKeyPath: keyPath, with: animation)
  }

  /// Replaces animations of a key path with another one.
  private func replaceAnimations(withKeys keys: some Sequence<String>, ofKeyPath keyPath: String, with animation: CAPropertyAnimation) {
    #if DEBUG && !COMPOSEUI_BENCHMARK
    warnOfUnsupportedAnimation(ofKeyPath: keyPath)
    #endif
    for key in keys {
      removeAnimation(forKey: key)
    }
    addWithOwnTiming(animation, forKey: uniqueAnimationKey(key: LayerKeyPath.objectiveC(keyPath)))
  }
}

/// The keyframe animation of changes that overlap, which keeps the changes, so that they end with it.
final class ValueChangesAnimation: CAKeyframeAnimation {

  /// The changes.
  private(set) var changes = ValueChanges([])

  /// The value that the changes land on.
  private(set) var landingValue = AdditiveValue(kind: .number, components: .zero)

  /// The time the changes were recorded at, which the animation begins at, unless it begins at the commit.
  private(set) var recordedAt: TimeInterval = 0

  /// Creates the animation.
  ///
  /// - Parameters:
  ///   - changes: The changes, at least one.
  ///   - keyPath: The key path.
  ///   - landingValue: The value that the changes land on.
  ///   - now: The layer's current time.
  convenience init(_ changes: ValueChanges, ofKeyPath keyPath: String, landingValue: AdditiveValue, at now: TimeInterval) {
    self.init()
    self.keyPath = LayerKeyPath.objectiveC(keyPath)
    self.changes = changes
    self.landingValue = landingValue
    recordedAt = CAAnimation.beginTime(at: now)
    let keyframes = changes.keyframes(at: now)
    values = keyframes.values
    keyTimes = keyframes.keyTimes
    duration = keyframes.duration
    isAdditive = true
    // a forwards fill would hold the value right before the end, which misses a jump that a change lands with
    fillMode = .backwards
    applyPreferredFrameRateRange()

    // the changes move with the animation, and a running one would stand still until the commit, so the animation waits for
    // it only when all of them do
    beginTime = changes.changes.allSatisfy(\.beginsAtCommit) ? 0 : recordedAt
  }

  /// Whether the animation was made at a time, so the layer hasn't shown it yet then.
  func isMade(at now: TimeInterval) -> Bool {
    let now = CAAnimation.beginTime(at: now)
    return recordedAt == now || beginTime(committedAt: now) == now
  }

  /// Whether the last change was made at a time and still shows its whole offset then, so that it can go to another value
  /// without a jump.
  func canRedirectLast(at now: TimeInterval) -> Bool {
    guard isMade(at: now), let last = changes.changes.last, last.isNew else {
      return false
    }
    // a change can begin at an earlier time, so it can have moved when it's added
    return last.timing.remainingFactor(at: 0, now: recordedAt) == 1
  }

  override func copy(with zone: NSZone? = nil) -> Any {
    // Core Animation copies an animation when it's added, without the Swift properties, so the copy takes them here
    let copy = super.copy(with: zone) as! ValueChangesAnimation // swiftlint:disable:this force_cast
    copy.changes = changes
    copy.landingValue = landingValue
    copy.recordedAt = recordedAt
    return copy
  }
}
