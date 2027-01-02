//
//  CALayer+Opacity.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/25/26.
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

  /// Animates the opacity to a value, going on from the opacity the layer shows.
  ///
  /// The changes in flight go on under the new one and land with it at the latest, so the change ends when its timing does.
  /// The ones that haven't begun are replaced.
  ///
  /// - Parameters:
  ///   - targetValue: The opacity to animate to, also set as the model value.
  ///   - timing: The animation timing. A zero duration sets the value right away, or after the delay.
  ///   - freshStartValue: The opacity to start from when nothing is in flight. `nil` starts from the model value.
  ///   - completion: Called when the change ends, also when other changes of the opacity go on or stop it. A later call
  ///     with a completion or with a zero duration ends it early, as does the layer leaving the screen.
  @_spi(Private)
  func animateOpacity(to targetValue: Float,
                      timing: AnimationTiming,
                      freshStartValue: Float? = nil,
                      completion: (() -> Void)? = nil)
  {
    guard timing.timing.duration > 0 || timing.delay > 0 else {
      for (key, _) in keyedPropertyAnimations(forKeyPath: "opacity").animations {
        removeAnimation(forKey: key)
      }
      endFadeCompletion()
      setKeyPathValue("opacity", targetValue)
      completion?()
      return
    }

    if let freshStartValue, !hasOpacityAnimationInFlight {
      setKeyPathValue("opacity", freshStartValue)
    }
    animate(keyPath: "opacity", to: targetValue, timing: timing, takesOver: true, updateAnimation: nil)
    if let completion {
      // other changes replace the animation of the opacity, so the completion has its own, which changes nothing
      let animation = CABasicAnimation.makeAnimation(timing)
      // the fade replaced the changes that hadn't ended, so it's the only one that runs, and the completion ends with it
      if let fade = opacityAnimationInFlight {
        animation.beginTime = fade.beginTime
        animation.duration = fade.duration
        animation.speed = fade.speed
      }
      animation.delegate = AnimationDelegate(animationDidStop: { _, _ in completion() })
      addWithOwnTiming(animation, forKey: fadeCompletionKey)
    }
  }

  /// Calls the completion of a fade that hasn't ended, see `animateOpacity(to:timing:freshStartValue:completion:)`.
  internal func endFadeCompletion() {
    removeAnimation(forKey: fadeCompletionKey)
  }

  /// Sets the opacity and continues the in-flight opacity animations toward it, see `retarget(keyPath:to:)`.
  ///
  /// - Parameter value: The opacity to set.
  @_spi(Private)
  func retargetOpacity(to value: Float) {
    // most updates don't change the opacity, and comparing it as a number costs less than by key path
    guard opacity != value else {
      return
    }
    retargetToChangedValue(keyPath: "opacity", to: value)
  }

  /// Whether an animation of the opacity hasn't ended.
  internal var hasOpacityAnimationInFlight: Bool {
    opacityAnimationInFlight != nil
  }

  /// An animation of the opacity that hasn't ended.
  private var opacityAnimationInFlight: CAPropertyAnimation? {
    let animations = keyedPropertyAnimations(forKeyPath: "opacity").animations
    // reading the current time converts it through the layer tree, so it's read only with animations
    guard !animations.isEmpty else {
      return nil
    }
    let now = currentTime
    return animations.first { !AnimationPlayback($0.animation, commitTime: now).isOver(at: now) }?.animation
  }
}

/// The key of the animation that calls the completion of `CALayer.animateOpacity(to:timing:freshStartValue:completion:)`.
private let fadeCompletionKey = "io.chouti.composeui.fadeCompletion"
