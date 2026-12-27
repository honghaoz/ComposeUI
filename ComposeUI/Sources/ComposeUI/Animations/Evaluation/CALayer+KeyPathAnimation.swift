//
//  CALayer+KeyPathAnimation.swift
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

extension CALayer {

  /// The layer's basic animations animating the given key path.
  ///
  /// - Parameter keyPath: The animated key path.
  /// - Returns: The basic animations animating `keyPath`, in the layer's animation key order.
  func basicAnimations(forKeyPath keyPath: String) -> [CABasicAnimation] {
    guard let animations = animationSequence(forKeyPath: keyPath) else {
      return []
    }
    return animations.compactMap { $0.animation.directAnimation as? CABasicAnimation }
  }

  /// The layer's property animations animating the given key path, such as basic and keyframe animations.
  ///
  /// - Parameter keyPath: The animated key path.
  /// - Returns: The property animations animating `keyPath`, in the layer's animation key order.
  func propertyAnimations(forKeyPath keyPath: String) -> [CAPropertyAnimation] {
    keyedPropertyAnimations(forKeyPath: keyPath).animations.map(\.animation)
  }

  /// The layer's property animations animating the given key path, with their keys, and whether others loop on top of
  /// them, which aren't among them, see `KeyPathAnimation.looping`.
  ///
  /// - Parameter keyPath: The animated key path.
  /// - Returns: The property animations animating `keyPath` and their keys, in the layer's animation key order.
  func keyedPropertyAnimations(forKeyPath keyPath: String) -> KeyedPropertyAnimations {
    var keyedAnimations = InlineFirstArray<(key: String, animation: CAPropertyAnimation)>()
    var hasLoops = false
    guard let animations = animationSequence(forKeyPath: keyPath) else {
      return (keyedAnimations, hasLoops)
    }
    for (key, animation) in animations {
      if let directAnimation = animation.directAnimation {
        keyedAnimations.append((key, directAnimation))
      } else if animation.isLooping {
        hasLoops = true
      }
    }
    return (keyedAnimations, hasLoops)
  }

  /// Removes the layer's property animations animating the given key path, also the ones that loop, leaving other
  /// animations alone.
  ///
  /// An animation that changes the key path through another key path is left alone too, see `KeyPathAnimation.indirect`,
  /// since it's there for the other key path.
  ///
  /// - Parameter keyPath: The animated key path.
  func removeAnimations(forKeyPath keyPath: String) {
    guard let animations = animationSequence(forKeyPath: keyPath) else {
      return
    }
    // the sequence walks a copy of the keys, so removing an animation doesn't skip the next one
    for (key, animation) in animations where animation.directAnimation != nil || animation.isLooping {
      removeAnimation(forKey: key)
    }
  }

  /// The layer's animations that change what the given key path shows, with their keys, looked up as they're iterated:
  /// its property animations of the key path, and the ones that change it through another key path, see
  /// `KeyPathAnimation`.
  ///
  /// The first animation is found when the sequence is created, so a caller can skip the work the animations need, such
  /// as reading the layer's current time, when no animation changes the key path.
  ///
  /// An animation added without a key isn't included, since `animationKeys()` doesn't list it, and without a key it
  /// can't be looked up.
  ///
  /// - Parameter keyPath: The animated key path.
  /// - Returns: The animations in the layer's animation key order, or `nil` when no animation changes the key path.
  func animationSequence(forKeyPath keyPath: String) -> KeyPathAnimationSequence? {
    guard let keys = unbridgedAnimationKeys else {
      return nil
    }
    return animationSequence(forKeyPath: keyPath, keys: keys)
  }

  /// The layer's animations that change what the given key path shows, among the animations of the given keys, see
  /// `animationSequence(forKeyPath:)`.
  ///
  /// - Parameters:
  ///   - keyPath: The animated key path.
  ///   - keys: The layer's animation keys, see `unbridgedAnimationKeys`.
  /// - Returns: The animations in the keys' order, or `nil` when no animation changes the key path.
  func animationSequence(forKeyPath keyPath: String, keys: AnimationKeys) -> KeyPathAnimationSequence? {
    KeyPathAnimationSequence(layer: self, keyPath: keyPath, keys: keys)
  }

