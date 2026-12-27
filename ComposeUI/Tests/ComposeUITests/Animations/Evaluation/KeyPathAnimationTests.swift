//
//  KeyPathAnimationTests.swift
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

class KeyPathAnimationTests: XCTestCase {

  func test_resolvingPendingBegin() throws {
    // given: direct and indirect animations of the bounds size, waiting for the commit and on the clock's time
    let waiting = CABasicAnimation(keyPath: "bounds.size")
    let waitingGroup = group(of: [CABasicAnimation(keyPath: "bounds.size")])
    let scheduled = CABasicAnimation(keyPath: "bounds.size")
    scheduled.beginTime = 50
    let scheduledGroup = group(of: [CABasicAnimation(keyPath: "bounds.size")])
    scheduledGroup.beginTime = 50
    let animations: [KeyPathAnimation] = [.direct(waiting), .indirect(waitingGroup), .direct(scheduled), .indirect(scheduledGroup)]

    // when: resolving their pending begin times at 100
    let resolved = animations.map { $0.resolvingPendingBegin(at: 100) }

    // then: the waiting ones are copies of the same kind that begin at 100, leaving the originals waiting, and the others
    // are themselves
    expect(resolved.map { kind(of: $0) }) == ["direct", "indirect", "direct", "indirect"]
    expect(resolved.map(\.animation.beginTime)) == [100, 100, 50, 50]
    expect(resolved[0].animation) !== waiting
    expect(resolved[1].animation) !== waitingGroup
    expect(resolved[1].animation is CAAnimationGroup) == true
    expect(resolved[2].animation) === scheduled
    expect(resolved[3].animation) === scheduledGroup
    expect(waiting.beginTime) == 0
    expect(waitingGroup.beginTime) == 0
  }

  func test_init_animationThatLoops() {
    func kind(keyPath: String = "opacity", isAdditive: Bool = true, _ update: (CABasicAnimation) -> Void) -> String? {
      let animation = CABasicAnimation(keyPath: keyPath)
      animation.duration = 2
      animation.isAdditive = isAdditive
      update(animation)
      return KeyPathAnimation(animation, keyPath: keyPath).map { self.kind(of: $0) }
    }

    // then: an additive animation that repeats or reverses loops
    expect(kind { $0.repeatCount = .infinity }) == "looping"
    expect(kind { $0.repeatCount = 1.5 }) == "looping"
    expect(kind { $0.repeatDuration = 3 }) == "looping"
    expect(kind { $0.autoreverses = true }) == "looping"

    // then: one that doesn't repeat isn't looping, whatever its timing
    expect(kind { _ in }) == "direct"
    expect(kind { $0.timeOffset = 1 }) == "direct"
    expect(kind { $0.duration = .infinity }) == "direct"

    // then: neither does one that isn't additive, nor one of a transform
    expect(kind(isAdditive: false) { $0.repeatCount = .infinity }) == "direct"
    expect(kind(keyPath: "transform") { $0.repeatCount = .infinity }) == "direct"
  }

  func test_resolvingPendingBegin_animationThatLoops() throws {
    // given: a looping animation that waits for the commit
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.isAdditive = true
    animation.repeatCount = .infinity

    // when: resolving its begin at 10
    let resolved = try KeyPathAnimation(animation, keyPath: "opacity").unwrap().resolvingPendingBegin(at: 10)

    // then: it's a looping copy that begins then, and no change of the key path takes it over
    expect(kind(of: resolved)) == "looping"
    expect(resolved.animation.beginTime) == CAAnimation.beginTime(at: 10)
    expect(resolved.directAnimation) == nil
    expect(animation.beginTime) == 0
  }

  func test_inBeginOrder() {
    // given: animations with their begin times, 0 for one that waits for the commit
    func order(_ beginTimes: [TimeInterval], at time: TimeInterval = 10) -> [Int] {
      let animations = beginTimes.enumerated().map { index, beginTime in
        let animation = CABasicAnimation(keyPath: "\(index)")
        animation.beginTime = beginTime
        return KeyPathAnimation.direct(animation)
      }
      return animations.inBeginOrder(at: time).compactMap { $0.directAnimation?.keyPath.flatMap { Int($0) } }
    }

    // then: they're in the order they begin
    expect(order([])) == []
    expect(order([9])) == [0]
    expect(order([8, 9, 11])) == [0, 1, 2]
    expect(order([11, 8, 9])) == [1, 2, 0]

    // then: the ones that begin together keep their order
    expect(order([9, 9, 8, 8])) == [2, 3, 0, 1]

    // then: the ones that wait for the commit are after the ones that begin now, and before the ones that begin later
    expect(order([0, 0, 11, 10, 9])) == [4, 3, 0, 1, 2]

    // then: so are they on a timeline at 0, where an animation that begins now has the least begin time that counts
    expect(order([0, CAAnimation.beginTime(at: 0)], at: 0)) == [1, 0]
  }

  // MARK: - Helpers

  private func group(of animations: [CAAnimation]?) -> CAAnimationGroup {
    let group = CAAnimationGroup()
    group.animations = animations
    group.duration = 60
    return group
  }

  private func kind(of animation: KeyPathAnimation) -> String {
    switch animation {
    case .direct:
      return "direct"
    case .indirect:
      return "indirect"
    case .looping:
      return "looping"
    }
  }
}
