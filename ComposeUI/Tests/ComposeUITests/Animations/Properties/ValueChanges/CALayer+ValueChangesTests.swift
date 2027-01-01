//
//  CALayer+ValueChangesTests.swift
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

class CALayer_ValueChangesTests: XCTestCase {

  // MARK: - Overlapping Changes

  func test_animate_reversalHalfway_isContinuousInValueAndSpeed() throws {
    for keyPath in ["opacity", "shadowOpacity", "cornerRadius"] {
      try AnimationClock.sharingTime(at: 1000) {
        // given: a property at 0 that animates to 1, and its value and speed halfway
        let layer = layer(keyPath: keyPath, value: 0)
        layer.animate(keyPath: keyPath, to: CGFloat(1), timing: .easeInEaseOut(duration: 1))
        let valueBefore = try value(of: layer, keyPath: keyPath, at: 1000.5)
        let speedBefore = try valueBefore - value(of: layer, keyPath: keyPath, at: 1000.49)

        // when: animating it back to 0
        AnimationClock.sharingTime(at: 1000.5) {
          layer.animate(keyPath: keyPath, to: CGFloat(0), timing: .easeInEaseOut(duration: 1))
        }

        // then: it goes on from the value at the same speed, and ends at 0
        let valueAfter = try value(of: layer, keyPath: keyPath, at: 1000.5)
        let speedAfter = try value(of: layer, keyPath: keyPath, at: 1000.51) - valueAfter
        expect(valueAfter, keyPath).to(beApproximatelyEqual(to: valueBefore, within: 1e-6))
        expect(valueAfter, keyPath).to(beApproximatelyEqual(to: 0.5, within: 1e-5))
        expect(speedAfter, keyPath).to(beApproximatelyEqual(to: speedBefore, within: 0.001))
        expect(speedAfter, keyPath) > 0.01
        expect(try value(of: layer, keyPath: keyPath, at: 1001.4999), keyPath).to(beApproximatelyEqual(to: 0, within: 1e-3))
        expect(layer.animationKeys(), keyPath) == [keyPath]
      }
    }
  }

  func test_animate_whileAChangeWaitsToBegin_staysOneAnimation() throws {
    try AnimationClock.sharingTime(at: 1000) {
      // given: an opacity at 0 that fades in over half a second
      let layer = layer(keyPath: "opacity", value: 0)
      layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 0.5))

