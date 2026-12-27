//
//  AnimationPlaybackTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/25/26.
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

import ChouTiTest

@_spi(Private) @testable import ComposeUI

class AnimationPlaybackTests: XCTestCase {

  func test_isOver() {
    // given: an animation from 10 to 11 with updates to it
    func isOver(at time: TimeInterval, _ update: (CABasicAnimation) -> Void = { _ in }) -> Bool {
      let animation = CABasicAnimation(keyPath: "opacity")
      animation.beginTime = 10
      animation.duration = 1
      update(animation)
      return AnimationPlayback(animation, commitTime: 100).isOver(at: time)
    }

    // then: it's over once it has ended, not while it waits to begin without showing
    expect(isOver(at: 9)) == false
    expect(isOver(at: 10.5)) == false
    expect(isOver(at: 11)) == true

    // then: one that keeps showing its end isn't over, nor is one that repeats or is paused
    let isKeptOver = isOver(at: 12) {
      $0.isRemovedOnCompletion = false
      $0.fillMode = .forwards
    }
    expect(isKeptOver) == false
    expect(isOver(at: 12) { $0.repeatCount = .infinity }) == false
    expect(isOver(at: 12) { $0.speed = 0 }) == false
  }

  func test_beginTime() {
    // given: an animation with a begin time, one without, one that UIKit delays from the commit, and one that was
    // committed on a layer paused at zero
    let absolute = animation()
    let uncommitted = animation { $0.beginTime = 0 }
    let delayed = animation {
      $0.beginTime = 0.5
      $0.setValue("relative", forKey: "beginTimeMode")
    }

    let committedAtZero = animation {
      $0.beginTime = 0
      $0.setValue("absolute", forKey: "beginTimeMode")
    }

    // then: an animation that isn't committed yet begins at the commit, or its delay after it
    expect(AnimationPlayback(absolute, commitTime: 100).beginTime) == 10
    expect(AnimationPlayback(uncommitted, commitTime: 100).beginTime) == 100
    expect(AnimationPlayback(delayed, commitTime: 100).beginTime) == 100.5
    expect(AnimationPlayback(delayed, commitTime: 100).settleTime) == 102.5
    expect(AnimationPlayback(committedAtZero, commitTime: 100).beginTime) == 0
  }

  func test_settleTime() {
    func settleTime(_ configure: (CABasicAnimation) -> Void) -> TimeInterval {
      AnimationPlayback(animation(configure), commitTime: 100).settleTime
    }

    // then: it's the end, with the speed, whichever way it plays, and the repeats
    expect(settleTime { _ in }) == 12
    expect(settleTime { $0.speed = 2 }) == 11
    expect(settleTime { $0.speed = -2 }) == 11
    expect(settleTime { $0.timeOffset = 1 }) == 12
    expect(settleTime { $0.repeatCount = 1.5 }) == 13
    expect(settleTime { $0.repeatDuration = 5 }) == 15
    expect(settleTime { $0.autoreverses = true }) == 14

    // then: it's the begin for an animation that is paused or has no duration, and never for one that never ends
    expect(settleTime { $0.speed = 0 }) == 10
    expect(settleTime { $0.duration = 0 }) == 10
    expect(settleTime { $0.repeatCount = .infinity }) == .infinity
    expect(settleTime { $0.repeatCount = .greatestFiniteMagnitude }) == .infinity
    expect(settleTime {
      $0.duration = 0.25
      $0.repeatCount = .greatestFiniteMagnitude
    }) == .infinity
    expect(settleTime { $0.duration = .infinity }) == .infinity
  }

  func test_playsOnce() {
    func playsOnce(_ configure: (CABasicAnimation) -> Void) -> Bool {
      AnimationPlayback(animation(configure), commitTime: 100).playsOnce
    }

    // then: an animation with a time offset, repeats, a way back or a negative speed doesn't
    expect(playsOnce { $0.speed = 2 }) == true
    expect(playsOnce { $0.timeOffset = 1 }) == false
    expect(playsOnce { $0.repeatCount = 2 }) == false
    expect(playsOnce { $0.repeatDuration = 3 }) == false
    expect(playsOnce { $0.autoreverses = true }) == false
    expect(playsOnce { $0.speed = -1 }) == false
  }

  func test_progress_fills() {
    func progress(fillMode: CAMediaTimingFillMode, isRemovedOnCompletion: Bool = false) -> [Double?] {
      let playback = AnimationPlayback(animation {
        $0.fillMode = fillMode
        $0.isRemovedOnCompletion = isRemovedOnCompletion
      }, commitTime: 100)
      return [9, 10, 11, 12, 100].map { playback.progress(at: $0) }
    }

    // then: the animation shows before it begins and after it ends only with a fill, and after it ends only when it's kept
    expect(progress(fillMode: .removed)) == [nil, 0, 0.5, nil, nil]
    expect(progress(fillMode: .backwards)) == [0, 0, 0.5, nil, nil]
    expect(progress(fillMode: .forwards)) == [nil, 0, 0.5, 1, 1]
    expect(progress(fillMode: .both)) == [0, 0, 0.5, 1, 1]
    expect(progress(fillMode: .both, isRemovedOnCompletion: true)) == [0, 0, 0.5, nil, nil]
  }

