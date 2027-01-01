//
//  CALayer+AnimationOwnerTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 1/1/27.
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

class CALayer_AnimationOwnerTests: XCTestCase {

  private let keyPaths = ["opacity", "shadowOpacity", "cornerRadius", "borderWidth"]

  /// Changes a property to a value, linearly over four seconds.
  private func animate(_ keyPath: String, of timeline: PausedTimeline, to value: Double, owner: AnyObject?) {
    timeline.layer.animate(keyPath: keyPath, to: value, timing: .linear(duration: 4)) { $0.animationOwner = owner }
  }

  func test_removeAnimations_leavesTheOthersAndTheModelValue() throws {
    for keyPath in keyPaths {
      for removedIndex in [0, 1, 2] {
        // given: changes of three owners that overlap, 0 to 0.2 to 0.6 to 1
        let timeline = PausedTimeline(keyPath, .number(0))
        let owners = [NSObject(), NSObject(), NSObject()]
        animate(keyPath, of: timeline, to: 0.2, owner: owners[0])
        timeline.show(at: 101)
        animate(keyPath, of: timeline, to: 0.6, owner: owners[1])
        timeline.show(at: 102)
        animate(keyPath, of: timeline, to: 1, owner: owners[2])
        timeline.show(at: 103)
        try timeline.expectShown(keyPath, .number(0.15 + 0.2 + 0.1), at: 103)

        // when:
        timeline.layer.removeAnimations(forKeyPath: keyPath, ownedBy: owners[removedIndex])

        // then: what was left of the change shows right away, and the others go on
        let leftAt103 = [0.05, 0.2, 0.3], leftAt104 = [0, 0.1, 0.2]
        let message = "\(keyPath) \(removedIndex)"
        expect(try timeline.shown(keyPath, at: 103).components.x, message).to(beApproximatelyEqual(to: 0.45 + leftAt103[removedIndex], within: 1e-4))
        expect(try timeline.shown(keyPath, at: 104).components.x, message).to(beApproximatelyEqual(to: 0.7 + leftAt104[removedIndex], within: 1e-4))
        try timeline.expectShown(keyPath, .number(1), at: 107)
        try timeline.expectModelValue(keyPath, .number(1))
      }
    }
  }

  func test_removeAnimations_ofAllOwners_leavesNoAnimation() throws {
    for keyPath in keyPaths {
      for count in [1, 2] {
        // given:
        let timeline = PausedTimeline(keyPath, .number(0))
        let owners = (0 ..< count).map { _ in NSObject() }
        for (index, owner) in owners.enumerated() {
          animate(keyPath, of: timeline, to: 0.5 * Double(index + 1), owner: owner)
        }
        timeline.show(at: 101)

        // when:
        for owner in owners {
          timeline.layer.removeAnimations(forKeyPath: keyPath, ownedBy: owner)
        }

        // then:
        expect(timeline.layer.animationKeys(), keyPath) == nil
        try timeline.expectModelValue(keyPath, .number(0.5 * Double(count)))
      }
    }
  }

  func test_removeAnimations_ofAnotherOwner_changesNothing() throws {
    for keyPath in keyPaths {
      // given: a layer without an animation, and one with changes of an owner and of none
      let timeline = PausedTimeline(keyPath, .number(0))
      timeline.layer.removeAnimations(forKeyPath: keyPath, ownedBy: self)
      animate(keyPath, of: timeline, to: 0.4, owner: NSObject())
      animate(keyPath, of: timeline, to: 0.8, owner: nil)
      let keys = timeline.layer.animationKeys()

      // when:
      timeline.layer.removeAnimations(forKeyPath: keyPath, ownedBy: self)

      // then:
      expect(timeline.layer.animationKeys()) == keys
      try timeline.expectShown(keyPath, .number(0.4), at: 102)
    }
  }

  func test_removeAnimations_beforeTheCommit_keepsTheOthersWaiting() throws {
    // given: two changes that begin at the commit
    let timeline = PausedTimeline("cornerRadius", .number(0))
    AnimationClock.beginsAtCommit = true
    animate("cornerRadius", of: timeline, to: 4, owner: self)
    animate("cornerRadius", of: timeline, to: 12, owner: nil)

    // when: one is removed, and the commit comes a second later
    timeline.layer.removeAnimations(forKeyPath: "cornerRadius", ownedBy: self)
    AnimationClock.beginsAtCommit = false
    timeline.show(at: 101)

    // then:
    try timeline.expectShown("cornerRadius", .number(4), at: 101)
    try timeline.expectShown("cornerRadius", .number(8), at: 103)
  }

