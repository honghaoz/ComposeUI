//
//  CALayer+AnimationsTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 3/25/22.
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

class CALayer_AnimationsTests: XCTestCase {

  // MARK: - animate

  func test_animateFloatingPoint() throws {
    // given: a layer hosted in a window with full opacity
    let testWindow = TestWindow()

    let layer = CALayer()
    testWindow.layer.addSublayer(layer)
    layer.opacity = 1.0

    // when: animating the opacity
    layer.animate(keyPath: "opacity", to: CGFloat(0.5), timing: .easeInEaseOut(duration: 1))

    // then: an additive opacity animation is added and the model value is set
    let animation = try (layer.animation(forKey: "opacity") as? CABasicAnimation).unwrap()
    expect(animation.fromValue as? CGFloat) == 0.5 // current (1.0) - target (0.5) = 0.5
    expect(animation.toValue as? CGFloat) == 0.0
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .easeInEaseOut)
    expect(animation.duration) == 1
    expect(animation.isAdditive) == true
    expect(animation.isRemovedOnCompletion) == true
    expect(animation.fillMode) == .backwards
    expect(layer.opacity) == 0.5 // model value should be set
  }

  func test_animateFloatingPoint_readsCurrentValueWithoutKVC() throws {
    // given: a layer that counts KVC reads, with a corner radius
    let layer = KVCCountingLayer()
    layer.cornerRadius = 3

    // when: animating the corner radius to a value of its property type
    layer.animate(keyPath: "cornerRadius", to: CGFloat(8), timing: .easeInEaseOut(duration: 1))

    // then: an additive animation starts from the current value, read without KVC, and the model value is set
    let animation = try (layer.animation(forKey: "cornerRadius") as? CABasicAnimation).unwrap()
    expect(animation.fromValue as? CGFloat) == -5 // current (3) - target (8) = -5
    expect(animation.toValue as? CGFloat) == 0
    expect(animation.isAdditive) == true
    expect(layer.cornerRadius) == 8
    expect(layer.kvcReadCount) == 0
  }

  func test_animateCGSize() throws {
    // given: a layer hosted in a window with a bounds size
    let testWindow = TestWindow()

    let layer = CALayer()
    testWindow.layer.addSublayer(layer)
    layer.bounds.size = CGSize(width: 100, height: 50)

    // when: animating the bounds size
    layer.animate(keyPath: "bounds.size", to: CGSize(width: 200, height: 100), timing: .easeInEaseOut(duration: 1))

    // then: an additive bounds.size animation is added and the model value is set
    let animation = try (layer.animation(forKey: "bounds.size") as? CABasicAnimation).unwrap()
    expect(animation.fromValue as? CGSize) == CGSize(width: -100, height: -50) // current (100,50) - target (200,100) = (-100,-50)
    expect(animation.toValue as? CGSize) == CGSize.zero
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .easeInEaseOut)
    expect(animation.duration) == 1
    expect(animation.isAdditive) == true
    expect(animation.isRemovedOnCompletion) == true
    expect(animation.fillMode) == .backwards
    expect(layer.bounds.size) == CGSize(width: 200, height: 100) // model value should be set
  }

  func test_animateCGPoint() throws {
    // given: a layer hosted in a window with a position
    let testWindow = TestWindow()

    let layer = CALayer()
    testWindow.layer.addSublayer(layer)
    layer.position = CGPoint(x: 50, y: 75)

    // when: animating the position
    layer.animate(keyPath: "position", to: CGPoint(x: 150, y: 200), timing: .easeInEaseOut(duration: 1))

    // then: an additive position animation is added and the model value is set
    let animation = try (layer.animation(forKey: "position") as? CABasicAnimation).unwrap()
    expect(animation.fromValue as? CGPoint) == CGPoint(x: -100, y: -125) // current (50,75) - target (150,200) = (-100,-125)
    expect(animation.toValue as? CGPoint) == CGPoint.zero
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .easeInEaseOut)
    expect(animation.duration) == 1
    expect(animation.isAdditive) == true
    expect(animation.isRemovedOnCompletion) == true
    expect(animation.fillMode) == .backwards
    expect(layer.position) == CGPoint(x: 150, y: 200) // model value should be set
  }

  func test_animate() throws {
    // given: a layer hosted in a window
    let testWindow = TestWindow()

    let layer = CALayer()
    testWindow.layer.addSublayer(layer)
    layer.frame = testWindow.layer.bounds

    // when: animating the position with explicit from and to values
    layer.animate(
      keyPath: "position",
      timing: .easeInEaseOut(duration: 1),
      from: { _ in CGPoint(x: 100, y: 100) },
      to: { _ in CGPoint(x: 200, y: 200) }
    )

    // then: a non-additive position animation is added with the from and to values
    let animation = try (layer.animation(forKey: "position") as? CABasicAnimation).unwrap()
    expect(animation.fromValue as? CGPoint) == CGPoint(x: 100, y: 100)
    expect(animation.toValue as? CGPoint) == CGPoint(x: 200, y: 200)
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .easeInEaseOut)
    expect(animation.duration) == 1
    expect(animation.isAdditive) == false
    expect(animation.isRemovedOnCompletion) == true
    expect(animation.fillMode) == .backwards
  }

  func test_animate_delayZero() throws {
    // given: a layer hosted in a window
    let testWindow = TestWindow()

    let layer = CALayer()
    testWindow.layer.addSublayer(layer)
    layer.frame = testWindow.layer.bounds

    // when: animating the position with a zero duration
    layer.animate(
      keyPath: "position",
      timing: .easeInEaseOut(duration: 0),
      from: { _ in CGPoint(x: 100, y: 100) },
      to: { _ in CGPoint(x: 200, y: 200) }
    )

    // then: no animation is added and the model value is set
    expect(layer.animationKeys()?.isEmpty) == nil
    expect(layer.position) == CGPoint(x: 200, y: 200)
  }

  func test_animate_delayed_schedulesAnimation() throws {
    // given: a layer with partial opacity
    let layer = CALayer()
    layer.opacity = 0.2

    // when: animating the opacity with a delay
    layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 1, delay: 0.5))

    // then: the model value is set at dispatch, and the animation is scheduled in the future by the delay, holding
    // the from delta so the layer keeps rendering the old value during the delay window
    expect(layer.opacity) == 1
    let animation = try unwrap(layer.animation(forKey: "opacity") as? CABasicAnimation)
    expect(try unwrap(animation.fromValue as? Float)).to(beApproximatelyEqual(to: -0.8, within: 1e-6))
    expect(animation.toValue as? Float) == 0
    expect(animation.fillMode) == .backwards

    let now = layer.currentTime
    expect(animation.beginTime - now).to(beApproximatelyEqual(to: 0.5, within: 0.1))
  }

  func test_animate_zeroDuration_appliesModelImmediately() {
    // given: a layer with partial opacity
    let layer = CALayer()
    layer.opacity = 0.2

    // when: animating the opacity with a zero duration and no delay
    layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 0))

    // then: a zero-duration timing without a delay applies the model value immediately
    expect(layer.opacity) == 1
    expect(layer.animationKeys()) == nil
  }

  func test_animate_delayed_zeroDuration_schedulesSnap() throws {
    // given: a layer with partial opacity
    let layer = CALayer()
    layer.opacity = 0.2

    // when: animating the opacity with a zero duration and a delay
    layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 0, delay: 0.5))

    // then: a zero-duration timing with a delay is a scheduled snap: the animation holds the old value for the
    // delay window, then applies the model value as an instant change
    expect(layer.opacity) == 1
    let animation = try unwrap(layer.animation(forKey: "opacity") as? CABasicAnimation)
    expect(try unwrap(animation.fromValue as? Float)).to(beApproximatelyEqual(to: -0.8, within: 1e-6))
    expect(animation.duration).to(beApproximatelyEqual(to: 0.0001, within: 1e-9))

    let now = layer.currentTime
    expect(animation.beginTime - now).to(beApproximatelyEqual(to: 0.5, within: 0.1))
  }

  func test_animateBy_numberSizeAndPoint() throws {
    let timing = AnimationTiming.linear(duration: 2)
    let changes: [(keyPath: String, start: AdditiveValue, animate: (CALayer) -> Void, halfway: AdditiveValue)] = [
      ("borderWidth", .number(2), { $0.animate(keyPath: "borderWidth", by: 4, timing: timing) }, .number(4)),
      ("opacity", .number(0), { $0.animate(keyPath: "opacity", by: Float(1), timing: timing) }, .number(0.5)),
      ("bounds.size", .size(10, 20), { $0.animate(keyPath: "bounds.size", by: CGSize(width: 20, height: -10), timing: timing) }, .size(20, 15)),
      ("position", .point(10, 20), { $0.animate(keyPath: "position", by: CGPoint(x: 100, y: -10), timing: timing) }, .point(60, 15)),
    ]
    for (keyPath, start, animate, halfway) in changes {
      // given:
      let timeline = PausedTimeline(keyPath, start)

      // when:
      animate(timeline.layer)

      // then:
      try timeline.expectShown(keyPath, halfway, at: 101)
    }
  }

  func test_animateBy_distanceOfAnotherKind_leavesTheLayerAlone() {
    // given:
    var messages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      messages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 50, height: 50)
    layer.transform = CATransform3DMakeScale(2, 2, 1)

    // when: a size for a point, a number for a value that doesn't add up and for no value, and a rect, which can't have a
    // negative size
    layer.animate(keyPath: "position", by: CGSize(width: 1, height: 2), timing: .linear(duration: 1))
    layer.animate(keyPath: "transform", by: 1.0, timing: .linear(duration: 1))
    layer.animate(keyPath: "backgroundColor", by: 1.0, timing: .linear(duration: 1))
    layer.animate(keyPath: "bounds", by: AdditiveValue(kind: .rect, components: SIMD4(0, 0, -20, -20)), timing: .linear(duration: 1))

    // then:
    expect(messages) == [
      "position can't move by (1.0, 2.0)",
      "transform can't move by 1.0",
      "backgroundColor can't move by 1.0",
      "bounds can't move by (0.0, 0.0, -20.0, -20.0)",
    ]
    expect(layer.animationKeys()) == nil
    expect(layer.position) == .zero
    expect(layer.transform.m11) == 2
    expect(layer.bounds) == CGRect(x: 0, y: 0, width: 50, height: 50)
  }

  func test_animateBy_pastTheRange_movesByLess() throws {
    for (keyPath, start, distance, end) in [("opacity", 0.5, 1, 1), ("shadowOpacity", 0.5, -1, 0), ("cornerRadius", 5, -20, 0)] as [(String, Double, Double, Double)] {
      // given:
      let timeline = PausedTimeline(keyPath, .number(start))

      // when:
      timeline.layer.animate(keyPath: keyPath, by: .number(distance), timing: .linear(duration: 2))

      // then:
      try timeline.expectShown(keyPath, .number((start + end) / 2), at: 101)
      try timeline.expectModelValue(keyPath, .number(end))
    }
  }

  func test_animateBy_atATime_beginsThen() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // given:
      let timeline = PausedTimeline(keyPath, start)

      // when: changes made in the past, now and later, with and without a delay
      timeline.layer.animate(keyPath: keyPath, by: distance, timing: .linear(duration: 2), at: 99)
      timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: -0.5), timing: .linear(duration: 1, delay: 1), at: 101)
      timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.25), timing: .linear(duration: 0), at: 104)

      // then:
      for (time, progress) in [(100, 0.5), (101, 1), (102, 1), (102.5, 0.75), (103, 0.5), (103.9, 0.5), (104.01, 0.75)] {
        // Core Animation rounds the end of a very short animation
        try timeline.expectShown(keyPath, start + distance.scaled(by: progress), at: time, within: time > 104 ? 0.03 : 1e-4)
      }
      try timeline.expectModelValue(keyPath, start + distance.scaled(by: 0.75))
    }
  }

  func test_animateBy_withoutADuration_changesAtOnce() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      for time in [nil, 99, 100] as [TimeInterval?] {
        // given:
        let timeline = PausedTimeline(keyPath, start)

        // when:
        timeline.layer.animate(keyPath: keyPath, by: distance, timing: .linear(duration: 0), at: time)

        // then:
        expect(timeline.layer.animationKeys(), keyPath) == nil
        try timeline.expectModelValue(keyPath, start + distance)
      }
    }
  }

  func test_animateBy_withoutADuration_atTimeZero_changesAtOnce() {
    // given: a layer whose time is zero
    let layer = CALayer()
    layer.speed = 0
    expect(layer.currentTime) == 0

    // when:
    layer.animate(keyPath: "borderWidth", by: .number(4), timing: .linear(duration: 0), at: 0)

    // then:
    expect(layer.animationKeys()) == nil
    expect(layer.borderWidth) == 4
  }

  func test_animateBy_atATime_whileAnimationsBeginAtTheCommit_beginsThen() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // given: a change in flight, while animations begin at the commit
      let timeline = PausedTimeline(keyPath, start)
      timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.5), timing: .linear(duration: 4), at: 100)
      CATransaction.flush()
      AnimationClock.beginsAtCommit = true
      defer {
        AnimationClock.beginsAtCommit = false
      }

      // when: a change that commits later than its time
      timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.5), timing: .linear(duration: 4), at: 100)
      timeline.show(at: 101)

      // then:
      for (time, progress) in [(101, 0.25), (102, 0.5), (103, 0.75)] as [(TimeInterval, Double)] {
        try timeline.expectShown(keyPath, start + distance.scaled(by: progress), at: time, within: 1e-3)
      }
    }
  }

  func test_animate_duringARunningChange_whileAnimationsBeginAtTheCommit() throws {
    for (keyPath, start, distance) in PausedTimeline.changes where AnimatedValueRange(keyPath: keyPath) != .any {
      for movesByDistance in [false, true] {
        // given: a change that runs for two seconds
        let timeline = PausedTimeline(keyPath, start)
        let half = distance.scaled(by: 0.5)
        timeline.layer.animate(keyPath: keyPath, by: half, timing: .linear(duration: 4))
        timeline.show(at: 102)

        // when: another one joins it while animations begin at the commit, which comes half a second later
        AnimationClock.beginsAtCommit = true
        if movesByDistance {
          timeline.layer.animate(keyPath: keyPath, by: half, timing: .linear(duration: 4))
        } else {
          timeline.layer.animate(keyPath: keyPath, to: (start + distance).components.x, timing: .linear(duration: 4))
        }
        AnimationClock.beginsAtCommit = false
        timeline.show(at: 102.5)

        // then: the running one goes on, and the other one began when it was made
        for (time, progress) in [(102.5, 0.625 + 0.125), (103, 0.75 + 0.25), (105, 1 + 0.75), (107, 2)] {
          try timeline.expectShown(keyPath, start + half.scaled(by: progress), at: time, within: 1e-3)
        }
      }
    }
  }

  func test_animateBy_atATime_withLaterChanges_whileAnimationsBeginAtTheCommit() throws {
    for animate in [
      { $0.animate(keyPath: $1, by: .number(10), timing: .linear(duration: 4), at: 100) },
      { $0.animate(keyPath: $1, to: 10.0, timing: .linear(duration: 4), updateAnimation: { $0.beginTime = 100 }) },
    ] as [(CALayer, String) -> Void] {
      // given: a change at a time, while animations begin at the commit
      let timeline = PausedTimeline("cornerRadius", .number(0))
      AnimationClock.beginsAtCommit = true
      defer {
        AnimationClock.beginsAtCommit = false
      }
      animate(timeline.layer, "cornerRadius")

      // when: changes without a time, and a commit that comes later
      timeline.layer.animate(keyPath: "cornerRadius", by: .number(4), timing: .linear(duration: 4))
      timeline.layer.animate(keyPath: "cornerRadius", by: .number(6), timing: .linear(duration: 4))
      timeline.show(at: 101)

      // then: the first change keeps its time, and the others begin with it
      try timeline.expectShown("cornerRadius", .number(5), at: 101, within: 1e-3)
    }
  }

  func test_animateTo_withoutADuration_betweenOverlappingChanges_changesAtOnce() throws {
    for keyPath in ["borderWidth", "cornerRadius", "opacity", "shadowOpacity"] {
      // given: two changes
      let timeline = PausedTimeline(keyPath, .number(0))
      timeline.layer.animate(keyPath: keyPath, to: 0.1, timing: .linear(duration: 4))
      timeline.layer.animate(keyPath: keyPath, to: 0.2, timing: .linear(duration: 4))

      // when: a change without a duration, and another one with one
      timeline.layer.animate(keyPath: keyPath, to: 0.3, timing: .linear(duration: 0))
      timeline.layer.animate(keyPath: keyPath, to: 0.4, timing: .linear(duration: 4))

      // then: it shows right away, and only the others animate
      try timeline.expectShown(keyPath, .number(0.1), at: 100)
      try timeline.expectShown(keyPath, .number(0.25), at: 102)
      try timeline.expectShown(keyPath, .number(0.4), at: 105)
    }
  }

  func test_animateBy_withoutADuration_betweenOverlappingChanges_changesAtOnce() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // given: two changes
      let timeline = PausedTimeline(keyPath, start)
      let tenth = distance.scaled(by: 0.1)
      timeline.layer.animate(keyPath: keyPath, by: tenth, timing: .linear(duration: 4))
      timeline.layer.animate(keyPath: keyPath, by: tenth, timing: .linear(duration: 4))

      // when: a change without a duration, and another one with one
      timeline.layer.animate(keyPath: keyPath, by: tenth, timing: .linear(duration: 0))
      timeline.layer.animate(keyPath: keyPath, by: tenth, timing: .linear(duration: 4))

      // then: it shows right away, and only the others animate
      try timeline.expectShown(keyPath, start + tenth, at: 100)
      try timeline.expectShown(keyPath, start + tenth.scaled(by: 2.5), at: 102)
      try timeline.expectShown(keyPath, start + tenth.scaled(by: 4), at: 105)
    }
  }

  func test_animate_withoutADuration_whileAnimationsBeginAtTheCommit_keepsTheOthersWaiting() throws {
    // given: two changes that begin at the commit
    let timeline = PausedTimeline("cornerRadius", .number(0))
    AnimationClock.beginsAtCommit = true
    timeline.layer.animate(keyPath: "cornerRadius", by: 4, timing: .linear(duration: 4))
    timeline.layer.animate(keyPath: "cornerRadius", by: 4, timing: .linear(duration: 4))

    // when: a change without a duration, and a commit a second later
    timeline.layer.animate(keyPath: "cornerRadius", by: 2, timing: .linear(duration: 0))
    AnimationClock.beginsAtCommit = false
    timeline.show(at: 101)

    // then: it shows right away, and the others begin at the commit
    try timeline.expectShown("cornerRadius", .number(2), at: 101)
    try timeline.expectShown("cornerRadius", .number(6), at: 103)
  }

  func test_animateBy_atAnEarlierTime_duringASpringThatNeverSettles_startsFromTheValueShown() throws {
    // given: a spring that can't be added up with others
    let timeline = PausedTimeline("opacity", .number(0.3))
    timeline.layer.animate(keyPath: "opacity", by: .number(0.1), timing: .spring(dampingRatio: 0, response: 1))
    let shownBefore = try timeline.shown("opacity", at: 100.6)

    // when:
    timeline.layer.animate(keyPath: "opacity", by: .number(0.5), timing: .linear(duration: 4), at: 99)

    // then: it doesn't jump
    try timeline.expectShown("opacity", shownBefore, at: 100.6)
    try timeline.expectShown("opacity", .number(0.9), at: 104.7)
  }

  func test_animate_scale_layerScaledIn2D_startsFromItsScale() throws {
    // given: a layer scaled in 2D, whose scale along the z axis stays 1
    let timeline = PausedTimeline(frame: CGRect(x: 0, y: 0, width: 10, height: 10), anchorPoint: CGPoint(x: 0.5, y: 0.5))
    timeline.layer.disableActions(for: "transform") {
      timeline.layer.transform = CATransform3DMakeScale(2, 2, 1)
    }
    CATransaction.flush()

    // when:
    timeline.layer.animate(keyPath: "transform.scale", to: CGFloat(4), timing: .linear(duration: 2))

    // then: it goes from 2 to 4
    for (time, scale) in [(100, 2), (101, 3), (101.999, 4)] as [(TimeInterval, CGFloat)] {
      timeline.show(at: time)
      expect(try timeline.layer.presentation().unwrap().transform.m11, "\(time)").to(beApproximatelyEqual(to: scale, within: 0.01))
    }
  }

  func test_animate_delayedScale_withoutAFromValue_layerScaledIn2D_startsFromItsScale() throws {
    // an animation of the whole transform can't be evaluated for the scale, so it's read from the presentation layer, or
    // from the model layer before a commit
    for (hasTransformAnimation, isCommitted, scale) in [(false, true, 2), (true, true, 4), (true, false, 2)] as [(Bool, Bool, CGFloat)] {
      // given: a layer scaled in 2D, and an animation that scales it by 2 more
      let timeline = PausedTimeline(frame: CGRect(x: 0, y: 0, width: 10, height: 10), anchorPoint: CGPoint(x: 0.5, y: 0.5))
      let layer = isCommitted ? timeline.layer : CALayer()
      layer.disableActions(for: "transform") {
        layer.transform = CATransform3DMakeScale(2, 2, 1)
      }
      if hasTransformAnimation {
        let animation = CABasicAnimation(keyPath: "transform")
        animation.isAdditive = true
        animation.fromValue = CATransform3DMakeScale(2, 2, 1)
        animation.toValue = CATransform3DMakeScale(2, 2, 1)
        animation.duration = 4
        layer.add(animation, forKey: "transform")
      }
      if isCommitted {
        CATransaction.flush()
      }

      // when:
      layer.animate(keyPath: "transform.scale", timing: .linear(duration: 1, delay: 1), from: { _ in nil as CGFloat? }, to: { _ in 4 as CGFloat? })

      // then: it holds the scale that the layer shows during the delay
      let animation = try unwrap(layer.animation(forKey: "transform.scale") as? CABasicAnimation)
      expect(animation.fromValue as? CGFloat, "\(hasTransformAnimation) \(isCommitted)") == scale
    }
  }

  func test_animate_delayed_beginTime_usesLayerTimeSpace() throws {
    // given: a layer with a doubled time speed and partial opacity
    let layer = CALayer()
    layer.speed = 2
    layer.opacity = 0.2

    // when: animating the opacity with a delay
    layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 1, delay: 0.5))

    // then: the delay is expressed in the layer's time space, which runs at twice the media time for this layer,
    // so the begin time is the layer's current time plus the delay (far from the media time plus the delay)
    let animation = try unwrap(layer.animation(forKey: "opacity") as? CABasicAnimation)
    let layerNow = layer.currentTime
    expect(animation.beginTime - layerNow).to(beApproximatelyEqual(to: 0.5, within: 0.1))
    expect(abs(animation.beginTime - (AnimationClock.now + 0.5))).toNot(beApproximatelyEqual(to: 0, within: 1))
  }

  func test_animate_beginsAtTheClocksTimeInTheLayersTimeSpace() throws {
    // given: a layer in a layer tree whose time runs at twice the media time
    let root = CALayer()
    root.speed = 2
    let layer = CALayer()
    root.addSublayer(layer)
    layer.opacity = 0.2

    // when: at the media time 1000, animating the opacity, and the corner radius after a delay
    AnimationClock.sharingTime(at: 1000) {
      layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 1))
      layer.animate(keyPath: "cornerRadius", to: CGFloat(10), timing: .linear(duration: 1, delay: 0.5))
    }

    // then: the animations begin at 1000 in the layer's time space, 2000, the delayed one after its delay, instead of
    // at a time Core Animation sets when the transaction commits
    expect(try layer.animation(forKey: "opacity").unwrap().beginTime) == 2000
    expect(try layer.animation(forKey: "cornerRadius").unwrap().beginTime) == 2000.5
  }

  func test_animate_hosted_showsTheValueItsBeginTimeGives() throws {
    // given: a layer hosted in a window, at an x of 5, in a new turn of the run loop, so an animation added now begins
    // now
    let testWindow = TestWindow()
    let layer = CALayer()
    testWindow.layer.addSublayer(layer)
    layer.frame = CGRect(x: 0, y: 0, width: 10, height: 10)
    RunLoop.main.run(until: Date())

    // when: animating the x to 1005 linearly over 10 seconds, 100 points per second, and the transaction commits 50 ms
    // later, as it does when the main thread is busy. the animation has no timing function, so Core Animation paces it
    // linearly instead of solving the linear timing function's curve, which it does only to within 1e-5 of the change,
    // 0.01 points here, too loose for the bounds below
    layer.animate(keyPath: "position.x", to: CGFloat(1005), timing: .linear(duration: 10), updateAnimation: { $0.timingFunction = nil })
    let beginTime = try layer.convertTime(layer.animation(forKey: "position.x").unwrap().beginTime, to: nil)
    Thread.sleep(forTimeInterval: 0.05)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))

    // then: the layer shows the x the timing gives from the begin time at the time it's read, instead of from the commit
    for _ in 0 ..< 5 {
      let timeBefore = CACurrentMediaTime()
      let shownX = try Double(layer.presentation().unwrap().position.x)
      let timeAfter = CACurrentMediaTime()
      expect(shownX).to(beBetween(5 + 100 * (timeBefore - beginTime), and: 5 + 100 * (timeAfter - beginTime)))
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
    }
  }

  func test_animate_negativeDelay_beginsNow() throws {
    for delay: TimeInterval in [-0.5, -2, -.infinity] {
      // given: a layer with partial opacity
      let layer = CALayer()
      layer.opacity = 0.2

      // when: animating the opacity with a negative delay
      layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 1, delay: delay))

      // then: the animation begins now, as without a delay, instead of that far in the past
      expect(try layer.animation(forKey: "opacity").unwrap().beginTime, "delay \(delay)") == layer.currentTime
    }
  }

  func test_animate_pausedTimelineAtZero_beginsAtZero() throws {
    // given: a layer hosted in a window at an opacity of 0, on a timeline paused at zero
    let testWindow = TestWindow()
    let root = CALayer()
    root.speed = 0
    root.timeOffset = 0
    testWindow.layer.addSublayer(root)
    let layer = CALayer()
    root.addSublayer(layer)
    layer.opacity = 0
    CATransaction.flush()

    // when: animating the opacity to 1 over two seconds at the timeline's zero, then moving the timeline to 1 before the
    // transaction commits, and on to 1.5
    layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 2))
    root.timeOffset = 1
    CATransaction.flush()
    root.timeOffset = 1.5
    CATransaction.flush()

    // then: the animation keeps a begin time at zero, instead of the time of the commit, which Core Animation gives a
    // begin time of zero, so it shows three quarters of the way
    expect(try layer.animation(forKey: "opacity").unwrap().beginTime) == .leastNormalMagnitude
    expect(try layer.presentation().unwrap().opacity).to(beApproximatelyEqual(to: 0.75, within: 1e-6))
  }

  func test_animate_delayed_nilFromValue_resolvesAtDispatch() throws {
    // given: an unhosted layer with a green background
    let red = CGColor(red: 1, green: 0, blue: 0, alpha: 1)
    let green = CGColor(red: 0, green: 1, blue: 0, alpha: 1)

    let layer = CALayer()
    layer.backgroundColor = green

    // when: animating the background color with a delay, with a from closure that resolves to nil because an
    // unhosted layer has no presentation
    layer.animate(
      keyPath: "backgroundColor",
      timing: .linear(duration: 1, delay: 0.5),
      from: { $0.presentation()?.backgroundColor },
      to: { _ in red }
    )

    // then: the nil from value is resolved at dispatch from the model value, so the scheduled animation's fill can
    // hold the old value during the delay window instead of showing the target
    let animation = try unwrap(layer.animation(forKey: "backgroundColor") as? CABasicAnimation)
    expect(try unwrap(animation.fromValue) as! CGColor) == green // swiftlint:disable:this force_cast
    expect(layer.backgroundColor) == red
  }

  func test_animate_atALaterTime_nilFromValue_resolvesAtDispatch() throws {
    // given: a layer in a timeline at 100
    let timeline = PausedTimeline("borderWidth", .number(2))

    // when: a change that is made later, without a start value
    timeline.layer.animate(keyPath: "borderWidth", timing: .linear(duration: 2), at: 101, from: { _ in CGFloat?.none }, to: { _ in 6 }, model: nil)

    // then: it shows the old value until then
    try timeline.expectShown("borderWidth", .number(2), at: 100.5)
    try timeline.expectShown("borderWidth", .number(4), at: 102)
  }

  func test_animate_delayed_nilFromValue_animationInFlight_resolvesToTheShownValue() throws {
    // given: an unhosted layer whose background color animates from red to blue over two seconds, from 1000
    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
    let blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    let layer = CALayer()
    AnimationClock.sharingTime(at: 1000) {
      layer.animate(keyPath: "backgroundColor", timing: .linear(duration: 2), from: { _ in red }, to: { _ in blue })
    }

    // when: a quarter of the way, animating the background color to green with a delay, from a nil value
    AnimationClock.sharingTime(at: 1000.5) {
      layer.animate(
        keyPath: "backgroundColor",
        timing: .linear(duration: 1, delay: 0.5),
        from: { _ -> CGColor? in nil },
        to: { _ in CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1) }
      )
    }

    // then: the nil from value is resolved to the color the layer shows at the clock's time, a quarter of the way to
    // blue, instead of the model color
    let animation = try unwrap(layer.animation(forKey: "backgroundColor") as? CABasicAnimation)
    try expectExtendedSRGBComponents(of: colorValue(animation.fromValue), toBe: [0.75, 0, 0.25, 1])
  }

  func test_animate_delayed_nilFromValue_unevaluableAnimationInFlight_resolvesToTheModelValue() throws {
    // given: an unhosted green layer with a cubic keyframe animation of its background color from blue, which can't be
    // evaluated
    let green = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)
    let layer = CALayer()
    layer.backgroundColor = green
    let keyframeAnimation = CAKeyframeAnimation(keyPath: "backgroundColor")
    keyframeAnimation.values = [CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1), green]
    keyframeAnimation.calculationMode = .cubic
    keyframeAnimation.duration = 2
    layer.add(keyframeAnimation, forKey: "keyframes")

    // when: animating the background color to red with a delay, from a nil value
    layer.animate(
      keyPath: "backgroundColor",
      timing: .linear(duration: 1, delay: 0.5),
      from: { _ -> CGColor? in nil },
      to: { _ in CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1) }
    )

    // then: the layer has no presentation layer to fall back to, so the nil from value is resolved to the model color
    let animation = try unwrap(layer.animation(forKey: "backgroundColor") as? CABasicAnimation)
    expect(try colorValue(animation.fromValue)) == green
  }

  func test_animate_delayed_holdsFromValueDuringDelayWindow() throws {
    // given: a layer hosted in a window with partial opacity, in a new turn of the run loop, so an animation added now
    // begins now
    let testWindow = TestWindow()

    let layer = CALayer()
    testWindow.layer.addSublayer(layer)
    layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    layer.opacity = 0.2
    RunLoop.main.run(until: Date())

    // when: animating the opacity with a delay and a completion delegate
    var isCompleted = false
    layer.animate(
      keyPath: "opacity",
      to: Float(1),
      timing: .linear(duration: 0.2, delay: 0.5),
      updateAnimation: {
        $0.delegate = AnimationDelegate(animationDidStop: { _, _ in
          isCompleted = true
        })
      }
    )

    // then: during the delay window, the model is at the target while the presentation holds the old value
    expect(layer.presentation()).toEventuallyNot(beNil())
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
    expect(layer.opacity) == 1
    expect(try unwrap(layer.presentation()).opacity).to(beApproximatelyEqual(to: 0.2, within: 0.05))
    expect(isCompleted) == false

    // then: the animation completes after the delay and the duration, landing at the target
    expect(isCompleted).toEventually(beTrue(), timeout: 2)
    expect(try unwrap(layer.presentation()).opacity).to(beApproximatelyEqual(to: 1, within: 0.05))
  }

  #if canImport(AppKit)
  func test_animate_springThatIsCutOff_showsTheEndAfterIt() throws {
    // given: a rendered layer
    let renderer = try PausedLayerRenderer(time: 10)

    // when: it fades out with a spring that is cut off long before it settles
    renderer.layer.animate(keyPath: "opacity", to: Float(0), timing: .spring(dampingRatio: 1, response: 1, duration: 0.2))

    // then: it's partly faded right before the end, and nothing of it shows once the animation ended
    renderer.move(to: 10.199)
    expect(renderer.renderedOpacity()) > 0.5
    renderer.move(to: 10.201)
    expect(renderer.renderedOpacity()) == 0
  }
  #endif

  func test_animate_updateAnimation_thatNeverEndsTheAnimation_asserts() {
    let spring = AnimationTiming.spring(dampingRatio: 0.5, response: 0.5)
    typealias Animate = (CALayer, @escaping (CABasicAnimation) -> Void) -> Void
    let functions: [(name: String, animate: Animate)] = [
      ("number", { $0.animate(keyPath: "borderWidth", to: CGFloat(5), timing: spring, updateAnimation: $1) }),
      ("number that overlaps another", { layer, update in
        layer.animate(keyPath: "cornerRadius", to: CGFloat(5), timing: spring)
        layer.animate(keyPath: "cornerRadius", to: CGFloat(8), timing: spring, updateAnimation: update)
      }),
      ("size", { $0.animate(keyPath: "shadowOffset", to: CGSize(width: 5, height: 5), timing: spring, updateAnimation: $1) }),
      ("point", { $0.animate(keyPath: "position", to: CGPoint(x: 5, y: 5), timing: spring, updateAnimation: $1) }),
      ("values", { $0.animate(keyPath: "zPosition", timing: spring, from: { _ in CGFloat(0) }, to: { _ in CGFloat(5) }, updateAnimation: $1) }),
    ]
    func durationMessage(_ duration: TimeInterval) -> String {
      "updateAnimation can't set a duration of \(duration), use a timing with a zero duration to set the value at once"
    }
    let keptMessage = "updateAnimation can't turn off isRemovedOnCompletion, the layer keeps the value it's animated to without it"
    let updates: [(update: (CABasicAnimation) -> Void, messages: [String])] = [
      ({ $0.duration = 0 }, [durationMessage(0)]),
      ({ $0.duration = -1 }, [durationMessage(-1)]),
      ({ $0.isRemovedOnCompletion = false }, [keptMessage]),
      ({ $0.duration = 0.001 }, []),
    ]

    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    for (name, animate) in functions {
      for (update, messages) in updates {
        // when: animating with a closure that updates the animation
        assertionMessages = []
        animate(CALayer(), update)

        // then: it asserts, once, only when the animation wouldn't end or wouldn't be removed
        expect(assertionMessages, name) == messages
      }
    }
  }

  func test_animationKey() {
    // when: animating without an explicit key
    do {
      let layer = CALayer()
      layer.animate(
        keyPath: "position",
        timing: .easeInEaseOut(duration: 1),
        from: { _ in CGPoint(x: 100, y: 100) },
        to: { _ in CGPoint(x: 200, y: 200) }
      )

      // then: the key path is used as the animation key
      expect(layer.animationKeys()) == ["position"]
    }

    // when: animating with an explicit key
    do {
      let layer = CALayer()
      layer.animate(
        key: "test",
        keyPath: "position",
        timing: .easeInEaseOut(duration: 1),
        from: { _ in CGPoint(x: 100, y: 100) },
        to: { _ in CGPoint(x: 200, y: 200) }
      )

      // then: the explicit key is used as the animation key
      expect(layer.animationKeys()) == ["test"]
    }
  }

  func test_animationKey_additive() {
    // when: adding an additive animation without an explicit key
    do {
      let layer = CALayer()
      layer.animate(
        keyPath: "position",
        timing: .easeInEaseOut(duration: 1),
        from: { $0.position - CGPoint(x: 100, y: 100) },
        to: { _ in .zero },
        model: { _ in CGPoint(x: 100, y: 100) },
        updateAnimation: { $0.isAdditive = true }
      )

      // then: the key path is used as the animation key
      expect(layer.animationKeys()) == ["position"]

      // when: adding another additive animation with the same key path
      layer.animate(
        keyPath: "position",
        timing: .easeInEaseOut(duration: 1),
        from: { $0.position - CGPoint(x: 100, y: 100) },
        to: { _ in .zero },
        model: { _ in CGPoint(x: 100, y: 100) },
        updateAnimation: { $0.isAdditive = true }
      )

      // then: a unique key is generated
      expect(layer.animationKeys()) == ["position", "position-1"]
    }

    // when: adding an additive animation with an explicit key
    do {
      let layer = CALayer()
      layer.animate(
        key: "test",
        keyPath: "position",
        timing: .easeInEaseOut(duration: 1),
        from: { $0.position - CGPoint(x: 100, y: 100) },
        to: { _ in .zero },
        model: { _ in CGPoint(x: 100, y: 100) },
        updateAnimation: { $0.isAdditive = true }
      )

      // then: the explicit key is used as the animation key
      expect(layer.animationKeys()) == ["test"]

      // when: adding another additive animation with the same explicit key
      layer.animate(
        key: "test",
        keyPath: "position",
        timing: .easeInEaseOut(duration: 1),
        from: { $0.position - CGPoint(x: 100, y: 100) },
        to: { _ in .zero },
        model: { _ in CGPoint(x: 100, y: 100) },
        updateAnimation: { $0.isAdditive = true }
      )

      // then: a unique key is generated
      expect(layer.animationKeys()) == ["test", "test-1"]
    }
  }

  // MARK: - uniqueAnimationKey

  func test_uniqueAnimationKey_noExistingAnimations() {
    // given: a layer with no animations
    let layer = CALayer()

    // then: the original key is returned
    expect(layer.uniqueAnimationKey(key: "opacity")) == "opacity"
  }

  func test_uniqueAnimationKey_withExistingAnimations() {
    // given: a layer with existing animations
    let layer = CALayer()

    let animation = CABasicAnimation()
    layer.add(animation, forKey: "position")
    layer.add(animation, forKey: "position-1")

    // then: the next available key is generated
    expect(layer.uniqueAnimationKey(key: "position")) == "position-2"
  }

  func test_uniqueAnimationKey_withNonSequentialKeys() {
    // given: a layer with existing animations with non-sequential keys
    let layer = CALayer()

    let animation = CABasicAnimation()
    layer.add(animation, forKey: "position")
    layer.add(animation, forKey: "position-2")

    // then: the next sequential number is still used
    expect(layer.uniqueAnimationKey(key: "position")) == "position-1"
  }

  // MARK: - anyValue

  func test_anyValue_any() {
    // given: an object in an `Any`
    weak var weakObject: NSObject?
    do {
      let object = NSObject()
      weakObject = object
      let value: Any = object

      // when: passing the value on as an `Any`
      let anyValue = CALayer.anyValue(value)

      // then: it's the object
      expect(anyValue as? NSObject) === object
    }

    // then: the object is released with its owners, so passing it on doesn't leak it
    expect(weakObject) == nil
  }

  func test_anyValue_otherType() {
    // given: values of other types
    let size = CGSize(width: 1, height: 2)
    let optionalRadius: CGFloat? = 3

    // when: passing them on as `Any`
    let sizeValue = CALayer.anyValue(size)
    let radiusValue = CALayer.anyValue(optionalRadius)

    // then: each is its value
    expect(sizeValue as? CGSize) == size
    expect(radiusValue as? CGFloat) == 3
  }
}
