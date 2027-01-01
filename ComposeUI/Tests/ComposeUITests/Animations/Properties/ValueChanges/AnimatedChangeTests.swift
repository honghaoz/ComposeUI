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

  func test_stop_afterTheEnd_removesTheAnimation() {
    for keyPath in ["borderWidth", "opacity"] {
      // given: changes that are over, whose animations Core Animation keeps until the next commit
      let timeline = PausedTimeline(keyPath, .number(0))
      let change = timeline.layer.animate(keyPath: keyPath, by: .number(0.4), timing: .linear(duration: 1))
      let other = timeline.layer.animate(keyPath: keyPath, by: .number(0.4), timing: .linear(duration: 2))
      timeline.move(to: 103)
      expect(timeline.layer.animationKeys()) != nil

      // when:
      change.stop()
      other.stop()

      // then:
      expect(timeline.layer.animationKeys(), keyPath) == nil
      expect(change.distance.components.x) == 0.4
    }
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

  func test_stop_fadedSince_goesOnWithTheFade() {
    // given: a change, and a longer fade that takes it over
    let timeline = PausedTimeline("opacity", .number(0))
    let change = timeline.layer.animate(keyPath: "opacity", by: .number(0.5), timing: .linear(duration: 4))
    timeline.show(at: 101)
    var isCompleted = false
    timeline.layer.animateOpacity(to: 0.2, timing: .linear(duration: 6)) { isCompleted = true }
    timeline.show(at: 102)

    // when:
    change.stop()
    CATransaction.flush()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))

    // then: the fade isn't over
    expect(isCompleted) == false
    expect(change.distance.components.x) == 0.5
    expect(timeline.layer.opacity) == 0.2
  }

  // MARK: - Other Animations

  func test_stop_overAGroup_doesNotJump() throws {
    // given: a change that covers a group's animation
    let timeline = PausedTimeline("opacity", .number(1))
    let fade = CABasicAnimation(keyPath: "opacity")
    fade.fromValue = 0
    fade.toValue = 0.8
    fade.duration = 4
    let group = CAAnimationGroup()
    group.animations = [fade]
    group.duration = 4
    group.beginTime = 100
    timeline.layer.add(group, forKey: "group")
    timeline.show(at: 101)
    let change = timeline.layer.animate(keyPath: "opacity", by: .number(-0.5), timing: .linear(duration: 2))
    try timeline.expectShown("opacity", .number(0.35), at: 102)

    // when:
    change.stop()

    // then: it goes on from the value shown, with the group, and ends where half of the change takes it
    try timeline.expectShown("opacity", .number(0.35), at: 102)
    try timeline.expectShown("opacity", .number(0.6), at: 103.01, within: 5e-3)
    try timeline.expectShown("opacity", .number(0.75), at: 105)
    try timeline.expectModelValue("opacity", .number(0.75))
    expect(change.distance.components.x).to(beApproximatelyEqual(to: -0.25, within: 1e-6))
  }

  func test_stop_coveredByALaterAnimation_doesNotJump() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // given: a change, and an animation between two values that covers it
      let timeline = PausedTimeline(keyPath, start)
      let change = timeline.layer.animate(keyPath: keyPath, by: distance, timing: .linear(duration: 4))
      timeline.show(at: 101)
      let values = [0.2, 0.6].map { (start + distance.scaled(by: $0)).value }
      timeline.layer.animate(key: "cover", keyPath: keyPath, timing: .linear(duration: 2), from: { _ in values[0] }, to: { _ in values[1] })
      timeline.show(at: 102)

      // when:
      change.stop()

      // then: the later one goes on as before
      for (time, progress) in [(102, 0.4), (102.5, 0.5), (104, 0.6)] as [(TimeInterval, Double)] {
        try timeline.expectShown(keyPath, start + distance.scaled(by: progress), at: time)
      }
    }
  }

  func test_stop_coveredWithOthersByALaterAnimation_staysCovered() throws {
    for coverTime in [100.0, 101] {
      // given: changes that share an animation, and an animation that begins with them or later and covers them
      let timeline = PausedTimeline("opacity", .number(0))
      let change = timeline.layer.animate(keyPath: "opacity", by: 0.4, timing: .linear(duration: 4))
      timeline.layer.animate(keyPath: "opacity", by: 0.4, timing: .linear(duration: 4))
      timeline.show(at: coverTime)
      timeline.layer.animate(key: "cover", keyPath: "opacity", timing: .linear(duration: 103 - coverTime), from: { _ in 0.2 }, to: { _ in 0.6 })
      let covered = try [102, 102.5, 102.9].map { try timeline.shown("opacity", at: $0) }
      timeline.show(at: 102)

      // when:
      change.stop()

      // then: only the cover shows until it ends, and the other change after it
      for (time, opacity) in zip([102, 102.5, 102.9, 103.5, 104], covered + [.number(0.55), .number(0.6)]) {
        try timeline.expectShown("opacity", opacity, at: time)
      }
    }
  }

  func test_stop_aboveALoopThatBeganWithIt_staysAbove() throws {
    func shownRadius(stopsAnotherChange: Bool) throws -> AdditiveValue {
      // given: a loop, and a change that begins with it, which the range cuts off differently below the loop
      let timeline = PausedTimeline("cornerRadius", .number(10))
      let loop = CABasicAnimation(keyPath: "cornerRadius")
      loop.beginTime = 100
      loop.fromValue = 0
      loop.toValue = -10
      loop.duration = 2
      loop.repeatCount = .infinity
      loop.isAdditive = true
      timeline.layer.add(loop, forKey: "loop")
      timeline.layer.animate(keyPath: "cornerRadius", by: -8, timing: .linear(duration: 4))
      if stopsAnotherChange {
        let change = timeline.layer.animate(keyPath: "cornerRadius", by: 1, timing: .linear(duration: 4, delay: 1))
        timeline.show(at: 100.125)

        // when: another change is stopped before it begins
        change.stop()
      }
      return try (timeline.layer.shownValue(forKeyPath: "cornerRadius", at: 101).flatMap { AdditiveValue($0) }).unwrap()
    }

    // then:
    let radius = try shownRadius(stopsAnotherChange: false)
    expect(radius.isClose(to: .number(6))) == true
    try expect(shownRadius(stopsAnotherChange: true).isClose(to: radius)) == true
  }

  func test_stop_beforeTheChangeBegins_leavesNothingOfIt() {
    // given: a loop that is cut off at the range's end, and a group that makes a change cover the ones before it
    let loop = CABasicAnimation(keyPath: "cornerRadius")
    loop.fromValue = -8
    loop.toValue = -8
    loop.duration = 1
    loop.repeatCount = .infinity
    loop.isAdditive = true
    let groupedAnimation = CABasicAnimation(keyPath: "cornerRadius")
    groupedAnimation.fromValue = 10
    groupedAnimation.toValue = 12
    let group = CAAnimationGroup()
    group.animations = [groupedAnimation]
    group.duration = 10

    for (animation, earlierDistance, distance) in [(loop, 0, -10), (group, 20, 20)] as [(CAAnimation, Double, Double)] {
      let timeline = PausedTimeline("cornerRadius", .number(10))
      animation.beginTime = 100
      timeline.layer.add(animation, forKey: "other")
      timeline.layer.animate(keyPath: "cornerRadius", by: earlierDistance, timing: .linear(duration: 4))
      timeline.show(at: 101)
      let change = timeline.layer.animate(keyPath: "cornerRadius", by: distance, timing: .linear(duration: 4, delay: 1))

      // when:
      change.stop()

      // then:
      expect(timeline.layer.cornerRadius) == 10 + earlierDistance
      expect(change.distance.components.x) == 0
    }
  }

  func test_stop_duringALoopAtTheEndOfTheRange_doesNotJump() throws {
    // given: a loop that Core Animation cuts off at the range's end, and a change that is retargeted in the same turn
    let timeline = PausedTimeline("cornerRadius", .number(10))
    let loop = CABasicAnimation(keyPath: "cornerRadius")
    loop.fromValue = 0
    loop.toValue = -4
    loop.duration = 1
    loop.autoreverses = true
    loop.repeatCount = .infinity
    loop.isAdditive = true
    loop.beginTime = 100
    timeline.layer.add(loop, forKey: "loop")
    let change = timeline.layer.animate(keyPath: "cornerRadius", by: .number(-10), timing: .linear(duration: 4))
    timeline.show(at: 101)
    timeline.layer.animate(keyPath: "cornerRadius", by: .number(-2), timing: .linear(duration: 3))
    timeline.layer.retarget(keyPath: "cornerRadius", to: CGFloat(6))
    let shownBefore = try (timeline.layer.shownValue(forKeyPath: "cornerRadius") as? CGFloat).unwrap()

    // when:
    change.stop()

    // then:
    try timeline.expectShown("cornerRadius", .number(shownBefore), at: 101)
  }

  func test_stop_afterAComponentChanged_staysThere() throws {
    for stopsPosition in [true, false] {
      // given: changes of a position and of its x
      let timeline = PausedTimeline("position", .point(10, 20))
      let change: AnimatedChange
      if stopsPosition {
        change = timeline.layer.animate(keyPath: "position", by: .point(100, 0), timing: .linear(duration: 4))
        timeline.move(to: 101)
        timeline.layer.animate(keyPath: "position.x", by: .number(10), timing: .linear(duration: 4))
      } else {
        change = timeline.layer.animate(keyPath: "position.x", by: .number(100), timing: .linear(duration: 4))
        timeline.move(to: 101)
        timeline.layer.animate(keyPath: "position", by: .point(10, 0), timing: .linear(duration: 4))
      }

      // when: the first one stops halfway
      timeline.show(at: 102)
      change.stop()

      // then: the other one goes on
      try timeline.expectModelValue("position", .point(70, 20))
      try timeline.expectShown("position", .point(62.5, 20), at: 102)
      try timeline.expectShown("position", .point(70, 20), at: 106)
    }
  }

  // MARK: - A Value Set Since

  func test_stop_retargetedAwayAndBack_endsThere() throws {
    // given: a spring, which goes on while another value is set, and then its own end again
    let timeline = PausedTimeline("borderWidth", .number(0))
    let change = timeline.layer.animate(keyPath: "borderWidth", by: .number(10), timing: .spring(dampingRatio: 0.5, response: 4))
    timeline.show(at: 100.5)
    timeline.layer.retarget(keyPath: "borderWidth", to: CGFloat(20))
    timeline.layer.retarget(keyPath: "borderWidth", to: CGFloat(10))

    // when:
    change.stop()

    // then:
    try timeline.expectModelValue("borderWidth", .number(10))
    try timeline.expectShown("borderWidth", .number(10), at: 120)
  }

  func test_stop_retargetedWithoutAGlide_endsThere() throws {
    // given: a spring, and a change of which 6 are left
    let timeline = PausedTimeline("borderWidth", .number(0))
    let change = timeline.layer.animate(keyPath: "borderWidth", by: .number(10), timing: .spring(dampingRatio: 0.5, response: 4))
    timeline.layer.animate(keyPath: "borderWidth", by: .number(8), timing: .linear(duration: 4))
    timeline.show(at: 101)

    // when: a retarget to 6 less has nothing to glide, and the end is set again
    timeline.layer.retarget(keyPath: "borderWidth", to: CGFloat(12))
    expect(timeline.layer.basicAnimations(forKeyPath: "borderWidth").count) == 1
    timeline.layer.setKeyPathValue("borderWidth", CGFloat(18))
    change.stop()

    // then:
    try timeline.expectModelValue("borderWidth", .number(18))
  }

  func test_stop_setSince_thenMovedBackToItsEnd_endsThere() throws {
    // given: another value that is set during a change, and a change from there to the end of the first one
    let timeline = PausedTimeline("borderWidth", .number(0))
    let change = timeline.layer.animate(keyPath: "borderWidth", by: .number(10), timing: .linear(duration: 4))
    timeline.show(at: 101)
    timeline.layer.setKeyPathValue("borderWidth", CGFloat(20))
    timeline.layer.animate(keyPath: "borderWidth", by: .number(-10), timing: .linear(duration: 1))

    // when:
    change.stop()

    // then:
    try timeline.expectModelValue("borderWidth", .number(10))
  }

  func test_stop_setToANearValueSince_endsThere() throws {
    // given:
    let timeline = PausedTimeline("opacity", .number(0))
    let change = timeline.layer.animate(keyPath: "opacity", by: .number(1), timing: .linear(duration: 4))
    timeline.show(at: 101)
    timeline.layer.setKeyPathValue("opacity", Float(0.9995))

    // when:
    change.stop()

    // then:
    try timeline.expectModelValue("opacity", .number(0.9995))
  }

  func test_stop_coverThatNeverSettles_setSince_endsThere() throws {
    // given: a spring without damping, which covers another change as it can't be added to it, and a value set since
    let timeline = PausedTimeline("opacity", .number(0.5))
    timeline.layer.animate(keyPath: "opacity", by: .number(0.1), timing: .linear(duration: 1))
    let change = timeline.layer.animate(keyPath: "opacity", by: .number(0.1), timing: .spring(dampingRatio: 0, response: 1))
    timeline.show(at: 101)
    timeline.layer.setKeyPathValue("opacity", Float(0.4))

    // when:
    change.stop()

    // then:
    try timeline.expectShown("opacity", .number(0.4), at: 110)
  }

  func test_stop_setSince_laterRetargetKeepsASpringRunning() throws {
    // given: a spring and another change, which stops after a value was set, and the same spring alone
    let spring = AnimationTiming.spring(dampingRatio: 0.3, response: 2)
    let timeline = PausedTimeline("position", .point(0, 0))
    let change = timeline.layer.animate(keyPath: "position", by: .point(10, 0), timing: .linear(duration: 1))
    timeline.layer.animate(keyPath: "position", by: .point(100, 0), timing: spring)
    let reference = PausedTimeline("position", .point(-40, 0))
    reference.layer.animate(keyPath: "position", by: .point(100, 0), timing: spring)
    timeline.show(at: 100.25)
    timeline.layer.setKeyPathValue("position", CGPoint(x: 50, y: 0))
    change.stop()

    // when:
    timeline.layer.retarget(keyPath: "position", to: CGPoint(x: 60, y: 0))

    // then: it ends at the later value, and only the spring moves it once the glides have landed
    let glideEnd = try timeline.layer.basicAnimations(forKeyPath: "position").filter { !($0 is CASpringAnimation) }.map { $0.beginTime + $0.duration }.max().unwrap()
    for time in [glideEnd + 0.01, glideEnd + 0.5, glideEnd + 1] {
      try timeline.expectShown("position", reference.shown("position", at: time), at: time, within: 2e-2)
    }
    try timeline.expectModelValue("position", .point(60, 0))
  }

  func test_stop_setDirectlySince_staysThere() throws {
    for (keyPath, start, distance) in PausedTimeline.changes {
      // given: a change, and a value that is set past ComposeUI a quarter in
      let timeline = PausedTimeline(keyPath, start)
      let change = timeline.layer.animate(keyPath: keyPath, by: distance, timing: .linear(duration: 4))
      timeline.show(at: 101)
      CATransaction.disableAnimations {
        timeline.layer.setValue(AnimatedValueRange(keyPath: keyPath).value(of: start + distance.scaled(by: 0.875)), forKeyPath: keyPath)
      }

      // when:
      change.stop()

      // then:
      let end = start + distance.scaled(by: 0.125)
      try timeline.expectShown(keyPath, end, at: 101)
      try timeline.expectModelValue(keyPath, end)
    }
  }

  func test_stop_frameSetSince_endsThere() throws {
    let frame = CGRect(x: 20, y: 30, width: 40, height: 50)
    let updates: [(CALayer) -> Void] = [
      { $0.animateFrame(to: frame, timing: .linear(duration: 1)) },
      { $0.retargetFrame(to: frame) },
    ]
    for update in updates {
      // given: a move and a resize, and a new frame
      let timeline = PausedTimeline(frame: CGRect(x: 0, y: 0, width: 10, height: 10), anchorPoint: CGPoint(x: 0.5, y: 0.5))
      let move = timeline.layer.animate(keyPath: "position", by: .point(100, 0), timing: .linear(duration: 4))
      let resize = timeline.layer.animate(keyPath: "bounds.size", by: .size(20, 0), timing: .linear(duration: 4))
      timeline.show(at: 101)
      update(timeline.layer)

      // when:
      move.stop()
      resize.stop()

      // then:
      expect(timeline.layer.frame) == frame
      try timeline.expectShown("position", .point(40, 55), at: 110)
      try timeline.expectShown("bounds.size", .size(40, 50), at: 110)
    }
  }

  func test_stop_renderableMovedSince_endsThere() throws {
    for transform in [CATransform3DIdentity, CATransform3DMakeScale(2, 2, 1)] {
      // given: changes of a renderable's layer, and a frame that it's placed at during them
      let timeline = PausedTimeline("position", .point(10, 20))
      timeline.layer.transform = transform
      let changes = [
        timeline.layer.animate(keyPath: "position", by: .point(100, 0), timing: .linear(duration: 4)),
        timeline.layer.animate(keyPath: "bounds.size", by: CGSize(width: 20, height: 0), timing: .linear(duration: 4)),
      ]
      timeline.show(at: 101)
      Renderable.layer(timeline.layer).setFrame(CGRect(x: 30, y: 40, width: 50, height: 60))
      let position = timeline.layer.position

      // when:
      changes.forEach { $0.stop() }

      // then:
      expect(timeline.layer.position) == position
      expect(timeline.layer.bounds.size) == CGSize(width: 50, height: 60)
    }
  }

  func test_stop_zPositionSetByARefreshSince_endsThere() throws {
    // given: a change of a rendered layer's z position, which a refresh sets back to the layer's place
    let layer = CALayer()
    let view = ComposeView { LayerNode(layer) }
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    view.refresh(animated: false)
    let zPosition = layer.zPosition
    let change = layer.animate(keyPath: "zPosition", by: 5, timing: .linear(duration: 4))
    expect(layer.zPosition) == zPosition + 5
    view.refresh(animated: false)

    // when:
    change.stop()

    // then:
    expect(layer.zPosition) == zPosition
  }

  func test_stop_componentAnimatedToAValueSince_endsThere() throws {
    for (keyPath, end) in [("position", AdditiveValue.point(100, 40)), ("position.y", .point(25, 40))] {
      // given: a move, and an animation of a component of the position to a value
      let timeline = PausedTimeline("position", .point(0, 0))
      let change = timeline.layer.animate(keyPath: "position", by: .point(100, 0), timing: .linear(duration: 4))
      timeline.show(at: 101)
      if keyPath == "position" {
        timeline.layer.animate(keyPath: "position.y", to: 40, timing: .linear(duration: 1))
      } else {
        // a distance takes nothing over
        timeline.layer.animate(keyPath: "position.y", by: 40, timing: .linear(duration: 1))
      }

      // when:
      change.stop()

      // then:
      try timeline.expectShown("position", .point(25, 0), at: 101)
      try timeline.expectShown("position", end, at: 110)
      try timeline.expectModelValue("position", end)
    }
  }

  func test_stop_retargetedInTheSameTurn_movesNothing() throws {
    for keyPath in ["opacity", "shadowOpacity", "cornerRadius"] {
      // given: a change that begins later, which goes to another value instead
      let timeline = PausedTimeline(keyPath, .number(0))
      timeline.layer.animate(keyPath: keyPath, by: .number(0.2), timing: .linear(duration: 4))
      timeline.show(at: 101)
      let change = timeline.layer.animate(keyPath: keyPath, by: .number(0.2), timing: .linear(duration: 4, delay: 1))
      timeline.layer.retarget(keyPath: keyPath, to: AnimatedValueRange(keyPath: keyPath).value(of: .number(0.9)))

      // when:
      change.stop()

      // then: the property still ends where the other value took it
      expect(change.distance.components.x, keyPath).to(beApproximatelyEqual(to: 0.2, within: 1e-6))
      try timeline.expectShown(keyPath, .number(0.05), at: 101)
      try timeline.expectShown(keyPath, .number(0.9), at: 107)
    }
  }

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

  func test_stop_setToTheSameValueSince_endsThere() throws {
    for (keyPath, distance, set) in [
      ("borderWidth", .number(10), { $0.retarget(keyPath: "borderWidth", to: $0.borderWidth) }),
      ("cornerRadius", .number(10), { $0.retarget(keyPath: "cornerRadius", to: $0.cornerRadius) }),
      ("opacity", .number(-0.5), { $0.retargetOpacity(to: $0.opacity) }),
      ("transform.scale", .number(1), { $0.retargetTransform(to: $0.transform) }),
    ] as [(String, AdditiveValue, (CALayer) -> Void)] {
      // given: a change, and the value that it ends at, which is set during it
      let timeline = PausedTimeline("cornerRadius", .number(0))
      let change = timeline.layer.animate(keyPath: keyPath, by: distance, timing: .linear(duration: 4))
      let end = try (timeline.layer.modelValue(forKeyPath: keyPath).flatMap { AdditiveValue($0) }).unwrap()
      timeline.show(at: 101)
      set(timeline.layer)

      // when:
      change.stop()

      // then:
      try timeline.expectModelValue(keyPath, end)
    }
  }

  func test_stop_refreshedToTheSameValueSince_endsThere() throws {
    let keyPaths = [
      "position", "bounds.size", "zPosition", "transform.scale", "opacity", "borderWidth", "cornerRadius",
      "shadowOpacity", "shadowRadius", "shadowOffset",
    ]
    for isAnimated in [true, false] {
      // given: a layer whose node sets every property that can change by a distance, and its values for two states
      let layer = CALayer()
      var (opacity, length) = (CGFloat(0.75), CGFloat(15))
      let view = ComposeView {
        LayerNode(layer)
          .flexibleSize()
          .transform(CATransform3DMakeScale(length, length, length))
          .opacity(opacity)
          .border(color: .red, width: length)
          .cornerRadius(length)
          .shadow(color: .black, opacity: opacity, radius: length, offset: CGSize(width: length, height: length), path: nil)
          .frame(width: length, height: length)
          .padding(length)
          .frame(width: 100, height: 100, alignment: .topLeft)
          .zIndex(length)
          .animation(.linear(duration: 1))
      }
      view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
      func values() throws -> [AdditiveValue] {
        try keyPaths.map { try (layer.modelValue(forKeyPath: $0).flatMap { AdditiveValue($0) }).unwrap(description: $0) }
      }
      view.refresh(animated: false)
      let ends = try values()
      (opacity, length) = (0.25, 5)
      view.refresh(animated: false)
      let starts = try values()

      // when: changes go to the other state, a refresh gives the layer the values that it then has, and the changes stop
      var changes: [AnimatedChange] = []
      for (keyPath, (start, end)) in zip(keyPaths, zip(starts, ends)) {
        expect((end - start).isZero, keyPath) == false
        changes.append(layer.animate(keyPath: keyPath, by: end - start, timing: .linear(duration: 4)))
      }
      (opacity, length) = (0.75, 15)
      view.refresh(animated: isAnimated)
      changes.forEach { $0.stop() }

      // then:
      for (keyPath, (value, end)) in try zip(keyPaths, zip(values(), ends)) {
        expect(value.isClose(to: end), "\(keyPath), animated: \(isAnimated)") == true
      }
    }
  }

  func test_stop_shadowLayerUpdatedToTheSameValueSince_endsThere() throws {
    let path = { (size: CGSize) in CGPath(rect: CGRect(origin: .zero, size: size), transform: nil) }
    let dropShadow = DropShadowLayer()
    let innerShadow = InnerShadowLayer()
    for (layer, update) in [
      (dropShadow, { dropShadow.update(color: .black, opacity: $0, radius: $1, offset: $2, path: path, animationTiming: $3) }),
      (innerShadow, { innerShadow.update(color: .black, opacity: $0, radius: $1, offset: $2, path: path, animationTiming: $3) }),
    ] as [(CALayer, (CGFloat, CGFloat, CGSize, AnimationTiming?) -> Void)] {
      // given: a shadow, and changes of it
      layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
      update(0.25, 5, CGSize(width: 1, height: 2), nil)
      let changes = [
        layer.animate(keyPath: "shadowOpacity", by: 0.5, timing: .linear(duration: 4)),
        layer.animate(keyPath: "shadowRadius", by: 10, timing: .linear(duration: 4)),
        layer.animate(keyPath: "shadowOffset", by: CGSize(width: 10, height: 20), timing: .linear(duration: 4)),
      ]

      // when: an animated update gives it the values that the changes end at, and then they're stopped
      update(0.75, 15, CGSize(width: 11, height: 22), .linear(duration: 1))
      changes.forEach { $0.stop() }

      // then:
      expect(layer.shadowOpacity) == 0.75
      expect(layer.shadowRadius) == 15
      expect(layer.shadowOffset) == CGSize(width: 11, height: 22)
    }
  }

  func test_stop_zPositionKeptByARefreshSince_endsThere() throws {
    // given: a change of a rendered layer's z position by one z-index, which a refresh then gives the layer
    let layer = CALayer()
    var zIndex: CGFloat = 0
    let view = ComposeView { LayerNode(layer).zIndex(zIndex) }
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    view.refresh(animated: false)
    let change = layer.animate(keyPath: "zPosition", by: 1, timing: .linear(duration: 4))
    let zPosition = layer.zPosition
    zIndex = 1
    view.refresh(animated: false)
    expect(layer.zPosition) == zPosition

    // when:
    change.stop()

    // then:
    expect(layer.zPosition) == zPosition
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

  func test_stop_transformSetSince_endsThere() throws {
    for (name, set) in [
      ("retarget", { $0.retargetTransform(to: CATransform3DMakeRotation(0.5, 0, 0, 1)) }),
      ("animate", { $0.animateTransform(to: CATransform3DMakeRotation(0.5, 0, 0, 1), timing: .linear(duration: 1)) }),
    ] as [(String, (CALayer) -> Void)] {
      // given: a rotation, and a transform that is set during it
      let timeline = PausedTimeline("transform.rotation", .number(0))
      let change = timeline.layer.animate(keyPath: "transform.rotation", by: 1, timing: .linear(duration: 4))
      timeline.show(at: 101)
      set(timeline.layer)

      // when:
      change.stop()

      // then:
      let angle = try (timeline.layer.value(forKeyPath: "transform.rotation") as? Double).unwrap()
      expect(angle, name).to(beApproximatelyEqual(to: 0.5, within: 1e-6))
    }
  }

  func test_stop_rotationBelowOrAboveATransformAnimation_doesNotJump() throws {
    let transform = CATransform3DMakeRotation(0.5, 0, 0, 1)
    // the transform's animation hides the rotation below it, and adds up with the rotation above it
    for (isAbove, angle, end) in [(false, 0.375, 0.5), (true, 1.0 / 3 - 0.75, 0.75)] {
      // given: a rotation, and an animation of the whole transform that begins after or before it
      let timeline = PausedTimeline("transform.rotation", .number(0))
      if isAbove {
        timeline.layer.animateTransform(to: transform, timing: .linear(duration: 3))
      }
      timeline.show(at: isAbove ? 101 : 100)
      let change = timeline.layer.animate(keyPath: "transform.rotation", by: 1, timing: .linear(duration: 4))
      if !isAbove {
        timeline.show(at: 101)
        timeline.layer.animateTransform(to: transform, timing: .linear(duration: 2))
      }
      try timeline.expectShown("transform.rotation", .number(angle), at: 102)

      // when:
      change.stop()

      // then:
      try timeline.expectShown("transform.rotation", .number(angle), at: 102)
      try timeline.expectShown("transform.rotation", .number(end), at: 106)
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

  func test_stop_whileOthersOvershootTheRange_theyGoOn() throws {
    // given: a spring that overshoots the range during another change, and the same spring from where that one stops
    let spring = AnimationTiming.spring(dampingRatio: 0.2, response: 1)
    let timeline = PausedTimeline("cornerRadius", .number(1.5))
    let change = timeline.layer.animate(keyPath: "cornerRadius", by: .number(-0.5), timing: .linear(duration: 4))
    timeline.layer.animate(keyPath: "cornerRadius", by: .number(-1), timing: spring)
    let reference = PausedTimeline("cornerRadius", .number(1.4375))
    reference.layer.animate(keyPath: "cornerRadius", by: .number(-1), timing: spring)
    try timeline.expectShown("cornerRadius", .number(0), at: 100.5)

    // when:
    change.stop()

    // then:
    for time in [100.5, 100.7, 101, 102] {
      try timeline.expectShown("cornerRadius", reference.shown("cornerRadius", at: time), at: time, within: 2e-3)
    }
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
    expect(change.distance.components.x) == -10
  }

  // MARK: - Animate

  func test_count_changeThatEnded_isReleased() {
    for keyPath in ["borderWidth", "opacity"] {
      let count = AnimatedChange.count
      let timeline = PausedTimeline(keyPath, .number(0))
      autoreleasepool {
        // given: changes that overlap
        for _ in 0 ..< 3 {
          timeline.layer.animate(keyPath: keyPath, by: .number(0.1), timing: .linear(duration: 1))
        }
        expect(AnimatedChange.count, keyPath) == count + 3

        // when:
        timeline.layer.removeAllAnimations()
        CATransaction.flush()
      }

      // then: they're released while the layer is alive
      withExtendedLifetime(timeline) {
        expect(AnimatedChange.count, keyPath).toEventually(beEqual(to: count))
      }
    }
  }

  #if canImport(AppKit)
  func test_viewLayer_movedSince_scaleChangeStaysFree() throws {
    // given: a view that keeps its transform, whose layer scales
    let window = TestWindow()
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
    window.contentView().addSubview(view)
    let layer = view.layer()
    layer.transform = CATransform3DMakeScale(2, 2, 1)
    layer.keepTransform(layer.transform)
    let change = layer.animate(keyPath: "transform.scale", by: .number(2), timing: .linear(duration: 1, delay: 1))

    // when: the view moves, which makes AppKit reset the transform for a moment
    layer.setKeyPathValue("position", CGPoint(x: 50, y: 50))
    change.stop()

    // then:
    try expect((layer.value(forKeyPath: "transform.scale") as? CGFloat).unwrap()).to(beApproximatelyEqual(to: 2, within: 1e-6))
  }

  func test_viewLayer_changedWhileTheViewMoves() throws {
    // given: a view whose owner changes its layer once AppKit tells it that the view moved
    let window = TestWindow()
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
    window.contentView().addSubview(view)
    let layer = view.layer()
    var nestedChange: AnimatedChange?
    let observer = NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: view, queue: nil) { _ in
      if nestedChange == nil {
        nestedChange = layer.animate(keyPath: "borderWidth", by: 10, timing: .linear(duration: 1, delay: 1))
        layer.animate(keyPath: "position", to: CGPoint(x: 50, y: 50), timing: .linear(duration: 1))
      }
    }
    defer {
      NotificationCenter.default.removeObserver(observer)
    }

    // when:
    let change = layer.animate(keyPath: "position", by: CGPoint(x: 100, y: 0), timing: .linear(duration: 1, delay: 1))
    layer.animate(keyPath: "borderWidth", to: 4, timing: .linear(duration: 1))
    change.stop()
    try nestedChange.unwrap().stop()

    // then: both end at the values that were set after them
    expect(layer.position) == CGPoint(x: 50, y: 50)
    expect(layer.borderWidth) == 4
  }
  #endif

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
