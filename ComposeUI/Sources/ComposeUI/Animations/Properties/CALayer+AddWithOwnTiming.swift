//
//  CALayer+AddWithOwnTiming.swift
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

public extension CALayer {

  /// Adds an animation that keeps its own timing function.
  ///
  /// `add(_:forKey:)` replaces the animation's timing function with the current transaction's, if the transaction has one,
  /// such as in an `NSAnimationContext` group with a timing function.
  ///
  /// - Parameters:
  ///   - animation: The animation to add.
  ///   - key: The key of the animation.
  @_spi(Private)
  func addWithOwnTiming(_ animation: CAAnimation, forKey key: String) {
    #if DEBUG && !COMPOSEUI_BENCHMARK
    animation.setValue(true, forKey: UnsupportedAnimationWarning.markKey)
    if let keyPath = (animation as? CAPropertyAnimation)?.keyPath {
      warnOfUnsupportedAnimation(ofKeyPath: keyPath)
    }
    #endif
    if let timingFunction = CATransaction.animationTimingFunction() {
      // set aside in the current transaction instead of in a nested one, as `CATransaction.disableAnimations(_:)` does
      CATransaction.setAnimationTimingFunction(nil)
      add(animation, forKey: key)
      CATransaction.setAnimationTimingFunction(timingFunction)
    } else {
      add(animation, forKey: key)
    }
    #if DEBUG
    WorkCounter.count(.animation)
    #endif
  }
}
