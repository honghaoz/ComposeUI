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
  ///   - updateAnimation: A closure to update the animation of the change alone.
  /// - Returns: `false`, with the layer left alone, when the change overlaps nothing or the key path has no range.
  func animateOverlapping(keyPath: String, to value: some FloatingPoint, timing: AnimationTiming, updateAnimation: ((CABasicAnimation) -> Void)?) -> Bool {
    guard AnimatedValueRange(keyPath: keyPath) != .any,
          timing.timing.duration > 0 || timing.delay > 0,
          let animations = animationSequence(forKeyPath: keyPath),
          let oldValue = modelValue(forKeyPath: keyPath).flatMap({ AdditiveValue($0) }),
          let newValue = AdditiveValue(value)
    else {
      return false
    }

    let now = currentTime
    let changes = ValueChanges(animations.lazy.map(\.animation), modelValue: oldValue, at: now)
    guard changes?.changes.isEmpty != true else {
      return false
    }

    let changeAnimation = CABasicAnimation.makeAnimation(timing)
    changeAnimation.keyPath = LayerKeyPath.objectiveC(keyPath)
    changeAnimation.fromValue = (oldValue - newValue).value
    changeAnimation.toValue = newValue.zero.value
    changeAnimation.isAdditive = true
    changeAnimation.beginTime = CAAnimation.addedBeginTime(at: now, delay: timing.delay)
    updateAnimation?(changeAnimation)

    let animation: CAPropertyAnimation
    if let changes, let change = ValueChanges(changeAnimation, modelValue: newValue, at: now) {
      animation = ValueChangesAnimation(ValueChanges(changes.changes + change.changes), at: now)
      animation.keyPath = changeAnimation.keyPath
      animation.delegate = changeAnimation.delegate
    } else {
      // it isn't additive, so that it covers an animation that isn't replaced, such as a group
      changeAnimation.isAdditive = false
      changeAnimation.fromValue = shownValue(forKeyPath: keyPath, animations: animations.lazy.map(\.animation), at: now) ?? oldValue.value
      changeAnimation.toValue = value
      animation = changeAnimation
    }

    removeAnimations(forKeyPath: keyPath)
    addWithOwnTiming(animation, forKey: uniqueAnimationKey(key: LayerKeyPath.objectiveC(keyPath)))
    setKeyPathValue(keyPath, value)
    return true
  }
}

/// The keyframe animation of changes that overlap, which keeps the changes, so that they end with it.
final class ValueChangesAnimation: CAKeyframeAnimation {

  /// The changes.
  private(set) var changes = ValueChanges([])

  /// The time the changes were recorded at, which the animation begins at, unless it begins at the commit.
  private(set) var recordedAt: TimeInterval = 0

  /// Creates the animation.
  ///
  /// - Parameters:
  ///   - changes: The changes, at least one.
  ///   - now: The layer's current time.
  convenience init(_ changes: ValueChanges, at now: TimeInterval) {
    self.init()
    self.changes = changes
    recordedAt = CAAnimation.beginTime(at: now)
    let keyframes = changes.keyframes(at: now)
    values = keyframes.values
    keyTimes = keyframes.keyTimes
    duration = keyframes.duration
    isAdditive = true
    fillMode = .both
    applyPreferredFrameRateRange()

    // a change that begins later keeps the keyframes on the clock's time, so it begins when it's due
    beginTime = changes.changes.allSatisfy { $0.timing.beginTime <= recordedAt } ? CAAnimation.addedBeginTime(at: now) : recordedAt
  }

  override func copy(with zone: NSZone? = nil) -> Any {
    // Core Animation copies an animation when it's added, without the Swift properties, so the copy takes them here
    let copy = super.copy(with: zone) as! ValueChangesAnimation // swiftlint:disable:this force_cast
    copy.changes = changes
    copy.recordedAt = recordedAt
    return copy
  }
}