  func test_removeAnimations_othersGoOnAsIfItNeverMoved() throws {
    let linear = AnimationTiming.linear(duration: 4)
    let spring = AnimationTiming.spring(dampingRatio: 0.5, response: 2)
    let owner = NSObject(), otherOwner = NSObject()
    typealias Step = (time: TimeInterval, distance: Double, timing: AnimationTiming, owner: AnyObject?)
    let cases: [(name: String, steps: [Step], removedAt: TimeInterval)] = [
      ("alone", [(100, 0.4, linear, owner)], 101),
      ("first of two", [(100, 0.4, linear, owner), (101, 0.2, linear, otherOwner)], 102),
      ("last of two", [(100, 0.2, linear, otherOwner), (101, 0.4, linear, owner)], 102),
      ("same owner twice", [(100, 0.2, linear, owner), (101, 0.2, linear, otherOwner), (101.5, 0.3, linear, owner)], 102),
      ("made just now, alone", [(100, 0.4, linear, owner)], 100),
      ("made just now, first", [(100, 0.1, linear, otherOwner), (101, 0.4, linear, owner), (101, 0.2, linear, nil)], 101),
      ("made just now, last", [(100, 0.1, linear, otherOwner), (101, 0.2, linear, nil), (101, 0.4, linear, owner)], 101),
      ("waits for its delay", [(100, 0.2, linear, otherOwner), (101, 0.4, .linear(duration: 1, delay: 2), owner)], 102),
      ("another waits for its delay", [(100, 0.4, linear, owner), (101, 0.2, .linear(duration: 1, delay: 2), otherOwner)], 102),
      ("has ended", [(100, 0.4, .linear(duration: 1), owner), (100.5, 0.2, linear, otherOwner)], 102),
      ("spring", [(100, 0.2, linear, otherOwner), (101, 0.4, spring, owner)], 101.5),
      ("other spring", [(100, 0.2, spring, otherOwner), (100.5, 0.4, linear, owner)], 101),
    ]
    for keyPath in keyPaths {
      for (name, steps, removedAt) in cases {
        // given: changes of several owners, and the same changes without the owner's, from the value that the owner's end at
        let removedDistance = steps.filter { $0.owner === owner }.reduce(0) { $0 + $1.distance }
        let timeline = PausedTimeline(keyPath, .number(0.1))
        let reference = PausedTimeline(keyPath, .number(0.1 + removedDistance))
        for step in steps {
          for timeline in [timeline, reference] where timeline === reference ? step.owner !== owner : true {
            timeline.show(at: step.time)
            try timeline.animate(keyPath, by: .number(step.distance), timing: step.timing, owner: step.owner)
          }
        }
        timeline.show(at: removedAt)

        // when:
        timeline.layer.removeAnimations(forKeyPath: keyPath, ownedBy: owner)

        // then:
        try timeline.expectModelValue(keyPath, .number(0.1 + steps.reduce(0) { $0 + $1.distance }))
        for time in [removedAt, removedAt + 0.01, removedAt + 0.6, removedAt + 1.3, removedAt + 2.5, removedAt + 8] {
          let shown = try timeline.shown(keyPath, at: time, within: 1e-2).components.x
          expect(shown, "\(keyPath), \(name), at \(time)").to(try beApproximatelyEqual(to: reference.shown(keyPath, at: time, within: 1e-2).components.x, within: 2e-3))
        }
      }
    }
  }

  func test_removeAnimations_duringAFadeThatEndsTheOthers() throws {
    // given: changes of two owners, and a fade that ends them, and the same without the first change
    let timeline = PausedTimeline("opacity", .number(0))
    let reference = PausedTimeline("opacity", .number(0.3))
    animate("opacity", of: timeline, to: 0.3, owner: self)
    animate("opacity", of: timeline, to: 0.8, owner: NSObject())
    animate("opacity", of: reference, to: 0.8, owner: nil)
    for timeline in [timeline, reference] {
      timeline.show(at: 101)
      timeline.layer.animateOpacity(to: 0.5, timing: .linear(duration: 1))
      timeline.show(at: 101.5)
    }

    // when:
    timeline.layer.removeAnimations(forKeyPath: "opacity", ownedBy: self)

    // then: the other change still ends with the fade
    try timeline.expectModelValue("opacity", .number(0.5))
    for time in [101.5, 101.75, 102, 103] {
      try timeline.expectShown("opacity", reference.shown("opacity", at: time), at: time)
    }
    try timeline.expectShown("opacity", .number(0.5), at: 102)
  }

