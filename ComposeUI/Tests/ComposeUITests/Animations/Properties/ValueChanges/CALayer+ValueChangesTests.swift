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
    // given: a corner radius a quarter through a change from 0 to 10, and an update to 20 that begins at the commit
    let layer = layer(keyPath: "cornerRadius", value: 0)
    AnimationClock.sharingTime(at: 1000) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(10), timing: .linear(duration: 1))
    }
    AnimationClock.beginsAtCommit = true
    defer {
      AnimationClock.beginsAtCommit = false
    }
    AnimationClock.sharingTime(at: 1000.25) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(20), timing: .linear(duration: 1))
    }
    let animation = try (layer.animation(forKey: "cornerRadius") as? ValueChangesAnimation).unwrap()
    expect(animation.beginTime) == 0

    // when: the animation begins 0.1 seconds later, as the commit sets it
    let committedAnimation = try unwrap(animation.copy() as? ValueChangesAnimation)
    committedAnimation.beginTime = 1000.35
    let modelValue = try AdditiveValue(CGFloat(20)).unwrap()
    let changes = try ValueChanges(committedAnimation, modelValue: modelValue, at: 1000.35).unwrap()

    // then: the changes begin that much later too, so they still show the radius of the update
    expect(changes.changes.count) == 2
    for (change, beginTime) in zip(changes.changes, [1000.1, 1000.35]) {
      expect(change.timing.beginTime).to(beApproximatelyEqual(to: beginTime, within: 1e-9))
    }
    expect(changes.keyframes(at: 1000.35).values.first as? Double ?? 0).to(beApproximatelyEqual(to: -17.5, within: 1e-6))

    // when: a change that is delayed joins them
    AnimationClock.sharingTime(at: 1000.25) {
      layer.animate(keyPath: "cornerRadius", to: CGFloat(0), timing: .linear(duration: 1, delay: 1))
    }

    // then: the animation begins on the clock's time, so the delayed change begins when it's due
    expect(layer.animation(forKey: "cornerRadius")?.beginTime) == 1000.25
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

  // MARK: - Next to Other Functions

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

        // then: it replaces the changes from the shown opacity
        expect(layer.animationKeys()) == ["opacity"]
        expect(try value(of: layer, keyPath: "opacity", at: 1000.5)).to(beApproximatelyEqual(to: shown, within: 1e-6))
        expect(try value(of: layer, keyPath: "opacity", at: 1001)).to(beApproximatelyEqual(to: (shown + 0.6) / 2, within: 1e-6))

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
