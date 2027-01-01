//
//  CAAnimation+BeginTime.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/27/26.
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

extension CAAnimation {

  /// The begin time of an animation added at a time with a delay: the time plus the delay, where a delay of zero or less
  /// is none, as everywhere a delay is read. It is never zero.
  ///
  /// - Parameters:
  ///   - now: The time the animation is added at, in its layer's time space, see `CALayer.currentTime`.
  ///   - delay: The delay, see `AnimationTiming.delay`.
  /// - Returns: The begin time.
  static func beginTime(at now: TimeInterval, delay: TimeInterval = 0) -> TimeInterval {
    let beginTime = now + max(0, delay)
    // Core Animation takes a begin time of zero as unset and replaces it with the time of the commit, which the start of
    // a paused or offset timeline can give, so zero takes the least positive time instead, which shows the same
    return beginTime == 0 ? .leastNormalMagnitude : beginTime
  }

  /// The begin time of an animation added now: zero, for Core Animation to set at the commit, without a delay while
  /// `AnimationClock.addsAtCommit` is on, and `beginTime(at:delay:)` otherwise.
  ///
  /// - Parameters:
  ///   - now: The time the animation is added at, in its layer's time space, see `CALayer.currentTime`.
  ///   - delay: The delay, see `AnimationTiming.delay`.
  /// - Returns: The begin time.
  static func addedBeginTime(at now: TimeInterval, delay: TimeInterval = 0) -> TimeInterval {
    if delay <= 0, AnimationClock.addsAtCommit {
      return 0
    } else {
      return beginTime(at: now, delay: delay)
    }
  }

  /// Whether a change waits for the commit: it begins now while `AnimationClock.addsAtCommit` is on.
  ///
  /// An animation of several changes moves them together, so it can wait for the commit only when all of them do.
  /// Otherwise a running change would stand still until the commit, and a later one would begin late.
  ///
  /// - Parameters:
  ///   - beginTime: The time the change begins, see `beginTime(at:delay:)`.
  ///   - now: The time the animation is added at, in its layer's time space, see `CALayer.currentTime`.
  /// - Returns: `true` if the change waits.
  static func waitsForCommit(beginningAt beginTime: TimeInterval, at now: TimeInterval) -> Bool {
    beginTime == self.beginTime(at: now) && AnimationClock.addsAtCommit
  }

  /// The time the animation begins at once it's committed.
  ///
  /// - Parameter commitTime: The time of the commit, in the layer's time space, if the animation isn't committed yet.
  /// - Returns: The time, in the layer's time space.
  func beginTime(committedAt commitTime: TimeInterval) -> TimeInterval {
    let beginTime = beginTime
    if beginTime == 0 {
      return beginsAtCommit ? commitTime : 0
    } else {
      // UIKit gives an animation with a delay a begin time from the commit, and a relative mode until it's committed
      return hasBeginTimeMode(BeginTimeMode.relative) ? commitTime + beginTime : beginTime
    }
  }

  /// Whether the animation has no begin time yet and begins at the commit, see `AnimationClock.addsAtCommit`.
  var beginsAtCommit: Bool {
    // the commit gives an animation on a layer that is paused at zero that time, and an absolute mode
    beginTime == 0 && !hasBeginTimeMode(BeginTimeMode.absolute)
  }

  /// Whether Core Animation's `beginTimeMode` is a mode, which tells what the begin time is from.
  private func hasBeginTimeMode(_ mode: NSString) -> Bool {
    guard let beginTimeMode = BeginTimeMode.getter else {
      return false
    }
    return beginTimeMode(self, BeginTimeMode.selector)?.takeUnretainedValue().isEqual(mode) == true
  }
}

private enum BeginTimeMode {

  typealias Getter = @convention(c) (CAAnimation, Selector) -> Unmanaged<AnyObject>?

  static let selector = NSSelectorFromString(String("emiTnigeb".reversed()) + "Mode")

  /// The method that reads the mode, or `nil` when Core Animation doesn't have it.
  ///
  /// The begin time is read for every animation that a value is computed from, so the method is called directly: KVC
  /// takes several times as long, and `perform(_:)` autoreleases the animation.
  static let getter: Getter? = {
    guard CAAnimation.instancesRespond(to: selector), let method = CAAnimation.instanceMethod(for: selector) else {
      return nil
    }
    return unsafeBitCast(method, to: Getter.self)
  }()

  static let absolute = "absolute" as NSString
  static let relative = "relative" as NSString
}
