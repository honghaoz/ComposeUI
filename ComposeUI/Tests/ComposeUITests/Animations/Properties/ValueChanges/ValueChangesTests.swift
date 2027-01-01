//
//  ValueChangesTests.swift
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

import ChouTiTest

@_spi(Private) @testable import ComposeUI

class ValueChangesTests: XCTestCase {

  // MARK: - Reading Animations

  func test_init_additiveAnimation() throws {
    // given: an additive animation that is a quarter through
    let animation = animation(from: -0.8, to: 0, beginTime: 99.75, isAdditive: true)

    // when: reading its changes
    let changes = try ValueChanges(animation, modelValue: number(1), at: 100).unwrap()

    // then: it's one change of its offset
    expect(changes.changes.map(\.offset.components.x)) == [-0.8]
    expect(changes.changes.map(\.timing.beginTime)) == [99.75]
  }

  func test_init_animationToTheModelValue() throws {
    // given: animations that aren't additive and end at the model value of 0.8, a `Float` in the layer, with a to value
    // and without one
    let modelValue = Double(Float(0.8))
    for to in [0.8, nil] {
      // when: reading the changes
      let changes = try ValueChanges(animation(from: 0.2, to: to, beginTime: 99.5), modelValue: number(modelValue), at: 100).unwrap()

      // then: it's one change from the from value to the model value
      expect(changes.changes.count) == 1
      expect(changes.changes[0].offset.components.x) == 0.2 - modelValue
    }
  }

  func test_init_landedAnimation_hasNoChanges() {
    // given: an animation that has ended and is still on its layer
    let animation = animation(from: -1, to: 0, beginTime: 98, isAdditive: true)

    // then: it shows no change
    expect(ValueChanges(animation, modelValue: number(1), at: 100)?.changes.isEmpty) == true
  }

  func test_init_animationThatIsNoChange() {
    let additive = { (update: (CABasicAnimation) -> Void) in
      let animation = self.animation(from: -1, to: 0, beginTime: 99.5, isAdditive: true)
      update(animation)
      return animation
    }
    let spring = CABasicAnimation.makeAnimation(.spring(dampingRatio: 0, response: 0.5))
    spring.fromValue = -1.0
    spring.toValue = 0.0
    spring.isAdditive = true
    spring.beginTime = 99.5
    let keyframes = CAKeyframeAnimation(keyPath: "opacity")
    keyframes.values = [0.0, 1.0]
    keyframes.duration = 1

    // given: animations that don't show a change that finishes at the model value of 1
    let animations: [(name: String, animation: CAPropertyAnimation)] = [
      ("keyframes", keyframes),
      ("a spring that never settles", spring),
      ("a repeating one", additive { $0.repeatCount = 2 }),
      ("a paused one", additive { $0.speed = 0 }),
      ("one without a from value", additive { $0.fromValue = nil }),
      ("one with a by value", additive { $0.byValue = 1.0 }),
      ("one that shows nothing until it begins", additive {
        $0.beginTime = 101
        $0.fillMode = .removed
      }),
      ("an additive one that ends at an offset", additive { $0.toValue = 0.5 }),
      ("one that ends at another value", animation(from: 0, to: 0.5, beginTime: 99.5)),
      ("one of another kind of value", additive { $0.fromValue = CGPoint.zero }),
    ]

    for testCase in animations {
      // then: it has no changes to read
      expect(ValueChanges(testCase.animation, modelValue: number(1), at: 100) == nil, testCase.name) == true
    }
  }

  func test_init_severalAnimations_areInTheOrderTheyBegin() throws {
    // given: an additive animation, and one that isn't, which begins after it and so covers it
    let covered = KeyPathAnimation.direct(animation(from: -0.5, to: 0, beginTime: 99.4, isAdditive: true))
    let covering = KeyPathAnimation.direct(animation(from: 0.2, to: 1, beginTime: 99.5))
    let added = KeyPathAnimation.direct(animation(from: -0.1, to: 0, beginTime: 99.6, isAdditive: true))

    // when: reading the changes, whatever the animations' order
    let changes = try ValueChanges([added, covering, covered], modelValue: number(1), at: 100).unwrap()

    // then: the covered animation is left out, and the later one adds to the covering one
    expect(changes.changes.map(\.timing.beginTime)) == [99.5, 99.6]
    expect(changes.changes.map(\.offset.components.x)) == [-0.8, -0.1]
  }

  func test_init_severalAnimations_withOneThatIsNoChange() {
    // given: an additive animation, and a group that changes the property
    let additive = KeyPathAnimation.direct(animation(from: -0.5, to: 0, beginTime: 99.4, isAdditive: true))
    let group = CAAnimationGroup()
    group.duration = 1
    group.beginTime = 99.5

    // then: there are no changes to read
    expect(ValueChanges([additive, .indirect(group)], modelValue: number(1), at: 100) == nil) == true
  }

