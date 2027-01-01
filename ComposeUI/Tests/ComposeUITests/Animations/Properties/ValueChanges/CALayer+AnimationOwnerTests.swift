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
}
