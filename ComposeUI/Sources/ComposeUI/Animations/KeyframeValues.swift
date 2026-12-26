//
//  KeyframeValues.swift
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

/// The values of a keyframe animation, read once, and the two of them that the animation is between over time.
///
/// The keyframes are looked up as Core Animation looks them up. The linear mode shows between two values, each at its key
/// time, and the discrete mode shows each value from its key time to the next one, which takes one more key time than
/// values. Without key times, the values are spread evenly.
///
/// A timing function with control points that aren't finite isn't supported, for the animation or for a keyframe: what it
/// shows isn't defined and can be no number, and the lookup only makes sure not to trap.
struct KeyframeValues {

  /// The values. An animation without values shows nothing, and one with a single value shows it all the time.
  let values: [Any]

  private let keyTimes: [NSNumber]?
  private let timingFunctions: [CAMediaTimingFunction]?
  private let isDiscrete: Bool

  /// Reads the values of an animation.
  ///
  /// - Parameter animation: The animation.
  /// - Returns: `nil` for an animation that isn't evaluated: along a path, which replaces the values, or in a paced or
  ///   cubic mode.
  init?(_ animation: CAKeyframeAnimation) {
    switch animation.calculationMode {
    case .linear:
      isDiscrete = false
    case .discrete:
      isDiscrete = true
    default:
      return nil
    }
    guard animation.path == nil else {
      return nil
    }
    values = animation.values ?? []
    keyTimes = animation.keyTimes
    timingFunctions = animation.timingFunctions
  }

  /// The two values that the animation is between at a progress of its own timing, and the progress between them.
  ///
  /// - Parameter time: The progress, which is the time that the keyframes are looked up at, from 0 to 1. Where the timing
  ///   function goes past that, the animation shows its first or its last value, unlike a basic animation, which goes past
  ///   its values.
  /// - Returns: The values, which are one value twice in the discrete mode. `nil` when it isn't evaluated: for key times
  ///   that aren't as many as the mode takes, from 0 to 1, and from the end on with several keyframes there.
  func interval(at time: Double) -> (from: Any, to: Any, progress: Double)? {
    guard values.count != 1 else {
      // `presentation()` leaves such an animation out, but it shows on screen, whatever its key times
      return (values[0], values[0], 0)
    }

    let intervalCount = isDiscrete ? values.count : values.count - 1
    var index: Int
    var progress: Double
    if let keyTimes {
      guard keyTimes.count == intervalCount + 1, keyTimes[0].doubleValue == 0, keyTimes[intervalCount].doubleValue == 1 else {
        return nil
      }
      // with several keyframes at 1, what Core Animation shows from 1 on depends on the timing function and on whether
      // the animation has ended: the first of them, the last of them, or no number at all
      guard time < 1 || keyTimes[intervalCount - 1].doubleValue < 1 else {
        return nil
      }
      // the interval is the first one that ends after the time, or the last one, so keyframes with the same key time
      // jump from one value to the next, and the last of them shows at that time. the key times are taken to be in
      // order, as Core Animation requires, since checking that takes a pass over them all on every read, and they're
      // searched from the first instead of by halves, since an animation usually has a few
      index = 0
      while index < intervalCount - 1, time >= keyTimes[index + 1].doubleValue {
        index += 1
      }
      let start = keyTimes[index].doubleValue
      let end = keyTimes[index + 1].doubleValue
      // only a time below 0 finds an interval with no length, the first one with several keyframes at 0, where the
      // division gives negative infinity, which shows the first value
      progress = min(max((time - start) / (end - start), 0), 1)
    } else {
      // the time is brought within 0 to 1 before it's scaled, since a timing function can put it beyond what an index
      // can hold, or give no number, which isn't above 0, and converting either to an index would trap
      let position = (time > 0 ? min(time, 1) : 0) * Double(intervalCount)
      index = min(Int(position), intervalCount - 1)
      progress = position - Double(index)
    }

    if isDiscrete {
      return (values[index], values[index], 0)
    } else {
      // a keyframe's timing function paces the interval to the next keyframe, and goes past the two values where it
      // goes past 0 or 1. an interval without one is linear
      if let timingFunctions, index < timingFunctions.count {
        progress = AnimationCurve(timingFunction: timingFunctions[index]).progress(atFraction: progress)
      }
      return (values[index], values[index + 1], progress)
    }
  }
}
