//
//  ManualClock.swift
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

@testable import ComposeUI

/// A scheduler whose time passes only when a test moves it.
///
/// A test of something that waits takes the waits' time in steps, so it doesn't wait, and it can check the state
/// between two deadlines, which the real time can pass at any moment.
///
/// To reach a time exactly, move by steps that add up to it exactly, such as whole seconds, or by the delay that the
/// work was scheduled with at the time it was scheduled, since the times are compared as they're computed.
final class ManualClock: DelayScheduler {

  /// The time, in seconds, which starts at zero.
  private(set) var now: TimeInterval = 0

  /// The work that waits for its time, in the order that it was scheduled.
  private var works: [Work] = []

  /// Whether work is scheduled.
  var hasScheduledWork: Bool {
    !works.isEmpty
  }

  func schedule(after delay: TimeInterval, _ block: @escaping () -> Void) -> ScheduledWork {
    let work = Work(time: now + delay, block: block, clock: self)
    works.append(work)
    return work
  }

  /// Moves the time forward, and runs the work whose time comes, each at its own time.
  ///
  /// The work runs from the soonest, and in the order that it was scheduled for the same time. Work that is scheduled
  /// during the move runs in it too when its time comes.
  ///
  /// - Parameter interval: The time to move by, in seconds, which isn't negative.
  func advance(by interval: TimeInterval) {
    precondition(interval >= 0, "the time only moves forward")
    let end = now + interval
    while let work = nextWork, work.time <= end {
      run(work)
    }
    now = end
  }

  /// Moves the time to the next scheduled work, and runs it.
  ///
  /// A test calls it until it returns `false` to look at the state after each wait, without knowing the waits' times.
  ///
  /// - Returns: Whether work was scheduled.
  func advanceToNextWork() -> Bool {
    guard let work = nextWork else {
      return false
    }
    run(work)
    return true
  }

  /// The work that runs next: the soonest, and of the work for the same time, the one scheduled first.
  private var nextWork: Work? {
    works.min { $0.time < $1.time }
  }

  /// Runs scheduled work at its time.
  private func run(_ work: Work) {
    works.removeAll { $0 === work }
    now = max(now, work.time)
    work.block()
  }

  private func cancel(_ work: Work) {
    works.removeAll { $0 === work }
  }

  /// A block that waits for its time.
  private final class Work: ScheduledWork {

    let time: TimeInterval
    let block: () -> Void
    private weak var clock: ManualClock?

    init(time: TimeInterval, block: @escaping () -> Void, clock: ManualClock) {
      self.time = time
      self.block = block
      self.clock = clock
    }

    func cancel() {
      clock?.cancel(self)
    }
  }
}
