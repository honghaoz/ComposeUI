//
//  AnimationPlayback.swift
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

/// The playback of an animation on its layer's timeline, read from the animation once: when it begins and settles, and
/// how far along it is at any time, past or future, with its speed, time offset, repeats and fills.
@_spi(Private)
public struct AnimationPlayback {

  /// The time the animation begins at, in its layer's time space.
  public let beginTime: TimeInterval

  /// The time after which the animation shows the same: its end, or its begin when it's paused. Infinite for an animation
  /// that never ends.
  public let settleTime: TimeInterval

  /// Whether the animation plays its duration once, forwards from its start, without a time offset, repeats or a way back.
  var playsOnce: Bool {
    cycleCount == 1 && cycleOffset == 0 && speed >= 0
  }

  private let curve: AnimationCurve
  private let speed: Double

  /// The time from the begin to the end, infinite for an animation that never ends.
  private let runningTime: TimeInterval

  /// How many times the animation plays its duration, where each way of an autoreversing one counts.
  private let cycleCount: Double

  /// The time offset, in cycles.
  private let cycleOffset: Double

  private let autoreverses: Bool
  private let showsBeforeBegin: Bool
  private let showsAfterEnd: Bool

  /// Reads the playback of an animation.
  ///
  /// - Parameters:
  ///   - animation: The animation.
  ///   - commitTime: The time of the commit, in the layer's time space, which an animation that isn't committed yet
  ///     begins at, or after with a delay.
  public init(_ animation: CAAnimation, commitTime: TimeInterval) {
    self.init(animation, beginTime: animation.beginTime(committedAt: commitTime), isInGroup: false)
  }

  /// Reads the playback of an animation in a group, which plays in the group's time, see `groupTime(at:)`.
  ///
  /// - Parameter animation: The animation.
  init(inGroup animation: CAAnimation) {
    self.init(animation, beginTime: animation.beginTime, isInGroup: true)
  }

  private init(_ animation: CAAnimation, beginTime: TimeInterval, isInGroup: Bool) {
    curve = AnimationCurve(animation)
    self.beginTime = beginTime
    speed = Double(animation.speed)
    autoreverses = animation.autoreverses
    // the fill modes are compared as objects, since `==` bridges both to strings every time
    let fillMode = animation.fillMode as AnyObject
    let fillsBothSides = fillMode.isEqual(Constants.bothFillMode)
    showsBeforeBegin = fillsBothSides || fillMode.isEqual(Constants.backwardsFillMode)
    // Core Animation removes an animation once it ends, whatever its fill, unless it's kept or in a group
    showsAfterEnd = (fillsBothSides || fillMode.isEqual(Constants.forwardsFillMode)) && (isInGroup || !animation.isRemovedOnCompletion)

    let duration = curve.duration
    guard duration > 0 else {
      cycleCount = 0
      cycleOffset = 0
      runningTime = 0
      settleTime = beginTime
      return
    }
    cycleOffset = animation.timeOffset / duration
    let repeatDuration = animation.repeatDuration
    if repeatDuration > 0 {
      cycleCount = repeatDuration / duration
    } else {
      let repeatCount = animation.repeatCount
      cycleCount = (repeatCount > 0 ? Double(repeatCount) : 1) * (autoreverses ? 2 : 1)
    }
    let playedTime = repeatDuration > 0 ? repeatDuration : duration * cycleCount
    // a repeat count that is forever makes a short duration less than forever, so the count is checked too
    if speed == 0 || CAAnimation.neverFinishes(duration: playedTime) || cycleCount >= Double(Float.greatestFiniteMagnitude) {
      runningTime = .infinity
    } else {
      runningTime = playedTime / abs(speed)
    }
    settleTime = speed == 0 ? beginTime : beginTime + runningTime
  }

  /// Whether the animation shows nothing from a time on. Core Animation removes such an animation, but it can stay on its
  /// layer until a commit.
  ///
  /// - Parameter time: The time, in the layer's time space.
  /// - Returns: `false` for an animation that still shows, or will.
  func isOver(at time: TimeInterval) -> Bool {
    settleTime <= time && progress(at: time) == nil
  }

  /// The animation's progress from its first value (0) to its last (1) at a time, see `AnimationCurve`.
  ///
  /// - Parameter time: The time, in the layer's time space.
  /// - Returns: The progress, or `nil` while the animation doesn't show: before it begins or after it ends, without a
  ///   fill.
  public func progress(at time: TimeInterval) -> Double? {
    progress(sinceBegin: time - beginTime, hasEnded: hasEnded(at: time))
  }

