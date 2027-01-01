//
//  CALayer+AnimationOwner.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 1/1/27.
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

public extension CAAnimation {

  /// What added the animation, to remove only its animations later, see `CALayer.removeAnimations(forKeyPath:ownedBy:)`.
  /// The animation keeps it.
  @_spi(Private)
  var animationOwner: AnyObject? {
    get { value(forKey: "io.chouti.composeui.animationOwner") as AnyObject? }
    set { setValue(newValue, forKey: "io.chouti.composeui.animationOwner") }
  }
}

public extension CALayer {

  /// Removes an owner's animations of a key path, and leaves the others.
  ///
  /// An animation that shows the changes of several owners goes on without this owner's. The model value stays the same, so
  /// the property can jump.
  ///
  /// - Parameters:
  ///   - keyPath: The animated key path.
  ///   - owner: The owner, see `CAAnimation.animationOwner`.
  @_spi(Private)
  func removeAnimations(forKeyPath keyPath: String, ownedBy owner: AnyObject) {
    guard let animations = animationSequence(forKeyPath: keyPath) else {
      return
    }
    let now = currentTime
    // an animation that changes the key path through another one is there for the other one, see `KeyPathAnimation.indirect`
    for (key, animation) in animations where animation.directAnimation != nil || animation.isLooping {
      if animation.animation.animationOwner === owner {
        removeAnimation(forKey: key)
      } else if let animation = animation.animation as? ValueChangesAnimation, animation.changes.changes.contains(where: { $0.owner === owner }) {
        // the changes share the animation, so the others get a new one
        let changes = ValueChanges(animation, modelValue: animation.landingValue, at: now)?.changes.filter { $0.owner !== owner } ?? []
        let newAnimation = changes.isEmpty ? nil : ValueChangesAnimation(ValueChanges(changes), ofKeyPath: keyPath, landingValue: animation.landingValue, at: now)
        if animation.changes.changes.last?.owner !== owner {
          newAnimation?.takeDelegate(from: animation)
        }
        removeAnimation(forKey: key)
        if let newAnimation {
          addWithOwnTiming(newAnimation, forKey: key)
        }
      }
    }
  }
}
