//
//  CALayer+OpacityTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/25/26.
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

import ChouTiTest

@_spi(Private) @testable import ComposeUI

class CALayer_OpacityTests: XCTestCase {

  // MARK: - animateOpacity

  func test_animateOpacity_withoutInFlightAnimation_startsFromTheModelValue() throws {
    // given: a layer at 0.3 with nothing in flight
    let layer = CALayer()
    layer.opacity = 0.3

    // when: animating to 1 without a fresh start value or completion
    layer.animateOpacity(to: 1, timing: .linear(duration: 1))

    // then: one animation starts from the model's 0.3, with no delegate
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    let animation = try animations.first.unwrap()
    expect(animation.isAdditive) == true
    expect(try (animation.fromValue as? Float).unwrap()).to(beApproximatelyEqual(to: -0.7, within: 1e-6))
    expect(animation.delegate) == nil
    expect(layer.opacity) == 1
  }

  func test_animateOpacity_duringAFade_goesOnAtItsSpeed() throws {
    for timing in [AnimationTiming.easeInEaseOut(duration: 1), .spring(dampingRatio: 0.5, response: 0.5, duration: 1)] {
      // given: a layer at 0 that fades in over a second from 1000, and its opacity and speed at 1000.4
      let layer = layer(opacity: 0)
      AnimationClock.sharingTime(at: 1000) {
        layer.animateOpacity(to: 1, timing: .easeInEaseOut(duration: 1))
      }
      let shown = try layer.shownOpacity(at: 1000.4)
      let speed = try (shown - layer.shownOpacity(at: 1000.399)) / 0.001

      // when: fading it out then
      AnimationClock.sharingTime(at: 1000.4) {
        layer.animateOpacity(to: 0, timing: timing)
      }

      // then: one animation goes on from the shown opacity, still rising, and ends at 0 after the fade out's second
      expect(layer.animationKeys()) == ["opacity"]
      expect(try layer.shownOpacity(at: 1000.4)).to(beApproximatelyEqual(to: shown, within: 1e-6))
      expect(try (layer.shownOpacity(at: 1000.401) - shown) / 0.001) > speed / 2
      expect(speed) > 1
      expect(try layer.animation(forKey: "opacity").unwrap().duration).to(beApproximatelyEqual(to: 1, within: 1e-9))
      expect(layer.opacity) == 0
    }
  }

  func test_animateOpacity_shorterThanTheFadeItInterrupts_endsWhenItsTimingDoes() throws {
    // a spring that swings past its end, and one that is cut off where it has nearly settled
    let timings: [(name: String, timing: AnimationTiming, duration: TimeInterval)] = [
      ("linear", .linear(duration: 0.2), 0.2),
      ("ease", .easeInEaseOut(duration: 0.2), 0.2),
      ("bouncy spring", .spring(dampingRatio: 0.4, response: 0.3, duration: 1), 1),
    ]
    for (name, timing, duration) in timings {
      // given: a layer at 0 that fades in over 10 seconds from 1000
      let layer = layer(opacity: 0)
      AnimationClock.sharingTime(at: 1000) {
        layer.animateOpacity(to: 1, timing: .linear(duration: 10))
      }

      // when: fading it to 0.2 at 1005
      AnimationClock.sharingTime(at: 1005) {
        layer.animateOpacity(to: 0.2, timing: timing)
      }

      // then: it goes on from 0.5 and lands on 0.2 with the shorter fade, without a jump there
      let animation = try layer.animation(forKey: "opacity").unwrap()
      expect(animation.beginTime, name) == 1005
      expect(animation.duration, name).to(beApproximatelyEqual(to: duration, within: 1e-9))
      expect(try layer.shownOpacity(at: 1005), name).to(beApproximatelyEqual(to: 0.5, within: 1e-6))
      expect(try layer.shownOpacity(at: 1005 + duration - 1e-4), name).to(beApproximatelyEqual(to: 0.2, within: 0.002))
    }
  }

  func test_animateOpacity_shortFadeOutInterruptingAnEarlyFadeIn_doesNotFlash() throws {
    let timings: [(name: String, timing: AnimationTiming)] = [
      ("linear", .linear(duration: 0.2)),
      ("ease in", .easeIn(duration: 0.2)),
      ("ease out", .easeOut(duration: 0.2)),
      ("ease in and out", .easeInEaseOut(duration: 0.2)),
      ("spring", .spring(dampingRatio: 0.6, response: 0.1, duration: 0.2)),
    ]
    for (name, timing) in timings {
      // given: a fade-in of 2 seconds that has just begun, and the same one that goes on
      let layers = [layer(opacity: 0), layer(opacity: 0)]
      AnimationClock.sharingTime(at: 100) {
        layers.forEach { $0.animateOpacity(to: 1, timing: .linear(duration: 2)) }
      }

      // when: a short fade-out interrupts one
      AnimationClock.sharingTime(at: 100.05) {
        layers[0].animateOpacity(to: 0, timing: timing)
      }

      // then: it never shows more than it would have without the fade-out, and it ends at 0
      expect(try layers[0].shownOpacity(at: 100.05), name).to(beApproximatelyEqual(to: 0.025, within: 1e-5))
      for time in stride(from: 100.05, through: 100.25, by: 0.005) {
        let uninterrupted = try layers[1].shownOpacity(at: time)
        expect(try layers[0].shownOpacity(at: time), "\(name) at \(time)") <= uninterrupted + 1e-5
      }
      expect(try layers[0].shownOpacity(at: 100.251), name) == 0
    }
  }

