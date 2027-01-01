//
//  KeyPathAnimation.swift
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

/// A layer's animation that changes what a key path shows, see `CALayer.animationSequence(forKeyPath:)`.
enum KeyPathAnimation {

  /// A property animation of the key path.
  case direct(CAPropertyAnimation)

  /// An animation that changes the key path through another key path: a property animation of a component of the key
  /// path, such as `position.x` of `position`, or of a key path the key path is a component of, such as `bounds` of
  /// `bounds.size`, or a group with an animation of the key path or of such a key path, at any depth.
  case indirect(CAAnimation)

  /// An additive property animation of the key path that repeats or reverses. It keeps running on top of the value when
  /// the key path changes, since ComposeUI's own animations play once.
  case looping(CAPropertyAnimation)

  /// Tells how an animation changes what a key path shows.
  ///
  /// - Parameters:
  ///   - animation: The animation.
  ///   - keyPath: The key path.
  /// - Returns: `nil` when the animation doesn't change it.
  init?(_ animation: CAAnimation, keyPath: String) {
    if let propertyAnimation = animation as? CAPropertyAnimation, let animatedKeyPath = propertyAnimation.keyPath {
      if animatedKeyPath == keyPath {
        // an additive transform multiplies, and the negative size of an additive rect turns positive, so a change of
        // these starts from all of their animations
        let isLooping = propertyAnimation.isAdditive && propertyAnimation.repeats && keyPath != "transform" && keyPath != "bounds"
        self = isLooping ? .looping(propertyAnimation) : .direct(propertyAnimation)
      } else if Self.isKeyPath(animatedKeyPath, relatedTo: keyPath) {
        self = .indirect(propertyAnimation)
      } else {
        return nil
      }
    } else if let group = animation as? CAAnimationGroup, Self.group(group, changes: keyPath) {
      self = .indirect(group)
    } else {
      return nil
    }
  }

  /// The animation.
  var animation: CAAnimation {
    switch self {
    case .direct(let animation),
         .looping(let animation):
      return animation
    case .indirect(let animation):
      return animation
    }
  }

  /// The animation, or a copy that begins at a time when it waits for the commit, see `AnimationClock.addsAtCommit`.
  ///
  /// - Parameter now: The time, in the layer's time space.
  /// - Returns: The animation.
  func resolvingPendingBegin(at now: TimeInterval) -> KeyPathAnimation {
    guard animation.beginTime == 0 else {
      return self
    }
    switch self {
    case .direct(let animation):
      let copy = animation.copy() as! CAPropertyAnimation // swiftlint:disable:this force_cast
      copy.beginTime = CAAnimation.beginTime(at: now)
      return .direct(copy)
    case .indirect(let animation):
      let copy = animation.copy() as! CAAnimation // swiftlint:disable:this force_cast
      copy.beginTime = CAAnimation.beginTime(at: now)
      return .indirect(copy)
    case .looping(let animation):
      let copy = animation.copy() as! CAPropertyAnimation // swiftlint:disable:this force_cast
      copy.beginTime = CAAnimation.beginTime(at: now)
      return .looping(copy)
    }
  }

  /// The property animation of the key path that a change of the key path takes over, or `nil` for an animation that keeps
  /// running.
  var directAnimation: CAPropertyAnimation? {
    switch self {
    case .direct(let animation):
      return animation
    case .indirect,
         .looping:
      return nil
    }
  }

  /// Whether the animation is an additive one that loops, see `looping`.
  var isLooping: Bool {
    switch self {
    case .looping:
      return true
    case .direct,
         .indirect:
      return false
    }
  }

  /// Whether the animation shows its own value for the whole key path at a time, which hides what's below it.
  ///
  /// It's `false` for a group, whatever its animations show.
  ///
  /// - Parameters:
  ///   - keyPath: The key path.
  ///   - now: The time, in the layer's time space.
  /// - Returns: `false` for an animation that is additive, that doesn't show, or that changes only a component.
  func covers(_ keyPath: String, at now: TimeInterval) -> Bool {
    guard let animation = animation as? CAPropertyAnimation, !animation.isAdditive, let animatedKeyPath = animation.keyPath,
          animatedKeyPath == keyPath || Self.isKeyPath(keyPath, aComponentOf: animatedKeyPath)
    else {
      return false
    }
    return AnimationPlayback(animation, commitTime: now).progress(at: now) != nil
  }

  /// Whether a group changes what a key path shows, with an animation in it or in a group of its own.
  private static func group(_ group: CAAnimationGroup, changes keyPath: String) -> Bool {
    group.animations?.contains { KeyPathAnimation($0, keyPath: keyPath) != nil } ?? false
  }

  /// Whether a change of a key path changes another one: they're the same, or one is a component of the other.
  static func isKeyPath(_ keyPath: String, relatedTo otherKeyPath: String) -> Bool {
    keyPath == otherKeyPath || isKeyPath(keyPath, aComponentOf: otherKeyPath) || isKeyPath(otherKeyPath, aComponentOf: keyPath)
  }

  /// Whether a key path is a component of another, such as `position.x` of `position`: it starts with the other key
  /// path and a dot.
  ///
  /// The bytes are compared instead of splitting the key path into components by character, since splitting by
  /// character segments grapheme clusters, which costs more than the lookup the check is for.
  private static func isKeyPath(_ keyPath: String, aComponentOf otherKeyPath: String) -> Bool {
    let bytes = keyPath.utf8
    let otherBytes = otherKeyPath.utf8
    return bytes.count > otherBytes.count && bytes.starts(with: otherBytes) && bytes.dropFirst(otherBytes.count).first == UInt8(ascii: ".")
  }
}

extension Sequence<KeyPathAnimation> {

  /// The animations in the order they begin, which is the order Core Animation applies them on screen. The ones that
  /// begin together keep their order.
  ///
  /// `animationKeys()` has another order: an animation added without a begin time comes before the ones that already
  /// run, and stays there once it's committed. `presentation()` applies them in that order too, unlike the screen.
  ///
  /// - Parameter time: The time in the layer's time space, which an animation that waits for the commit begins right
  ///   after.
  /// - Returns: The animations.
  func inBeginOrder(at time: TimeInterval) -> InlineFirstArray<KeyPathAnimation> {
    let commitTime = CAAnimation.beginTime(at: time).nextUp
    var animations = InlineFirstArray<KeyPathAnimation>()
    for animation in self {
      // the animations are nearly always in order, so the place is looked for from the end
      var index = animations.count
      while index > 0, animation.animation.beginTime(committedAt: commitTime) < animations[index - 1].animation.beginTime(committedAt: commitTime) {
        index -= 1
      }
      animations.insert(animation, at: index)
    }
    return animations
  }
}