  func test_removeAnimations_afterARetarget() throws {
    for keyPath in keyPaths {
      for (timing, isFolded) in [(.linear(duration: 4), true), (.spring(dampingRatio: 0.5, response: 2), false)] as [(AnimationTiming, Bool)] {
        // given: a change, and a retarget that folds it into a glide, or keeps it when it's a spring
        let timeline = PausedTimeline(keyPath, .number(0.1))
        try timeline.animate(keyPath, by: .number(0.5), timing: timing, owner: self)
        timeline.show(at: 100.2)
        timeline.layer.retarget(keyPath: keyPath, to: 0.4)
        let shownBefore = try timeline.shown(keyPath, at: 100.3).components.x

        // when:
        timeline.layer.removeAnimations(forKeyPath: keyPath, ownedBy: self)

        // then: the glide goes on
        let shownAfter = try timeline.shown(keyPath, at: 100.3).components.x
        if isFolded {
          expect(shownAfter, keyPath).to(beApproximatelyEqual(to: shownBefore, within: 1e-3))
        } else {
          expect(abs(shownAfter - shownBefore), keyPath) > 0.05
        }
        expect(timeline.layer.animationKeys(), keyPath) != nil
        try timeline.expectModelValue(keyPath, .number(0.4))
        try timeline.expectShown(keyPath, .number(0.4), at: 120)
      }
    }
  }

  func test_removeAnimations_leavesTheOwnersAnimationsOfOtherKeyPaths() {
    for (keyPath, otherKeyPath) in [("transform.scale", "transform"), ("transform", "transform.scale"), ("position.x", "position"), ("bounds", "bounds.size")] {
      // given: an owner's animations of a key path and of a related one, alone and in a group
      let layer = CALayer()
      for animatedKeyPath in [keyPath, otherKeyPath] {
        let animation = CABasicAnimation(keyPath: animatedKeyPath)
        animation.duration = 4
        animation.animationOwner = self
        layer.add(animation, forKey: animatedKeyPath)
      }
      let group = CAAnimationGroup()
      group.animations = [CABasicAnimation(keyPath: keyPath), CABasicAnimation(keyPath: "opacity")]
      group.duration = 4
      group.animationOwner = self
      layer.add(group, forKey: "group")

      // when:
      layer.removeAnimations(forKeyPath: keyPath, ownedBy: self)

      // then:
      expect(layer.animationKeys(), keyPath) == [otherKeyPath, "group"]
    }
  }

  func test_removeAnimations_removesALoop() {
    // given: an additive loop, and another owner's
    let layer = CALayer()
    for (key, owner) in [("loop", self), ("other", layer)] as [(String, AnyObject)] {
      let animation = CABasicAnimation(keyPath: "opacity")
      animation.duration = 4
      animation.repeatCount = .infinity
      animation.isAdditive = true
      animation.animationOwner = owner
      layer.add(animation, forKey: key)
    }

    // when:
    layer.removeAnimations(forKeyPath: "opacity", ownedBy: self)

    // then:
    expect(layer.animationKeys()) == ["other"]
  }

  func test_removeAnimations_keepsTheCompletionOfTheLastChange() throws {
    let cases: [(removed: [String], isCommitted: Bool, expectedEvents: [String])] = [
      (["first"], true, ["start", "finish"]),
      (["first", "second"], true, ["start", "finish"]),
      (["first", "second"], false, ["start", "finish"]),
      (["last"], true, ["start", "stop"]),
      (["first", "last"], true, ["start", "stop"]),
    ]
    for (removed, isCommitted, expectedEvents) in cases {
      // given: a layer on screen with changes of three owners, the last of which has a delegate
      let window = TestWindow()
      #if canImport(AppKit)
      window.orderFront(nil)
      defer {
        window.orderOut(nil)
      }
      #else
      window.isHidden = false
      #endif
      let layer = CALayer()
      layer.frame = CGRect(x: 0, y: 0, width: 10, height: 10)
      window.contentView().layer().addSublayer(layer)
      CATransaction.flush()

      let owners = ["first": NSObject(), "second": NSObject(), "last": NSObject()]
      var events: [String] = []
      layer.animate(keyPath: "opacity", to: 0.5, timing: .linear(duration: 1)) { $0.animationOwner = owners["first"] }
      layer.animate(keyPath: "opacity", to: 0.4, timing: .linear(duration: 1)) { $0.animationOwner = owners["second"] }
      layer.animate(keyPath: "opacity", to: 0.2, timing: .linear(duration: 0.5)) {
        $0.animationOwner = owners["last"]
        $0.delegate = AnimationDelegate(
          animationDidStart: { _ in events.append("start") },
          animationDidStop: { _, isFinished in events.append(isFinished ? "finish" : "stop") }
        )
      }
      if isCommitted {
        CATransaction.flush()
        expect(events, "\(removed)").toEventually(beEqual(to: ["start"]))
      }

      // when:
      for owner in removed {
        try layer.removeAnimations(forKeyPath: "opacity", ownedBy: owners[owner].unwrap())
      }
      CATransaction.flush()

      // then: the delegate hears of its own change only
      expect(layer.animationKeys()?.count, "\(removed)") == 1
      expect(events, "\(removed), \(isCommitted)").toEventually(beEqual(to: expectedEvents), timeout: 3)
    }
  }

