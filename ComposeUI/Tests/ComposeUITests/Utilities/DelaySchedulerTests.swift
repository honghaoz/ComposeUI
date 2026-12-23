//
//  DelaySchedulerTests.swift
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

import ChouTiTest

@testable import ComposeUI

final class DelaySchedulerTests: XCTestCase {

  // MARK: - MainQueueScheduler

  func test_mainQueueScheduler_runsTheBlockAfterTheDelay() {
    // given: a main queue scheduler
    let scheduler = MainQueueScheduler()
    var runTime: UInt64?
    var ranOnMainThread: Bool?

    // when: schedule a block
    let scheduleTime = DispatchTime.now().uptimeNanoseconds
    _ = scheduler.schedule(after: 0.02) {
      runTime = DispatchTime.now().uptimeNanoseconds
      ranOnMainThread = Thread.isMainThread
    }

    // then: the block doesn't run at once
    expect(runTime) == nil

    // then: it runs on the main thread, no sooner than the delay after it was scheduled
    // a deadline can only be late, so this holds however long the main thread stalls
    expect(runTime).toEventuallyNot(beNil())
    expect(ranOnMainThread) == true
    expect(runTime.map { Int64($0) - Int64(scheduleTime) } ?? 0) >= 20000000
  }

  func test_mainQueueScheduler_now() {
    // given: a main queue scheduler
    let scheduler = MainQueueScheduler()
    var runTime: TimeInterval?

    // when: schedule a block
    let scheduleTime = scheduler.now
    _ = scheduler.schedule(after: 0.02) { runTime = scheduler.now }

    // then: the time has moved by at least the delay when the block runs
    expect(runTime).toEventuallyNot(beNil())
    expect((runTime ?? 0) - scheduleTime) >= 0.02
  }

  func test_mainQueueScheduler_cancel() {
    // given: a scheduled block that is cancelled, and a block scheduled for a later time
    let scheduler = MainQueueScheduler()
    var ran: [String] = []
    let cancelled = scheduler.schedule(after: 0.01) { ran.append("cancelled") }
    _ = scheduler.schedule(after: 0.02) { ran.append("later") }

    // when: cancel the first block
    cancelled.cancel()

    // then: only the later block runs. The main queue runs its blocks in the order of their deadlines, so the first
    // block would have run by then.
    expect(ran).toEventually(beEqual(to: ["later"]))

    // when: cancel the block after its time
    cancelled.cancel()

    // then: nothing more runs
    expect(ran) == ["later"]
  }

  // MARK: - ManualClock

  func test_manualClock_runsTheWorkAtItsTime() {
    // given: a manual clock with work scheduled for three times, out of order
    let clock = ManualClock()
    var ran: [String] = []
    _ = clock.schedule(after: 3) { ran.append("3 at \(clock.now)") }
    _ = clock.schedule(after: 1) { ran.append("1 at \(clock.now)") }
    _ = clock.schedule(after: 2) { ran.append("2 at \(clock.now)") }

    // then: nothing runs before the time moves
    expect(ran) == []
    expect(clock.now) == 0

    // when: move the time to before the first work
    clock.advance(by: 0.5)

    // then: nothing runs
    expect(ran) == []
    expect(clock.now) == 0.5

    // when: move the time to the second work's time
    clock.advance(by: 1.5)

    // then: the work whose time came ran, in the order of the times, each at its own time
    expect(ran) == ["1 at 1.0", "2 at 2.0"]
    expect(clock.now) == 2

    // when: move the time past the last work
    clock.advance(by: 5)

    // then: the last work ran at its time
    expect(ran) == ["1 at 1.0", "2 at 2.0", "3 at 3.0"]
    expect(clock.now) == 7
  }

  func test_manualClock_sameTime() {
    // given: a manual clock with work scheduled for the same time
    let clock = ManualClock()
    var ran: [String] = []
    _ = clock.schedule(after: 1) { ran.append("first") }
    _ = clock.schedule(after: 1) { ran.append("second") }

    // when: move the time to it
    clock.advance(by: 1)

    // then: the work runs in the order that it was scheduled
    expect(ran) == ["first", "second"]
  }

  func test_manualClock_workScheduledDuringAMove() {
    // given: a manual clock with work that schedules more work
    let clock = ManualClock()
    var ran: [String] = []
    _ = clock.schedule(after: 1) {
      ran.append("first at \(clock.now)")
      _ = clock.schedule(after: 2) { ran.append("inner at \(clock.now)") }
      _ = clock.schedule(after: 5) { ran.append("late at \(clock.now)") }
    }
    _ = clock.schedule(after: 4) { ran.append("outer at \(clock.now)") }

    // when: move the time past the inner work's time, which counts from the time of the work that scheduled it
    clock.advance(by: 4)

    // then: the inner work ran in the move, in the order of the times
    expect(ran) == ["first at 1.0", "inner at 3.0", "outer at 4.0"]
  }

  func test_manualClock_cancel() {
    // given: a manual clock with scheduled work
    let clock = ManualClock()
    var ran: [String] = []
    let cancelled = clock.schedule(after: 1) { ran.append("cancelled") }
    let kept = clock.schedule(after: 1) { ran.append("kept") }

    // when: cancel one work, then move the time to both
    cancelled.cancel()
    clock.advance(by: 1)

    // then: only the other work runs
    expect(ran) == ["kept"]

    // when: cancel the work that ran
    kept.cancel()

    // then: nothing changes
    expect(ran) == ["kept"]
  }

  func test_manualClock_noDelay() {
    // given: a manual clock at a later time, with work scheduled without a delay and with a negative one
    let clock = ManualClock()
    clock.advance(by: 2)
    var ran: [String] = []
    _ = clock.schedule(after: 0) { ran.append("zero at \(clock.now)") }
    _ = clock.schedule(after: -1) { ran.append("negative at \(clock.now)") }

    // then: the work doesn't run at once, as a block on the main queue doesn't
    expect(ran) == []

    // when: move the time by nothing
    clock.advance(by: 0)

    // then: the work runs, the one for the earlier time first, and the time doesn't go back
    expect(ran) == ["negative at 2.0", "zero at 2.0"]
    expect(clock.now) == 2
  }

  func test_manualClock_advanceToNextWork() {
    // given: a manual clock with work for three times, two of them the same, one of which schedules more work, and
    // with cancelled work
    let clock = ManualClock()
    var ran: [String] = []
    _ = clock.schedule(after: 3) { ran.append("3 at \(clock.now)") }
    _ = clock.schedule(after: 1) {
      ran.append("1 at \(clock.now)")
      _ = clock.schedule(after: 1) { ran.append("inner at \(clock.now)") }
    }
    _ = clock.schedule(after: 3) { ran.append("3 again at \(clock.now)") }
    clock.schedule(after: 2.5) { ran.append("cancelled") }.cancel()
    expect(clock.hasScheduledWork) == true

    // when: move the time to the next work, until there's none
    var steps: [[String]] = []
    while clock.advanceToNextWork() {
      steps.append(ran)
      ran = []
    }

    // then: each move runs one work at its time: the soonest, and for the same time, the one scheduled first
    expect(steps) == [["1 at 1.0"], ["inner at 2.0"], ["3 at 3.0"], ["3 again at 3.0"]]
    expect(clock.now) == 3
    expect(clock.hasScheduledWork) == false

    // when: move the time to the next work again
    let moved = clock.advanceToNextWork()

    // then: nothing runs, and the time stays
    expect(moved) == false
    expect(ran) == []
    expect(clock.now) == 3
  }
}