  func test_init_severalAnimations_withEndedOnes() throws {
    // given: an additive animation, and ones that show no change but have ended, still on the layer
    let additive = KeyPathAnimation.direct(animation(from: -0.5, to: 0, beginTime: 99.4, isAdditive: true))
    let endedElsewhere = KeyPathAnimation.direct(animation(from: 0, to: 0.5, beginTime: 98))
    let endedGroup = CAAnimationGroup()
    endedGroup.duration = 1
    endedGroup.beginTime = 98

    // then: only the running one is read
    let changes = try ValueChanges([endedElsewhere, .indirect(endedGroup), additive], modelValue: number(1), at: 100).unwrap()
    expect(changes.changes.map(\.timing.beginTime)) == [99.4]

    // given: one that repeats, past its first cycle
    let repeating = animation(from: -1, to: 0, beginTime: 98.5, isAdditive: true)
    repeating.repeatCount = 3

    // then: it hasn't ended, so there are no changes to read
    expect(ValueChanges([additive, .direct(repeating)], modelValue: number(1), at: 100) == nil) == true
  }

  func test_init_ofAnAnimationMadeNow_leavesOutAValueSetSince() throws {
    for (isNew, now, offset) in [(true, 100, 0.3), (true, 100.5, -0.3), (false, 100, -0.3)] as [(Bool, TimeInterval, Double)] {
      // given: an animation made at 100, of a change to 0.8 that is made then or earlier
      var change = change(-0.3, beginTime: 100)
      change.isNew = isNew
      let animation = ValueChangesAnimation(ValueChanges([change]), ofKeyPath: "opacity", landingValue: number(0.8), at: 100)

      // when: reading its changes over a model value of 0.2, at once and later
      let changes = try ValueChanges(animation, modelValue: number(0.2), at: now).unwrap()

      // then: a new change still starts from 0.5 at once, and it moves along with the model value once the layer showed it
      expect(changes.changes[0].offset.components.x, "\(isNew) \(now)").to(beApproximatelyEqual(to: offset, within: 1e-9))
      expect(changes.changes[0].isNew, "\(isNew) \(now)") == (isNew && now == 100)
    }
  }

  func test_init_withALandedChangeThatEndedOthers_dropsThemToo() throws {
    // given: an animation of a long change, a short one that ends it, and one after them
    let ending = change(1, beginTime: 100, endsOthers: true)
    let changes = ValueChanges([change(-1, beginTime: 99, duration: 10), ending, change(-1, beginTime: 100.5, duration: 2)])
    let animation = ValueChangesAnimation(changes, ofKeyPath: "opacity", landingValue: number(1), at: 100.5)

    // then: they're all there until the short one lands, and then only the last one
    expect(try ValueChanges(animation, modelValue: number(1), at: 100.9).unwrap().changes.count) == 3
    expect(try ValueChanges(animation, modelValue: number(1), at: 101.1).unwrap().changes.map(\.timing.beginTime)) == [100.5]
  }

  // MARK: - Changes That End Others

  func test_sum_changeThatEndsOthers_takesThemAlong() {
    // given: a change of 10 seconds, halfway, and one of a second that begins now and ends it
    let ending = change(0.5, beginTime: 100, endsOthers: true)
    let changes = ValueChanges([change(-1, beginTime: 95, duration: 10), ending])

    // then: they last as long as the short one, whose curve takes what's left of both away
    expect(changes.remainingTime(at: 100)) == 1
    let sum = { changes.sum(at: $0, now: 100, zero: self.number(0)).components.x }
    expect(sum(0)) == 0
    expect(sum(0.25)).to(beApproximatelyEqual(to: (0.5 - 0.475) * 0.75, within: 1e-9))
    expect(sum(0.5)).to(beApproximatelyEqual(to: (0.5 - 0.45) * 0.5, within: 1e-9))
    expect(sum(1)) == 0
  }

  // MARK: - Folding

  func test_foldWaiting() {
    // given: a running change, one that begins now and one that begins later
    var changes = ValueChanges([change(-1, beginTime: 99.5), change(0.3, beginTime: 100), change(0.2, beginTime: 101)])

    // when: folding the ones that haven't begun to move
    let offset = changes.foldWaiting(at: 100, zero: number(0))

    // then: the running one is left, and the others give all of theirs
    expect(changes.changes.map(\.offset.components.x)) == [-1]
    expect(offset.components.x).to(beApproximatelyEqual(to: 0.5, within: 1e-9))
  }