  func test_removeAnimations_duringAFadeOut_keepsTheContentUntilTheFadeEnds() throws {
    // given: content that fades out while an owner's change runs
    let window = TestWindow()
    var isShown = true
    var layer: CALayer?
    let view = ComposeView {
      if isShown {
        LayerNode()
          .onInsert { renderable, _ in layer = renderable.layer }
          .transition(.opacity(timing: .linear(duration: 10)))
          .frame(50)
      }
    }
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    window.contentView().addSubview(view)
    view.refresh(animated: false)
    let fadingLayer = try layer.unwrap()
    fadingLayer.animate(keyPath: "opacity", to: 0.5, timing: .linear(duration: 10)) { $0.animationOwner = self }
    CATransaction.flush()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
    isShown = false
    view.refresh(animated: true)
    CATransaction.flush()

    // when:
    fadingLayer.removeAnimations(forKeyPath: "opacity", ownedBy: self)
    CATransaction.flush()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))

    // then:
    expect(fadingLayer.superlayer) != nil
  }

  func test_removeAnimations_releasesTheOwner() {
    for keyPath in keyPaths {
      // given: two changes that overlap
      let timeline = PausedTimeline(keyPath, .number(0))
      weak var weakOwner: NSObject?
      autoreleasepool {
        let owner = NSObject()
        weakOwner = owner
        animate(keyPath, of: timeline, to: 0.4, owner: owner)
        animate(keyPath, of: timeline, to: 0.8, owner: self)
        CATransaction.flush()

        // when:
        timeline.layer.removeAnimations(forKeyPath: keyPath, ownedBy: owner)
        CATransaction.flush()
      }

      // then:
      withExtendedLifetime(timeline) {
        expect(weakOwner, keyPath).toEventually(beNil())
      }
    }
  }

  func test_endedAnimations_releaseTheOwner() {
    for keyPath in keyPaths {
      // given: a layer on screen
      let window = TestWindow()
      #if canImport(AppKit)
      window.orderFront(nil)
      defer {
        window.orderOut(nil)
      }
      #else
      window.isHidden = false
      #endif
      let layer = CALayer()
      layer.frame = CGRect(x: 0, y: 0, width: 10, height: 10)
      window.contentView().layer().addSublayer(layer)
      CATransaction.flush()

      // when: two changes that overlap end
      weak var weakOwner: NSObject?
      autoreleasepool {
        let owner = NSObject()
        weakOwner = owner
        for value in [0.4, 0.8] {
          layer.animate(keyPath: keyPath, to: value, timing: .linear(duration: 0.05)) { $0.animationOwner = owner }
        }
        CATransaction.flush()
      }
      expect(weakOwner, keyPath) != nil
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))

      // then: they're gone with the next commit, as Core Animation keeps them until then on iOS
      autoreleasepool {
        layer.zPosition = 1
        CATransaction.flush()
      }
      withExtendedLifetime(window) {
        expect(weakOwner, keyPath).toEventually(beNil())
      }
    }
  }
}

private extension PausedTimeline {

  /// Animates a number by a distance, for an owner.
  func animate(_ keyPath: String, by distance: AdditiveValue, timing: AnimationTiming, owner: AnyObject?) throws {
    let value = try AdditiveValue(layer.modelValue(forKeyPath: keyPath).unwrap()).unwrap() + distance
    layer.animate(keyPath: keyPath, to: value.components.x, timing: timing) { $0.animationOwner = owner }
  }
}
