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
  /// - Parameters:
  ///   - keyPath: The key path to animate.
  ///   - value: The value to animate to.
  ///   - timing: The animation timing.
  ///   - takesOver: Whether the change takes the place of the ones that haven't begun, and the running ones land with it
  ///     when they would go on for longer, instead of only adding to them.
  ///   - updateAnimation: A closure to update the animation of the change alone.
  /// - Returns: `false`, with the layer left alone, when the change overlaps nothing, the key path has no range, or setting
  ///   the value is enough.
  func animateOverlapping(keyPath: String, to value: some FloatingPoint, timing: AnimationTiming, takesOver: Bool, updateAnimation: ((CABasicAnimation) -> Void)?) -> Bool {
    guard AnimatedValueRange(keyPath: keyPath) != .any,
          let animations = animationSequence(forKeyPath: keyPath),
          let oldValue = modelValue(forKeyPath: keyPath).flatMap({ AdditiveValue($0) }),
          let newValue = AdditiveValue(value)
    else {
      return false
    }

    let now = currentTime
    guard timing.timing.duration > 0 || timing.delay > 0 else {
      // changes made just now take a value that is only set for where they go, so they're put in again to land on it
      for (key, animation) in animations {
        if let animation = animation.animation as? ValueChangesAnimation,
           animation.canRedirectLast(at: now),
           let changes = ValueChanges(animation, modelValue: oldValue, at: now)
        {
          let animation = ValueChangesAnimation(changes, ofKeyPath: keyPath, landingValue: newValue, at: now)
          replaceAnimations(withKeys: CollectionOfOne(key), ofKeyPath: keyPath, with: animation, value: value)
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
  /// hasn't moved goes to the new value instead.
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
      replaceAnimations(withKeys: animations.lazy.map(\.key), ofKeyPath: keyPath, with: ValueChangesAnimation(changes, ofKeyPath: keyPath, landingValue: newValue, at: now), value: value)
      return true
    }

    let offset = oldValue - newValue + changes.foldAllButRunningSprings(at: now, zero: newValue.zero)
    if offset.isZero, changes.changes.isEmpty, !hasLoops {
      // the shown value already is the new value, so there is nothing to glide
      for (key, _) in animations {
        removeAnimation(forKey: key)
      }
      setKeyPathValue(keyPath, value)
    } else {
      replaceAnimations(withKeys: animations.lazy.map(\.key), ofKeyPath: keyPath, withChangeTo: value, from: offset, over: changes, hasLoops: hasLoops, timing: timing, landsLast: false, at: now)
    }
    return true
  }

  /// Replaces animations of a key path with one that adds a change to others, and sets the key path's value.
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
                                 landsLast: Bool,
                                 at now: TimeInterval,
                                 updateAnimation: ((CABasicAnimation) -> Void)? = nil)
  {
    let changeAnimation = CABasicAnimation.makeAnimation(timing)
    changeAnimation.keyPath = LayerKeyPath.objectiveC(keyPath)
    changeAnimation.isAdditive = true
    changeAnimation.beginTime = CAAnimation.addedBeginTime(at: now, delay: timing.delay)
    updateAnimation?(changeAnimation)
    #if DEBUG
    changeAnimation.assertUpdateIsSupported()
    #endif

    var (offset, changes) = (offset, changes)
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
      animation.delegate = changeAnimation.delegate.map { MovableDelegate($0) }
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

    replaceAnimations(withKeys: keys, ofKeyPath: keyPath, with: animation, value: value)
  }

  /// Replaces animations of a key path with another one, and sets the key path's value.
  private func replaceAnimations(withKeys keys: some Sequence<String>, ofKeyPath keyPath: String, with animation: CAPropertyAnimation, value: Any) {
    #if DEBUG && !COMPOSEUI_BENCHMARK
    warnOfUnsupportedAnimation(ofKeyPath: keyPath)
    #endif
    for key in keys {
      removeAnimation(forKey: key)
    }
    addWithOwnTiming(animation, forKey: uniqueAnimationKey(key: LayerKeyPath.objectiveC(keyPath)))
    setKeyPathValue(keyPath, value)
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

  /// Takes the delegate of the last change from the animation that this one replaces, which doesn't tell it that it stopped.
  func takeDelegate(from animation: ValueChangesAnimation) {
    delegate = (animation.delegate as? MovableDelegate)?.move()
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

/// The delegate of an animation, which can move to the animation that replaces it, as if they were one.
private final class MovableDelegate: NSObject, CAAnimationDelegate {

  private var delegate: CAAnimationDelegate?
  private var didStart = false

  init(_ delegate: CAAnimationDelegate) {
    self.delegate = delegate
  }

  /// Makes the delegate for the new animation. The old animation tells nothing from now on.
  func move() -> MovableDelegate? {
    guard let delegate else {
      return nil
    }
    self.delegate = nil
    let movedDelegate = MovableDelegate(delegate)
    movedDelegate.didStart = didStart
    return movedDelegate
  }

  func animationDidStart(_ animation: CAAnimation) {
    guard !didStart else {
      return
    }
    didStart = true
    delegate?.animationDidStart?(animation)
  }

  func animationDidStop(_ animation: CAAnimation, finished isFinished: Bool) {
    delegate?.animationDidStop?(animation, finished: isFinished)
  }
}
