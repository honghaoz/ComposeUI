//
//  DelayScheduler.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/5/26.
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

import Foundation

/// Runs blocks on the main thread after a delay.
///
/// A type that waits for a time, such as a button that waits for a second tap, schedules the wait through a scheduler,
/// so that its tests can step the time with a scheduler of their own instead of waiting for it.
protocol DelayScheduler {

  /// The time that the delays count from, in seconds.
  var now: TimeInterval { get }

  /// Schedules a block to run after a delay.
  ///
  /// - Parameters:
  ///   - delay: The delay, in seconds.
  ///   - block: The block to run.
  /// - Returns: The scheduled work, which doesn't run once it's cancelled.
  func schedule(after delay: TimeInterval, _ block: @escaping () -> Void) -> ScheduledWork
}

/// Work that a `DelayScheduler` runs later, unless it's cancelled first.
protocol ScheduledWork: AnyObject {

  /// Keeps the work from running. It does nothing once the work ran.
  func cancel()
}

extension DispatchWorkItem: ScheduledWork {}

/// A scheduler that runs the blocks on the main queue.
struct MainQueueScheduler: DelayScheduler {

  var now: TimeInterval {
    TimeInterval(DispatchTime.now().uptimeNanoseconds) / TimeInterval(NSEC_PER_SEC)
  }

  func schedule(after delay: TimeInterval, _ block: @escaping () -> Void) -> ScheduledWork {
    let work = DispatchWorkItem(block: block)
    DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    return work
  }
}