  /// The layer's animation keys, or `nil` when it has no animations.
  ///
  /// `animationKeys()` bridges Core Animation's array of keys to a Swift array of strings, which costs more than
  /// looking up the animations, so the keys are read through `AnimationKeysMessage`, which declares the array as it is.
  var unbridgedAnimationKeys: AnimationKeys? {
    let layer: AnyObject = self
    let keys = layer.animationKeyArray?() ?? nil
    return keys.map { AnimationKeys($0) }
  }
}

/// The property animations of a key path, with their keys, and whether others loop on top of them, see
/// `CALayer.keyedPropertyAnimations(forKeyPath:)`.
typealias KeyedPropertyAnimations = (animations: InlineFirstArray<(key: String, animation: CAPropertyAnimation)>, hasLoops: Bool)

/// The Objective-C message of `CALayer`'s `animationKeys()`, declared with Core Animation's array of keys as it is
/// instead of bridged to a Swift array of strings, see `CALayer.unbridgedAnimationKeys`.
///
/// Nothing conforms to it. A layer receives the message through `AnyObject`'s lookup of Objective-C methods, by a Swift
/// name no other method has, which checks that the layer responds first. Reinterpreting the layer as the protocol with
/// `unsafeBitCast` would skip the check, but Apple documents `unsafeBitCast` with class types as undefined behavior,
/// and `perform(_:)` costs more, as it adds a dispatch and needs an `autoreleasepool` on every call.
@objc private protocol AnimationKeysMessage {

  @objc(animationKeys)
  func animationKeyArray() -> NSArray?
}

/// A layer's animation keys, read from Core Animation's array of keys as they're accessed, see
/// `CALayer.unbridgedAnimationKeys`.
struct AnimationKeys: RandomAccessCollection {

  private let keys: NSArray

  let endIndex: Int

  var startIndex: Int {
    0
  }

  fileprivate init(_ keys: NSArray) {
    self.keys = keys
    endIndex = keys.count
  }

  subscript(index: Int) -> String {
    // Core Animation's keys are strings
    unsafeDowncast(keys.object(at: index) as AnyObject, to: NSString.self) as String
  }
}

/// A layer's animations that change what a key path shows, with their keys, looked up as they're iterated, see
/// `CALayer.animationSequence(forKeyPath:)`.
struct KeyPathAnimationSequence: Sequence, IteratorProtocol {

  private let layer: CALayer
  private let keyPath: String
  private let keys: AnimationKeys
  private var index: Int

  /// The first animation, found when the sequence is created, which `next()` returns first.
  private let first: (key: String, animation: KeyPathAnimation)

  /// Whether `next()` returned `first`.
  private var hasReturnedFirst: Bool

  /// Creates the sequence, or returns `nil` when no animation changes the key path.
  fileprivate init?(layer: CALayer, keyPath: String, keys: AnimationKeys) {
    // the first animation is found before the properties are set, which a lookup through the sequence would need, and
    // each property is set once, without a default value, since setting one again, or a default value in a failable
    // initializer, makes the compiler copy the sequence when the initializer returns
    var index = 0
    guard let first = Self.nextAnimation(of: layer, keyPath: keyPath, keys: keys, index: &index) else {
      return nil
    }
    self.layer = layer
    self.keyPath = keyPath
    self.keys = keys
    self.index = index
    self.first = first
    hasReturnedFirst = false
  }

  mutating func next() -> (key: String, animation: KeyPathAnimation)? {
    if hasReturnedFirst {
      return Self.nextAnimation(of: layer, keyPath: keyPath, keys: keys, index: &index)
    } else {
      hasReturnedFirst = true
      return first
    }
  }

  /// Returns the next animation of the layer that changes the key path, from the key at the index, and moves the index
  /// past the keys that it looks up.
  private static func nextAnimation(of layer: CALayer,
                                    keyPath: String,
                                    keys: AnimationKeys,
                                    index: inout Int) -> (key: String, animation: KeyPathAnimation)?
  {
    while index < keys.endIndex {
      let key = keys[index]
      index += 1
      if let animation = layer.animation(forKey: key).flatMap({ KeyPathAnimation($0, keyPath: keyPath) }) {
        return (key, animation)
      }
    }
    return nil
  }
}