  func test_animateOpacity_longerThanTheFadeItInterrupts_letsItLand() throws {
    // given: a layer at 1 that fades out over a second from 1000
    let layer = layer(opacity: 1)
    AnimationClock.sharingTime(at: 1000) {
      layer.animateOpacity(to: 0, timing: .linear(duration: 1))
    }

    // when: fading it in over 2 seconds, halfway
    AnimationClock.sharingTime(at: 1000.5) {
      layer.animateOpacity(to: 1, timing: .linear(duration: 2))
    }

    // then: the fade out lands under the fade in, which goes on alone
    for (time, opacity) in [(1000.5, 0.5), (1000.75, 0.375), (1001, 0.25), (1001.5, 0.5), (1002, 0.75), (1002.4999, 1)] {
      expect(try layer.shownOpacity(at: time), "\(time)").to(beApproximatelyEqual(to: opacity, within: 1e-3))
    }
  }

  func test_animateOpacity_afterAShorterOne_keepsWhatTheShorterOneTookAlong() throws {
    // given: a layer at 0 that fades in over 10 seconds, interrupted by a fade out of a second at 1005
    let layer = layer(opacity: 0)
    AnimationClock.sharingTime(at: 1000) {
      layer.animateOpacity(to: 1, timing: .linear(duration: 10))
    }
    AnimationClock.sharingTime(at: 1005) {
      layer.animateOpacity(to: 0, timing: .linear(duration: 1))
    }
    let shown = try layer.shownOpacity(at: 1005.5)

    // when: fading it in again halfway, for longer than the fade out has left
    AnimationClock.sharingTime(at: 1005.5) {
      layer.animateOpacity(to: 1, timing: .linear(duration: 2))
    }

    // then: it goes on from the shown opacity, and the first fade still lands with the fade out
    expect(try layer.shownOpacity(at: 1005.5)).to(beApproximatelyEqual(to: shown, within: 1e-6))
    expect(try layer.animation(forKey: "opacity").unwrap().duration).to(beApproximatelyEqual(to: 2, within: 1e-9))
    expect(try layer.shownOpacity(at: 1006) - layer.shownOpacity(at: 1005.999)).to(beApproximatelyEqual(to: 0, within: 0.01))

    // when: animating it once more after the fade out landed
    AnimationClock.sharingTime(at: 1006.5) {
      layer.animateOpacity(to: 0.5, timing: .linear(duration: 1))
    }

    // then: only the fade in goes on under it
    expect(try (layer.animation(forKey: "opacity") as? ValueChangesAnimation).unwrap().changes.changes.count) == 2
  }