  func test_progress_withoutADuration_isAtTheEnd() {
    // given: a kept animation without a duration
    let playback = AnimationPlayback(animation { $0.duration = 0 }, commitTime: 100)

    // then: it's at its start before it begins, and at its end from then on
    expect(playback.progress(at: 9)) == 0
    expect(playback.progress(at: 10)) == 1
    expect(playback.progress(at: 11)) == 1
  }

  func test_progress_withoutADurationAndPaused() {
    // given: a kept animation without a duration or a speed
    let playback = AnimationPlayback(animation {
      $0.duration = 0
      $0.speed = 0
    }, commitTime: 100)

    // then: it's at its end from its begin on, by the time and by the time from the begin
    expect(playback.progress(at: 10)) == 1
    expect(playback.progress(sinceBegin: 0)) == 1
  }

  func test_progress_atTheSettleTime() {
    // given: a removed animation whose time from its begin to its settle time rounds to less than its duration
    let playback = AnimationPlayback(animation {
      $0.duration = 0.1
      $0.isRemovedOnCompletion = true
    }, commitTime: 100)
    expect(playback.settleTime - playback.beginTime) < 0.1

    // then: it has ended
    expect(playback.progress(at: playback.settleTime) == nil) == true
  }

  func test_progress_repeatDurationOfAnEndlessSpring() {
    // given: a kept spring without damping, which never settles, that ends after a second
    let spring = CASpringAnimation(keyPath: "opacity")
    spring.damping = 0
    spring.duration = spring.settlingDuration
    spring.repeatDuration = 1
    spring.beginTime = 10
    spring.fillMode = .both
    spring.isRemovedOnCompletion = false
    let playback = AnimationPlayback(spring, commitTime: 100)

    // then: it plays its start, and stays where it ends
    for (time, elapsed) in [(9.0, 0.0), (10, 0), (10.25, 0.25), (11, 1), (20, 1)] {
      expect(playback.progress(at: time) ?? -1, "\(time)").to(beApproximatelyEqual(to: 1 - cos(10 * elapsed), within: 1e-6))
    }
  }

  func test_progress_endOfTheLastCycle() {
    // then: repeats whose number rounds to a bit more or less than a whole one end at the end of the last cycle
    for (duration, repeatDuration) in [(0.1, 0.1 * 3), (0.1, 0.7), (0.2, 0.6)] {
      let playback = AnimationPlayback(animation {
        $0.duration = duration
        $0.repeatDuration = repeatDuration
      }, commitTime: 100)
      expect(playback.progress(at: 20) ?? 0, "\(repeatDuration) of \(duration)").to(beApproximatelyEqual(to: 1, within: 1e-9))
    }
  }

  func test_groupTime() {
    func groupTime(at time: TimeInterval, _ configure: (CABasicAnimation) -> Void = { _ in }) -> TimeInterval? {
      AnimationPlayback(animation(configure), commitTime: 100).groupTime(at: time)
    }

    // then: it's the time from the start, with the speed and the repeats, while the group shows
    expect(groupTime(at: 9) { $0.fillMode = .removed } == nil) == true
    expect(groupTime(at: 10)) == 0
    expect(groupTime(at: 11)) == 1
    expect(groupTime(at: 10.5) { $0.speed = 2 }) == 1
    expect(groupTime(at: 12.5) { $0.repeatCount = 2 }) == 0.5

    // then: it goes past the ends of the group with a timing function that does
    let timingFunction = CAMediaTimingFunction(controlPoints: 0.5, -1, 0.5, 2)
    expect(try unwrap(groupTime(at: 10.4) { $0.timingFunction = timingFunction })) < 0
    expect(try unwrap(groupTime(at: 11.6) { $0.timingFunction = timingFunction })) > 2

    // then: a kept group that has ended is right before its end, or right after its start when it ends there
    expect(groupTime(at: 20)).to(beApproximatelyEqual(to: 2 - 1e-6, within: 1e-9))
    expect(groupTime(at: 20) { $0.autoreverses = true }).to(beApproximatelyEqual(to: 1e-6, within: 1e-9))

    // then: an endless group has none
    expect(groupTime(at: 11) { $0.duration = .infinity } == nil) == true
  }

