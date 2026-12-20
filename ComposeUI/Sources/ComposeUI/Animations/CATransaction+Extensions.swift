//
//  CATransaction+Extensions.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 10/22/21.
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

public extension CATransaction {

  /// Execute the block with Core Animation implicit animations disabled and return the result.
  ///
  /// The block runs in the current transaction, with actions off and a zero animation duration. Both settings are set
  /// back after the block. The block's changes are committed with the transaction, not on their own.
  ///
  /// If you need to disable implicit animations for a specific layer, prefer to use `CALayer.disableActions(for:_:)` instead.
  ///
  /// - Important: Other settings the block changes in the current transaction, such as a completion block, stay
  ///   changed after the block returns.
  /// - Important: On a thread without a run loop, call it in an explicit transaction. Nothing else commits the changes
  ///   there in time.
  ///
  /// - Parameter work: The block to execute.
  /// - Returns: The result of the work block.
  @_spi(Private)
  @inlinable
  @inline(__always)
  static func disableAnimations<T>(_ work: () throws -> T) rethrows -> T {
    // a transaction begun here would commit on its own when no transaction is open, as in a touch or a display link
    // callback. that commit would send the block's changes to the screen apart from the frame's other changes. so the
    // settings are changed in the current transaction and set back after the block
    let disablesActions = CATransaction.disableActions()
    let animationDuration = CATransaction.animationDuration()
    CATransaction.setDisableActions(true)
    // turning off actions doesn't stop an animation that the block adds without a duration. a transaction with a zero
    // duration drops it. on AppKit, `NSAnimationContext.current.duration` is the transaction's duration, so it's zero
    // in the block too
    CATransaction.setAnimationDuration(0)
    defer {
      CATransaction.setDisableActions(disablesActions)
      CATransaction.setAnimationDuration(animationDuration)
    }
    return try work()
  }
}

extension CATransaction {

  /// Execute the block with Core Animation implicit animations disabled, like `disableAnimations(_:)`, but without
  /// changing the settings of a transaction that already disables actions.
  ///
  /// In a transaction that already disables actions, the block runs as it is, with the transaction's animation
  /// duration. That saves changing the settings and setting them back.
  ///
  /// If the block turns actions back on with `CATransaction.setDisableActions(false)`, actions are turned off again
  /// after the block, so implicit animations stay off for the rest of the current transaction.
  ///
  /// - Important: Other settings the block changes in the current transaction, such as a completion block, stay
  ///   changed after the block returns. In a transaction that already disables actions, so does the animation
  ///   duration.
  ///
  /// - Parameter work: The block to execute.
  @inline(__always)
  static func disableAnimationsIfNeeded(_ work: () -> Void) {
    if CATransaction.disableActions() {
      work()

      if !CATransaction.disableActions() {
        CATransaction.setDisableActions(true)
      }

      return
    }

    CATransaction.disableAnimations(work)
  }
}