  func test_fold_changeThatEndsOthers_keepsWhatShows() {
    // given: a change, one that ends it, halfway, and a linear change after them
    let spring = AnimationTiming.spring(dampingRatio: 1, response: 0.5, duration: 1)
    let last = change(-0.2, beginTime: 99.75)
    let endedByASpring = [change(-1, beginTime: 95, duration: 10), ValueChanges.Change(offset: number(0.5), timing: ChangeTiming(spring, at: 99.5), endsOthers: true), last]
    let springEnded = [ValueChanges.Change(offset: number(-1), timing: ChangeTiming(spring, at: 99.9)), change(0.5, beginTime: 99.5, endsOthers: true), last]

    for (original, keptCount) in [(endedByASpring, 1), (springEnded, 0)] {
      var changes = ValueChanges(original)
      let sum = changes.sum(at: 0, now: 100, zero: number(0)).components.x

      // when: folding all but the running springs
      let offset = changes.foldAllButRunningSprings(at: 100, zero: number(0)).components.x

      // then: a spring that ends others goes on, and one that's ended folds with the change that ends it, so that it
      // doesn't go on for longer. they show the same as before
      expect(changes.changes.count) == keptCount
      expect(offset + changes.sum(at: 0, now: 100, zero: number(0)).components.x).to(beApproximatelyEqual(to: sum, within: 1e-9))
    }
  }

  func test_foldAllButRunningSprings() {
    // given: a linear change a quarter through, a running spring and a spring that waits to begin
    let spring = AnimationTiming.spring(dampingRatio: 0.5, response: 0.5, duration: 1)
    var changes = ValueChanges([
      change(-8, beginTime: 99.75),
      ValueChanges.Change(offset: number(-20), timing: ChangeTiming(spring, at: 99.9)),
      ValueChanges.Change(offset: number(3), timing: ChangeTiming(spring, at: 100.1)),
    ])

    // when: folding them
    let offset = changes.foldAllButRunningSprings(at: 100, zero: number(0))

    // then: the running spring is left, and the others give what they have left, a waiting one all of it
    expect(changes.changes.map(\.offset.components.x)) == [-20]
    expect(offset.components.x).to(beApproximatelyEqual(to: -8 * 0.75 + 3, within: 1e-9))
  }

  func test_foldAllButRunningSprings_noChanges() {
    // given: no changes
    var changes = ValueChanges([])

    // when: folding them
    let offset = changes.foldAllButRunningSprings(at: 100, zero: number(0))

    // then: nothing is left
    expect(changes.changes.isEmpty) == true
    expect(offset.isZero) == true
  }

  // MARK: - Keyframes

  func test_keyframes_ofOneChange() {
    // given: a change that is three quarters through
    let changes = ValueChanges([change(-1, beginTime: 99.25)])

    // when: making the keyframes
    let keyframes = changes.keyframes(at: 100)

    // then: 120 keyframes a second go from the offset that is left to zero
    expect(keyframes.duration) == 0.25
    expect(keyframes.values.count) == 31
    expect(keyframes.values.first as? Double) == -0.25
    expect(keyframes.values.last as? Double) == 0
    expect(keyframes.keyTimes.count) == 31
    expect(keyframes.keyTimes.first) == 0
    expect(keyframes.keyTimes.last) == 1
  }

  func test_keyframes_holdTheSum() {
    // given: a fade in of 1 that is halfway, and one of 0.8 that begins now
    let changes = ValueChanges([change(-1, beginTime: 99.5), change(-0.8, beginTime: 100)])

    // when: making the keyframes
    let keyframes = changes.keyframes(at: 100)

    // then: they begin at the sum of what is left, though it's past what an opacity can go
    expect(keyframes.values.first as? Double) == -1.3
    expect(keyframes.values.last as? Double) == 0
  }

  func test_keyframes_ofChangesWithAGap() throws {
    // given: a fade in to 1, and a fade out to 0 that begins half a second after it lands, off the times of the keyframes
    let changes = ValueChanges([change(-1, beginTime: 100, duration: 0.5), change(1, beginTime: 101.003, duration: 0.5)])

    // when: making the keyframes
    let keyframes = changes.keyframes(at: 100)

    // then: a keyframe is where a change begins and lands, and none is in the gap, which holds the offset of the 1
    expect(keyframes.duration).to(beApproximatelyEqual(to: 1.503, within: 1e-9))
    let times = keyframes.keyTimes.map { $0.doubleValue * keyframes.duration }
    let gapIndex = try times.firstIndex { $0 >= 0.5 - 1e-9 }.unwrap()
    expect(times[gapIndex]).to(beApproximatelyEqual(to: 0.5, within: 1e-9))
    expect(times[gapIndex + 1]).to(beApproximatelyEqual(to: 1.003, within: 1e-9))
    expect(keyframes.values[gapIndex] as? Double) == 1
    expect(keyframes.values[gapIndex + 1] as? Double) == 1
    expect(keyframes.values.last as? Double) == 0
  }