      // when: scheduling the fade out half a second after the fade in lands
      layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 0.5, delay: 1))

      // then: one animation shows the fade in, the hold and the fade out
      expect(layer.animationKeys()) == ["opacity"]
      for (time, opacity) in [(0, 0), (0.25, 0.5), (0.5, 1), (0.75, 1), (1, 1), (1.25, 0.5), (1.4999, 0)] {
        expect(try value(of: layer, keyPath: "opacity", at: 1000 + time), "\(time)").to(beApproximatelyEqual(to: opacity, within: 1e-3))
      }
    }
  }

  func test_animate_afterTheChangeLanded_isAPlainAnimation() throws {
    // given: a corner radius with an animation that has landed and is still on the layer
    let layer = layer(keyPath: "cornerRadius", value: 0)
    AnimationClock.sharingTime(at: 1000) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(10), timing: .linear(duration: 1))
    }

    // when: animating it again
    AnimationClock.sharingTime(at: 1002) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(4), timing: .linear(duration: 1))
    }

    // then: the new change plays as a basic animation, and the landed one is left for Core Animation to remove
    expect(layer.animationKeys()) == ["cornerRadius", "cornerRadius-1"]
    expect((layer.animation(forKey: "cornerRadius-1") as? CABasicAnimation)?.fromValue as? CGFloat) == 6
  }

  func test_animate_dropsLandedChanges() throws {
    // given: a corner radius with two changes that overlap
    let layer = layer(keyPath: "cornerRadius", value: 0)
    AnimationClock.sharingTime(at: 1000) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(10), timing: .linear(duration: 1))
      layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .linear(duration: 3))
    }

    // when: animating it again once the shorter one has landed
    AnimationClock.sharingTime(at: 1002) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(0), timing: .linear(duration: 1))
    }

    // then: the two changes in flight are left
    let animation = try (layer.animation(forKey: "cornerRadius") as? ValueChangesAnimation).unwrap()
    expect(animation.changes.changes.map(\.offset.components.x)) == [-10, 20]
  }

  func test_animate_otherKeyPath_addsAnAnimationForEachChange() {
    // given: a layer whose border width animates
    let layer = CALayer()
    layer.animate(keyPath: "borderWidth", to: CGFloat(10), timing: .linear(duration: 1))

    // when: animating it again
    layer.animate(keyPath: "borderWidth", to: CGFloat(0), timing: .linear(duration: 1))

    // then: Core Animation adds the two up
    expect(layer.basicAnimations(forKeyPath: "borderWidth").count) == 2
  }

  func test_animate_zeroDuration_movesTheChangesAlong() throws {
    try AnimationClock.sharingTime(at: 1000) {
      // given: a corner radius of 20 with changes that overlap, showing 10
      let layer = layer(keyPath: "cornerRadius", value: 0)
      layer.animate(keyPath: "cornerRadius", to: CGFloat(10), timing: .linear(duration: 1))
      layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .linear(duration: 1))
      expect(try value(of: layer, keyPath: "cornerRadius", at: 1000.5)).to(beApproximatelyEqual(to: 10, within: 1e-6))

      // when: setting it to 25 with a timing of no duration
      layer.animate(keyPath: "cornerRadius", to: CGFloat(25), timing: .linear(duration: 0))

      // then: the radius shown moves by 5 at once, as with additive animations
      expect(layer.cornerRadius) == 25
      expect(try value(of: layer, keyPath: "cornerRadius", at: 1000)).to(beApproximatelyEqual(to: 5, within: 1e-6))
      expect(try value(of: layer, keyPath: "cornerRadius", at: 1000.5)).to(beApproximatelyEqual(to: 15, within: 1e-6))
    }
  }

  func test_removeAllAnimations_leavesNothingBehind() throws {
    try AnimationClock.sharingTime(at: 1000) {
      // given: a corner radius with changes that overlap
      let layer = layer(keyPath: "cornerRadius", value: 0)
      layer.animate(keyPath: "cornerRadius", to: CGFloat(10), timing: .linear(duration: 1))
      layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .linear(duration: 1))

      // when: removing every animation, and animating the radius again
      layer.removeAllAnimations()
      layer.animate(keyPath: "cornerRadius", to: CGFloat(12), timing: .linear(duration: 1))

      // then: only the new change is in flight, from the model value
      expect(layer.basicAnimations(forKeyPath: "cornerRadius").count) == 1
      expect(try value(of: layer, keyPath: "cornerRadius", at: 1000)) == 20
    }
  }

  func test_animate_beginningAtTheCommit_movesTheChangesWithTheAnimation() throws {
    // given: a corner radius with changes to 10 and 20 that both begin at the commit
    let layer = layer(keyPath: "cornerRadius", value: 0)
    AnimationClock.beginsAtCommit = true
    defer {
      AnimationClock.beginsAtCommit = false
    }
    AnimationClock.sharingTime(at: 1000) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(10), timing: .linear(duration: 1))
      layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .linear(duration: 1))
    }
    let animation = try (layer.animation(forKey: "cornerRadius") as? ValueChangesAnimation).unwrap()
    expect(animation.beginTime) == 0

    // when: the animation begins 0.1 seconds later, as the commit sets it
    let committedAnimation = try unwrap(animation.copy() as? ValueChangesAnimation)
    committedAnimation.beginTime = 1000.1
    let modelValue = try AdditiveValue(CGFloat(20)).unwrap()
    let changes = try ValueChanges(committedAnimation, modelValue: modelValue, at: 1000.1).unwrap()

    // then: the changes begin that much later too, so they still show the radius of the update
    expect(changes.changes.count) == 2
    for change in changes.changes {
      expect(change.timing.beginTime).to(beApproximatelyEqual(to: 1000.1, within: 1e-9))
      expect(change.beginsAtCommit) == false
    }
    expect(changes.keyframes(at: 1000.1).values.first as? Double ?? 0).to(beApproximatelyEqual(to: -20, within: 1e-6))

    // when: a change that is delayed joins them
    AnimationClock.sharingTime(at: 1000) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(0), timing: .linear(duration: 1, delay: 1))
    }

    // then: the animation begins on the clock's time, so the delayed change begins when it's due
    expect(layer.animation(forKey: "cornerRadius")?.beginTime) == 1000
  }

  func test_animate_beginningAtTheCommit_keepsTheTimeOfARunningChange() throws {
    // given: a corner radius a quarter through a change from 0 to 10
    let layer = layer(keyPath: "cornerRadius", value: 0)
    AnimationClock.sharingTime(at: 1000) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(10), timing: .linear(duration: 1))
    }

    // when: an update to 20 that would begin at the commit
    AnimationClock.beginsAtCommit = true
    defer {
      AnimationClock.beginsAtCommit = false
    }
    AnimationClock.sharingTime(at: 1000.25) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .linear(duration: 1))
    }

    // then: it begins on the clock's time, so the running change goes on
    let animation = try (layer.animation(forKey: "cornerRadius") as? ValueChangesAnimation).unwrap()
    expect(animation.beginTime) == 1000.25
    expect(animation.changes.changes.map(\.timing.beginTime)) == [1000, 1000.25]
    expect(try value(of: layer, keyPath: "cornerRadius", at: 1000.35)).to(beApproximatelyEqual(to: 4.5, within: 1e-6))
  }

  // MARK: - Changes That Can't Be Added Up

  func test_animate_overAnAnimationThatIsNoChange_replacesItFromTheShownValue() throws {
    let repeating = CABasicAnimation(keyPath: "opacity")
    repeating.fromValue = 0.0
    repeating.toValue = 0.8
    repeating.duration = 1
    repeating.repeatCount = .infinity
    let keyframes = CAKeyframeAnimation(keyPath: "opacity")
    keyframes.values = [0.0, 0.8]
    keyframes.duration = 1

    for animation in [repeating, keyframes] {
      // given: an opacity of 1 that an animation shows at 0.4
      let layer = layer(keyPath: "opacity", value: 1)
      animation.beginTime = 1000
      layer.add(animation, forKey: "foreign")

      try AnimationClock.sharingTime(at: 1000.5) {
        // when: animating the opacity to 0
        layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 1))

        // then: one animation from 0.4 to 0 replaces it
        expect(layer.animationKeys()) == ["opacity"]
        expect(try value(of: layer, keyPath: "opacity", at: 1000.5)).to(beApproximatelyEqual(to: 0.4, within: 1e-6))
        expect(try value(of: layer, keyPath: "opacity", at: 1001)).to(beApproximatelyEqual(to: 0.2, within: 1e-6))
      }
    }
  }

  func test_animate_overAGroup_coversItFromTheShownValue() throws {
    // given: an opacity of 1 that a group shows at 0.4, under the key that the opacity's animation takes
    let layer = layer(keyPath: "opacity", value: 1)
    let fade = CABasicAnimation(keyPath: "opacity")
    fade.fromValue = 0.0
    fade.toValue = 0.8
    let group = CAAnimationGroup()
    group.animations = [fade]
    group.duration = 1
    group.beginTime = 1000
    layer.add(group, forKey: "opacity")

    try AnimationClock.sharingTime(at: 1000.5) {
      // when: animating the opacity to 0
      layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 1))

      // then: the group keeps running for its other key paths, and the opacity goes on from 0.4
      expect(layer.animationKeys()) == ["opacity", "opacity-1"]
      expect(try value(of: layer, keyPath: "opacity", at: 1000.5)).to(beApproximatelyEqual(to: 0.4, within: 1e-6))
      expect(try value(of: layer, keyPath: "opacity", at: 1000.75)).to(beApproximatelyEqual(to: 0.3, within: 1e-6))
    }
  }

  func test_animate_springThatNeverSettles_doesNotOverlap() throws {
    try AnimationClock.sharingTime(at: 1000) {
      // given: a corner radius of 10 that a spring without damping moves
      let endless = AnimationTiming.spring(dampingRatio: 0, response: 1)
      let layer = layer(keyPath: "cornerRadius", value: 0)
      layer.animate(keyPath: "cornerRadius", to: CGFloat(10), timing: endless)
      let shown = try value(of: layer, keyPath: "cornerRadius", at: 1000.2)

      try AnimationClock.sharingTime(at: 1000.2) {
        // when: animating it to 20
        layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .linear(duration: 1))

        // then: one animation from the shown radius replaces the spring
        expect(layer.basicAnimations(forKeyPath: "cornerRadius").count) == 1
        expect(try value(of: layer, keyPath: "cornerRadius", at: 1000.2)).to(beApproximatelyEqual(to: shown, within: 1e-6))
        expect(try value(of: layer, keyPath: "cornerRadius", at: 1000.7)).to(beApproximatelyEqual(to: (shown + 20) / 2, within: 1e-6))

        // when: animating it to 5 with such a spring
        layer.animate(keyPath: "cornerRadius", to: CGFloat(5), timing: endless)

        // then: the spring from the shown radius replaces the animation
        expect(layer.basicAnimations(forKeyPath: "cornerRadius").count) == 1
        expect(try value(of: layer, keyPath: "cornerRadius", at: 1000.2)).to(beApproximatelyEqual(to: shown, within: 1e-6))
        expect(try value(of: layer, keyPath: "cornerRadius", at: 1000.7)).to(beApproximatelyEqual(to: 10 - shown, within: 1e-6))
      }
    }
  }

  // MARK: - Updating the Animation

  func test_animate_updateAnimation_givesTheTiming() throws {
    try AnimationClock.sharingTime(at: 1000) {
      // given: an opacity that fades in
      let layer = layer(keyPath: "opacity", value: 0)
      layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 2))

      // when: fading it out with a closure that makes the change begin later
      layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 2)) { $0.beginTime = 1001 }

      // then: the change begins later
      expect(try value(of: layer, keyPath: "opacity", at: 1001)).to(beApproximatelyEqual(to: 0.5, within: 1e-6))
      expect(try value(of: layer, keyPath: "opacity", at: 1002)).to(beApproximatelyEqual(to: 0.5, within: 1e-6))
      expect(try value(of: layer, keyPath: "opacity", at: 1002.5)).to(beApproximatelyEqual(to: 0.25, within: 1e-6))
    }
  }

  func test_animate_updateAnimation_givesTheDelegate() {
    // given: a hosted layer that fades out, with a delegate
    let testWindow = TestWindow()
    let layer = CALayer()
    testWindow.layer.addSublayer(layer)
    CATransaction.flush()
    var stops: [String] = []
    layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 100)) {
      $0.delegate = AnimationDelegate(animationDidStop: { _, _ in stops.append("fade out") })
    }

    // when: fading it in with another delegate
    layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 100)) {
      $0.delegate = AnimationDelegate(animationDidStop: { _, _ in stops.append("fade in") })
    }

    // then: the first delegate is told that its animation is replaced
    expect(stops).toEventually(beEqual(to: ["fade out"]))

    // when: the animation of both is removed
    layer.removeAllAnimations()

    // then: the second delegate is told
    expect(stops).toEventually(beEqual(to: ["fade out", "fade in"]))
  }

  // MARK: - Retargeting

  func test_retarget_duringASpring_playsTheSpringAndTheGlideAsOne() throws {
    try AnimationClock.sharingTime(at: 1000) {
      // given: a corner radius of 2 that springs to 20
      let layer = layer(keyPath: "cornerRadius", value: 2)
      layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .spring(dampingRatio: 0.5, response: 0.5))
      let spring = try (layer.animation(forKey: "cornerRadius") as? CASpringAnimation).unwrap()
      let shown = try value(of: layer, keyPath: "cornerRadius", at: 1000.2)

      try AnimationClock.sharingTime(at: 1000.2) {
        // when: retargeting it to 5
        layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))

        // then: one animation adds an ease-out of the 15 that the model value jumps by to the spring
        expect(layer.cornerRadius) == 5
        expect(layer.animationKeys()) == ["cornerRadius"]
        let animation = try (layer.animation(forKey: "cornerRadius") as? ValueChangesAnimation).unwrap()
        let changes = animation.changes.changes
        expect(changes.map(\.offset.components.x)) == [-18, 15]
        expect(changes.map(\.timing.beginTime)) == [1000, 1000.2]
        expect(changes.map(\.timing.curve.isSpring)) == [true, false]
        expect(changes[1].timing.curve.progress(atFraction: 0.3)) == AnimationCurve(timingFunction: CAMediaTimingFunction(name: .easeOut)).progress(atFraction: 0.3)

        // then: the radius goes on from the one shown, and lands on 5 when the spring would have landed
        expect(try value(of: layer, keyPath: "cornerRadius", at: 1000.2)).to(beApproximatelyEqual(to: shown, within: 1e-6))
        expect(animation.duration).to(beApproximatelyEqual(to: spring.duration - 0.2, within: 1e-9))
        expect(try value(of: layer, keyPath: "cornerRadius", at: 1000 + spring.duration)).to(beApproximatelyEqual(to: 5, within: 1e-6))
      }
    }
  }

  func test_retarget_duringASpring_repeatedly_keepsTheSpringAndOneGlide() throws {
    // given: a corner radius that springs from 0 to 20 while a slower change from 20 to 10 goes on
    let layer = layer(keyPath: "cornerRadius", value: 0)
    AnimationClock.sharingTime(at: 1000) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .spring(dampingRatio: 0.2, response: 0.5))
      layer.animate(keyPath: "cornerRadius", to: CGFloat(10), timing: .linear(duration: 2))
    }

    // when: retargeting it every frame, back and forth between 12 and 16
    for step in 1 ... 60 {
      let now = 1000 + Double(step) / 120
      let shown = try value(of: layer, keyPath: "cornerRadius", at: now)
      AnimationClock.sharingTime(at: now) {
        layer.retarget(keyPath: "cornerRadius", to: CGFloat(step.isMultiple(of: 2) ? 12 : 16))
      }

      // then: the spring and one glide are left, without a jump
      let animation = try (layer.animation(forKey: "cornerRadius") as? ValueChangesAnimation).unwrap()
      expect(animation.changes.changes.map(\.timing.curve.isSpring), "\(step)") == [true, false]
      expect(try value(of: layer, keyPath: "cornerRadius", at: now), "\(step)").to(beApproximatelyEqual(to: shown, within: 1e-6))
    }
  }

  func test_retarget_withoutASpring_playsOneGlide() throws {
    let timings: [(name: String, timing: AnimationTiming)] = [
      ("ease", .easeInEaseOut(duration: 1)),
      ("spring that waits to begin", .spring(dampingRatio: 0.5, response: 0.5, delay: 1)),
    ]
    for (name, timing) in timings {
      // given: a corner radius of 2 that animates to 20 without the momentum of a spring
      let layer = layer(keyPath: "cornerRadius", value: 2)
      AnimationClock.sharingTime(at: 1000) {
        layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: timing)
      }
      let shown = try value(of: layer, keyPath: "cornerRadius", at: 1000.25)

      // when: retargeting it to 5
      AnimationClock.sharingTime(at: 1000.25) {
        layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))
      }

      // then: the change folds into one additive ease-out from the shown radius
      expect(layer.animationKeys(), name) == ["cornerRadius"]
      let glide = try (layer.animation(forKey: "cornerRadius") as? CABasicAnimation).unwrap()
      expect(glide.isAdditive, name) == true
      expect(glide is CASpringAnimation, name) == false
      expect(glide.timingFunction, name) == CAMediaTimingFunction(name: .easeOut)
      expect(try value(of: layer, keyPath: "cornerRadius", at: 1000.25), name).to(beApproximatelyEqual(to: shown, within: 1e-6))
    }
  }

  func test_retarget_toTheShownValue_setsItDirectly() {
    AnimationClock.sharingTime(at: 1000) {
      // given: a corner radius of 0 with an animation to 20 that has just begun
      let layer = layer(keyPath: "cornerRadius", value: 0)
      layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .linear(duration: 1))

      // when: retargeting it to 0
      layer.retarget(keyPath: "cornerRadius", to: CGFloat(0))

      // then: nothing is left to animate
      expect(layer.animationKeys()) == nil
      expect(layer.cornerRadius) == 0
    }
  }

  func test_retarget_rightAfterAChangeAtATime_goesOnFromTheShownValue() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // a change that is halfway, one that is over, and ones that begin now and later
      for (time, duration) in [(100, 4), (90, 1), (102, 4), (103, 4)] as [(TimeInterval, TimeInterval)] {
        // given: a change halfway through, and another one that was just added
        let timeline = PausedTimeline(keyPath, start)
        timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.5), timing: .linear(duration: 4))
        timeline.show(at: 102)
        timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.25), timing: .linear(duration: duration), at: time)
        let shown = try AdditiveValue(timeline.layer.shownValue(forKeyPath: keyPath, at: 102).unwrap()).unwrap()

        // when:
        let end = start + distance.scaled(by: 0.9)
        timeline.layer.retarget(keyPath: keyPath, to: AnimatedValueRange(keyPath: keyPath).value(of: end))

        // then:
        try timeline.expectShown(keyPath, shown, at: 102, within: 1e-3)
        if time == 103, AnimatedValueRange(keyPath: keyPath) != .any {
          // the change that begins later goes to the new value, and still waits until then
          try timeline.expectShown(keyPath, start + distance.scaled(by: 0.375), at: 103, within: 1e-3)
        }
        try timeline.expectShown(keyPath, end, at: 110)
      }
    }
  }

  func test_retarget_rightAfterAChangeThatIsOver_duringAWaitingOne_glidesNow() throws {
    for keyPath in ["opacity", "shadowOpacity", "cornerRadius"] {
      // given: a change that begins later, and one that is over when it's made
      let timeline = PausedTimeline(keyPath, .number(0))
      timeline.layer.animate(keyPath: keyPath, by: .number(0.5), timing: .linear(duration: 4, delay: 4))
      timeline.show(at: 102)
      timeline.layer.animate(keyPath: keyPath, by: .number(0.25), timing: .linear(duration: 1), at: 90)
      try timeline.expectShown(keyPath, .number(0.25), at: 102)

      // when:
      timeline.layer.retarget(keyPath: keyPath, to: AnimatedValueRange(keyPath: keyPath).value(of: .number(0.85)))

      // then: it doesn't wait for the change that begins later, and ends when that would have ended
      try timeline.expectShown(keyPath, .number(0.25), at: 102)
      expect(try timeline.shown(keyPath, at: 103).components.x, keyPath) > 0.3
      try timeline.expectShown(keyPath, .number(0.85), at: 108)
    }
  }

  func test_retarget_overAnimationsThatCannotBeAddedUp_replacesThemFromTheShownValue() throws {
    let fade = CABasicAnimation(keyPath: "cornerRadius")
    fade.fromValue = 4.0
    fade.toValue = 8.0
    let group = CAAnimationGroup()
    group.animations = [fade]
    group.duration = 1
    group.beginTime = 1000.1
    let cases: [(name: String, timing: AnimationTiming, group: CAAnimationGroup?, duration: TimeInterval)] = [
      ("spring that never settles", .spring(dampingRatio: 0, response: 0.5), nil, Animations.defaultAnimationDuration),
      ("group", .spring(dampingRatio: 0.5, response: 0.5, duration: 2), group, 1.8),
    ]
    for (name, timing, group, duration) in cases {
      // given: a corner radius of 2 that a spring moves, and maybe a group
      let layer = layer(keyPath: "cornerRadius", value: 2)
      AnimationClock.sharingTime(at: 1000) {
        layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: timing)
      }
      if let group {
        layer.add(group, forKey: "group")
      }
      let shown = try value(of: layer, keyPath: "cornerRadius", at: 1000.2)

      // when: retargeting it to 5
      AnimationClock.sharingTime(at: 1000.2) {
        layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))
      }

      // then: one ease-out from the shown radius covers what's left on the layer
      expect(layer.animationKeys(), name) == (group == nil ? [] : ["group"]) + ["cornerRadius"]
      let animation = try (layer.animation(forKey: "cornerRadius") as? CABasicAnimation).unwrap()
      expect(animation.isAdditive, name) == false
      expect(animation.duration, name).to(beApproximatelyEqual(to: duration, within: 1e-9))
      expect(try value(of: layer, keyPath: "cornerRadius", at: 1000.2), name).to(beApproximatelyEqual(to: shown, within: 1e-6))
    }
  }

  func test_retarget_nextToARepeatingAnimation_keepsIt() throws {
    let timings: [(name: String, timing: AnimationTiming)] = [
      ("ease", .linear(duration: 1)),
      ("spring", .spring(dampingRatio: 0.5, response: 0.5)),
    ]
    for (name, timing) in timings {
      // given: a corner radius that animates from 20 to 30, with an app's own additive pulse that repeats
      let layer = layer(keyPath: "cornerRadius", value: 20)
      AnimationClock.sharingTime(at: 1000) {
        layer.animate(keyPath: "cornerRadius", to: CGFloat(30), timing: timing)
      }
      let pulse = CABasicAnimation(keyPath: "cornerRadius")
      pulse.fromValue = 0.0
      pulse.toValue = 10.0
      pulse.isAdditive = true
      pulse.duration = 0.1
      pulse.autoreverses = true
      pulse.repeatCount = .infinity
      pulse.beginTime = 1000.05
      layer.add(pulse, forKey: "pulse")
      let shown = try value(of: layer, keyPath: "cornerRadius", at: 1000.32)

      // when: retargeting it to 25, after the pulse's first cycle
      AnimationClock.sharingTime(at: 1000.32) {
        layer.retarget(keyPath: "cornerRadius", to: CGFloat(25))
      }

      // then: the pulse keeps running, and the radius goes on from the one shown
      expect(layer.animation(forKey: "pulse"), name) != nil
      expect(try value(of: layer, keyPath: "cornerRadius", at: 1000.32), name).to(beApproximatelyEqual(to: shown, within: 1e-6))
    }
  }

  func test_replacingAnimations_leavesAnEndedOneToCoreAnimation() {
    let replacements: [(name: String, replace: (CALayer) -> Void)] = [
      ("animate", { $0.animate(keyPath: "cornerRadius", to: CGFloat(3), timing: .linear(duration: 100)) }),
      ("retarget", { $0.retarget(keyPath: "cornerRadius", to: CGFloat(3)) }),
    ]
    for (name, replace) in replacements {
      // given: a hosted layer with an animation that has ended since the last commit, and one in flight
      let testWindow = TestWindow()
      let layer = CALayer()
      testWindow.layer.addSublayer(layer)
      CATransaction.flush()
      var stops: [String] = []
      func addAnimation(_ key: String, beginTime: TimeInterval, duration: TimeInterval) {
        let animation = CABasicAnimation(keyPath: "cornerRadius")
        animation.fromValue = 1.0
        animation.beginTime = beginTime
        animation.duration = duration
        animation.delegate = AnimationDelegate(animationDidStop: { _, finished in
          stops.append("\(key) \(finished ? "finished" : "stopped")")
        })
        layer.add(animation, forKey: key)
      }
      addAnimation("ended", beginTime: layer.currentTime - 2, duration: 1)
      addAnimation("in flight", beginTime: layer.currentTime, duration: 100)

      // when: replacing them
      replace(layer)

      // then: only the one in flight is removed, and the ended one's delegate is told that it finished
      expect(layer.animationKeys()?.sorted(), name) == ["cornerRadius", "ended"]
      expect(stops.sorted(), name).toEventually(beEqual(to: ["ended finished", "in flight stopped"]))
    }
  }

  // MARK: - Next to Other Functions

  func test_setValue_rightAfterAChangeAtAnEarlierTime_movesTheShownValueAlong() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // a change that is halfway, and one that is over
      for (time, duration, progress) in [(100, 4, 0.375), (90, 1, 0.5)] as [(TimeInterval, TimeInterval, Double)] {
        // given: a change halfway through, and another one that was made earlier
        let timeline = PausedTimeline(keyPath, start)
        timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.5), timing: .linear(duration: 4))
        timeline.show(at: 102)
        timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.25), timing: .linear(duration: duration), at: time)

        // when: the value is set, and another change is made
        timeline.layer.setKeyPathValue(keyPath, AnimatedValueRange(keyPath: keyPath).value(of: start + distance.scaled(by: 0.85)))
        timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.1), timing: .linear(duration: 4))

        // then:
        try timeline.expectShown(keyPath, start + distance.scaled(by: progress + 0.1), at: 102, within: 1e-3)
        try timeline.expectShown(keyPath, start + distance.scaled(by: 0.95), at: 110)
      }
    }
  }

  func test_setValue_rightAfterAChangeThatIsOver_duringAWaitingOne_movesTheShownValueAlong() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // given: a change that begins later, and one that is over when it's made
      let timeline = PausedTimeline(keyPath, start)
      timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.5), timing: .linear(duration: 4, delay: 4))
      timeline.show(at: 102)
      timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.25), timing: .linear(duration: 1), at: 90)

      // when: the value is set, and another change is made
      timeline.layer.setKeyPathValue(keyPath, AnimatedValueRange(keyPath: keyPath).value(of: start + distance.scaled(by: 0.85)))
      timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.1), timing: .linear(duration: 4))

      // then:
      try timeline.expectShown(keyPath, start + distance.scaled(by: 0.35), at: 102, within: 1e-3)
      try timeline.expectShown(keyPath, start + distance.scaled(by: 0.95), at: 110)
    }
  }

  func test_retarget_duringOverlappingChanges_glidesFromTheShownValue() throws {
    for keyPath in ["opacity", "shadowOpacity", "cornerRadius"] {
      try AnimationClock.sharingTime(at: 1000) {
        // given: a property whose changes overlap
        let layer = layer(keyPath: keyPath, value: 0)
        layer.animate(keyPath: keyPath, to: CGFloat(1), timing: .linear(duration: 1))
        layer.animate(keyPath: keyPath, to: CGFloat(0.2), timing: .linear(duration: 2))
        let shown = try value(of: layer, keyPath: keyPath, at: 1000.5)

        try AnimationClock.sharingTime(at: 1000.5) {
          // when: retargeting it to 0.6
          layer.retarget(keyPath: keyPath, to: keyPath == "cornerRadius" ? CGFloat(0.6) : Float(0.6))

          // then: one ease-out from the shown value lands when the changes would have
          let animation = try (layer.animation(forKey: keyPath) as? CABasicAnimation).unwrap()
          expect(layer.animationKeys(), keyPath) == [keyPath]
          expect(animation.duration, keyPath) == 1.5
          expect(try value(of: layer, keyPath: keyPath, at: 1000.5), keyPath).to(beApproximatelyEqual(to: shown, within: 1e-6))
          expect(try value(of: layer, keyPath: keyPath, at: 1001.9999), keyPath).to(beApproximatelyEqual(to: 0.6, within: 1e-3))
        }
      }
    }
  }

  func test_animateOpacity_duringOverlappingChanges_continuesFromTheShownOpacity() throws {
    try AnimationClock.sharingTime(at: 1000) {
      // given: an opacity whose changes overlap
      let layer = layer(keyPath: "opacity", value: 0)
      layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 1))
      layer.animate(keyPath: "opacity", to: Float(0.2), timing: .linear(duration: 2))
      let shown = try value(of: layer, keyPath: "opacity", at: 1000.5)

      try AnimationClock.sharingTime(at: 1000.5) {
        // when: animating the opacity with one animation
        layer.animateOpacity(to: 0.6, timing: .linear(duration: 1))

        // then: it goes on from the shown opacity, and the change of 0.8 that would land later lands with it, halfway gone
        expect(layer.animationKeys()) == ["opacity"]
        expect(try value(of: layer, keyPath: "opacity", at: 1000.5)).to(beApproximatelyEqual(to: shown, within: 1e-6))
        expect(try value(of: layer, keyPath: "opacity", at: 1001)).to(beApproximatelyEqual(to: 0.6 - 0.4 * 0.5 + 0.8 * 0.5 * 0.5, within: 1e-6))

        // when: animating the opacity additively
        layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 1))

        // then: the change adds to that animation, without a jump
        expect(layer.animationKeys()) == ["opacity"]
        expect(try value(of: layer, keyPath: "opacity", at: 1000.5)).to(beApproximatelyEqual(to: shown, within: 1e-6))
      }
    }
  }

  // MARK: - Rendered Values

  #if canImport(AppKit)

  // `presentation()` doesn't show that Core Animation limits an opacity after each animation, so the values are read
  // from what `CARenderer` draws

  func test_render_reversalHalfway() throws {
    // given: an opacity at 0 that fades in, halfway
    let renderer = try PausedLayerRenderer(time: 10)
    set(renderer.layer, "opacity", 0)
    renderer.layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 1))
    renderer.move(to: 10.5)

    // when: fading it out
    renderer.layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 1))

    // then: it goes on from 0.5, where the changes hold each other until the first lands
    expectOpacities(renderer, [(10.5, 0.5), (10.75, 0.5), (11, 0.5), (11.25, 0.25), (11.5, 0)])
  }

  func test_render_threeChanges() throws {
    // given: an opacity at 0 with a fade in and a fade out that overlap
    let renderer = try PausedLayerRenderer(time: 10)
    set(renderer.layer, "opacity", 0)
    renderer.layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 1))
    renderer.move(to: 10.5)
    renderer.layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 1))
    renderer.move(to: 10.75)

    // when: fading it in again
    renderer.layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 1))

    // then: the three add up
    expectOpacities(renderer, [(10.75, 0.5), (11, 0.75), (11.25, 0.75), (11.5, 0.75), (11.625, 0.875), (11.75, 1)])
  }

  func test_render_sumAtItsLimit() throws {
    // given: an opacity at 0 that fades in over two seconds, a quarter through
    let renderer = try PausedLayerRenderer(time: 10)
    set(renderer.layer, "opacity", 0)
    renderer.layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 2))
    renderer.move(to: 10.5)

    // when: fading it out in half a second, which takes the sum to -0.5 while the fade in goes on
    renderer.layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 0.5))

    // then: it rests at 0 from where the sum gets there
    expectOpacities(renderer, [(10.5, 0.25), (10.55, 0.175), (10.6, 0.1), (10.7, 0), (11, 0), (11.5, 0), (12, 0)])
  }

  func test_render_sumAboveOne() throws {
    // given: an opacity at 1 that fades out over two seconds, a quarter through
    let renderer = try PausedLayerRenderer(time: 10)
    set(renderer.layer, "opacity", 1)
    renderer.layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 2))
    renderer.move(to: 10.5)

    // when: fading it in within half a second, which takes the sum to 1.5
    renderer.layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 0.5))

    // then: it rests at 1 from where the sum gets there, on screen and as the shown value
    expectOpacities(renderer, [(10.5, 0.75), (10.6, 0.9), (10.7, 1), (11, 1), (11.5, 1), (12, 1)])
    expect(try value(of: renderer.layer, keyPath: "opacity", at: 11)) == 1
  }

  func test_render_delayAndGap() throws {
    // given: an opacity at 0 that fades in over half a second
    let renderer = try PausedLayerRenderer(time: 10)
    set(renderer.layer, "opacity", 0)
    renderer.layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 0.5))

    // when: fading it out half a second after the fade in lands
    renderer.layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 0.5, delay: 1))

    // then: the fade in shows, holds through the gap and fades out
    expectOpacities(renderer, [(10, 0), (10.25, 0.5), (10.5, 1), (10.75, 1), (11, 1), (11.25, 0.5), (11.5, 0)])
  }

  func test_render_springThatIsCutOff_jumpsWhereItLands() throws {
    // given: an opacity at 0 that fades in with a spring cut off after 0.1 seconds, a time between two keyframes
    let spring = AnimationTiming.spring(dampingRatio: 1, response: 1, duration: 0.1037)
    let landingFactor = ChangeTiming(spring, at: 10).landingFactor
    let renderer = try PausedLayerRenderer(time: 10)
    set(renderer.layer, "opacity", 0)
    renderer.layer.animate(keyPath: "opacity", to: Float(1), timing: spring)

    // when: fading it halfway out during it
    renderer.layer.animate(keyPath: "opacity", to: Float(0.5), timing: .linear(duration: 1))

    // then: the opacity jumps within a millisecond where the spring lands
    expect(landingFactor) > 0.5
    expectOpacities(renderer, [
      (10.1036, 0.5 + 0.5 * (1 - 0.1036) - landingFactor),
      (10.1038, 0.5 + 0.5 * (1 - 0.1038)),
    ])
  }

  func test_render_lastChangeJumpsAtItsEnd_showsTheEndAfterIt() throws {
    for timing in [AnimationTiming.linear(duration: 0, delay: 0.5), .spring(dampingRatio: 1, response: 1, duration: 0.2, delay: 0.3)] {
      // given: an opacity at 1 that fades to 0.9
      let renderer = try PausedLayerRenderer(time: 10)
      renderer.layer.animate(keyPath: "opacity", to: Float(0.9), timing: .linear(duration: 0.3))

      // when: a snap or a spring that is cut off takes it to 0 later
      renderer.layer.animate(keyPath: "opacity", to: Float(0), timing: timing)

      // then: it shows 0 once the animation ended, not the value right before
      renderer.move(to: 10.6)
      expect(renderer.renderedOpacity()) == 0
    }
  }

  func test_render_foreignBasicAnimation() throws {
    // given: an opacity of 1 that an app's own animation fades in, halfway
    let renderer = try PausedLayerRenderer(time: 10)
    set(renderer.layer, "opacity", 1)
    let foreign = CABasicAnimation(keyPath: "opacity")
    foreign.fromValue = 0
    foreign.duration = 1
    foreign.beginTime = 10
    renderer.layer.add(foreign, forKey: "foreign")
    renderer.move(to: 10.5)

    // when: fading it out
    renderer.layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 1))

    // then: the fade in keeps its motion under the fade out
    expect(renderer.layer.animationKeys()) == ["opacity"]
    expectOpacities(renderer, [(10.5, 0.5), (10.75, 0.5), (11, 0.5), (11.25, 0.25), (11.5, 0)])
  }

  func test_render_modelValueSetDuringChanges_movesThemAlong() throws {
    // given: an opacity at 0.5 with a fade out and a fade in that overlap, showing 0.25 and 0.5
    let renderer = try PausedLayerRenderer(time: 10)
    set(renderer.layer, "opacity", 0.5)
    renderer.layer.animate(keyPath: "opacity", to: Float(0), timing: .linear(duration: 1))
    renderer.move(to: 10.5)
    renderer.layer.animate(keyPath: "opacity", to: Float(0.5), timing: .linear(duration: 1))
    expectOpacities(renderer, [(10.5, 0.25), (11.5, 0.5)])
    renderer.move(to: 11.25)

    // when: setting the opacity without an animation
    set(renderer.layer, "opacity", 0.8)

    // then: the opacity shown moves along
    expectOpacities(renderer, [(11.25, 0.675), (11.5, 0.8)])
  }

  func test_render_shadowOpacityReversal() throws {
    // given: a layer that draws only a white shadow over the pixels, whose opacity animates from 0 to 1, halfway
    let renderer = try PausedLayerRenderer(time: 10)
    let layer = renderer.layer
    layer.disableActions(for: ["backgroundColor", "shadowColor", "shadowOffset", "shadowRadius", "shadowPath"]) {
      layer.backgroundColor = nil
      layer.shadowColor = CGColor(red: 1, green: 1, blue: 1, alpha: 1)
      layer.shadowOffset = .zero
      layer.shadowRadius = 0
      layer.shadowPath = CGPath(rect: CGRect(x: -10, y: -10, width: 24, height: 24), transform: nil)
    }
    set(layer, "shadowOpacity", 0)
    layer.animate(keyPath: "shadowOpacity", to: Float(1), timing: .linear(duration: 1))
    renderer.move(to: 10.5)

    // when: animating it back
    layer.animate(keyPath: "shadowOpacity", to: Float(0), timing: .linear(duration: 1))

    // then: the shadow goes on from 0.5
    expectOpacities(renderer, [(10.5, 0.5), (11, 0.5), (11.25, 0.25), (11.5, 0)])
  }

  func test_render_cornerRadiusBelowZero() throws {
    // given: a corner radius of 0 that animates to 3, halfway, and the corner pixel that a radius of 1.5 draws
    let reference = try PausedLayerRenderer(time: 10)
    set(reference.layer, "cornerRadius", 1.5)
    let expectedCorner = reference.renderedOpacity(x: 0, y: 0)
    expect(expectedCorner).to(beBetween(0.3, and: 0.95))

    let renderer = try PausedLayerRenderer(time: 10)
    set(renderer.layer, "cornerRadius", 0)
    renderer.layer.animate(keyPath: "cornerRadius", to: CGFloat(3), timing: .linear(duration: 1))
    renderer.move(to: 10.5)

    // when: animating it back
    renderer.layer.animate(keyPath: "cornerRadius", to: CGFloat(0), timing: .linear(duration: 1))

    // then: the corner goes on from the radius of 1.5 instead of the 3 that limiting each animation at 0 gives
    expect(renderer.renderedOpacity(x: 0, y: 0)).to(beApproximatelyEqual(to: expectedCorner, within: 0.01))
    renderer.move(to: 11)
    expect(renderer.renderedOpacity(x: 0, y: 0)).to(beApproximatelyEqual(to: expectedCorner, within: 0.01))
    renderer.move(to: 11.5)
    expect(renderer.renderedOpacity(x: 0, y: 0)).to(beApproximatelyEqual(to: 1, within: 0.01))
  }

  func test_render_cornerRadiusSpringReversedEarly() throws {
    // the numbers are the ones of https://github.com/honghaoz/ComposeUI/issues/77
    let spring = AnimationTiming.spring(dampingRatio: 0.5, response: 0.5)
    for curve in [CALayerCornerCurve.circular, .continuous] {
      let radius = try radiusReader(curve: curve)
      for isAnimated in [true, false] {
        let name = "\(curve.rawValue), \(isAnimated ? "animated" : "not animated")"

        // given: a corner radius that springs from 2 to 20, 0.08 seconds in, too early for the sum of additive
        // animations to stay above 0
        let renderer = try PausedLayerRenderer(time: 10, size: 100)
        let layer = renderer.layer
        layer.cornerCurve = curve
        set(layer, "cornerRadius", 2)
        layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: spring)
        renderer.move(to: 10.08)
        let radiusBefore = radius(renderer)
        expect(radiusBefore, name).to(beBetween(7, and: 9))

        // when: changing it to 5
        if isAnimated {
          layer.animate(keyPath: "cornerRadius", to: CGFloat(5), timing: spring)
        } else {
          layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))
        }

        // then: the drawn radius goes on from where it was
        expect(radius(renderer), name).to(beApproximatelyEqual(to: radiusBefore, within: 0.1))

        // when: animating it to 8 a moment later
        renderer.move(to: 10.12)
        let radiusBeforeNext = radius(renderer)
        layer.animate(keyPath: "cornerRadius", to: CGFloat(8), timing: spring)

        // then: the drawn radius goes on again, without a jump in the frames after, and lands on 8
        expect(radius(renderer), name).to(beApproximatelyEqual(to: radiusBeforeNext, within: 0.1))
        var previousRadius = radiusBeforeNext
        for frame in 1 ... 60 {
          renderer.move(to: 10.12 + Double(frame) / 120)
          let nextRadius = radius(renderer)
          expect(abs(nextRadius - previousRadius), "\(name), frame \(frame)") < 1.5
          previousRadius = nextRadius
        }
        renderer.move(to: 13)
        expect(radius(renderer), name).to(beApproximatelyEqual(to: 8, within: 0.1))
      }
    }
  }

  func test_render_cornerRadiusWithALoop() throws {
    let radius = try radiusReader(curve: .circular)
    for isInterrupted in [false, true] {
      // given: a corner radius of 20 with an additive animation that loops from -6 to 0, and a change to it or not
      let renderer = try PausedLayerRenderer(time: 10, size: 100)
      let layer = renderer.layer
      set(layer, "cornerRadius", 20)
      let loop = CABasicAnimation(keyPath: "cornerRadius")
      loop.fromValue = -6.0
      loop.toValue = 0.0
      loop.isAdditive = true
      loop.duration = 1
      loop.repeatCount = .infinity
      loop.beginTime = 10
      layer.add(loop, forKey: "loop")
      renderer.move(to: 10.25)
      if isInterrupted {
        layer.animate(keyPath: "cornerRadius", to: CGFloat(16), timing: .linear(duration: 1))
      }
      renderer.move(to: 10.5)
      let radiusBefore = radius(renderer)
      expect(radiusBefore, "\(isInterrupted)").to(beApproximatelyEqual(to: isInterrupted ? 16 : 17, within: 0.1))

      // when: animating the radius to 2, which the loop takes below 0
      layer.animate(keyPath: "cornerRadius", to: CGFloat(2), timing: .linear(duration: 1))

      // then: the drawn radius goes on from where it was, and the loop shows over the new radius
      expect(radius(renderer), "\(isInterrupted)").to(beApproximatelyEqual(to: radiusBefore, within: 0.1))
      renderer.move(to: 11.95)
      expect(radius(renderer), "\(isInterrupted)").to(beApproximatelyEqual(to: 1.7, within: 0.25))
      expect(layer.animation(forKey: "loop"), "\(isInterrupted)") != nil
    }
  }

  /// Makes a function that tells the corner radius that a renderer of 100 by 100 pixels draws, from the area that
  /// layers with a set radius draw.
  private func radiusReader(curve: CALayerCornerCurve) throws -> (PausedLayerRenderer) -> Double {
    let reference = try PausedLayerRenderer(time: 10, size: 100)
    reference.layer.cornerCurve = curve
    let areas = stride(from: 0.0, through: 30, by: 0.5).map { radius in
      set(reference.layer, "cornerRadius", radius)
      return (radius: radius, area: reference.renderedArea())
    }
    return { renderer in
      let area = renderer.renderedArea()
      guard let index = areas.firstIndex(where: { $0.area <= area }), index > 0 else {
        return area >= areas[0].area ? 0 : .infinity
      }
      let (larger, smaller) = (areas[index - 1], areas[index])
      return larger.radius + (smaller.radius - larger.radius) * (larger.area - area) / (larger.area - smaller.area)
    }
  }

  /// Expects the opacities that a renderer draws at times.
  ///
  /// The tolerance is two steps of the 8-bit pixels.
  private func expectOpacities(_ renderer: PausedLayerRenderer, _ opacities: [(time: TimeInterval, opacity: Double)]) {
    for (time, opacity) in opacities {
      renderer.move(to: time)
      expect(renderer.renderedOpacity(), "\(time)").to(beApproximatelyEqual(to: opacity, within: 0.0079))
    }
  }

  #endif

  // MARK: - Helpers

  /// A layer with a value at a key path.
  private func layer(keyPath: String, value: Double) -> CALayer {
    let layer = CALayer()
    set(layer, keyPath, value)
    return layer
  }

  private func set(_ layer: CALayer, _ keyPath: String, _ value: Double) {
    layer.disableActions(for: keyPath) {
      layer.setValue(value, forKeyPath: keyPath)
    }
  }

  /// The value that the layer shows at a time.
  private func value(of layer: CALayer, keyPath: String, at time: TimeInterval) throws -> Double {
    try AdditiveValue(layer.shownValue(forKeyPath: keyPath, at: time).unwrap()).unwrap().components.x
  }
}