  func test_animateOpacity_twiceAtTheSameTime_isOneChange() throws {
    // given: a layer at 1, halfway through a 10 s fade in from 0, showing 0.5
    for beginsAtCommit in [false, true] {
      let layer = layer(opacity: 1)
      addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)

      // when: animating it to 0.8, then to 0 at the same time
      var completions: [String] = []
      AnimationClock.beginsAtCommit = beginsAtCommit
      let now = layer.currentTime
      AnimationClock.sharingTime(at: now) {
        layer.animateOpacity(to: 0.8, timing: .linear(duration: 3)) { completions.append("first") }
        layer.animateOpacity(to: 0, timing: .linear(duration: 1)) { completions.append("second") }
      }
      AnimationClock.beginsAtCommit = false

      // then: the second takes the place of the first
      let animation = try (layer.animation(forKey: "opacity") as? ValueChangesAnimation).unwrap()
      expect(animation.changes.changes.count, "\(beginsAtCommit)") == 2
      expect(animation.duration, "\(beginsAtCommit)").to(beApproximatelyEqual(to: 1, within: 1e-9))
      expect(try layer.shownOpacity(at: now), "\(beginsAtCommit)").to(beApproximatelyEqual(to: 0.5, within: 1e-3))

      // then: each completion is called once, the second's as the commit removes the animation of a layer without a window
      expect(completions.sorted(), "\(beginsAtCommit)").toEventually(beEqual(to: ["first", "second"]))
    }
  }

  func test_animateOpacity_afterTheOpacityIsSetDirectly_goesOnFromTheShownOpacity() throws {
    // given: a layer at 1, halfway through a 10 s fade in from 0 at 1000, showing 0.5
    let layer = layer(opacity: 1)
    AnimationClock.sharingTime(at: 1000) {
      addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)

      // when: animating it to 0.8, setting it to 0.2 directly, and animating it to 0.2, all at the same time
      layer.animateOpacity(to: 0.8, timing: .linear(duration: 1))
      layer.disableActions(for: "opacity") {
        layer.opacity = 0.2
      }
      layer.animateOpacity(to: 0.2, timing: .linear(duration: 1))
    }

    // then: it goes on from 0.5, since the layer never showed the opacity that was set
    expect(try layer.shownOpacity(at: 1000)).to(beApproximatelyEqual(to: 0.5, within: 1e-6))
    expect(try layer.shownOpacity(at: 1000.9999)).to(beApproximatelyEqual(to: 0.2, within: 1e-3))
  }

  func test_animateOpacity_withADelay_letsTheFadeGoOnUntilThen() throws {
    // given: a layer at 0 that fades in over a second from 1000
    let layer = layer(opacity: 0)
    AnimationClock.sharingTime(at: 1000) {
      layer.animateOpacity(to: 1, timing: .linear(duration: 1))
    }

    // when: fading it out half a second later, with a delay of a quarter of a second
    AnimationClock.sharingTime(at: 1000.5) {
      layer.animateOpacity(to: 0, timing: .linear(duration: 0.5, delay: 0.25))
    }

    // then: it fades in during the delay, then out
    for (time, opacity) in [(1000.5, 0.5), (1000.625, 0.625), (1000.75, 0.75), (1001, 0.5), (1001.2499, 0)] {
      expect(try layer.shownOpacity(at: time), "\(time)").to(beApproximatelyEqual(to: opacity, within: 1e-3))
    }

    // when: fading it in before the delay is over
    AnimationClock.sharingTime(at: 1000.625) {
      layer.animateOpacity(to: 1, timing: .linear(duration: 1))
    }

    // then: the fade out that hasn't begun is gone, and the opacity only rises
    var previous = try layer.shownOpacity(at: 1000.625)
    expect(previous).to(beApproximatelyEqual(to: 0.625, within: 1e-3))
    for step in 1 ... 50 {
      let opacity = try layer.shownOpacity(at: 1000.625 + Double(step) * 0.0199)
      expect(opacity, "\(step)") >= previous - 1e-6
      previous = opacity
    }
    expect(previous).to(beApproximatelyEqual(to: 1, within: 0.02))
  }

  func test_animateOpacity_freshStartValue() throws {
    // given: a layer at 0.3 with nothing in flight, and one with an animation that has ended and is still on it
    for hasEndedAnimation in [false, true] {
      let layer = layer(opacity: 0.3)
      if hasEndedAnimation {
        addInFlightAnimation(to: layer, from: -0.3, progress: 2, duration: 1)
      }

      // when: animating it to 1 with a fresh start value of 0.1
      layer.animateOpacity(to: 1, timing: .linear(duration: 5), freshStartValue: 0.1)

      // then: it starts from 0.1
      expect(try layer.shownOpacity(at: layer.currentTime), "\(hasEndedAnimation)").to(beApproximatelyEqual(to: 0.1, within: 0.01))
    }

    // given: a layer that shows 0.5 in a fade
    let layer = layer(opacity: 1)
    addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)

    // when: animating it with a fresh start value
    layer.animateOpacity(to: 0, timing: .linear(duration: 5), freshStartValue: 0.1)

    // then: it starts from the shown opacity
    try layer.expectOneFade(from: 0.5, to: 0, duration: 5)
  }

  func test_animateOpacity_completion_isCalledOnce() throws {
    // the tests before can share the turn of the main run loop, whose time would be older than the short fade out is long
    AnimationClock.resetForTesting()

    // given: a hosted layer that fades in
    let testWindow = TestWindow()
    let layer = layer(opacity: 0)
    testWindow.layer.addSublayer(layer)
    CATransaction.flush()
    var completions: [String] = []
    layer.animateOpacity(to: 1, timing: .linear(duration: 10)) { completions.append("fade in") }
    CATransaction.flush()

    // when: a short fade out interrupts it
    let beginTime = CACurrentMediaTime()
    layer.animateOpacity(to: 0, timing: .linear(duration: 0.2)) { completions.append("fade out") }
    expect(completions.contains("fade out")) == false

    // then: the fade in's completion is called right away, and the fade out's when the fade out ends, though the fade in
    // would have gone on
    expect(completions).toEventually(beEqual(to: ["fade in", "fade out"]))
    expect(CACurrentMediaTime() - beginTime) < 9

    // when: a zero duration sets the opacity
    layer.animateOpacity(to: 1, timing: .linear(duration: 0)) { completions.append("set") }

    // then: its completion is called right away
    expect(completions) == ["fade in", "fade out", "set"]
    expect(layer.opacity) == 1
  }

  func test_animateOpacity_completion_isCalledWhenTheFadeEnds() throws {
    let linear = AnimationTiming.linear(duration: 0.3)
    let cases: [(name: String, timing: AnimationTiming, speed: Float, expectedDuration: TimeInterval, interrupt: (CALayer) -> Void)] = [
      ("nothing", linear, 1, 0.3, { _ in }),
      ("another change", linear, 1, 0.3, { $0.animate(keyPath: "opacity", to: 0.5, timing: .linear(duration: 20)) }),
      ("another fade", linear, 1, 0.3, { $0.animateOpacity(to: 0.5, timing: .linear(duration: 20)) }),
      ("retarget", linear, 1, 0.3, { $0.retargetOpacity(to: 0.5) }),
      ("direct set", linear, 1, 0.3, { $0.opacity = 0.5 }),
      ("removed animations", linear, 1, 0.3, { $0.removeAnimations(forKeyPath: "opacity") }),
      ("removed owner", linear, 1, 0.3, { $0.removeAnimations(forKeyPath: "opacity", ownedBy: self) }),
      ("delay", .linear(duration: 0.2, delay: 0.2), 1, 0.4, { $0.animate(keyPath: "opacity", to: 0.5, timing: .linear(duration: 20)) }),
      ("spring", .spring(dampingRatio: 1, response: 0.3), 1, 0.3, { $0.animate(keyPath: "opacity", to: 0.5, timing: .linear(duration: 20)) }),
      ("fast layer", .linear(duration: 0.6), 2, 0.3, { $0.animate(keyPath: "opacity", to: 0.5, timing: .linear(duration: 20)) }),
    ]
    for beginsAtCommit in [false, true] {
      for (name, timing, speed, expectedDuration, interrupt) in cases {
        // given: a layer on screen that fades out while another change runs
        let (window, layer) = layerOnScreen()
        defer {
          hide(window)
        }
        layer.speed = speed
        layer.animate(keyPath: "opacity", to: 0.9, timing: .linear(duration: 20)) { $0.animationOwner = self }
        CATransaction.flush()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))

        var completionTimes: [TimeInterval] = []
        let beginTime = CACurrentMediaTime()
        AnimationClock.resetForTesting()
        AnimationClock.beginsAtCommit = beginsAtCommit
        layer.animateOpacity(to: 0, timing: timing) { completionTimes.append(CACurrentMediaTime()) }
        AnimationClock.beginsAtCommit = false
        try expectCompletionEndsWithFade(of: layer, committedAt: layer.currentTime + 0.05, "\(name), \(beginsAtCommit)")
        CATransaction.flush()

        // when: something else happens to the opacity
        interrupt(layer)
        CATransaction.flush()

        // then: the completion is called once, when the fade ends
        expect(completionTimes.count, "\(name), \(beginsAtCommit)").toEventually(beEqual(to: 1), timeout: 5)
        expect((completionTimes.first ?? 0) - beginTime, "\(name), \(beginsAtCommit)") >= expectedDuration - 0.01
      }
    }
  }

  func test_animateOpacity_completion_endsWithTheFade() throws {
    let timings: [(name: String, timing: AnimationTiming)] = [
      ("linear", .linear(duration: 0.5)),
      ("delay", .linear(duration: 0.5, delay: 0.3)),
      ("speed", .linear(duration: 0.5, speed: 2)),
      ("very short", .linear(duration: 1e-4)),
      ("delay without a duration", .linear(duration: 0, delay: 0.3)),
      ("spring", .spring(dampingRatio: 0.5, response: 0.4)),
      ("delayed spring", .spring(dampingRatio: 0.5, response: 0.4, delay: 0.3)),
    ]
    let others: [(name: String, add: (CALayer) -> Void)] = [
      ("alone", { _ in }),
      ("long change", { $0.animate(keyPath: "opacity", to: 0.8, timing: .linear(duration: 10)) }),
      ("short change", { $0.animate(keyPath: "opacity", to: 0.8, timing: .linear(duration: 0.1)) }),
      ("delayed change", { $0.animate(keyPath: "opacity", to: 0.8, timing: .linear(duration: 10, delay: 2)) }),
      ("fade", { $0.animateOpacity(to: 0.8, timing: .linear(duration: 10)) {} }),
      ("change that ended and is kept", {
        let change = CABasicAnimation(keyPath: "opacity")
        change.fromValue = -0.5
        change.toValue = 0
        change.duration = 0.1
        change.beginTime = 99
        change.isAdditive = true
        change.fillMode = .forwards
        change.isRemovedOnCompletion = false
        $0.add(change, forKey: "kept")
      }),
      ("change that played backwards", {
        $0.animate(keyPath: "opacity", to: 0.8, timing: .linear(duration: 1)) {
          $0.beginTime = 98
          $0.speed = -1
        }
      }),
      ("loop", {
        let loop = CABasicAnimation(keyPath: "opacity")
        loop.fromValue = -0.2
        loop.toValue = 0
        loop.duration = 1
        loop.beginTime = 90
        loop.repeatCount = .infinity
        loop.isAdditive = true
        $0.add(loop, forKey: "opacity")
      }),
      ("group", {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.2
        fade.toValue = 0.4
        let group = CAAnimationGroup()
        group.animations = [fade]
        group.duration = 10
        group.beginTime = 99
        $0.add(group, forKey: "group")
      }),
    ]
    for (timingName, timing) in timings {
      for (otherName, addOther) in others {
        // the other change began 1 s before the fade, or waits for the same commit
        for (otherTime, otherWaits) in [(100.0, false), (101.0, false), (101.0, true)] {
          for waits in [false, true] {
            // given: another change
            let layer = CALayer()
            defer {
              AnimationClock.beginsAtCommit = false
            }
            AnimationClock.beginsAtCommit = otherWaits
            AnimationClock.sharingTime(at: otherTime) { addOther(layer) }

            // when: a fade begins
            AnimationClock.beginsAtCommit = waits
            AnimationClock.sharingTime(at: 101) { layer.animateOpacity(to: 0, timing: timing) {} }

            // then:
            try expectCompletionEndsWithFade(of: layer, committedAt: 101.2, "\(timingName), \(otherName) at \(otherTime), \(otherWaits), \(waits)")
          }
        }
      }
    }
  }

  func test_animateOpacity_completion_ofAFadeThatIsOverAtOnce_doesNotWait() {
    // given: a layer on screen, where Core Animation removes an animation as soon as it's over
    let (window, layer) = layerOnScreen()
    defer {
      hide(window)
    }

    // when:
    var completionCount = 0
    layer.animateOpacity(to: 0, timing: .linear(duration: 1e-6)) { completionCount += 1 }

    // then: the completion doesn't take longer than the fade
    expect(layer.animation(forKey: "io.chouti.composeui.fadeCompletion")?.duration ?? 0) <= 1e-6
    CATransaction.flush()
    expect(completionCount).toEventually(beEqual(to: 1), timeout: 5)
  }

  func test_animateOpacity_completion_isCalledWhenTheFadeIsGone() {
    let cases: [(name: String, interrupt: (CALayer) -> Void)] = [
      ("all animations removed", { $0.removeAllAnimations() }),
      ("removed layer", { $0.removeFromSuperlayer() }),
      ("removed parent", { $0.superlayer?.removeFromSuperlayer() }),
      ("zero duration", { $0.animateOpacity(to: 1, timing: .linear(duration: 0)) }),
      ("fade with a completion", { $0.animateOpacity(to: 1, timing: .linear(duration: 20)) {} }),
    ]
    for (name, interrupt) in cases {
      // given: a layer on screen that fades out slowly
      let (window, layer) = layerOnScreen()
      defer {
        hide(window)
      }
      var completionCount = 0
      let beginTime = CACurrentMediaTime()
      layer.animateOpacity(to: 0, timing: .linear(duration: 20)) { completionCount += 1 }
      CATransaction.flush()

      // when:
      interrupt(layer)
      CATransaction.flush()

      // then: the completion is called once, without the rest of the fade
      expect(completionCount, name).toEventually(beEqual(to: 1), timeout: 5)
      expect(CACurrentMediaTime() - beginTime, name) < 19
    }
  }

  func test_animateOpacity_completion_ofAPausedLayer_waits() {
    // given: a layer on screen that is paused in a fade
    let (window, layer) = layerOnScreen()
    defer {
      hide(window)
    }
    layer.timeOffset = layer.convertTime(CACurrentMediaTime(), from: nil)
    layer.speed = 0
    var completionCount = 0
    layer.animateOpacity(to: 0, timing: .linear(duration: 0.1)) { completionCount += 1 }
    CATransaction.flush()

    // then: the fade doesn't end
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    expect(completionCount) == 0

    // when: it goes on
    layer.beginTime = CACurrentMediaTime() - layer.timeOffset
    layer.timeOffset = 0
    layer.speed = 1
    CATransaction.flush()

    // then:
    expect(completionCount).toEventually(beEqual(to: 1), timeout: 5)
  }

  /// Checks that the animation that calls the completion ends with the fade, which is the last one of the opacity to end.
  private func expectCompletionEndsWithFade(of layer: CALayer, committedAt commitTime: TimeInterval, _ message: String) throws {
    func endTime(_ animation: CAAnimation) -> TimeInterval {
      animation.beginTime(committedAt: commitTime) + animation.duration / Double(abs(animation.speed))
    }
    let completionEndTime = try layer.animation(forKey: "io.chouti.composeui.fadeCompletion").map(endTime).unwrap()
    let fadeEndTime = try layer.propertyAnimations(forKeyPath: "opacity").map(endTime).max().unwrap()
    expect(completionEndTime, message).to(beApproximatelyEqual(to: fadeEndTime, within: 1e-9))
  }

  /// Makes a layer in a layer on screen.
  private func layerOnScreen() -> (window: TestWindow, layer: CALayer) {
    let window = TestWindow()
    #if canImport(AppKit)
    window.orderFront(nil)
    #else
    window.isHidden = false
    #endif
    let parent = CALayer()
    window.contentView().layer().addSublayer(parent)
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 10, height: 10)
    parent.addSublayer(layer)
    CATransaction.flush()
    return (window, layer)
  }

  private func hide(_ window: TestWindow) {
    #if canImport(AppKit)
    window.orderOut(nil)
    #else
    window.isHidden = true
    #endif
  }

  func test_animateOpacity_overAnAnimationThatCannotBeEvaluated_startsFromTheModelValue() throws {
    // given: a layer at 0.6 with an animation without numbers
    let layer = layer(opacity: 0.6)
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = "not a number"
    animation.toValue = "not a number"
    animation.duration = 10
    layer.add(animation, forKey: "other")

    // when: animating the opacity
    layer.animateOpacity(to: 0, timing: .linear(duration: 5))

    // then: one animation starts from the model's 0.6
    expect(layer.animationKeys()) == ["opacity"]
    try layer.expectOneFade(from: 0.6, to: 0, duration: 5)
  }

  #if canImport(AppKit)

  // MARK: - Rendering

  func test_render_interruptedFades_goOnWithoutAJump() throws {
    let ease = { AnimationTiming.easeInEaseOut(duration: $0) }
    let spring = AnimationTiming.spring(dampingRatio: 0.6, response: 0.4, duration: 1)
    // the fade in, and the fade out and the fade in that interrupt it 0.2 seconds after each other
    let cases: [(name: String, timings: [AnimationTiming], endTime: TimeInterval)] = [
      ("ease", [ease(0.5), ease(0.5), ease(0.5)], 10.9),
      ("a short fade in a long one", [ease(5), ease(0.4), ease(0.5)], 10.9),
      ("a long fade in a short one", [ease(0.3), ease(2), ease(2)], 12.4),
      ("springs", [spring, spring, spring], 11.4),
      ("with a delay", [ease(0.5), .easeInEaseOut(duration: 0.5, delay: 0.1), ease(0.5)], 10.9),
    ]
    for (name, timings, endTime) in cases {
      // given: a rendered layer at 0
      let renderer = try PausedLayerRenderer(time: 10)
      renderer.layer.disableActions(for: "opacity") {
        renderer.layer.opacity = 0
      }

      // when: fading it in, out and in, and drawing 120 frames a second
      var opacities: [Double] = []
      for frame in 0 ... 120 * 3 {
        renderer.move(to: 10 + Double(frame) / 120)
        if frame % 24 == 0, frame / 24 < timings.count {
          renderer.layer.animateOpacity(to: frame / 24 == 1 ? 0 : 1, timing: timings[frame / 24])
        }
        opacities.append(renderer.renderedOpacity())
        let time = 10 + Double(frame) / 120
        if time >= endTime + 1e-6 {
          expect(opacities[frame], "\(name), \(time)") == 1
        }
      }

      // then: no frame jumps, and no frame turns sharply where a fade is interrupted
      let steps = zip(opacities.dropFirst(), opacities).map { $0 - $1 }
      expect(steps.map(abs).max() ?? 1, name) < 0.09
      for frame in [24, 48] {
        expect(abs(steps[frame] - steps[frame - 1]), "\(name), frame \(frame)") < 0.02
      }
    }
  }

  func test_render_shortFadeInALongOne_isGoneWhenItEnds() throws {
    // given: a rendered layer at 0, halfway through a 10 s fade in
    let renderer = try PausedLayerRenderer(time: 10)
    renderer.layer.disableActions(for: "opacity") {
      renderer.layer.opacity = 0
    }
    renderer.layer.animateOpacity(to: 1, timing: .linear(duration: 10))
    renderer.move(to: 15)

    // when: fading it out over a quarter of a second
    renderer.layer.animateOpacity(to: 0, timing: .linear(duration: 0.25))

    // then: it goes on from 0.5 and is gone after it
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.5, within: 0.01))
    renderer.move(to: 15.125)
    expect(renderer.renderedOpacity()).to(beBetween(0.2, and: 0.5))
    renderer.move(to: 15.249)
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0, within: 0.01))
    renderer.move(to: 15.25)
    expect(renderer.renderedOpacity()) == 0
  }
  #endif

  // MARK: - retargetOpacity

  func test_retargetOpacity_afterAShortFadeEndedASpring_doesNotBringTheSpringBack() throws {
    // given: a spring of 4 seconds, interrupted by a short fade, and that by a fade of a second
    let layer = layer(opacity: 0)
    AnimationClock.sharingTime(at: 100) {
      layer.animateOpacity(to: 1, timing: .spring(dampingRatio: 0.5, response: 2, duration: 4))
    }
    AnimationClock.sharingTime(at: 100.1) {
      layer.animateOpacity(to: 0, timing: .linear(duration: 0.2))
    }
    AnimationClock.sharingTime(at: 100.2) {
      layer.animateOpacity(to: 1, timing: .linear(duration: 1))
    }
    let shown = try layer.shownOpacity(at: 100.25)

    // when: setting the opacity
    AnimationClock.sharingTime(at: 100.25) {
      layer.retargetOpacity(to: 0.51)
    }

    // then: it glides there without a bounce, and lands with the last fade
    let opacities = try stride(from: 100.25, through: 101.2, by: 0.05).map { try layer.shownOpacity(at: $0) }
    expect(opacities[0]).to(beApproximatelyEqual(to: shown, within: 1e-5))
    expect(opacities) == opacities.sorted(by: shown < 0.51 ? { $0 < $1 } : { $0 > $1 })
    expect(try layer.shownOpacity(at: 101.201)).to(beApproximatelyEqual(to: 0.51, within: 1e-5))
  }

  func test_retargetOpacity_duringAShortFadeOverALongSpring_landsWithTheFade() throws {
    // given: a spring of 4 seconds, interrupted by a fade of 0.2 seconds
    let layer = CALayer()
    layer.opacity = 0
    AnimationClock.sharingTime(at: 100) {
      layer.animateOpacity(to: 1, timing: .spring(dampingRatio: 0.5, response: 2, duration: 4))
    }
    AnimationClock.sharingTime(at: 100.1) {
      layer.animateOpacity(to: 0, timing: .linear(duration: 0.2))
    }
    let shown = try layer.shownOpacity(at: 100.2)

    // when: setting the opacity halfway through the fade
    AnimationClock.sharingTime(at: 100.2) {
      layer.retargetOpacity(to: 0.8)
    }

    // then: it goes on from the shown opacity, and lands when the fade would have
    expect(try layer.shownOpacity(at: 100.2)).to(beApproximatelyEqual(to: shown, within: 1e-5))
    expect(try layer.animation(forKey: "opacity").unwrap().duration).to(beApproximatelyEqual(to: 0.1, within: 1e-6))
    expect(try layer.shownOpacity(at: 100.301)).to(beApproximatelyEqual(to: 0.8, within: 1e-5))
  }

  func test_retargetOpacity_duringTheDelayOfAShortFadeOverALongSpring_landsWithTheFade() throws {
    // given: a long spring, and a short fade over it that waits
    let layer = CALayer()
    layer.opacity = 0
    AnimationClock.sharingTime(at: 100) {
      layer.animateOpacity(to: 1, timing: .spring(dampingRatio: 0.5, response: 2, duration: 4))
    }
    AnimationClock.sharingTime(at: 100.1) {
      layer.animateOpacity(to: 0, timing: .linear(duration: 0.2, delay: 0.2))
    }
    let shownOpacity = try layer.shownOpacity(at: 100.2)

    // when: the opacity is set without an animation during the delay
    AnimationClock.sharingTime(at: 100.2) {
      layer.retargetOpacity(to: 0.8)
    }

    // then: it goes on from the shown opacity and lands when the fade would have
    expect(try layer.shownOpacity(at: 100.2)).to(beApproximatelyEqual(to: shownOpacity, within: 1e-5))
    expect(try layer.animation(forKey: "opacity").unwrap().duration).to(beApproximatelyEqual(to: 0.3, within: 1e-6))
    expect(try layer.shownOpacity(at: 100.501)).to(beApproximatelyEqual(to: 0.8, within: 1e-5))
  }

  func test_retargetOpacity_withoutInFlightAnimation_setsTheValue() {
    // given: a layer at 0.3 with nothing in flight
    let layer = CALayer()
    layer.opacity = 0.3

    // when: retargeting the opacity to 0.6
    layer.retargetOpacity(to: 0.6)

    // then: the value is set without an animation
    expect(layer.opacity) == 0.6
    expect(layer.animationKeys()) == nil
  }

  func test_retargetOpacity_toTheModelValue_leavesTheInFlightAnimation() throws {
    // given: a layer fading in to 1, halfway through
    let layer = CALayer()
    layer.opacity = 1
    addInFlightAnimation(to: layer, from: -1, progress: 0.5, duration: 10)
    let inFlightAnimation = try layer.animation(forKey: "opacity").unwrap()

    // when: retargeting to 1, where the fade lands
    layer.retargetOpacity(to: 1)

    // then: the fade is kept
    expect(layer.animationKeys()) == ["opacity"]
    expect(layer.animation(forKey: "opacity")) === inFlightAnimation
    expect(layer.opacity) == 1
  }

  func test_retargetOpacity_withInFlightAnimation_glidesFromTheShownOpacityOverTheRemainingTime() throws {
    // given: a layer fading from 1 to 0.2 over 10 s, halfway through at 0.6
    let layer = CALayer()
    layer.opacity = 0.2
    addInFlightAnimation(to: layer, from: 0.8, progress: 0.5, duration: 10)
    let fadeEndTime = try layer.animation(forKey: "opacity").unwrap().beginTime + 10

    // when: retargeting the opacity to 1
    layer.retargetOpacity(to: 1)

    // then: an ease-out glide replaces the fade, from the shown 0.6 to 1, landing when the fade would have
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    let glide = try animations.first.unwrap()
    expect(glide.isAdditive) == true
    expect(try AdditiveValue(glide.fromValue.unwrap()).unwrap().components.x).to(beApproximatelyEqual(to: -0.4, within: 0.01))
    expect(try AdditiveValue(glide.toValue.unwrap()).unwrap().isZero) == true
    expect(glide.duration).to(beApproximatelyEqual(to: 5, within: 0.05))
    expect(glide.beginTime + glide.duration).to(beApproximatelyEqual(to: fadeEndTime, within: 1e-9))
    expect(glide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
    expect(layer.opacity) == 1
  }

  func test_retargetOpacity_withAnimationThatNeverFinishes_glidesOverTheDefaultDuration() throws {
    // given: a layer with an opacity animation that never finishes
    let layer = CALayer()
    layer.opacity = 0.2
    addInFlightAnimation(to: layer, from: 0.8, progress: 0, duration: TimeInterval(Float.greatestFiniteMagnitude))

    // when: retargeting the opacity to 1
    layer.retargetOpacity(to: 1)

    // then: the glide takes the default duration
    let glide = try layer.basicAnimations(forKeyPath: "opacity").first.unwrap()
    expect(glide.duration) == Animations.defaultAnimationDuration
    expect(layer.opacity) == 1
  }

  func test_retargetOpacity_withEndedAnimation_setsTheValue() {
    // given: a layer with an ended opacity animation that hasn't been removed yet
    let layer = CALayer()
    layer.opacity = 0.2
    addInFlightAnimation(to: layer, from: 0.8, progress: 2, duration: 1)

    // when: retargeting the opacity to 1
    layer.retargetOpacity(to: 1)

    // then: the value is set without a new animation
    expect(layer.opacity) == 1
    expect(layer.animationKeys()) == ["opacity"]
  }

  func test_retargetOpacity_afterAChangeAtTheSameTime_goesToTheNewValue() throws {
    // given: a layer at 0 that fades in over a second from 1000, and out over a second from 1000.5
    let layer = layer(opacity: 0)
    AnimationClock.sharingTime(at: 1000) {
      layer.animateOpacity(to: 1, timing: .linear(duration: 1))
    }
    AnimationClock.sharingTime(at: 1000.5) {
      layer.animateOpacity(to: 0, timing: .linear(duration: 1))

      // when: setting the opacity to 0.6 at the same time
      layer.retargetOpacity(to: 0.6)
    }

    // then: the fade goes from the shown 0.5 to 0.6 instead, over the fade in that is still running
    expect(layer.opacity) == 0.6
    for (time, opacity) in [(1000.5, 0.5), (1000.75, 0.65), (1001, 0.8), (1001.25, 0.7), (1001.4999, 0.6)] {
      expect(try layer.shownOpacity(at: time), "\(time)").to(beApproximatelyEqual(to: opacity, within: 1e-3))
    }
  }

  // MARK: - Helpers

  private func layer(opacity: Float) -> CALayer {
    let layer = CALayer()
    layer.disableActions(for: "opacity") {
      layer.opacity = opacity
    }
    return layer
  }

  /// Adds a linear additive opacity animation from `from` to 0 that is `progress` of the way through.
  private func addInFlightAnimation(to layer: CALayer, from: Double, progress: Double, duration: TimeInterval) {
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = from
    animation.toValue = 0.0
    animation.duration = duration
    animation.timingFunction = CAMediaTimingFunction(name: .linear)
    animation.isAdditive = true
    animation.beginTime = layer.currentTime - duration * progress
    layer.add(animation, forKey: "opacity")
  }
}
