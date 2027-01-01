//
//  CALayer+AdditivePathTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/24/26.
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

class CALayer_AdditivePathTests: XCTestCase {

  // MARK: - Animate Path

  func test_animatePath_animatesFromTheCurrentPath() throws {
    // given: a shape layer with a rect path
    let layer = makeLayer()

    // when: animating the path to an inset rect at 1000
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .easeIn(duration: 2))
    }

    // then: a basic animation goes from the rect to the inset rect with the timing, beginning at 1000, and the model has
    // the inset rect
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(animation.fromValue))) == PathPoints(rect())
    expect(try pathValue(animation.toValue)) == rect(inset: 10)
    expect(animation.duration) == 2
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .easeIn)
    expect(animation.fillMode) == .backwards
    expect(animation.beginTime) == 1000
    expect(layer.path) == rect(inset: 10)
  }

  func test_animatePath_atTheCommit_beginsAtTheCommit_andItsChangesWithIt() throws {
    // given: a shape layer with a rect path, while the animation clock begins animations at the commit
    let layer = makeLayer()
    AnimationClock.beginsAtCommit = true
    defer {
      AnimationClock.beginsAtCommit = false
    }

    // when: animating the path at 1000
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))
    }

    // then: the animation begins at the commit, and its change, recorded at 1000, begins with it: at 1000 until the
    // commit, and at the commit's time once committed
    let animation = try unwrap(layer.animation(forKey: "path") as? CABasicAnimation)
    expect(animation.beginTime) == 0
    let box = try unwrap(animation.value(forKey: PathChangesBox.key) as? PathChangesBox)
    expect(box.recordedAtForCommit) == 1000
    expect(box.changes(beginningWith: 0, at: 1000).changes.map(\.beginTime)) == [1000]
    expect(box.changes(beginningWith: 0, at: 1000.01).changes.map(\.beginTime)) == [1000.01]
    expect(box.changes(beginningWith: 1000.02, at: 1000).changes.map(\.beginTime)) == [1000.02]

    // when: animating the path again a second later, before the commit, as keyframes of both changes
    AnimationClock.sharingTime(at: 1001) {
      layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 2))
    }

    // then: the keyframes begin at the commit, and both changes begin with them, since the first hasn't begun either
    let keyframes = try unwrap(layer.animation(forKey: "path") as? CAKeyframeAnimation)
    expect(keyframes.beginTime) == 0
    let keyframesBox = try unwrap(keyframes.value(forKey: PathChangesBox.key) as? PathChangesBox)
    expect(keyframesBox.recordedAtForCommit) == 1001
    expect(keyframesBox.changes(beginningWith: 1001.02, at: 1001).changes.map(\.beginTime)) == [1001.02, 1001.02]
  }

  func test_animatePath_atTheCommit_withADelayedChange_keepsTheClocksTime() throws {
    // given: a shape layer whose path changes after a delay, while the animation clock begins animations at the commit
    let layer = makeLayer()
    AnimationClock.beginsAtCommit = true
    defer {
      AnimationClock.beginsAtCommit = false
    }
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2, delay: 0.5))
    }

    // when: animating the path again at once, as keyframes of both changes
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 2))
    }

    // then: the keyframes begin at the clock's time, so that the delayed change begins when it's due, and the changes
    // keep their times
    let keyframes = try unwrap(layer.animation(forKey: "path") as? CAKeyframeAnimation)
    expect(keyframes.beginTime) == 1000
    let box = try unwrap(keyframes.value(forKey: PathChangesBox.key) as? PathChangesBox)
    expect(box.recordedAtForCommit) == nil
    expect(box.changes(beginningWith: 1000, at: 1000).changes.map(\.beginTime)) == [1000.5, 1000]
  }

  func test_animatePath_atTheCommit_updatedInALaterTurnBeforeTheCommit_continuesFromTheStart() throws {
    // given: a shape layer whose path animation, added at 1000, begins at a commit that hasn't come by 1000.5, as a
    // rotation's commit can come turns after its layout
    let layer = makeLayer()
    AnimationClock.beginsAtCommit = true
    defer {
      AnimationClock.beginsAtCommit = false
    }
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 1))
    }

    // when: animating the path again at 1000.5, before the commit
    AnimationClock.sharingTime(at: 1000.5) {
      layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 1))
    }

    // then: the change that hasn't begun is still at its start, so the keyframes start from the old path and follow it
    // for its whole second
    let keyframes = try unwrap(layer.animation(forKey: "path") as? CAKeyframeAnimation)
    let values = try pathValues(of: keyframes)
    expect(try values.first.unwrap().maxPointDistance(to: rect(inset: 0))) < 1e-9
    expect(keyframes.duration) == 1

    // then: the keyframes wait for the commit too
    expect(keyframes.beginTime) == 0
  }

  func test_animatePath_atTheCommit_duringARunningChange_keepsItGoing() throws {
    // given: a path that has moved by 5 of 10 points
    let timeline = PausedTimeline(frame: CGRect(x: 0, y: 0, width: 100, height: 100), anchorPoint: .zero)
    let layer = makeLayer()
    timeline.layer.addSublayer(layer)
    CATransaction.flush()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 4))
    timeline.show(at: 102)

    // when: another change joins it while animations begin at the commit, which comes half a second later
    AnimationClock.beginsAtCommit = true
    layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 4))
    AnimationClock.beginsAtCommit = false

    // then: the running one goes on, and the other one began when it was made
    for (time, inset) in [(102.5, 6.25 + 1.25), (103, 7.5 + 2.5), (105, 10 + 7.5), (107, 20)] as [(TimeInterval, CGFloat)] {
      timeline.show(at: time)
      let path = try layer.presentation().unwrap().path.unwrap()
      expect(path.maxPointDistance(to: rect(inset: inset)), "\(time)") < 1e-3
    }
  }

  func test_animatePath_atTheCommit_withADelay_keepsItsBeginTime() throws {
    // given: a shape layer with a rect path, while the animation clock begins animations at the commit
    let layer = makeLayer()
    AnimationClock.beginsAtCommit = true
    defer {
      AnimationClock.beginsAtCommit = false
    }

    // when: animating the path with a delay at 1000
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2, delay: 0.5))
    }

    // then: the animation begins after the delay, as its change does
    let animation = try unwrap(layer.animation(forKey: "path") as? CABasicAnimation)
    expect(animation.beginTime) == 1000.5
    let box = try unwrap(animation.value(forKey: PathChangesBox.key) as? PathChangesBox)
    expect(box.recordedAtForCommit) == nil
    expect(box.changes(beginningWith: 1000.5, at: 1000).changes.map(\.beginTime)) == [1000.5]
  }

  func test_animatePath_withoutPath_setsThePath() {
    // given: a shape layer without a path
    let layer = CAShapeLayer()

    // when: animating the path to a rect
    layer.animatePath(keyPath: "path", to: rect(), timing: .linear(duration: 1))

    // then: there is no path to animate from, so the rect shows at once
    expect(layer.path) == rect()
    expect(layer.animationKeys()) == nil
  }

  func test_animatePath_modelPathCleared_setsThePathAtOnce() {
    // given: a shape layer whose rect path changes to an inset rect, and whose model path is then cleared without
    // animation, which leaves the animation of the change on the layer
    let layer = makeLayer()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))
    CATransaction.disableAnimations {
      layer.path = nil
    }
    expect(layer.animation(forKey: "path")) != nil

    // when: animating to a more inset rect
    layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 2))

    // then: the change in flight has no model path to add to, so it is dropped with its animation, and the inset rect
    // shows at once
    expect(layer.path) == rect(inset: 20)
    expect(layer.animation(forKey: "path")) == nil
  }

  func test_animatePath_samePath_keepsTheChangeInFlight() throws {
    // given: a shape layer whose rect path changes to an inset rect over two seconds
    let layer = makeLayer()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))

    // when: animating to the inset rect again with another timing
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 5))

    // then: the change in flight already lands on the path, so it is left alone
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(animation.duration) == 2
  }

  func test_animatePath_changeInFlight_addsTheChanges() throws {
    // given: a shape layer whose rect path changes to an inset rect over one second, from 1000
    let layer = makeLayer()
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 1))
    }

    // when: animating to a more inset rect over two seconds at the same time
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 2))
    }

    // then: the path animates with keyframes of both changes added up, spread evenly from the path shown to the new
    // path, until the longer change lands. the changes begin at 1000, and so do the keyframes
    let animation = try (layer.animation(forKey: "path") as? CAKeyframeAnimation).unwrap()
    let values = try pathValues(of: animation)
    expect(values.count) == 121
    expect(animation.keyTimes) == nil
    expect(animation.calculationMode) == .linear
    expect(animation.duration) == 2
    expect(animation.fillMode) == .backwards
    expect(animation.beginTime) == 1000
    expect(try values.first.unwrap().maxPointDistance(to: rect(inset: 0))) < 1e-9
    expect(values[60].maxPointDistance(to: rect(inset: 15))) < 1e-3 // at one second
    expect(values.last) == rect(inset: 20)
    expect(layer.path) == rect(inset: 20)
  }

  func test_animatePath_prefersAHighFrameRate() throws {
    guard #available(macOS 12.0, iOS 15.0, tvOS 15.0, *) else {
      try skip("frame rate ranges are available from macOS 12, iOS 15 and tvOS 15")
    }

    // given: a shape layer
    let layer = makeLayer()
    let highFrameRate = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)

    // when: animating the path to an inset rect over one second at 1000
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 1))
    }

    // then: the basic animation of the change asks for 80 to 120 Hz, preferring 120 Hz
    expect(try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap().preferredFrameRateRange) == highFrameRate

    // when: animating to a more inset rect at the same time, while the change is in flight
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 2))
    }

    // then: the keyframes of both changes added up ask for the same rate
    expect(try (layer.animation(forKey: "path") as? CAKeyframeAnimation).unwrap().preferredFrameRateRange) == highFrameRate
  }

  func test_animatePath_interruptedResize_staysOnTheResizedShape() throws {
    // given: a shape layer whose rounded rect path grows from 100 to 200 wide over two seconds, from 999.5
    let layer = makeLayer(path: roundedRect(width: 100))
    AnimationClock.sharingTime(at: 999.5) {
      layer.animatePath(keyPath: "path", to: roundedRect(width: 200), timing: .linear(duration: 2))
    }

    // when: it grows on to 300 wide over one second, at 1000
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: roundedRect(width: 300), timing: .linear(duration: 1))
    }

    // then: the path is the rounded rect of the width the two changes add up to: 125 wide now, as the first change is a
    // quarter done, 200 wide half a second later, and 300 wide when the first change lands. the keyframes begin now
    let animation = try (layer.animation(forKey: "path") as? CAKeyframeAnimation).unwrap()
    let values = try pathValues(of: animation)
    expect(animation.beginTime) == 1000
    expect(animation.duration) == 1.5
    expect(try values.first.unwrap().maxPointDistance(to: roundedRect(width: 125))) < 0.01
    expect(values.last) == roundedRect(width: 300)
    expect(try interpolatedPoints(of: animation, at: 0.5).path.maxPointDistance(to: roundedRect(width: 200))) < 0.01
  }

  func test_animatePath_pausedTimelineAtZero_interruptionContinuesFromTheShownPath() throws {
    // given: a hosted shape layer on a timeline paused at zero, whose rounded rect path animates from 100 to 200 wide
    // over two seconds from the timeline's zero, committed with the timeline moved to 1, and shown at 1.5
    let testWindow = TestWindow()
    let root = CALayer()
    root.speed = 0
    root.timeOffset = 0
    testWindow.layer.addSublayer(root)
    let layer = makeLayer(path: roundedRect(width: 100))
    root.addSublayer(layer)
    CATransaction.flush()
    layer.animatePath(keyPath: "path", to: roundedRect(width: 200), timing: .linear(duration: 2))
    root.timeOffset = 1
    CATransaction.flush()
    root.timeOffset = 1.5
    CATransaction.flush()
    let shownWidth = try layer.presentation().unwrap().path.unwrap().boundingBoxOfPath.width

    // when: the path grows on to 300 wide over a second
    layer.animatePath(keyPath: "path", to: roundedRect(width: 300), timing: .linear(duration: 1))

    // then: the first change keeps its begin time at zero, instead of the time of the commit, which Core Animation gives
    // a begin time of zero, so the keyframes start from the width shown, 175, and last as long as the new change, longer
    // than the half second the first change has left
    let animation = try (layer.animation(forKey: "path") as? CAKeyframeAnimation).unwrap()
    let values = try pathValues(of: animation)
    expect(shownWidth).to(beApproximatelyEqual(to: 175, within: 1e-6))
    expect(try values.first.unwrap().maxPointDistance(to: roundedRect(width: 175))) < 0.01
    expect(animation.duration) == 1
  }

  func test_animatePath_negativeDelay_beginsNow() throws {
    // given: a shape layer with a rect path
    let layer = makeLayer()

    // when: animating the path to an inset rect with a negative delay, at 1000
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2, delay: -0.5))
    }

    // then: the animation begins at 1000, as without a delay, instead of half a second earlier
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(animation.beginTime) == 1000
  }

  func test_animatePath_changesSurviveTheCommit() throws {
    // given: a hosted shape layer whose rect path changes to an inset rect over two seconds from a new turn of the run
    // loop, committed a while ago
    let testWindow = TestWindow()
    let layer = makeLayer()
    testWindow.layer.addSublayer(layer)
    RunLoop.main.run(until: Date())

    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))
    CATransaction.flush()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    let committedBeginTime = try layer.animation(forKey: "path").unwrap().beginTime
    expect(committedBeginTime) > 0

    // when: animating on to a more inset rect
    layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 1))

    // then: the change kept on the committed animation begins at the animation's begin time, and the keyframes begin
    // now, from the path shown: the first change's part done at the keyframes' begin
    let animation = try (layer.animation(forKey: "path") as? CAKeyframeAnimation).unwrap()
    let elapsedTime = animation.beginTime - committedBeginTime
    expect(elapsedTime) > 0
    let shownInset = 10 * elapsedTime / 2
    expect(try pathValues(of: animation).first.unwrap().maxPointDistance(to: rect(inset: shownInset))) < 1e-3
  }

  func test_animatePath_changesInFlight_showTheirSum() throws {
    // given: a hosted shape layer with a rect path
    let testWindow = TestWindow()
    let layer = makeLayer()
    testWindow.layer.addSublayer(layer)
    CATransaction.flush()
    expect(layer.presentation()).toEventuallyNot(beNil())

    // when: the path changes to an inset rect over one second, and on to a more inset rect over three seconds
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 1))
    layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 3))
    CATransaction.flush()

    // then: whenever the run loop lets the test look, the path shown is the rect inset by the sum of the changes left
    // at that time, between the insets for the times just before and after the look, as the inset only grows. a sample
    // only shows at its time if Core Animation spreads the keyframes evenly
    for _ in 0 ..< 6 {
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
      let beginTime = try layer.animation(forKey: "path").unwrap().beginTime
      expect(beginTime) > 0

      func expectedInset(at time: TimeInterval) -> CGFloat {
        let elapsedTime = time - beginTime
        return 20 - 10 * max(0, 1 - elapsedTime) - 10 * max(0, 1 - elapsedTime / 3)
      }

      // Core Animation turns the lines of a path it interpolates into curves, so the shape shown is compared by its bounds
      let (shownBounds, times) = try layer.readPresentation { try $0.path.unwrap().boundingBoxOfPath }
      for shownInset in [shownBounds.minX, shownBounds.minY, 100 - shownBounds.maxX, 50 - shownBounds.maxY] {
        expect(shownInset).to(beBetween(expectedInset(at: times.lowerBound), and: expectedInset(at: times.upperBound), within: 0.5))
      }
    }
  }

  func test_animatePath_delayedChange_keyframesBeginWhereTheOtherChangeBegins() throws {
    // given: a shape layer with a rect path
    let layer = makeLayer()

    // when: at 1000, the path changes to an inset rect over two seconds, and on to a more inset rect over two seconds
    // after a delay of a second
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))
      layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 2, delay: 1))
    }

    // then: the keyframes begin at 1000, where the change without a delay begins, and hold the delayed change until it
    // begins a second later, when the path shown is the first inset rect less the half of the first change left
    let animation = try (layer.animation(forKey: "path") as? CAKeyframeAnimation).unwrap()
    expect(animation.beginTime) == 1000
    expect(try interpolatedPoints(of: animation, at: 1).path.maxPointDistance(to: rect(inset: 10 - 10 * (1 - 1.0 / 2)))) < 1e-9
  }

  func test_animatePath_heldTransaction_followsTheFrame() throws {
    // given: a hosted shape layer with the path of its size, and a hosted layer of the same size
    let testWindow = TestWindow()
    let layer = makeLayer()
    let frameLayer = CALayer()
    frameLayer.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    testWindow.layer.addSublayer(layer)
    testWindow.layer.addSublayer(frameLayer)
    CATransaction.flush()
    expect(layer.presentation()).toEventuallyNot(beNil())

    // when: in a transaction held open for 0.3s, both grow 200 wide over two seconds, and 300 wide over two seconds
    // after a delay of a second
    for (width, timing) in [(CGFloat(200), AnimationTiming.linear(duration: 2)), (300, .linear(duration: 2, delay: 1))] {
      frameLayer.animateFrame(to: CGRect(x: 0, y: 0, width: width, height: 50), timing: timing)
      layer.animatePath(keyPath: "path", to: rect(width: width), timing: timing)
    }
    Thread.sleep(forTimeInterval: 0.3)
    CATransaction.flush()

    // then: while only the change without a delay moves, the path keeps the frame's width, as both begin when they were
    // added, not at the commit
    for _ in 0 ..< 3 {
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
      let shownWidth = try layer.presentation().unwrap().path.unwrap().boundingBoxOfPath.width
      let frameWidth = try frameLayer.presentation().unwrap().bounds.width
      expect(shownWidth).to(beApproximatelyEqual(to: frameWidth, within: 1))
    }

    // when: both grow on to 310 wide over half a second, in a transaction committed at once
    frameLayer.animateFrame(to: CGRect(x: 0, y: 0, width: 310, height: 50), timing: .linear(duration: 0.5))
    layer.animatePath(keyPath: "path", to: rect(width: 310), timing: .linear(duration: 0.5))
    CATransaction.flush()

    // then: the path keeps the frame's width past the delayed change's begin too, as the update draws the delayed change
    // at its own begin time again
    for _ in 0 ..< 8 {
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
      let shownWidth = try layer.presentation().unwrap().path.unwrap().boundingBoxOfPath.width
      let frameWidth = try frameLayer.presentation().unwrap().bounds.width
      expect(shownWidth).to(beApproximatelyEqual(to: frameWidth, within: 1))
    }
  }

  func test_animatePath_delayedSnap_holdsUntilItsDelayEnds() throws {
    // given: a shape layer whose rect path changes to an inset rect over two seconds, from 1000
    let layer = makeLayer()
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))
    }

    // when: at the same time, the path snaps on to a more inset rect after a delay that ends between two samples
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 0, delay: 0.508))
    }

    // then: right before the delay ends, the path shown is the first change's alone, and right after, the snap has
    // landed, as the keyframes hold the snap until its delay ends
    let animation = try (layer.animation(forKey: "path") as? CAKeyframeAnimation).unwrap()
    expect(try interpolatedPoints(of: animation, at: 0.507).path.maxPointDistance(to: rect(inset: 10 - 10 * (1 - 0.507 / 2)))) < 1e-6
    expect(try interpolatedPoints(of: animation, at: 0.51).path.maxPointDistance(to: rect(inset: 20 - 10 * (1 - 0.51 / 2)))) < 1e-6
  }

  func test_animatePath_truncatedSpring_jumpsWhenItLands() throws {
    // given: a hosted shape layer on a paused timeline, whose rect path grows from 100 to 200 points wide over two
    // seconds. the timeline is paused at a time that isn't zero, as a zero begin time means an unset one
    let testWindow = TestWindow()
    let timeline = CALayer()
    timeline.speed = 0
    timeline.timeOffset = 1000
    testWindow.layer.addSublayer(timeline)
    let layer = makeLayer()
    timeline.addSublayer(layer)
    CATransaction.flush()
    layer.animatePath(keyPath: "path", to: rect(width: 200), timing: .linear(duration: 2))

    // when: the path grows on to 300 points wide with a spring cut short by a duration of 0.1s, before it settles
    let springTiming = AnimationTiming.spring(dampingRatio: 1, response: 0.5, duration: 0.1)
    layer.animatePath(keyPath: "path", to: rect(width: 300), timing: springTiming)
    CATransaction.flush()

    // then: moving the paused timeline to each time, the path Core Animation shows follows the spring's curve until the
    // spring lands, as it shows a spring cut short, instead of heading to where the spring lands, and shows the spring
    // landed from its landing time on
    let beginTime = try layer.animation(forKey: "path").unwrap().beginTime
    func shownWidth(at time: TimeInterval) throws -> CGFloat {
      timeline.timeOffset = beginTime + time
      CATransaction.flush()
      // Core Animation turns the lines of a path it interpolates into curves, so the shape shown is compared by its bounds
      return try layer.presentation().unwrap().path.unwrap().boundingBoxOfPath.width
    }
    let springCurve = AnimationCurve(CABasicAnimation.makeAnimation(springTiming))
    for time in [0.09, 0.095, 0.099] {
      let expectedWidth = 300 - 100 * (1 - time / 2) - 100 * (1 - springCurve.progress(forElapsedTime: time))
      expect(try shownWidth(at: time), "time: \(time)").to(beApproximatelyEqual(to: expectedWidth, within: 0.5))
    }
    for time in [0.1, 0.101] {
      expect(try shownWidth(at: time), "time: \(time)").to(beApproximatelyEqual(to: 300 - 100 * (1 - time / 2), within: 0.5))
    }
  }

  #if canImport(AppKit)
  func test_animatePath_lastChangeJumpsAtItsEnd_showsThePathAfterIt() throws {
    for timing in [AnimationTiming.linear(duration: 0, delay: 0.5), .spring(dampingRatio: 1, response: 1, duration: 0.2, delay: 0.3)] {
      // given: a rendered shape layer whose rect path shrinks from 100 to 80 points wide
      let renderer = try PausedLayerRenderer(time: 10, size: 100)
      renderer.layer.disableActions(for: "backgroundColor") {
        renderer.layer.backgroundColor = nil
      }
      let layer = makeLayer()
      layer.fillColor = CGColor(red: 1, green: 1, blue: 1, alpha: 1)
      renderer.layer.addSublayer(layer)
      renderer.commit()
      layer.animatePath(keyPath: "path", to: rect(width: 80), timing: .linear(duration: 0.3))

      // when: a snap or a spring that is cut off takes it to 10 points wide later
      layer.animatePath(keyPath: "path", to: rect(width: 10), timing: timing)

      // then: it's 10 points wide once the animation ended, not as wide as right before
      renderer.move(to: 10.6)
      expect(renderer.renderedArea() / 50).to(beApproximatelyEqual(to: 10, within: 0.01))
    }
  }
  #endif

  func test_animatePath_otherSegments_setsThePathAtOnce() {
    // given: a shape layer whose rect path changes to an inset rect
    let layer = makeLayer()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))

    // when: animating to a rounded rect
    layer.animatePath(keyPath: "path", to: roundedRect(width: 100), timing: .linear(duration: 2))

    // then: the rounded rect can't take the rects' changes, so they are dropped and the rounded rect shows at once
    expect(layer.path) == roundedRect(width: 100)
    expect(layer.animation(forKey: "path")) == nil
  }

  func test_animatePath_pointsNotFinite_setsThePathAtOnce() {
    // given: a shape layer whose rect path changes to an inset rect
    let layer = makeLayer()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))

    // when: animating to the path of a null rect, whose points are at infinity
    let nullRect = CGPath(rect: .null, transform: nil)
    layer.animatePath(keyPath: "path", to: nullRect, timing: .linear(duration: 2))

    // then: the points don't blend, so the changes are dropped and the path shows at once
    expect(layer.path) == nullRect
    expect(layer.animation(forKey: "path")) == nil
  }

  func test_animatePath_zeroDuration() throws {
    // given: a shape layer with a rect path
    let layer = makeLayer()

    // when: animating to an inset rect with a zero duration
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 0))

    // then: the inset rect shows at once
    expect(layer.path) == rect(inset: 10)
    expect(layer.animation(forKey: "path")) == nil

    // when: a change is in flight, and another change has a zero duration
    layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 2))
    layer.animatePath(keyPath: "path", to: rect(width: 120, inset: 20), timing: .linear(duration: 0))

    // then: the new path shows at once, and the change in flight keeps adding to it
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(animation.fromValue))) == PathPoints(rect(width: 120, inset: 10))
    expect(try pathValue(animation.toValue)) == rect(width: 120, inset: 20)
    expect(animation.duration) == 2
  }

  func test_animatePath_delayedChange_holdsThePathUntilItBegins() throws {
    // given: a shape layer with a rect path
    let layer = makeLayer()

    // when: animating to an inset rect with a delay
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 1, delay: 0.5))

    // then: the animation begins after the delay, and fills backwards to hold the rect until then
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(animation.beginTime).to(beApproximatelyEqual(to: layer.currentTime + 0.5, within: 0.05))
    expect(animation.fillMode) == .backwards
    expect(try PathPoints(pathValue(animation.fromValue))) == PathPoints(rect())
  }

  func test_animatePath_spring() throws {
    // given: a shape layer with a rect path, and a spring timing
    let layer = makeLayer()
    let timing = AnimationTiming.spring(dampingRatio: 0.5, response: 0.4)
    let expectedAnimation = try (CABasicAnimation.makeAnimation(timing) as? CASpringAnimation).unwrap()

    // when: animating to an inset rect with the spring
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: timing)

    // then: the path animates with the spring, which Core Animation evaluates on every frame
    let animation = try (layer.animation(forKey: "path") as? CASpringAnimation).unwrap()
    expect(animation.mass) == expectedAnimation.mass
    expect(animation.stiffness) == expectedAnimation.stiffness
    expect(animation.damping) == expectedAnimation.damping
    expect(animation.duration) == expectedAnimation.duration
  }

  func test_animatePath_shadowPath() throws {
    // given: a layer with a rect shadow path
    let layer = CALayer()
    layer.setPath(keyPath: "shadowPath", to: rect())

    // when: animating the shadow path to an inset rect
    layer.animatePath(keyPath: "shadowPath", to: rect(inset: 10), timing: .linear(duration: 1))

    // then: the shadow path animates from the rect
    let animation = try (layer.animation(forKey: "shadowPath") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(animation.fromValue))) == PathPoints(rect())
    expect(layer.shadowPath) == rect(inset: 10)
  }

  func test_animatePath_otherAnimation_replacesTheChanges() throws {
    // given: a shape layer whose rect path changes to an inset rect, whose animation is replaced by another one
    let layer = makeLayer()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))
    let otherAnimation = CABasicAnimation(keyPath: "path")
    otherAnimation.duration = 10
    layer.add(otherAnimation, forKey: "path")

    // when: animating to a more inset rect
    layer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 1))

    // then: the changes went with the replaced animation, so the path animates from the model path alone
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(animation.fromValue))) == PathPoints(rect(inset: 10))
    expect(animation.duration) == 1

    // when: the layer's animations are removed, and the path animates again
    layer.removeAllAnimations()
    layer.animatePath(keyPath: "path", to: rect(inset: 5), timing: .linear(duration: 1))

    // then: the changes went with the animations too
    let newAnimation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(newAnimation.fromValue))) == PathPoints(rect(inset: 20))
  }

  func test_animatePath_keyPathWithoutPath_asserts() {
    // given: a layer with a number at a key path
    let layer = CALayer()
    layer.setValue(NSNumber(value: 1), forKey: "custom")

    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: animating a path at the key path
    layer.animatePath(keyPath: "custom", to: rect(), timing: .linear(duration: 1))

    // then: it asserts, as the key path doesn't hold a path, and leaves the layer alone
    expect(assertionMessages) == ["expected a path at \"custom\", got 1"]
    expect(layer.value(forKey: "custom") as? NSNumber) == 1
    expect(layer.animationKeys()) == nil
  }

  // MARK: - Set Path

  func test_setPath_withoutChangesInFlight_setsThePath() throws {
    // given: a shape layer with a rect path and another animation of the path
    let layer = makeLayer()
    let otherAnimation = CABasicAnimation(keyPath: "path")
    otherAnimation.duration = 10
    layer.add(otherAnimation, forKey: "path")

    // when: setting an inset rect
    layer.setPath(keyPath: "path", to: rect(inset: 10))

    // then: the model has the inset rect, and the other animation is left alone, as with any model value set
    expect(layer.path) == rect(inset: 10)
    expect(try layer.animation(forKey: "path").unwrap().duration) == 10
  }

  func test_setPath_changeInFlight_movesThePathShownByTheModelChange() throws {
    // given: a shape layer whose rect path changes to an inset rect over two seconds, from 1000
    let layer = makeLayer()
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))
    }

    // when: setting the inset rect 120 wide at the same time
    AnimationClock.sharingTime(at: 1000) {
      layer.setPath(keyPath: "path", to: rect(width: 120, inset: 10))
    }

    // then: the change keeps adding to the new path, so the path shown widens by 20 at once and still loses its inset
    // over the change's time, from the change's begin time
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(animation.fromValue))) == PathPoints(rect(width: 120))
    expect(try pathValue(animation.toValue)) == rect(width: 120, inset: 10)
    expect(animation.duration) == 2
    expect(animation.beginTime) == 1000
    expect(layer.path) == rect(width: 120, inset: 10)
  }

  func test_setPath_modelPathCleared_setsThePathAtOnce() {
    // given: a shape layer whose rect path changes to an inset rect, and whose model path is then cleared without
    // animation, which leaves the animation of the change on the layer
    let layer = makeLayer()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))
    CATransaction.disableAnimations {
      layer.path = nil
    }
    expect(layer.animation(forKey: "path")) != nil

    // when: setting a more inset rect
    layer.setPath(keyPath: "path", to: rect(inset: 20))

    // then: the change in flight has no model path to add to, so it is dropped with its animation, and the inset rect
    // shows at once
    expect(layer.path) == rect(inset: 20)
    expect(layer.animation(forKey: "path")) == nil
  }

  func test_setPath_samePath_doesNothing() throws {
    // given: a shape layer whose rect path changes to an inset rect over two seconds
    let layer = makeLayer()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))

    // when: setting the inset rect
    layer.setPath(keyPath: "path", to: rect(inset: 10))

    // then: the change in flight is left alone
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(animation.fromValue))) == PathPoints(rect())
  }

  func test_setPath_otherSegments_setsThePathAtOnce() {
    // given: a shape layer whose rect path changes to an inset rect
    let layer = makeLayer()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))

    // when: setting a rounded rect
    layer.setPath(keyPath: "path", to: roundedRect(width: 100))

    // then: the rounded rect can't take the rects' change, so it is dropped and the rounded rect shows at once
    expect(layer.path) == roundedRect(width: 100)
    expect(layer.animation(forKey: "path")) == nil
  }

  func test_setPath_pointsNotFinite_setsThePathAtOnce() {
    // given: a shape layer whose rect path changes to an inset rect
    let layer = makeLayer()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))

    // when: setting the path of a null rect, whose points are at infinity
    let nullRect = CGPath(rect: .null, transform: nil)
    layer.setPath(keyPath: "path", to: nullRect)

    // then: the change can't blend with it, so it is dropped and the path shows at once
    expect(layer.path) == nullRect
    expect(layer.animation(forKey: "path")) == nil
  }

  func test_setPath_keyPathWithoutPath_asserts() {
    // given: a layer with a number at a key path
    let layer = CALayer()
    layer.setValue(NSNumber(value: 1), forKey: "custom")

    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: setting a path at the key path
    layer.setPath(keyPath: "custom", to: rect())

    // then: it asserts, as the key path doesn't hold a path, and leaves the layer alone
    expect(assertionMessages) == ["expected a path at \"custom\", got 1"]
    expect(layer.value(forKey: "custom") as? NSNumber) == 1
  }

  func test_setPath_landedChanges_removesTheirAnimation() throws {
    // given: a shape layer whose path change of two seconds from 1000 has landed, while its animation is still on the
    // layer
    let layer = makeLayer()
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))
    }

    // when: setting another path at 1005
    AnimationClock.sharingTime(at: 1005) {
      layer.setPath(keyPath: "path", to: rect(inset: 20))
    }

    // then: nothing is in flight, so the animation of the landed change is removed and the path shows at once
    expect(layer.path) == rect(inset: 20)
    expect(layer.animation(forKey: "path")) == nil
  }

  // MARK: - Retarget Path

  func test_retargetPath_changeInFlight_glidesFromTheShownPath() throws {
    // given: a shape layer whose rect path widens from 100 to 200 points over 4 seconds from 1000
    let layer = makeLayer()
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(width: 200), timing: .linear(duration: 4))
    }

    // when: retargeting the path to 120 points wide a second in, when it shows 125 points wide
    AnimationClock.sharingTime(at: 1001) {
      layer.retargetPath(keyPath: "path", to: rect(width: 120))
    }

    // then: the model has the new path, and the change folds into one ease-out from the path shown over the 3 seconds
    // it had left
    expect(layer.path) == rect(width: 120)
    let glide = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(glide.fromValue))) == PathPoints(rect(width: 125))
    expect(try pathValue(glide.toValue)) == rect(width: 120)
    expect(glide.beginTime) == 1001
    expect(glide.duration) == 3
    expect(glide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
  }

  func test_retargetPath_heightChangeInFlight_glidesTheBottomEdge() throws {
    // given: a shape layer whose rect path grows from 50 to 100 points high over 4 seconds from 1000
    let layer = makeLayer()
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 100), transform: nil), timing: .linear(duration: 4))
    }

    // when: retargeting the path to 80 points high a second in, when it shows 62.5 points high
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 80), transform: nil)
    AnimationClock.sharingTime(at: 1001) {
      layer.retargetPath(keyPath: "path", to: path)
    }

    // then: the bottom edge glides from where it shows over the 3 seconds the change had left
    expect(layer.path) == path
    let glide = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(glide.fromValue))) == PathPoints(CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 62.5), transform: nil))
    expect(glide.duration) == 3
    expect(glide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
  }

  func test_retargetPath_coordinateAtRest_takesItsNewValueAtOnce() throws {
    // given: a shape layer whose rect path widens from 100 to 200 points over 4 seconds from 1000
    let layer = makeLayer()
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(width: 200), timing: .linear(duration: 4))
    }

    // when: retargeting the path a second in to 120 points wide and 80 points high
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: 120, height: 80), transform: nil)
    AnimationClock.sharingTime(at: 1001) {
      layer.retargetPath(keyPath: "path", to: path)
    }

    // then: the right edge glides from the 125 points shown, while the bottom edge, which isn't moving, takes its new
    // value at once
    expect(layer.path) == path
    let glide = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(glide.fromValue))) == PathPoints(CGPath(rect: CGRect(x: 0, y: 0, width: 125, height: 80), transform: nil))
    expect(glide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
  }

  func test_retargetPath_noChangedCoordinateInMotion_keepsTheChange() throws {
    // given: a shape layer whose rect path widens from 100 to 200 points over 4 seconds from 1000
    let layer = makeLayer()
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(width: 200), timing: .linear(duration: 4))
    }

    // when: retargeting the path a second in to 80 points high at the change's width
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: 200, height: 80), transform: nil)
    AnimationClock.sharingTime(at: 1001) {
      layer.retargetPath(keyPath: "path", to: path)
    }

    // then: the bottom edge, which isn't moving, takes its new value at once, and the change keeps going as it is, as
    // it still heads to the new width
    expect(layer.path) == path
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(animation.fromValue))) == PathPoints(CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 80), transform: nil))
    expect(animation.beginTime) == 1000
    expect(animation.duration) == 4
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .linear)
  }

  func test_retargetPath_springInFlight_keepsTheSpringAndGlidesTheJump() throws {
    // given: a shape layer whose rect path springs from 100 to 200 points wide from 1000
    let layer = makeLayer()
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(width: 200), timing: .spring(dampingRatio: 0.8, response: 0.5))
    }
    let spring = try (layer.animation(forKey: "path") as? CASpringAnimation).unwrap()

    // when: retargeting the path to 120 points wide 0.1 seconds in
    AnimationClock.sharingTime(at: 1000.1) {
      layer.retargetPath(keyPath: "path", to: rect(width: 120))
    }

    // then: the spring keeps going, so its momentum carries on, with a glide stacked on it that covers the jump the
    // model change would show, 80 points, over the spring's remaining time, so the path shown doesn't jump
    let animation = try (layer.animation(forKey: "path") as? CAKeyframeAnimation).unwrap()
    expect(animation.duration).to(beApproximatelyEqual(to: spring.duration - 0.1, within: 1e-9))
    let springOffset = 100 * (1 - spring.progress(forElapsedTime: 0.1))
    let shownPoints = try PathPoints(pathValues(of: animation).first.unwrap())
    expect(isPoints(shownPoints, closeTo: PathPoints(rect(width: 200 - springOffset)))) == true
  }

  func test_retargetPath_springThatNeverSettles_isFoldedIntoAGlideOfTheDefaultDuration() throws {
    // given: a shape layer whose rect path springs from 100 to 200 points wide without damping from 1000, so it bounces
    // forever
    let layer = makeLayer()
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", to: rect(width: 200), timing: .spring(dampingRatio: 0, response: 0.5))
    }

    // when: retargeting the path to 120 points wide 0.3 seconds in
    AnimationClock.sharingTime(at: 1000.3) {
      layer.retargetPath(keyPath: "path", to: rect(width: 120))
    }

    // then: a change that never finishes can't overlap others, so the spring folds into the glide, which takes the
    // default duration instead of forever
    let glide = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(glide is CASpringAnimation) == false
    expect(glide.duration) == Animations.defaultAnimationDuration
    expect(glide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
  }

  func test_retargetPath_withoutChangesInFlight_setsThePath() {
    // given: a shape layer with a rect path, without changes in flight
    let layer = makeLayer()

    // when: retargeting the path to an inset rect
    layer.retargetPath(keyPath: "path", to: rect(inset: 10))

    // then: the inset rect shows at once
    expect(layer.path) == rect(inset: 10)
    expect(layer.animationKeys()) == nil
  }

  func test_retargetPath_otherSegments_setsThePathAtOnce() {
    // given: a shape layer whose rect path changes to an inset rect
    let layer = makeLayer()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))

    // when: retargeting the path to a rounded rect
    layer.retargetPath(keyPath: "path", to: roundedRect(width: 100))

    // then: the rounded rect's points don't line up with the rects', so the change is dropped and it shows at once
    expect(layer.path) == roundedRect(width: 100)
    expect(layer.animation(forKey: "path")) == nil
  }

  func test_retargetPath_withoutPath_setsThePath() {
    // given: a shape layer without a path
    let layer = CAShapeLayer()

    // when: retargeting the path to a rect
    layer.retargetPath(keyPath: "path", to: rect())

    // then: there is nothing to glide from, so the rect shows at once
    expect(layer.path) == rect()
    expect(layer.animationKeys()) == nil
  }

  func test_retargetPath_samePath_leavesTheChangeAlone() throws {
    // given: a shape layer whose rect path changes to an inset rect
    let layer = makeLayer()
    layer.animatePath(keyPath: "path", to: rect(inset: 10), timing: .linear(duration: 2))
    let animation = try layer.animation(forKey: "path").unwrap()

    // when: retargeting the path to the inset rect
    layer.retargetPath(keyPath: "path", to: rect(inset: 10))

    // then: the change in flight is left alone
    expect(layer.animation(forKey: "path")) === animation
  }

  func test_retargetPath_keyPathWithoutPath_asserts() {
    // given: a layer with a number at a key path
    let layer = CALayer()
    layer.setValue(NSNumber(value: 1), forKey: "custom")

    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: retargeting a path at the key path
    layer.retargetPath(keyPath: "custom", to: rect())

    // then: it asserts, as the key path doesn't hold a path, and leaves the layer alone
    expect(assertionMessages) == ["expected a path at \"custom\", got 1"]
    expect(layer.value(forKey: "custom") as? NSNumber) == 1
  }

  // MARK: - Paths Following the Layer's Size

  func test_animatePath_pathForASize_animatesToThePathForTheLayersSize() throws {
    // given: a shape layer 100 points wide whose path is made for its size
    let layer = makeLayerFollowingItsSize(width: 100)
    expect(layer.path) == roundedRect(width: 100, cornerRadius: 5)

    // when: the layer resizes to 200 points wide, and its path animates for its size over 4 seconds from 1000
    layer.disableActions {
      layer.frame = CGRect(x: 0, y: 0, width: 200, height: 50)
    }
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", timing: .linear(duration: 4)) { self.roundedRect(size: $0, cornerRadius: 5) }
    }

    // then: the path animates from the one made for 100 points wide to the one made for 200 points wide
    expect(layer.path) == roundedRect(width: 200, cornerRadius: 5)
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try isPoints(PathPoints(pathValue(animation.fromValue)), closeTo: PathPoints(roundedRect(width: 100, cornerRadius: 5)))) == true
    expect(try pathValue(animation.toValue)) == roundedRect(width: 200, cornerRadius: 5)
    expect(animation.beginTime) == 1000
    expect(animation.duration) == 4
  }

  func test_retargetPath_pathForASize_shapeChangeDuringResize_keepsTheResize() throws {
    // given: a shape layer whose path, made for its size, widens with it from 100 to 200 points over 4 seconds from 1000
    let layer = makeLayerFollowingItsSize(width: 100)
    resize(layer, toWidth: 200, timing: .linear(duration: 4), at: 1000)

    // when: the corner radius changes to 10 without animation a second in, at the same size
    AnimationClock.sharingTime(at: 1001) {
      layer.retargetPath(keyPath: "path") { self.roundedRect(size: $0, cornerRadius: 10) }
    }

    // then: the layer remembers the size its path was made for, which tells the change of the shape apart from the
    // resize, so the new corner radius shows at once and the path keeps the resize's motion
    expect(layer.path) == roundedRect(width: 200, cornerRadius: 10)
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try isPoints(PathPoints(pathValue(animation.fromValue)), closeTo: PathPoints(roundedRect(width: 100, cornerRadius: 10)))) == true
    expect(animation.beginTime) == 1000
    expect(animation.duration) == 4
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .linear)
  }

  func test_retargetPath_pathForASize_resizeDuringShapeChange_takesTheNewSizeAtOnce() throws {
    // given: a shape layer 100 points wide whose path, made for its size, changes its corner radius from 5 to 10 over 4
    // seconds from 1000
    let layer = makeLayerFollowingItsSize(width: 100)
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "path", timing: .linear(duration: 4)) { self.roundedRect(size: $0, cornerRadius: 10) }
    }

    // when: the layer resizes to 200 points wide without animation a second in
    layer.disableActions {
      layer.frame = CGRect(x: 0, y: 0, width: 200, height: 50)
    }
    AnimationClock.sharingTime(at: 1001) {
      layer.retargetPath(keyPath: "path") { self.roundedRect(size: $0, cornerRadius: 10) }
    }

    // then: no resize is in flight, so the new width shows at once, and the change of the corner radius keeps going on it
    expect(layer.path) == roundedRect(width: 200, cornerRadius: 10)
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try isPoints(PathPoints(pathValue(animation.fromValue)), closeTo: PathPoints(roundedRect(width: 200, cornerRadius: 5)))) == true
    expect(animation.beginTime) == 1000
    expect(animation.duration) == 4
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .linear)
  }

  func test_retargetPath_pathForASize_afterThePathWasSetOtherwise_countsAsAChangeOfTheShape() throws {
    // given: a shape layer whose path, made for its size, widens with it from 100 to 200 points over 4 seconds from
    // 1000, and is then set some other way, to a corner radius of 7
    let layer = makeLayerFollowingItsSize(width: 100)
    resize(layer, toWidth: 200, timing: .linear(duration: 4), at: 1000)
    AnimationClock.sharingTime(at: 1000) {
      layer.setPath(keyPath: "path", to: roundedRect(width: 200, cornerRadius: 7))
    }

    // when: the layer resizes to 150 points wide without animation a second in
    layer.disableActions {
      layer.frame = CGRect(x: 0, y: 0, width: 150, height: 50)
    }
    AnimationClock.sharingTime(at: 1001) {
      layer.retargetPath(keyPath: "path") { self.roundedRect(size: $0, cornerRadius: 5) }
    }

    // then: the layer didn't make its current path, so it has no size to tell the resize by, and the change counts as a
    // change of the shape. no change of the shape is in flight, so the new path shows at once and the resize keeps going,
    // instead of gliding as the resize of a path made for the size would
    expect(layer.path) == roundedRect(width: 150, cornerRadius: 5)
    let animation = try (layer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(animation.beginTime) == 1000
    expect(animation.timingFunction) == CAMediaTimingFunction(name: .linear)
  }

  func test_pathsForASize_atTwoKeyPaths_rememberTheirOwnSizes() throws {
    // given: a shape layer 100 points wide whose path and shadow path are made for its size, and widen with it to 200
    // points over 4 seconds from 1000
    let layer = makeLayerFollowingItsSize(width: 100)
    layer.retargetPath(keyPath: "shadowPath") { self.roundedRect(size: $0, cornerRadius: 5) }
    resize(layer, toWidth: 200, timing: .linear(duration: 4), at: 1000)
    AnimationClock.sharingTime(at: 1000) {
      layer.animatePath(keyPath: "shadowPath", timing: .linear(duration: 4)) { self.roundedRect(size: $0, cornerRadius: 5) }
    }

    // when: the path's corner radius changes to 10 and the shadow path's to 15, without animation a second in
    AnimationClock.sharingTime(at: 1001) {
      layer.retargetPath(keyPath: "path") { self.roundedRect(size: $0, cornerRadius: 10) }
      layer.retargetPath(keyPath: "shadowPath") { self.roundedRect(size: $0, cornerRadius: 15) }
    }

    // then: each path keeps the resize's motion, with its new corner radius at once
    for (keyPath, cornerRadius) in [("path", CGFloat(10)), ("shadowPath", 15)] {
      let animation = try (layer.animation(forKey: keyPath) as? CABasicAnimation).unwrap()
      let shownPoints = try PathPoints(pathValue(animation.fromValue))
      expect(isPoints(shownPoints, closeTo: PathPoints(roundedRect(width: 100, cornerRadius: cornerRadius))), keyPath) == true
      expect(animation.beginTime, keyPath) == 1000
      expect(animation.timingFunction, keyPath) == CAMediaTimingFunction(name: .linear)
    }
  }

  // MARK: - Key Path Access

  func test_setPath_readsAndSetsPathsDirectly() throws {
    // given: a layer and a shape layer that count KVC reads and writes, without paths
    let layer = KVCCountingLayer()
    let shapeLayer = KVCCountingShapeLayer()

    // when: setting their paths, then setting and animating them again
    layer.setPath(keyPath: "shadowPath", to: rect())
    layer.setPath(keyPath: "shadowPath", to: rect(inset: 10))
    layer.animatePath(keyPath: "shadowPath", to: rect(inset: 20), timing: .linear(duration: 1))
    shapeLayer.setPath(keyPath: "path", to: rect())
    shapeLayer.setPath(keyPath: "path", to: rect(inset: 10))
    shapeLayer.animatePath(keyPath: "path", to: rect(inset: 20), timing: .linear(duration: 1))

    // then: the paths animate from the paths set before, and are read and set without KVC
    let shadowPathAnimation = try (layer.animation(forKey: "shadowPath") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(shadowPathAnimation.fromValue))) == PathPoints(rect(inset: 10))
    expect(layer.shadowPath) == rect(inset: 20)
    let pathAnimation = try (shapeLayer.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(pathAnimation.fromValue))) == PathPoints(rect(inset: 10))
    expect(shapeLayer.path) == rect(inset: 20)
    expect(layer.kvcReadCount) == 0
    expect(layer.kvcWriteCount) == 0
    expect(shapeLayer.kvcReadCount) == 0
    expect(shapeLayer.kvcWriteCount) == 0
  }

  func test_setPath_otherKeyPath_readsAndSetsThroughKVC() throws {
    // given: a layer that counts KVC reads and writes, which isn't a shape layer, so it has no `path` property
    let layer = KVCCountingLayer()

    // when: setting a path at the `path` key path, then another path
    layer.setPath(keyPath: "path", to: rect())
    layer.setPath(keyPath: "path", to: rect(inset: 10))

    // then: the paths are read and set through KVC, as a value for the key
    expect(try pathValue(layer.value(forKey: "path"))) == rect(inset: 10)
    expect(layer.kvcReadCount) == 2
    expect(layer.kvcWriteCount) == 2
  }

  // MARK: - Helpers

  /// A shape layer of 100 by 50 points at the origin, with the given path.
  private func makeLayer(path: CGPath? = nil) -> CAShapeLayer {
    let layer = CAShapeLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    layer.setPath(keyPath: "path", to: path ?? rect())
    return layer
  }

  /// A rect of the given width and 50 points high at the origin, inset by the given amount.
  private func rect(width: CGFloat = 100, inset: CGFloat = 0) -> CGPath {
    CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 50).insetBy(dx: inset, dy: inset), transform: nil)
  }

  /// A rounded rect of the given width and 50 points high at the origin.
  private func roundedRect(width: CGFloat, cornerRadius: CGFloat = 10) -> CGPath {
    roundedRect(size: CGSize(width: width, height: 50), cornerRadius: cornerRadius)
  }

  /// A rounded rect of the given size at the origin.
  private func roundedRect(size: CGSize, cornerRadius: CGFloat) -> CGPath {
    CGPath(roundedRect: CGRect(origin: .zero, size: size), cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
  }

  /// A shape layer of the given width and 50 points high at the origin, whose path, a rounded rect with a corner radius of
  /// 5, is made for its size.
  private func makeLayerFollowingItsSize(width: CGFloat) -> CAShapeLayer {
    let layer = CAShapeLayer()
    layer.frame = CGRect(x: 0, y: 0, width: width, height: 50)
    layer.retargetPath(keyPath: "path") { self.roundedRect(size: $0, cornerRadius: 5) }
    return layer
  }

  /// Resizes the layer to the width at once and animates its path for the new size with the timing at a time, as a render
  /// pass does after an animated frame change.
  private func resize(_ layer: CAShapeLayer, toWidth width: CGFloat, timing: AnimationTiming, at time: TimeInterval) {
    layer.disableActions {
      layer.frame = CGRect(x: 0, y: 0, width: width, height: 50)
    }
    AnimationClock.sharingTime(at: time) {
      layer.animatePath(keyPath: "path", timing: timing) { self.roundedRect(size: $0, cornerRadius: 5) }
    }
  }

  /// Whether points have the segments of others, with each point within rounding error of the other's.
  private func isPoints(_ points: PathPoints, closeTo other: PathPoints) -> Bool {
    points.hasSameSegments(as: other) && zip(points.points, other.points).allSatisfy {
      abs($0.x - $1.x) <= 1e-6 && abs($0.y - $1.y) <= 1e-6
    }
  }

  /// The points a keyframe animation of paths shows at a time from its begin, interpolated the way Core Animation
  /// interpolates linear keyframes: at the key times, or spread evenly without them.
  private func interpolatedPoints(of animation: CAKeyframeAnimation, at time: TimeInterval) throws -> PathPoints {
    let values = try pathValues(of: animation).map { PathPoints($0) }
    let times = animation.keyTimes?.map { $0.doubleValue * animation.duration }
      ?? values.indices.map { animation.duration * TimeInterval($0) / TimeInterval(values.count - 1) }
    let index = try times.lastIndex { $0 <= time }.unwrap()
    guard index < values.count - 1 else {
      return values[index]
    }
    let fraction = (time - times[index]) / (times[index + 1] - times[index])
    return values[index].adding(values[index + 1].subtracting(values[index]), multipliedBy: fraction)
  }
}