  func test_inGroup() {
    // given: an animation in a group, without a begin time, which fills after its end and isn't kept
    let playback = AnimationPlayback(inGroup: animation {
      $0.beginTime = 0
      $0.fillMode = .forwards
      $0.isRemovedOnCompletion = true
    })

    // then: it begins with the group, and shows after its end
    expect(playback.progress(at: 0)) == 0
    expect(playback.progress(at: 1)) == 0.5
    expect(playback.progress(at: 3)) == 1
  }

  func test_progressRate() {
    func rate(at time: TimeInterval, _ configure: (CABasicAnimation) -> Void = { _ in }) -> Double {
      let playback = AnimationPlayback(animation(configure), commitTime: 100)
      return playback.progressRate(at: time, progress: playback.progress(at: time) ?? 0, samplingInterval: 0.1)
    }

    // then: it's the change per second, also when the animation began less than an interval ago
    expect(rate(at: 11)).to(beApproximatelyEqual(to: 0.5, within: 1e-9))
    expect(rate(at: 10.05)).to(beApproximatelyEqual(to: 0.5, within: 1e-9))
    expect(rate(at: 10.5) { $0.speed = 2 }).to(beApproximatelyEqual(to: 1, within: 1e-9))

    // then: an animation that hasn't begun, just began, has ended or repeats is at rest
    expect(rate(at: 9)) == 0
    expect(rate(at: 10)) == 0
    expect(rate(at: 10 + 1e-7)) == 0
    expect(rate(at: 13)) == 0
    expect(rate(at: 11) { $0.repeatCount = 2 }) == 0
  }

  #if canImport(AppKit)
  func test_progress_matchesWhatRenders() throws {
    let configurations: [(name: String, configure: (CABasicAnimation) -> Void)] = [
      ("plain", { _ in }),
      ("eased", { $0.timingFunction = CAMediaTimingFunction(name: .easeIn) }),
      ("twice as fast", { $0.speed = 2 }),
      ("backwards", { $0.speed = -1 }),
      ("backwards with repeats and an offset", {
        $0.speed = -0.5
        $0.repeatCount = 2
        $0.timeOffset = 0.7
      }),
      ("paused", {
        $0.speed = 0
        $0.timeOffset = 0.6
      }),
      ("offset", { $0.timeOffset = 0.6 }),
      ("negative offset", { $0.timeOffset = -0.6 }),
      ("offset past the duration", { $0.timeOffset = 2.6 }),
      ("repeats", { $0.repeatCount = 2 }),
      ("half a repeat", { $0.repeatCount = 1.5 }),
      ("less than once", { $0.repeatCount = 0.5 }),
      ("repeats forever", { $0.repeatCount = .infinity }),
      ("repeat duration", { $0.repeatDuration = 3 }),
      ("repeat duration, twice as fast", {
        $0.repeatDuration = 3
        $0.speed = 2
      }),
      ("autoreverses", { $0.autoreverses = true }),
      ("autoreverses, eased", {
        $0.autoreverses = true
        $0.timingFunction = CAMediaTimingFunction(name: .easeIn)
      }),
      ("autoreverses with repeats", {
        $0.autoreverses = true
        $0.repeatCount = 1.5
      }),
      ("autoreverses with an offset", {
        $0.autoreverses = true
        $0.timeOffset = 1
      }),
    ]
    for (name, configure) in configurations {
      for fillMode in [CAMediaTimingFillMode.removed, .both] {
        // given: a rendered white layer at 0.5, with an opacity animation from 0 to 1 over two seconds from 10
        let renderer = try PausedLayerRenderer(time: 9)
        let layer = renderer.layer
        layer.disableActions(for: "opacity") {
          layer.opacity = 0.5
        }
        let animation = animation {
          $0.fillMode = fillMode
          configure($0)
        }
        layer.add(animation, forKey: "opacity")
        let playback = AnimationPlayback(animation, commitTime: 100)

        for time in [9.5, 10, 10.3, 11.1, 11.8, 12.3, 13.1, 13.8, 14.6, 17.1] {
          // when: moving the timeline
          renderer.move(to: time)

          // then: the opacity that renders is the progress, or the layer's own while the animation doesn't show
          expect(renderer.renderedOpacity(), "\(name), \(fillMode.rawValue) at \(time)")
            .to(beApproximatelyEqual(to: playback.progress(at: time) ?? 0.5, within: 0.01))
        }
      }
    }
  }
  #endif

  /// A kept animation of the opacity from 0 to 1 over two seconds from 10, with a fill on both sides.
  ///
  /// - Parameter configure: Changes the animation.
  /// - Returns: The animation.
  private func animation(_ configure: (CABasicAnimation) -> Void = { _ in }) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0.0
    animation.toValue = 1.0
    animation.beginTime = 10
    animation.duration = 2
    animation.fillMode = .both
    animation.isRemovedOnCompletion = false
    configure(animation)
    return animation
  }
}