  func test_keyframes_ofManyChanges_shareTheirTimes() {
    // given: 30 changes of a second, each made 10 ms after the last
    let changes = ValueChanges((0 ..< 30).map { change(-0.01, beginTime: 99.7 + Double($0) * 0.01) })

    // when: making the keyframes
    let keyframes = changes.keyframes(at: 100)

    // then: they are the 120 a second and the landings, instead of 120 a second for each change
    expect(keyframes.values.count) <= 121 + 30
  }

  func test_keyframes_ofALongChange_areFurtherApart() {
    // given: a change of 100 seconds, and a short one on top of it
    let long = change(-1, beginTime: 100, duration: 100)
    let short = change(0.1, beginTime: 100, duration: 0.5)

    // when: making the keyframes
    let longKeyframes = ValueChanges([long]).keyframes(at: 100)
    let keyframes = ValueChanges([long, short]).keyframes(at: 100)

    // then: the long one has at most 1,200 after the first, and the short one brings its own 120 a second
    expect(longKeyframes.values.count) == 751
    let shortTimes = keyframes.keyTimes.map { $0.doubleValue * 100 }.filter { $0 < 0.5 }
    expect(shortTimes.count) >= 60
    expect(zip(shortTimes, shortTimes.dropFirst()).map { $1 - $0 }.max() ?? 1) <= 1 / 120 + 1e-9
  }

  func test_keyframes_ofManyLongChanges_shareTheirTimes() {
    // given: 10 changes of 12 seconds, made a tenth of a second apart
    let changes = ValueChanges((0 ..< 10).map { change(0.01, beginTime: 99 + Double($0) * 0.1, duration: 12) })

    // when: making the keyframes
    let keyframes = changes.keyframes(at: 100)

    // then: they take about as many as one of the changes, besides one more where each lands
    expect(keyframes.values.count) <= 1201 + 10
  }

  func test_keyframes_ofAChangeThatIsCutOff_jumpWhereItLands() throws {
    // given: springs cut off early, one that lands during another change and one that lands last, on a keyframe's time
    // and off one
    for duration in [0.1, 0.1037] {
      let spring = ValueChanges.Change(offset: number(-0.5), timing: ChangeTiming(.spring(dampingRatio: 1, response: 1, duration: duration), at: 100))
      let landingFactor = spring.timing.landingFactor
      expect(landingFactor) > 0.5

      for other in [change(-0.4, beginTime: 100, duration: 0.5), change(-0.4, beginTime: 100, duration: 0.05)] {
        // when: making the keyframes
        let keyframes = ValueChanges([spring, other]).keyframes(at: 100)

        // then: two keyframes are at the landing, right before the jump and after it
        let landings = keyframes.keyTimes.indices.filter { abs(keyframes.keyTimes[$0].doubleValue * keyframes.duration - duration) < 1e-9 }
        expect(landings.count) == 2
        let otherLeft = -0.4 * other.timing.remainingFactor(at: duration, now: 100)
        expect(try keyframes.values[landings.first.unwrap()] as? Double ?? 0).to(beApproximatelyEqual(to: -0.5 * landingFactor + otherLeft, within: 1e-9))
        expect(try keyframes.values[landings.last.unwrap()] as? Double ?? 0).to(beApproximatelyEqual(to: otherLeft, within: 1e-9))
      }
    }
  }

  func test_keyframes_ofChangesThatLandTogether_endAtOne() {
    // given: changes that land within a rounding error of each other, in both orders
    for durations in [(0.5, 0.5 + 1e-12), (0.5 + 1e-12, 0.5)] {
      let changes = ValueChanges([change(-0.5, beginTime: 100, duration: durations.0), change(-0.5, beginTime: 100, duration: durations.1)])

      // when: making the keyframes
      let keyframes = changes.keyframes(at: 100)

      // then: one keyframe is at the end, at exactly 1, as Core Animation needs
      expect(keyframes.keyTimes.last) == 1
      expect(keyframes.keyTimes[keyframes.keyTimes.count - 2].doubleValue) < 0.99
      expect(keyframes.values.last as? Double) == 0
    }
  }

  // MARK: - Helpers

  private func number(_ value: Double) -> AdditiveValue {
    AdditiveValue(kind: .number, components: SIMD4(value, 0, 0, 0))
  }

  /// A linear change of a number.
  private func change(_ offset: Double, beginTime: TimeInterval, duration: TimeInterval = 1, endsOthers: Bool = false) -> ValueChanges.Change {
    ValueChanges.Change(offset: number(offset), timing: ChangeTiming(.linear(duration: duration), at: beginTime), endsOthers: endsOthers)
  }

  /// A linear animation of the opacity over a second.
  private func animation(from: Double?, to: Double?, beginTime: TimeInterval, isAdditive: Bool = false) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = from
    animation.toValue = to
    animation.beginTime = beginTime
    animation.duration = 1
    animation.isAdditive = isAdditive
    return animation
  }
}