  /// The animation's progress at a time from its begin, see `progress(at:)`.
  ///
  /// A time from the begin is exact, unlike one in the layer's time space, which rounds at the magnitude of a media time.
  ///
  /// - Parameter elapsed: The time since the animation began, negative before it begins.
  /// - Returns: The progress, or `nil` while the animation doesn't show.
  func progress(sinceBegin elapsed: TimeInterval) -> Double? {
    progress(sinceBegin: elapsed, hasEnded: elapsed >= runningTime)
  }

  private func progress(sinceBegin elapsed: TimeInterval, hasEnded: Bool) -> Double? {
    guard hasEnded ? showsAfterEnd : elapsed >= 0 || showsBeforeBegin else {
      return nil
    }
    guard curve.duration > 0 else {
      return hasEnded ? 1 : 0
    }

    // an animation that has ended shows right before its end, not the start of a next cycle or a next discrete value. the
    // tolerance is a part of less than one cycle, which a repeat duration can end the animation after
    let tolerance = Constants.cycleTolerance * min(cycleCount, 1)
    let playedCycles = min(max(elapsed, 0) * abs(speed) / curve.duration, cycleCount - tolerance)
    // the time offset moves what shows, not when the animation begins and ends, so it can show a later cycle. a negative
    // speed plays the cycles backwards from there
    let position = cycleOffset + (speed < 0 ? -playedCycles : playedCycles)
    let cycle = position.rounded(.down)
    var fraction = position - cycle
    if hasEnded {
      // the end of a cycle is exact
      if fraction < 2 * tolerance {
        fraction = 0
      } else if fraction > 1 - 2 * tolerance {
        fraction = 1
      }
    }
    let isReversed = autoreverses && cycle.truncatingRemainder(dividingBy: 2) != 0
    return curve.progress(atFraction: isReversed ? 1 - fraction : fraction)
  }

  /// The rate of the progress at a time: its change over an interval back from the time, or since the animation began
  /// when that's later.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - progress: The progress at the time.
  ///   - samplingInterval: The interval, in seconds.
  /// - Returns: The rate per second, or zero for an animation that isn't in flight, that began less than the shortest
  ///   interval ago, see `Constants`, or that doesn't play once, whose progress jumps at each repeat.
  func progressRate(at time: TimeInterval, progress: Double, samplingInterval: TimeInterval) -> Double {
    guard playsOnce, time < settleTime else {
      return 0
    }
    // the interval doesn't reach back before the animation began, when it held its start or didn't show, which isn't its
    // motion. an animation that hasn't begun has no interval, and one that waits for the commit begins at the time, so
    // both are at rest
    let elapsed = time - beginTime
    let interval = min(samplingInterval, elapsed)
    guard interval >= Constants.minimumRateSamplingInterval, let earlierProgress = self.progress(sinceBegin: elapsed - interval) else {
      return 0
    }
    return (progress - earlierProgress) / interval
  }

  /// The time that a group's animations show at a time, from the group's start. It goes past the group's ends where its
  /// timing function does.
  ///
  /// - Parameter time: The time, in the layer's time space.
  /// - Returns: The time, or `nil` while the group doesn't show, or for a group with an endless duration, whose animations
  ///   Core Animation doesn't show.
  func groupTime(at time: TimeInterval) -> TimeInterval? {
    guard curve.duration.isFinite, let progress = progress(at: time) else {
      return nil
    }
    let groupTime = progress * curve.duration
    guard hasEnded(at: time) else {
      return groupTime
    }
    // a group that has ended shows right before its end, so an animation that ends with it still shows
    return min(max(groupTime, Constants.groupEndTolerance), curve.duration - Constants.groupEndTolerance)
  }

  /// Whether the animation has ended at a time.
  ///
  /// It's told by the settle time, since the time from the begin can round to before the end.
  private func hasEnded(at time: TimeInterval) -> Bool {
    runningTime.isFinite && time >= settleTime
  }

  // MARK: - Constants

  private enum Constants {

    /// The time from what an ended animation shows to its end, in cycles, too short to be seen.
    static let cycleTolerance = 1e-9

    static let backwardsFillMode = CAMediaTimingFillMode.backwards as AnyObject
    static let forwardsFillMode = CAMediaTimingFillMode.forwards as AnyObject
    static let bothFillMode = CAMediaTimingFillMode.both as AnyObject

    /// The shortest time since an animation began that the rate of its progress is measured over. A microsecond is
    /// hundreds of times the resolution of a media time or more, so the time is told from a rounding error, and less
    /// than a thousandth of a frame, so an animation that began more recently has barely moved, and counts as at its
    /// start.
    static let minimumRateSamplingInterval: TimeInterval = 1e-6

    /// The time from the last that a group shows of its animations to its end, too short to be seen.
    static let groupEndTolerance: TimeInterval = 1e-6
  }
}
