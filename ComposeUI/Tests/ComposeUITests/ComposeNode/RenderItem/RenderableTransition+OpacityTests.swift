//
//  RenderableTransition+OpacityTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 8/26/26.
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

class RenderableTransition_OpacityTests: XCTestCase {

  func test_freshInsert() throws {
    // given: a layer with a junk model opacity
    let layer = CALayer()
    layer.opacity = 0.3 // junk model value, a fresh insertion starts from `from`

    // when: a fresh insert transition animates the layer
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5))
    try unwrap(transition.insert).animate(
      renderable: .layer(layer),
      context: RenderableTransition.InsertTransition.Context(targetFrame: CGRect(x: 0, y: 0, width: 10, height: 10), contentView: nil),
      completion: {}
    )

    // then: a single additive animation starts from the transition's from value, with the model at the target
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    expect(try unwrap(animations.first).fromValue as? Float) == -1
    expect(try unwrap(animations.first).isAdditive) == true
    expect(layer.opacity) == 1
  }

  func test_freshRemove_startsFromModelValue() throws {
    // given: a layer with a model opacity of 0.8
    let layer = CALayer()
    layer.opacity = 0.8

    // when: a fresh remove transition animates the layer
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5))
    try unwrap(transition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )

    // then: a single animation starts from the model value, with the model at 0
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    expect(try unwrap(unwrap(animations.first).fromValue as? Float)).to(beApproximatelyEqual(to: 0.8, within: 1e-6))
    expect(layer.opacity) == 0
  }

  func test_removeDuringInsert_retargetsFromCurrentValue() throws {
    // given: a layer mid-insertion showing opacity 0.5
    let layer = CALayer()
    layer.opacity = 1 // an in-flight insertion has the model at the target

    // an insertion halfway through: contribution is -0.5, current visual opacity is 0.5
    addInFlightAdditiveAnimation(to: layer, from: -1, progress: 0.5)

    // when: a remove transition interrupts
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5))
    try unwrap(transition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )

    // then: one animation fades it out from there
    try layer.expectOneFade(from: 0.5, to: 0, duration: 5)
  }

  func test_insertDuringRemove_retargetsFromCurrentValue() throws {
    // given: a layer mid-removal showing opacity 0.25
    let layer = CALayer()
    layer.opacity = 0 // an in-flight removal has the model at the target

    // a removal 75% through: contribution is +0.25, current visual opacity is 0.25
    addInFlightAdditiveAnimation(to: layer, from: 1, progress: 0.75)

    // when: an insert transition interrupts
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5))
    try unwrap(transition.insert).animate(
      renderable: .layer(layer),
      context: RenderableTransition.InsertTransition.Context(targetFrame: CGRect(x: 0, y: 0, width: 10, height: 10), contentView: nil),
      completion: {}
    )

    // then: one animation fades it in from there
    try layer.expectOneFade(from: 0.25, to: 1, duration: 5)
  }

  func test_retarget_immediateInterrupt_evaluatesProductionAnimation() throws {
    // pins the begin time resolution of production-added animations: the insert's animation is added with an unset
    // begin time (resolved by Core Animation on add), and an immediate interrupt must evaluate it at ~zero elapsed
    // time, sampling the insert's start value rather than the model value.

    // given: a layer with a junk model opacity
    let layer = CALayer()
    layer.opacity = 0.3

    // when: an insert transition starts
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 10))
    try unwrap(transition.insert).animate(
      renderable: .layer(layer),
      context: RenderableTransition.InsertTransition.Context(targetFrame: CGRect(x: 0, y: 0, width: 10, height: 10), contentView: nil),
      completion: {}
    )

    // then: the model moves to the target
    expect(layer.opacity) == 1 // the model is at the target, the animation contributes -1 for a rendered ≈ 0

    // when: a remove transition interrupts immediately
    try unwrap(transition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )

    // then: the remove continues from the insert's current rendered opacity (≈ 0), not the model value (1)
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    expect(try unwrap(unwrap(animations.first).fromValue as? Float)).to(beApproximatelyEqual(to: 0, within: 0.05))
    expect(layer.opacity) == 0
  }

  func test_resetForReuse_callsTheCompletionAfterTheReset() throws {
    // given: a fade-out
    let layer = CALayer()
    let removeTransition = try RenderableTransition.opacity(timing: .linear(duration: 20), options: .remove).remove.unwrap()
    var opacities: [Float] = []
    removeTransition.animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: { opacities.append(layer.opacity) }
    )

    // when:
    removeTransition.resetForReuse(renderable: .layer(layer))

    // then: nothing is left, and the completion is called once, after the reset
    expect(layer.animationKeys()) == nil
    expect(opacities) == []
    expect(opacities).toEventually(beEqual(to: [1]), timeout: 5)
  }

  func test_resetForReuse_undoesOwnResidue() throws {
    // given: a layer with a remove transition in flight and an unrelated spin animation
    let layer = CALayer()
    layer.opacity = 1

    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5))
    let removeTransition = try unwrap(transition.remove)
    removeTransition.animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )
    expect(layer.opacity) == 0
    expect(layer.basicAnimations(forKeyPath: "opacity").count) == 1

    // an animation of a property the transition doesn't animate
    let spinAnimation = CABasicAnimation(keyPath: "transform.rotation.z")
    spinAnimation.duration = 60
    layer.add(spinAnimation, forKey: "spin")

    // when: the transition resets the renderable for reuse
    removeTransition.resetForReuse(renderable: .layer(layer))

    // then: the reset restores the model opacity and removes the opacity animations, leaving other properties'
    // animations alone
    expect(layer.opacity) == 1
    expect(layer.basicAnimations(forKeyPath: "opacity").count) == 0
    expect(layer.animation(forKey: "spin")) != nil
  }

  func test_retarget_clampsCompositeValue() throws {
    // given: a layer whose composed opacity exceeds 1
    let layer = CALayer()
    layer.opacity = 1

    // a corrupted stack can compose beyond 1, the retarget starts from the visible (clamped) value
    addInFlightAdditiveAnimation(to: layer, from: 0.5, progress: 0)

    // when: a remove transition retargets
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5))
    try unwrap(transition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )

    // then: it fades out from the visible (clamped) value
    try layer.expectOneFade(from: 1, to: 0, duration: 5)
  }

  func test_retarget_nonAdditiveAnimationReplacesBase() throws {
    // given: a layer with a position animation and a non-additive opacity animation showing 0.5
    let layer = CALayer()
    layer.opacity = 0.6

    // an animation of another property is not an opacity transition and survives the retarget
    let positionAnimation = CABasicAnimation(keyPath: "position.x")
    positionAnimation.fromValue = 0.0
    positionAnimation.toValue = 1.0
    positionAnimation.duration = 10
    layer.add(positionAnimation, forKey: "position.x")

    // a non-additive opacity animation halfway through, showing 0.5: it replaces the model value (0.6) as the base
    let nonAdditiveAnimation = CABasicAnimation(keyPath: "opacity")
    nonAdditiveAnimation.fromValue = 0.0
    nonAdditiveAnimation.toValue = 1.0
    nonAdditiveAnimation.duration = 10
    nonAdditiveAnimation.timingFunction = CAMediaTimingFunction(name: .linear)
    nonAdditiveAnimation.beginTime = layer.currentTime - 5
    layer.add(nonAdditiveAnimation, forKey: "opacity")

    // when: a remove transition retargets
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5))
    try unwrap(transition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )

    // then: the retarget starts from the opacity the non-additive animation was showing, not the model value
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    expect(try unwrap(unwrap(animations.first).fromValue as? Float)).to(beApproximatelyEqual(to: 0.5, within: 0.01))

    // the position animation is untouched
    expect(layer.animation(forKey: "position.x")) != nil
  }

  func test_delayedTransition_releasedLayer() {
    // given: a layer with a delayed remove transition dispatched
    var layer: CALayer? = CALayer()

    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 1, delay: 0.05))
    transition.remove?.animate(
      renderable: .layer(layer!), // swiftlint:disable:this force_unwrapping
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )

    // when: the layer is released during the delay window
    weak let weakLayer = layer
    layer = nil

    // then: the layer is released with its scheduled animation once the pending transaction commits, without the
    // animation ever playing
    expect(weakLayer).toEventually(beNil())
  }

  func test_retarget_springTiming() throws {
    // given: a layer mid-insertion, showing 0.5 and rising
    let layer = CALayer()
    layer.opacity = 1

    // an insertion halfway through a 10s linear fade: value 0.5, rising at +0.1 per second
    addInFlightAdditiveAnimation(to: layer, from: -1, progress: 0.5)

    // when: a spring remove transition retargets
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .spring())
    try unwrap(transition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )

    // then: a spring fades it out from there, for as long as the spring takes, though the fade in would have gone on
    try layer.expectOneFade(from: 0.5, to: 0, duration: CABasicAnimation.makeAnimation(.spring()).duration)
  }

  func test_retarget_springTiming_delayed() throws {
    // given: a layer mid-insertion, showing 0.5 and rising
    let layer = CALayer()
    layer.opacity = 1

    // an insertion halfway through a 10s linear fade: value 0.5, rising at +0.1 per second
    addInFlightAdditiveAnimation(to: layer, from: -1, progress: 0.5)

    // when: a delayed spring remove transition retargets
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .spring(delay: 0.5))
    try unwrap(transition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )

    // then: the fade in goes on during the delay, and the spring fades it out after it
    let now = layer.currentTime
    try layer.expectOneFade(from: 0.5, to: 0, duration: 0.5 + CABasicAnimation.makeAnimation(.spring()).duration)
    expect(try layer.shownOpacity(at: now + 0.4)).to(beApproximatelyEqual(to: 0.54, within: 0.002))
  }

  func test_retarget_springTiming_freshStart_keepsConfiguredVelocity() throws {
    // given: a layer with no in-flight animation
    let layer = CALayer()
    layer.opacity = 1

    // when: a spring remove transition with a configured initial velocity animates
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .spring(initialVelocity: 3))
    try unwrap(transition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )

    // then: the configured initial velocity is kept
    let spring = try unwrap(layer.basicAnimations(forKeyPath: "opacity").first as? CASpringAnimation)
    expect(spring.initialVelocity) == 3
  }

  func test_delayedFreshInsert_schedulesHeldAnimation() throws {
    // given: a layer with a junk model opacity
    let layer = CALayer()
    layer.opacity = 0.3 // junk model value, a fresh insertion starts from `from`

    // when: a delayed fresh insert transition animates the layer
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 1, delay: 0.5))
    transition.insert?.animate(
      renderable: .layer(layer),
      context: RenderableTransition.InsertTransition.Context(targetFrame: CGRect(x: 0, y: 0, width: 10, height: 10), contentView: nil),
      completion: {}
    )

    // then: the model moves to the target and a scheduled animation holds the start delta
    // the model is at the target immediately, and the scheduled animation holds the start value's delta for the delay
    // window (the fill-mode hold itself is pinned by the hosted animate tests)
    expect(layer.opacity) == 1
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    let animation = try unwrap(animations.first)
    expect(try unwrap(animation.fromValue as? Float)) == -1
    expect(animation.toValue as? Float) == 0
    expect(animation.fillMode) == .backwards

    // the animation is scheduled in the future by the delay, and the layer shows the start value until then
    let now = layer.currentTime
    expect(animation.beginTime - now).to(beApproximatelyEqual(to: 0.5, within: 0.1))
    expect(layer.shownValue(forKeyPath: "opacity", at: now) as? Float) == 0
  }

  func test_delayedInsert_withInFlightAnimation_letsItGoOnDuringTheDelay() throws {
    // given: a layer mid-removal showing opacity 0.5
    let layer = CALayer()
    layer.opacity = 0

    // an in-flight removal, halfway through: rendered opacity is 0.5
    addInFlightAdditiveAnimation(to: layer, from: 1, progress: 0.5)

    // when: a delayed insert transition interrupts
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 1, delay: 0.5))
    transition.insert?.animate(
      renderable: .layer(layer),
      context: RenderableTransition.InsertTransition.Context(targetFrame: CGRect(x: 0, y: 0, width: 10, height: 10), contentView: nil),
      completion: {}
    )

    // then: the removal goes on during the delay, and the insertion fades it in after it
    let now = layer.currentTime
    try layer.expectOneFade(from: 0.5, to: 1, duration: 1.5)
    expect(try layer.shownOpacity(at: now + 0.4)).to(beApproximatelyEqual(to: 0.46, within: 0.002))
  }

  func test_delayedRetarget_scheduledAnimationIsSuperseded() throws {
    // given: a layer mid-removal with a delayed insert scheduled over it
    let layer = CALayer()
    layer.opacity = 0

    // an in-flight removal, halfway through: rendered opacity is 0.5
    addInFlightAdditiveAnimation(to: layer, from: 1, progress: 0.5)

    // a delayed insert is scheduled over it, model at 1
    var insertCompletionCallCount = 0
    let insertTransition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 1, delay: 0.5))
    insertTransition.insert?.animate(
      renderable: .layer(layer),
      context: RenderableTransition.InsertTransition.Context(targetFrame: CGRect(x: 0, y: 0, width: 10, height: 10), contentView: nil),
      completion: { insertCompletionCallCount += 1 }
    )

    // when: a remove interrupts during the insert's delay window
    let removeTransition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5))
    try unwrap(removeTransition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )

    // then: a single animation runs from the shown value towards 0, without the insert
    try layer.expectOneFade(from: 0.5, to: 0, duration: 5)

    // the superseded insert's animation was removed without finishing, so its completion reports as stopped (Core
    // Animation delivers the callback on a later run loop turn)
    expect(insertCompletionCallCount) == 0
    expect(insertCompletionCallCount).toEventually(beEqual(to: 1))
  }

  func test_delayedRetarget_scheduledRemove_supersededByInsert_continuesFromHeldValue() throws {
    // given: a layer with a delayed remove scheduled
    let layer = CALayer()
    layer.opacity = 1

    // a delayed remove: the model moves to 0 at dispatch, and the scheduled animation holds the old value (1) for the
    // delay window
    let removeTransition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5, delay: 0.5))
    try unwrap(removeTransition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )
    expect(layer.opacity) == 0
    expect(layer.basicAnimations(forKeyPath: "opacity").count) == 1

    // when: an insert supersedes the scheduled remove before its delay elapses
    // the layer still shows the held value (1), so the insert continues from it (a no-op fade from 1 to 1) instead of
    // restarting from its fresh start value (a snap to 0 followed by a fade-in)
    let insertTransition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5))
    try unwrap(insertTransition.insert).animate(
      renderable: .layer(layer),
      context: RenderableTransition.InsertTransition.Context(targetFrame: CGRect(x: 0, y: 0, width: 10, height: 10), contentView: nil),
      completion: {}
    )

    // then: the insert continues from the held value with the model at the target
    expect(layer.opacity) == 1
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    expect(try unwrap(animations.first?.fromValue as? Float)) == 0
  }

  func test_delayedInsert_overScheduledRemove_continuesFromHeldValue() throws {
    // given: a layer with a delayed remove scheduled
    let layer = CALayer()
    layer.opacity = 1

    // a delayed remove: the scheduled animation holds the old value (1) for the delay window
    let removeTransition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5, delay: 0.5))
    try unwrap(removeTransition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )

    // when: a delayed insert supersedes the scheduled remove
    // it samples the held value (1) at dispatch and schedules its own animation from it, so the layer keeps
    // rendering 1 through both delay windows
    let insertTransition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 5, delay: 0.5))
    try unwrap(insertTransition.insert).animate(
      renderable: .layer(layer),
      context: RenderableTransition.InsertTransition.Context(targetFrame: CGRect(x: 0, y: 0, width: 10, height: 10), contentView: nil),
      completion: {}
    )

    // then: a single scheduled animation continues from the held value
    expect(layer.opacity) == 1
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    let animation = try unwrap(animations.first)
    expect(try unwrap(animation.fromValue as? Float)) == 0

    let now = layer.currentTime
    expect(animation.beginTime - now).to(beApproximatelyEqual(to: 0.5, within: 0.1))
  }

  func test_delayedRetarget_scheduledAnimationIsRemovedByReset() throws {
    // given: a layer with a delayed remove scheduled
    let layer = CALayer()
    layer.opacity = 1

    // a delayed remove: the model moves to 0 at dispatch, and the scheduled animation holds the old value
    var removeCompletionCallCount = 0
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 1, delay: 0.5))
    let removeTransition = try unwrap(transition.remove)
    removeTransition.animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: { removeCompletionCallCount += 1 }
    )
    expect(layer.opacity) == 0
    expect(layer.basicAnimations(forKeyPath: "opacity").count) == 1

    // when: the renderable is reset during the delay window
    // e.g. recycled to the pool, or revived without a taking-over insert transition
    removeTransition.resetForReuse(renderable: .layer(layer))

    // then: the scheduled animation is removed with the rest of the residue
    expect(layer.opacity) == 1
    expect(layer.basicAnimations(forKeyPath: "opacity").count) == 0

    // the torn-down animation reports as stopped, so the completion fires on a later run loop turn. the framework
    // cancels the transition's completion before resetting, so the late call is inert there
    expect(removeCompletionCallCount) == 0
    expect(removeCompletionCallCount).toEventually(beEqual(to: 1))
  }

  func test_zeroDurationTransition_appliesTargetAndCompletes() throws {
    // given: a layer with an in-flight animation
    let layer = CALayer()
    layer.opacity = 1

    // an in-flight animation is torn down by the zero-duration retarget
    addInFlightAdditiveAnimation(to: layer, from: 1, progress: 0.5)

    // when: a zero-duration remove transition runs
    var removeCompletionCallCount = 0
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 0))
    try unwrap(transition.remove).animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: { removeCompletionCallCount += 1 }
    )

    // then: the target value applies and the transition completes immediately, with no animation left behind
    expect(layer.opacity) == 0
    expect(layer.basicAnimations(forKeyPath: "opacity").count) == 0
    expect(removeCompletionCallCount) == 1
  }

  func test_zeroDurationTransition_delayed_schedulesSnap() throws {
    // given: a layer mid-removal showing opacity 0.5
    let layer = CALayer()
    layer.opacity = 0

    // an in-flight removal, halfway through: rendered opacity is 0.5
    addInFlightAdditiveAnimation(to: layer, from: 1, progress: 0.5)

    // when: a delayed zero-duration insert transition runs
    var insertCompletionCallCount = 0
    let transition = RenderableTransition.opacity(from: 0, to: 1, timing: .linear(duration: 0, delay: 0.5))
    transition.insert?.animate(
      renderable: .layer(layer),
      context: RenderableTransition.InsertTransition.Context(targetFrame: CGRect(x: 0, y: 0, width: 10, height: 10), contentView: nil),
      completion: { insertCompletionCallCount += 1 }
    )

    // then: a zero-duration timing with a delay is a scheduled snap
    // the removal goes on during the delay, then the opacity snaps to the target, completing through the animation
    let now = layer.currentTime
    try layer.expectOneFade(from: 0.5, to: 1, duration: 0.5001)
    expect(try layer.shownOpacity(at: now + 0.4)).to(beApproximatelyEqual(to: 0.46, within: 0.002))
    expect(insertCompletionCallCount) == 0
  }

  func test_options_makeOnlyTheChosenTransitions() {
    // then: each option makes only its transition
    expect(RenderableTransition.opacity(options: .insert).insert) != nil
    expect(RenderableTransition.opacity(options: .insert).remove) == nil
    expect(RenderableTransition.opacity(options: .remove).insert) == nil
    expect(RenderableTransition.opacity(options: .remove).remove) != nil
  }

  // MARK: - Content Opacity

  func test_insert_withoutTo_endsAtTheModelOpacity() throws {
    // given: a layer whose content set its opacity to 0.5
    let layer = CALayer()
    layer.opacity = 0.5

    // when: an insertion without a `to` value
    let transition = RenderableTransition.opacity(timing: .linear(duration: 5))
    try unwrap(transition.insert).animate(renderable: .layer(layer), context: insertContext(), completion: {})

    // then: it fades from 0 to the content's 0.5
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    expect(try unwrap(animations.first).fromValue as? Float) == -0.5
    expect(layer.opacity) == 0.5
  }

  func test_revival_withoutTo_contentSetsNoOpacity_endsAtFullOpacity() throws {
    // given: a layer at 0.8, halfway through fading out at 0.4
    let layer = CALayer()
    layer.opacity = 0.8
    let transition = RenderableTransition.opacity(timing: .linear(duration: 5))
    try remove(layer, with: transition)
    layer.removeAnimations(forKeyPath: "opacity")
    addInFlightAdditiveAnimation(to: layer, from: 0.8, progress: 0.5)
    expect(layer.opacity) == 0

    // when: it's revived without the content setting an opacity
    try revive(layer, with: transition)

    // then: it fades from the shown 0.4 to 1, not back to the 0.8 from before the removal
    try layer.expectOneFade(from: 0.4, to: 1, duration: 5)
  }

  func test_revival_withoutTo_contentSetsAnOpacity_endsAtIt() throws {
    // given: a layer at 0.8, fading out
    let layer = CALayer()
    layer.opacity = 0.8
    let transition = RenderableTransition.opacity(timing: .linear(duration: 5))
    try remove(layer, with: transition)

    // when: it's revived after the content sets its opacity to 0.5
    try revive(layer, with: transition) {
      layer.retargetOpacity(to: 0.5)
    }

    // then: it fades to 0.5
    try layer.expectOneFade(from: 0.8, to: 0.5, duration: 5)
  }

  func test_revival_withoutTo_contentSetsTheRemovalOpacity_endsAtIt() throws {
    // given: a layer at 0.8, fading out to 0
    let layer = CALayer()
    layer.opacity = 0.8
    let transition = RenderableTransition.opacity(timing: .linear(duration: 5))
    try remove(layer, with: transition)

    // when: it's revived after the content sets its opacity to 0, the removal's opacity
    try revive(layer, with: transition) {
      layer.retargetOpacity(to: 0)
    }

    // then: it fades to 0
    expect(layer.opacity) == 0
  }

  func test_revival_withoutTo_opacitySetDirectly_fadesFromTheShownOpacityToIt() throws {
    // given: a layer at 0.8, halfway through fading out at 0.4
    let layer = CALayer()
    layer.opacity = 0.8
    let transition = RenderableTransition.opacity(timing: .linear(duration: 5))
    try remove(layer, with: transition)
    layer.removeAnimations(forKeyPath: "opacity")
    addInFlightAdditiveAnimation(to: layer, from: 0.8, progress: 0.5)

    // when: it's revived after its opacity is set directly to 0.5
    try revive(layer, with: transition) {
      layer.opacity = 0.5
    }

    // then: it fades from the shown 0.4 to 0.5
    try layer.expectOneFade(from: 0.4, to: 0.5, duration: 5)
  }

  func test_revival_withoutTo_opacitySetDirectlyToTheRemovalOpacity_fadesFromTheShownOpacityToIt() throws {
    // given: a layer at 0.8, halfway through fading out to 0, at 0.4
    let layer = CALayer()
    layer.opacity = 0.8
    let transition = RenderableTransition.opacity(timing: .linear(duration: 5))
    try remove(layer, with: transition)
    layer.removeAnimations(forKeyPath: "opacity")
    addInFlightAdditiveAnimation(to: layer, from: 0.8, progress: 0.5)

    // when: it's revived after its opacity is set directly to 0, the removal's opacity
    try revive(layer, with: transition) {
      layer.opacity = 0
    }

    // then: it fades from the shown 0.4 to 0
    try layer.expectOneFade(from: 0.4, to: 0, duration: 5)
  }

  #if canImport(AppKit)
  func test_revival_opacitySetDirectly_showsAContinuousOpacity() throws {
    // given: a rendered layer at 0.8, halfway through a 1 s fade-out
    let renderer = try PausedLayerRenderer(time: 10)
    let layer = renderer.layer
    layer.disableActions(for: "opacity") {
      layer.opacity = 0.8
    }
    let transition = RenderableTransition.opacity(timing: .linear(duration: 1))
    try remove(layer, with: transition)
    renderer.commit()
    renderer.move(to: 10.5)
    let opacityBeforeRevival = renderer.renderedOpacity()

    // when: it's revived after its opacity is set directly to 0.5
    try revive(layer, with: transition) {
      layer.opacity = 0.5
    }

    // then: it turns around at the shown 0.4 without a jump, and fades to 0.5
    expect(opacityBeforeRevival).to(beApproximatelyEqual(to: 0.4, within: 0.01))
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.4, within: 0.01))
    renderer.move(to: 11.5)
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.5, within: 0.01))
  }
  #endif

  func test_revival_springTiming() throws {
    // given: a layer at 0.8, halfway through fading out at 0.4
    let layer = CALayer()
    layer.opacity = 0.8
    let transition = RenderableTransition.opacity(timing: .spring())
    try remove(layer, with: transition)
    layer.removeAnimations(forKeyPath: "opacity")
    addInFlightAdditiveAnimation(to: layer, from: 0.8, progress: 0.5)

    // when: it's revived without the content setting an opacity
    try revive(layer, with: transition)

    // then: a spring fades it in from the shown 0.4 to 1
    try layer.expectOneFade(from: 0.4, to: 1, duration: CABasicAnimation.makeAnimation(.spring()).duration)
  }

  func test_revival_withTo_endsAtTo() throws {
    // given: a layer at 0.8, fading out
    let layer = CALayer()
    layer.opacity = 0.8
    let transition = RenderableTransition.opacity(to: 0.6, timing: .linear(duration: 5))
    try remove(layer, with: transition)

    // when: it's revived
    try revive(layer, with: transition)

    // then: it fades to `to`
    expect(layer.opacity) == 0.6
  }

  func test_insert_afterResetForReuse_endsAtTheModelOpacity() throws {
    // given: a layer at 0.8 whose fade-out was reset for reuse
    let layer = CALayer()
    layer.opacity = 0.8
    let transition = RenderableTransition.opacity(timing: .linear(duration: 5))
    try remove(layer, with: transition)
    try unwrap(transition.remove).resetForReuse(renderable: .layer(layer))

    // when: it's inserted after the content sets its opacity to 0
    layer.opacity = 0
    try unwrap(transition.insert).animate(renderable: .layer(layer), context: insertContext(), completion: {})

    // then: it fades to 0, not to the 0.8 from before the removal
    expect(layer.opacity) == 0
  }

  func test_insert_afterRevival_endsAtTheModelOpacity() throws {
    // given: a layer at 0.8, revived from a fade-out
    let layer = CALayer()
    layer.opacity = 0.8
    let transition = RenderableTransition.opacity(timing: .linear(duration: 5))
    try remove(layer, with: transition)
    try revive(layer, with: transition)
    expect(layer.opacity) == 1

    // when: it's inserted again after the content sets its opacity to 0
    layer.opacity = 0
    try unwrap(transition.insert).animate(renderable: .layer(layer), context: insertContext(), completion: {})

    // then: it fades to 0
    expect(layer.opacity) == 0
  }

  // MARK: - Prepare for Takeover

  func test_prepareForTakeover_setsFullOpacity_keepingTheShownOpacity() throws {
    // given: a layer at 0.8, halfway through fading out at 0.4
    let layer = CALayer()
    layer.opacity = 0.8
    let transition = RenderableTransition.opacity(timing: .linear(duration: 5))
    try remove(layer, with: transition)
    layer.removeAnimations(forKeyPath: "opacity")
    addInFlightAdditiveAnimation(to: layer, from: 0.8, progress: 0.5)

    // when: the fade-in prepares to take over the removal
    try unwrap(transition.insert).prepareForTakeover(renderable: .layer(layer))

    // then: the opacity is 1, while the layer still shows 0.4
    expect(layer.opacity) == 1
    expect(try layer.shownOpacity(at: layer.currentTime)).to(beApproximatelyEqual(to: 0.4, within: 0.01))
  }

  func test_prepareForTakeover_withoutAnAnimation_setsFullOpacity() throws {
    // given: a layer at 0 with nothing in flight
    let layer = CALayer()
    layer.opacity = 0
    let transition = RenderableTransition.opacity(timing: .linear(duration: 5))

    // when: the fade-in prepares to take over a removal
    try unwrap(transition.insert).prepareForTakeover(renderable: .layer(layer))

    // then: the opacity is 1 without an animation, so the fade-in starts from its own `from`
    expect(layer.opacity) == 1
    expect(layer.animationKeys()) == nil
  }

  func test_prepareForTakeover_atFullOpacity_keepsTheRemovalAnimation() throws {
    // given: a layer at 1, "fading out" to 1
    let layer = CALayer()
    let transition = RenderableTransition.opacity(from: 1, timing: .linear(duration: 5))
    try remove(layer, with: transition)
    let fade = try unwrap(layer.animation(forKey: "opacity"))

    // when: the fade-in prepares to take over the removal
    try unwrap(transition.insert).prepareForTakeover(renderable: .layer(layer))

    // then: nothing changes
    expect(layer.animation(forKey: "opacity")) === fade
    expect(layer.opacity) == 1
  }

  func test_prepareForTakeover_withTo_changesNothing() throws {
    // given: a layer at 0.8, fading out to 0, with a fade-in to 0.6
    let layer = CALayer()
    layer.opacity = 0.8
    let transition = RenderableTransition.opacity(to: 0.6, timing: .linear(duration: 5))
    try remove(layer, with: transition)
    let fade = try unwrap(layer.animation(forKey: "opacity"))

    // when: the fade-in prepares to take over the removal
    try unwrap(transition.insert).prepareForTakeover(renderable: .layer(layer))

    // then: nothing changes, as the fade-in ends at `to` whatever the content sets
    expect(layer.animation(forKey: "opacity")) === fade
    expect(layer.opacity) == 0
  }

  func test_composeViewIntegration_opacityModifier_fadesInToTheModifierOpacity() throws {
    // given: a layer node with an opacity of 0.5 and an opacity transition
    var layer: CALayer?
    let contentView = ComposeView {
      LayerNode()
        .opacity(0.5)
        .transition(.opacity(timing: .linear(duration: 10)))
        .onUpdate { renderable, _ in
          layer = renderable.layer
        }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)

    // when: the node is inserted
    contentView.refresh(animated: true)

    // then: it fades to 0.5, not 1
    let fadingLayer = try unwrap(layer)
    expect(fadingLayer.opacity) == 0.5
    let fade = try unwrap(fadingLayer.animation(forKey: "opacity") as? CABasicAnimation)
    expect(fade.fromValue as? Float) == -0.5

    // when: a non-animated refresh
    contentView.refresh(animated: false)

    // then: the fade is kept
    expect(fadingLayer.animation(forKey: "opacity")) === fade
    expect(fadingLayer.opacity) == 0.5
  }

  func test_composeViewIntegration_revival_withOpacityModifier_continuesToTheModifierOpacity() throws {
    // given: a layer node with an opacity of 0.5, fading out
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let makeContent: () -> ComposeContent = {
      LayerNode()
        .opacity(0.5)
        .transition(.opacity(timing: .linear(duration: 10)))
        .frame(width: 100, height: 100)
    }
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)
    expect(layer.opacity) == 0

    // when: the node is revived
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: one fade continues to 0.5
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(layer.basicAnimations(forKeyPath: "opacity").count) == 1
    expect(layer.opacity) == 0.5
  }

  func test_composeViewIntegration_revival_withOpacityChangedToTheRemovalOpacity_endsAtIt() throws {
    // given: a layer node with an opacity of 0.8, fading out to 0
    var opacity: CGFloat = 0.8
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let makeContent: () -> ComposeContent = {
      LayerNode()
        .opacity(opacity)
        .transition(.opacity(timing: .linear(duration: 10)))
        .frame(width: 100, height: 100)
    }
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)

    // when: the node is revived with its opacity changed to 0
    opacity = 0
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: it fades to 0, not back to 0.8
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(layer.opacity) == 0
  }

  func test_composeViewIntegration_revival_springFadeIn() throws {
    // given: a layer node with an opacity of 0.8 and a spring opacity transition, fading out
    var opacity: CGFloat = 0.8
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let makeContent: () -> ComposeContent = {
      LayerNode()
        .opacity(opacity)
        .transition(.opacity(timing: .spring()))
        .frame(width: 100, height: 100)
    }
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)

    // the fade-out on screen: halfway at 0.4
    layer.removeAnimations(forKeyPath: "opacity")
    addInFlightAdditiveAnimation(to: layer, from: 0.8, progress: 0.5)

    // when: the node is revived with its opacity changed to 0.6
    opacity = 0.6
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: a spring fades it in from the shown 0.4
    try layer.expectOneFade(from: 0.4, to: 0.6, duration: CABasicAnimation.makeAnimation(.spring()).duration)
  }

  func test_composeViewIntegration_revival_withOpacitySetDirectlyToTheRemovalOpacity_fadesFromTheShownOpacityToIt() throws {
    // given: a layer node that sets its opacity to 0.8 directly, halfway through fading out to 0, at 0.4
    var opacity: Float = 0.8
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let makeContent: () -> ComposeContent = {
      LayerNode()
        .onUpdate { renderable, _ in
          renderable.layer.opacity = opacity
        }
        .transition(.opacity(timing: .linear(duration: 10)))
        .frame(width: 100, height: 100)
    }
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)
    layer.removeAnimations(forKeyPath: "opacity")
    addInFlightAdditiveAnimation(to: layer, from: 0.8, progress: 0.5)

    // when: the node is revived with its opacity set directly to 0
    opacity = 0
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: it fades from the shown 0.4 to 0, not back to 0.8
    expect(contentView.test.removingRenderableMap.count) == 0
    try layer.expectOneFade(from: 0.4, to: 0, duration: 10)
  }

  func test_composeViewIntegration_revival_withoutOpacityModifier_returnsToFullOpacity() throws {
    // given: a layer node without an opacity modifier, fading out
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let makeContent: () -> ComposeContent = {
      LayerNode()
        .transition(.opacity(timing: .linear(duration: 10)))
        .frame(width: 100, height: 100)
    }
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)
    expect(layer.opacity) == 0

    // when: the node is revived
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: one fade continues back to 1
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(layer.basicAnimations(forKeyPath: "opacity").count) == 1
    expect(layer.opacity) == 1
  }

  func test_composeViewIntegration_revival_withOpacityModifierDropped_endsAtFullOpacity() throws {
    // given: a layer node with an opacity of 0.8, fading out
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    contentView.setContent {
      LayerNode()
        .opacity(0.8)
        .transition(.opacity(timing: .linear(duration: 10)))
        .frame(width: 100, height: 100)
    }
    contentView.refresh(animated: false)
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)

    // when: the node is revived without its opacity modifier
    contentView.setContent {
      LayerNode()
        .transition(.opacity(timing: .linear(duration: 10)))
        .frame(width: 100, height: 100)
    }
    contentView.refresh(animated: true)

    // then: it fades to 1, not back to 0.8
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(layer.opacity) == 1
  }

  func test_composeViewIntegration_revivalByACustomInsert_leavesTheRemovalResidueUntouched() throws {
    // given: a layer node fading out, whose custom insert transition takes over the opacity removal
    var insertedOpacity: Float?
    var insertedAnimation: CABasicAnimation?
    let transition = RenderableTransition(
      insert: RenderableTransition.InsertTransition(takesOverKeyPaths: ["opacity"]) { renderable, context, completion in
        insertedOpacity = renderable.layer.opacity
        insertedAnimation = renderable.layer.basicAnimations(forKeyPath: "opacity").first
        renderable.setFrame(context.targetFrame)
        completion()
      },
      remove: RenderableTransition.opacity(timing: .linear(duration: 10)).remove
    )
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let makeContent: () -> ComposeContent = {
      LayerNode()
        .transition(transition)
        .frame(width: 100, height: 100)
    }
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)
    let fade = try unwrap(layer.basicAnimations(forKeyPath: "opacity").first)

    // when: the node is revived
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: the custom insert transition sees the removal's opacity and in-flight fade
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(insertedOpacity) == 0
    expect(insertedAnimation) === fade
  }

  func test_composeViewIntegration_revivalByAWrappedFadeIn_withoutOpacityModifier_endsAtFullOpacityAndCompletes() throws {
    // given: a layer node without an opacity modifier, fading out, whose fade-in is wrapped with the preparation
    // forwarded, counting its completions
    var completionCount = 0
    let transition = try wrappedOpacityTransition(onInsertCompletion: { completionCount += 1 })
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let makeContent: () -> ComposeContent = {
      LayerNode()
        .transition(transition)
        .frame(width: 100, height: 100)
    }
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)

    // when: the node is revived
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: it fades to 1
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(layer.basicAnimations(forKeyPath: "opacity").count) == 1
    expect(layer.opacity) == 1

    // when: the fade-in is torn down
    layer.removeAnimations(forKeyPath: "opacity")

    // then: its completion comes through the wrapper, on a later run loop turn
    expect(completionCount).toEventually(beEqual(to: 1))
  }

  func test_composeViewIntegration_revivalByAWrappedFadeIn_withOpacityModifier_endsAtIt() throws {
    // given: a layer node with an opacity of 0.5, fading out, whose fade-in is wrapped with the preparation forwarded
    let transition = try wrappedOpacityTransition()
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let makeContent: () -> ComposeContent = {
      LayerNode()
        .opacity(0.5)
        .transition(transition)
        .frame(width: 100, height: 100)
    }
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)

    // when: the node is revived
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: it fades to 0.5
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(layer.basicAnimations(forKeyPath: "opacity").count) == 1
    expect(layer.opacity) == 0.5
  }

  func test_composeViewIntegration_shortFadeOut_interruptingALongFadeIn_removesTheViewOnTime() throws {
    // given: a hosted view that fades in over 10 seconds
    let testWindow = TestWindow()
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    testWindow.contentView().addSubview(contentView)
    let transition = RenderableTransition(
      insert: RenderableTransition.opacity(timing: .linear(duration: 10)).insert,
      remove: RenderableTransition.opacity(timing: .linear(duration: 0.2)).remove
    )
    var layer: CALayer?
    contentView.setContent {
      LayerNode()
        .onUpdate { renderable, _ in layer = renderable.layer }
        .transition(transition)
        .frame(width: 100, height: 100)
    }
    contentView.refresh(animated: true)
    CATransaction.flush()
    let fadingLayer = try unwrap(layer)
    expect(try fadingLayer.shownOpacity(at: fadingLayer.currentTime) > 0).toEventually(beTrue())

    // when: it's removed
    let removalTime = CACurrentMediaTime()
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    expect(fadingLayer.superlayer) != nil
    expect(fadingLayer.propertyAnimations(forKeyPath: "opacity").first is ValueChangesAnimation) == true

    // then: it leaves after the fade out, not when the fade in would have landed
    expect(fadingLayer.superlayer).toEventually(beNil())
    expect(CACurrentMediaTime() - removalTime) < 9
  }

  // MARK: - Helpers

  private func insertContext() -> RenderableTransition.InsertTransition.Context {
    RenderableTransition.InsertTransition.Context(targetFrame: CGRect(x: 0, y: 0, width: 10, height: 10), contentView: nil)
  }

  private func removeContext() -> RenderableTransition.RemoveTransition.Context {
    RenderableTransition.RemoveTransition.Context(contentView: nil)
  }

  /// The opacity transition, with its fade-in wrapped through public API, forwarding the preparation.
  ///
  /// - Parameter onInsertCompletion: Called when the wrapped fade-in completes.
  private func wrappedOpacityTransition(onInsertCompletion: @escaping () -> Void = {}) throws -> RenderableTransition {
    let fade = RenderableTransition.opacity(timing: .linear(duration: 10))
    let fadeIn = try unwrap(fade.insert)
    return RenderableTransition(
      insert: RenderableTransition.InsertTransition(
        takesOverKeyPaths: fadeIn.takesOverKeyPaths,
        prepareForTakeover: fadeIn.prepareForTakeover(renderable:),
        animate: { renderable, context, completion in
          fadeIn.animate(renderable: renderable, context: context, completion: {
            onInsertCompletion()
            completion()
          })
        }
      ),
      remove: fade.remove
    )
  }

  /// Starts removing the layer with the transition.
  private func remove(_ layer: CALayer, with transition: RenderableTransition) throws {
    try unwrap(transition.remove).animate(renderable: .layer(layer), context: removeContext(), completion: {})
  }

  /// Revives the layer like the render pass does when the insert transition takes over the removal.
  ///
  /// - Parameters:
  ///   - layer: The removing layer.
  ///   - transition: The transition.
  ///   - contentUpdate: The content update, which runs after the insert transition prepares the layer and before it
  ///     animates.
  private func revive(_ layer: CALayer, with transition: RenderableTransition, contentUpdate: () -> Void = {}) throws {
    let insertTransition = try unwrap(transition.insert)
    // the render pass runs without implicit animations
    CATransaction.disableAnimations {
      insertTransition.prepareForTakeover(renderable: .layer(layer))
      contentUpdate()
      insertTransition.animate(renderable: .layer(layer), context: insertContext(), completion: {})
    }
  }

  /// Adds an in-flight additive opacity animation with a known progress to `layer`.
  ///
  /// The animation is linear from `from` to 0, with its begin time set in the past so its current contribution is
  /// exactly `from * (1 - progress)`.
  private func addInFlightAdditiveAnimation(to layer: CALayer, from: Double, progress: Double, duration: TimeInterval = 10) {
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
