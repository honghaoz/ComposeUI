//
//  AnimatedChangeTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/30/26.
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

class AnimatedChangeTests: XCTestCase {

  // MARK: - Stop

  func test_stop_leavesTheValueShown() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // given: a property halfway through a change
      let timeline = PausedTimeline(keyPath, start)
      let change = timeline.layer.animate(keyPath: keyPath, by: distance, timing: .linear(duration: 2))
      timeline.show(at: 101)

      // when:
      expect(change.distance.components, keyPath) == distance.components
      change.stop()

      // then: it stays there, without an animation
      expect(change.distance.components, keyPath) == distance.scaled(by: 0.5).components
      expect(timeline.layer.animationKeys(), keyPath) == nil
      for time in [101.0, 103] {
        try timeline.expectShown(keyPath, start + distance.scaled(by: 0.5), at: time)
      }
      try timeline.expectModelValue(keyPath, start + distance.scaled(by: 0.5))
    }
  }

  func test_stop_otherChangesGoOn() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // given: a property with two changes
      let timeline = PausedTimeline(keyPath, start)
      let first = timeline.layer.animate(keyPath: keyPath, by: distance, timing: .linear(duration: 2))
      timeline.move(to: 101)
      timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: -0.5), timing: .linear(duration: 2))
      try timeline.expectShown(keyPath, start + distance.scaled(by: 0.5), at: 101)
      try timeline.expectShown(keyPath, start + distance.scaled(by: 0.625), at: 101.5)

      // when:
      first.stop()

      // then: only the second one goes on
      try timeline.expectShown(keyPath, start + distance.scaled(by: 0.625), at: 101.5)
      try timeline.expectShown(keyPath, start + distance.scaled(by: 0.5), at: 102)
      try timeline.expectShown(keyPath, start + distance.scaled(by: 0.25), at: 103)
      try timeline.expectModelValue(keyPath, start + distance.scaled(by: 0.25))
    }
  }

  func test_stop_beforeTheChangeBegins_neverShowsIt() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // given: a change that begins later
      let timeline = PausedTimeline(keyPath, start)
      let change = timeline.layer.animate(keyPath: keyPath, by: distance, timing: .linear(duration: 1, delay: 1))

      // when:
      change.stop()

      // then:
      expect(change.distance.isZero, keyPath) == true
      expect(timeline.layer.animationKeys(), keyPath) == nil
      try timeline.expectShown(keyPath, start, at: 101.5)
    }
  }

  func test_stop_whileAnimationsBeginAtTheCommit_keepsTheChangesTimes() throws {
    for keyPath in ["borderWidth", "opacity"] {
      // given: two changes
      let timeline = PausedTimeline(keyPath, .number(0))
      let change = timeline.layer.animate(keyPath: keyPath, by: .number(0.4), timing: .linear(duration: 4))
      timeline.layer.animate(keyPath: keyPath, by: .number(0.4), timing: .linear(duration: 4))
      timeline.show(at: 101)

      // when: one stops, and the commit comes later
      AnimationClock.beginsAtCommit = true
      change.stop()
      AnimationClock.beginsAtCommit = false
      timeline.show(at: 101.5)

      // then: both are where they would be without the commit
      for time in [101.5, 102, 103, 104] {
        let shown = 0.1 * (time - 100) + 0.1
        try timeline.expectShown(keyPath, .number(shown), at: time, within: 1e-3)
      }
    }
  }

  func test_stop_springThatNeverSettles() throws {
    // given: a spring without damping, which is at its value after a quarter of a second
    let timeline = PausedTimeline("borderWidth", .number(0))
    let change = timeline.layer.animate(keyPath: "borderWidth", by: .number(4), timing: .spring(dampingRatio: 0, response: 1))
    timeline.show(at: 100.25)

    // when:
    change.stop()

    // then:
    try timeline.expectShown("borderWidth", .number(4), at: 100.25, within: 1e-3)
    try timeline.expectShown("borderWidth", .number(4), at: 110, within: 1e-3)
    try timeline.expectModelValue("borderWidth", .number(4))
  }

  func test_stop_springThatNeverSettles_setSince_endsThere() throws {
    // given: a value that is set during a spring without damping
    let timeline = PausedTimeline("borderWidth", .number(0))
    let change = timeline.layer.animate(keyPath: "borderWidth", by: .number(4), timing: .spring(dampingRatio: 0, response: 1))
    timeline.show(at: 100.5)
    timeline.layer.setKeyPathValue("borderWidth", CGFloat(1))

    // when:
    change.stop()

    // then: it glides there from the value shown
    try timeline.expectShown("borderWidth", .number(5), at: 100.5, within: 1e-3)
    try timeline.expectShown("borderWidth", .number(1), at: 100.5 + Animations.defaultAnimationDuration + 0.01)
  }

  func test_stop_nothingToStop() throws {
    // given: a change that ends, one whose animation is removed, and one of a layer that is gone
    let timeline = PausedTimeline("position", .point(0, 0))
    let ended = timeline.layer.animate(keyPath: "position", by: .point(10, 0), timing: .linear(duration: 1))
    let removed = timeline.layer.animate(keyPath: "borderWidth", by: .number(10), timing: .linear(duration: 1))
    timeline.layer.removeAnimation(forKey: "borderWidth")
    var goneLayer: CALayer? = CALayer()
    let gone = try goneLayer.unwrap().animate(keyPath: "borderWidth", by: .number(10), timing: .linear(duration: 1))
    goneLayer = nil
    let immediate = timeline.layer.animate(keyPath: "shadowRadius", by: .number(1), timing: .linear(duration: 0))

    // when:
    timeline.show(at: 101.5)
    for change in [ended, removed, gone, immediate] {
      change.stop()
    }

    // then: they keep their distances and values
    expect([ended, removed, gone, immediate].map(\.distance.components.x)) == [10, 10, 10, 1]
    expect(timeline.layer.position) == CGPoint(x: 10, y: 0)
    expect(timeline.layer.borderWidth) == 10
    expect(timeline.layer.shadowRadius) == 4
  }

  func test_stop_duringAWaitingChange_thenRetargeted_glidesNow() throws {
    for keyPath in ["opacity", "shadowOpacity", "cornerRadius"] {
      // given: a change that runs, and one that begins later
      let timeline = PausedTimeline(keyPath, .number(0))
      let change = timeline.layer.animate(keyPath: keyPath, by: .number(0.4), timing: .linear(duration: 4))
      timeline.layer.animate(keyPath: keyPath, by: .number(0.5), timing: .linear(duration: 4, delay: 4))
      timeline.show(at: 102)

      // when: the first one stops, and another value is set right after
      change.stop()
      timeline.layer.retarget(keyPath: keyPath, to: AnimatedValueRange(keyPath: keyPath).value(of: .number(0.85)))

      // then: it doesn't wait for the change that begins later
      try timeline.expectShown(keyPath, .number(0.2), at: 102)
      expect(try timeline.shown(keyPath, at: 103).components.x, keyPath) > 0.25
      try timeline.expectShown(keyPath, .number(0.85), at: 108)
    }
  }

  func test_stop_changeThatLandsWithALaterOne_goesOn() throws {
    // given: a long fade, and a shorter one that ends it
    let timeline = PausedTimeline("opacity", .number(1))
    let fade = timeline.layer.animate(keyPath: "opacity", by: .number(-1), timing: .linear(duration: 4))
    timeline.move(to: 101)
    timeline.layer.animateOpacity(to: 1, timing: .linear(duration: 1))
    let shownBefore = try timeline.shown("opacity", at: 101.5)

    // when:
    fade.stop()

    // then:
    expect(fade.distance.components.x) == -1
    try timeline.expectShown("opacity", shownBefore, at: 101.5)
    try timeline.expectShown("opacity", .number(1), at: 102)
  }

  // MARK: - A Value Set Since

  func test_stop_animatedToAValueSince_endsThere() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // a change that goes on after the stop, and one that has landed by then
      for duration in [2, 0.5] {
        // given: a change, and an animation to a value a quarter in
        let timeline = PausedTimeline(keyPath, start)
        let change = timeline.layer.animate(keyPath: keyPath, by: distance, timing: .linear(duration: 4))
        timeline.show(at: 100.25)
        let value = start + distance.scaled(by: 0.5)
        timeline.layer.animate(keyPath: keyPath, to: value, timing: .linear(duration: duration))
        let shownBefore = try timeline.shown(keyPath, at: 101)

        // when:
        change.stop()

        // then: it doesn't jump, and ends at the value, by when the change would have ended
        try timeline.expectShown(keyPath, shownBefore, at: 101)
        try timeline.expectModelValue(keyPath, value)
        for time in [104.01, 106] {
          try timeline.expectShown(keyPath, value, at: time)
        }
      }
    }
  }

  func test_stop_animatedToTheSameValueSince_endsThere() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // given: a change, and an animation to the value that it ends at
      let timeline = PausedTimeline(keyPath, start)
      let change = timeline.layer.animate(keyPath: keyPath, by: distance, timing: .linear(duration: 4))
      timeline.show(at: 101)
      timeline.layer.animate(keyPath: keyPath, to: start + distance, timing: .linear(duration: 1))
      let shownBefore = try timeline.shown(keyPath, at: 102.5)

      // when:
      change.stop()

      // then: it ends at the value, as it was asked for
      try timeline.expectShown(keyPath, shownBefore, at: 102.5)
      try timeline.expectModelValue(keyPath, start + distance)
      try timeline.expectShown(keyPath, start + distance, at: 105)
    }
  }

  func test_stop_fadedToTheSameValueSince_endsThere() throws {
    // given: a change, and a longer fade to the value that it ends at
    let timeline = PausedTimeline("opacity", .number(0))
    let change = timeline.layer.animate(keyPath: "opacity", by: .number(0.5), timing: .linear(duration: 4))
    timeline.show(at: 101)
    timeline.layer.animateOpacity(to: 0.5, timing: .linear(duration: 6))

    // when:
    change.stop()

    // then:
    try timeline.expectShown("opacity", .number(0.125), at: 101)
    try timeline.expectModelValue("opacity", .number(0.5))
    try timeline.expectShown("opacity", .number(0.5), at: 108)
  }

  func test_stop_animatedToAValueSince_otherChangesAddToIt() throws {
    for (keyPath, start, distance) in PausedTimeline.changes where !["opacity", "shadowOpacity"].contains(keyPath) {
      // given: an animation to a value during two changes, and another change after it
      let timeline = PausedTimeline(keyPath, start)
      let changes = [1, 0.5].map { timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: $0), timing: .linear(duration: 4)) }
      let value = start + distance.scaled(by: 0.25)
      timeline.layer.animate(keyPath: keyPath, to: value, timing: .linear(duration: 2))
      let last = timeline.layer.animate(keyPath: keyPath, by: distance.scaled(by: 0.5), timing: .linear(duration: 4))
      timeline.show(at: 101)

      // when: the first ones stop
      changes.forEach { $0.stop() }

      // then: the last one still adds to the value
      try timeline.expectModelValue(keyPath, value + distance.scaled(by: 0.5))

      // when: the last one stops
      last.stop()

      // then: it stays a quarter of its distance away from the value
      try timeline.expectModelValue(keyPath, value + distance.scaled(by: 0.125))
      try timeline.expectShown(keyPath, value + distance.scaled(by: 0.125), at: 106)
    }
  }

  func test_stop_retargetedOrSetSince_endsThere() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      let value = start + distance.scaled(by: 0.5)
      let boxedValue = AnimatedValueRange(keyPath: keyPath).value(of: value)
      for (name, set) in [
        ("retarget", { $0.retarget(keyPath: keyPath, to: value) }),
        ("set", { $0.setKeyPathValue(keyPath, boxedValue) }),
      ] as [(String, (CALayer) -> Void)] {
        for timing in [.linear(duration: 4), .spring(dampingRatio: 0.8, response: 2)] as [AnimationTiming] {
          // given: a change, and a value that is set during it
          let timeline = PausedTimeline(keyPath, start)
          let change = timeline.layer.animate(keyPath: keyPath, by: distance, timing: timing)
          timeline.show(at: 101)
          set(timeline.layer)
          CATransaction.flush()

          // when:
          change.stop()

          // then:
          try timeline.expectModelValue(keyPath, value)
          let shown = try timeline.shown(keyPath, at: 120)
          expect(shown.components.x, "\(name) \(keyPath)").to(beApproximatelyEqual(to: value.components.x, within: 1e-3))
        }
      }
    }
  }

  // MARK: - Transform

  func test_stop_rotationPastHalfATurn() throws {
    // given: layers that compute another angle than the one that was set
    let transforms = [
      CATransform3DIdentity,
      CATransform3DMakeScale(2, 2, 1),
      CATransform3DMakeScale(1, -1, 1),
      CATransform3DMakeRotation(2, 0, 0, 1),
      CATransform3DMakeRotation(0.6, 1, 0, 0),
    ]
    let angles: [Double] = [1, 4, -4, 2 * .pi, 20]
    for (transform, angle) in transforms.flatMap({ transform in angles.map { (transform, $0) } }) {
      let timeline = PausedTimeline("transform.rotation", .number(0))
      timeline.layer.setKeyPathValue("transform", transform)
      CATransaction.flush()
      let change = timeline.layer.animate(keyPath: "transform.rotation", by: angle, timing: .linear(duration: 4))
      timeline.show(at: 102)

      // when:
      change.stop()

      // then: it stays there
      for (time, progress) in [(102, 0.5), (106, 0.5)] as [(TimeInterval, Double)] {
        timeline.show(at: time)
        let expected = CALayer()
        expected.transform = transform
        try expected.setValue((expected.value(forKeyPath: "transform.rotation") as? Double).unwrap() + angle * progress, forKeyPath: "transform.rotation")
        let shown = try timeline.layer.presentation().unwrap().transform
        for (shown, expected) in [(shown.m11, expected.transform.m11), (shown.m12, expected.transform.m12), (shown.m21, expected.transform.m21)] {
          expect(shown, "\(angle) at \(time)").to(beApproximatelyEqual(to: expected, within: 1e-3))
        }
      }
    }
  }

  // MARK: - Range

  func test_stop_othersEndPastTheRange_glidesToItsEnd() throws {
    // given: a fade out, and a fade back in
    let timeline = PausedTimeline("opacity", .number(1))
    let fadeOut = timeline.layer.animate(keyPath: "opacity", by: .number(-1), timing: .linear(duration: 4))
    timeline.move(to: 102)
    timeline.layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 4))
    try timeline.expectShown("opacity", .number(0.5), at: 103)

    // when: the fade out stops, so the fade in alone would end at 1.25
    fadeOut.stop()

    // then: the opacity doesn't jump, only goes up, and ends in the range
    expect(timeline.layer.opacity) == 1
    let values = try stride(from: 103.0, through: 106, by: 0.1).map { try timeline.shown("opacity", at: $0).components.x }
    expect(values[0]).to(beApproximatelyEqual(to: 0.5, within: 1e-4))
    expect(zip(values, values.dropFirst()).allSatisfy { $1 >= $0 - 1e-6 }) == true
    expect(zip(values, values.dropFirst()).allSatisfy { $1 - $0 < 0.05 }) == true
    expect(try values.last.unwrap()).to(beApproximatelyEqual(to: 1, within: 1e-6))
  }

  func test_stop_overshootPastTheRange_endsInRange() throws {
    // given: a spring that overshoots
    let timeline = PausedTimeline("cornerRadius", .number(10))
    let change = timeline.layer.animate(keyPath: "cornerRadius", by: .number(-10), timing: .spring(dampingRatio: 0.2, response: 1))
    timeline.show(at: 100.5)

    // when:
    change.stop()

    // then:
    expect(timeline.layer.cornerRadius) == 0
    expect(timeline.layer.animationKeys()) == nil
  }

  // MARK: - Animate

  func test_viewLayer_updatesTheView() throws {
    // given: a view that fades
    let window = TestWindow()
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
    window.contentView().addSubview(view)
    let layer = view.layer()

    // when:
    let change = layer.animate(keyPath: "opacity", by: .number(-0.5), timing: .linear(duration: 1, delay: 1))

    // then:
    expect(view.alpha) == 0.5

    // when:
    change.stop()

    // then:
    expect(view.alpha) == 1
  }
}

private extension CALayer {

  func animate(keyPath: String, to value: AdditiveValue, timing: AnimationTiming) {
    switch value.value {
    case let point as CGPoint:
      animate(keyPath: keyPath, to: point, timing: timing)
    case let size as CGSize:
      animate(keyPath: keyPath, to: size, timing: timing)
    default:
      animate(keyPath: keyPath, to: value.components.x, timing: timing)
    }
  }

  func retarget(keyPath: String, to value: AdditiveValue) {
    switch value.value {
    case let point as CGPoint:
      retarget(keyPath: keyPath, to: point)
    case let size as CGSize:
      retarget(keyPath: keyPath, to: size)
    default:
      retarget(keyPath: keyPath, to: value.components.x)
    }
  }
}
