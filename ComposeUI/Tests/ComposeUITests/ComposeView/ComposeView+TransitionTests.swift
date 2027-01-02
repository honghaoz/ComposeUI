//
//  ComposeView+TransitionTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 3/28/25.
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

class ComposeView_TransitionTests: XCTestCase {

  func test_transitions() {
    // given: a compose view and a transition with captured insertion and removal completions
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var insertionCompletion: (() -> Void)?
    var removalCompletion: (() -> Void)?
    defer { insertionCompletion = nil } // breaks the cycle with the transition
    defer { removalCompletion = nil } // breaks the cycle with the transition
    let transition = RenderableTransition(
      insert: RenderableTransition.InsertTransition { renderable, context, completion in
        renderable.setFrame(context.targetFrame)
        insertionCompletion = completion
      },
      remove: RenderableTransition.RemoveTransition { renderable, context, completion in
        removalCompletion = completion
      }
    )

    // when: content with the transition is rendered with animation
    var didInsert = false
    contentView.setContent {
      ColorNode(.red)
        .onInsert { _, _ in
          didInsert = true
        }
        .transition(transition)
        .frame(width: 100, height: 100)
    }
    contentView.refresh(animated: true)

    // then: before the insertion completion, the pending completion is tracked
    expect(didInsert) == false
    expect(contentView.test.insertingRenderableTransitionCompletionMap.count) == 1

    // when: the insertion completion is called
    insertionCompletion?()

    // then: after the insertion completion, the didInsert is called and the pending completion is untracked
    expect(didInsert) == true
    expect(contentView.test.insertingRenderableTransitionCompletionMap.count) == 0

    // when: the content is removed with animation
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: before the removal completion, the renderable is still in the removingRenderableMap
    expect(contentView.test.removingRenderableMap.count) == 1

    // when: the removal completion is called
    removalCompletion?()

    // then: after the removal completion, the renderable is removed from the removingRenderableMap
    expect(contentView.test.removingRenderableMap.count) == 0
  }

  func test_delayedTransition_removalCompletesThroughScheduledAnimation() {
    // given: a hosted compose view showing content with a delayed opacity transition, in a new turn of the run loop, so
    // its animations begin when they're added
    RunLoop.main.run(until: Date())
    let window = TestWindow()
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    window.contentView().addSubview(contentView)

    contentView.setContent {
      ColorNode(.red)
        .transition(.opacity(timing: .linear(duration: 0.1, delay: 0.3)))
        .frame(width: 100, height: 100)
    }
    contentView.refresh(animated: true)

    // when: the content is removed with animation
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: the removal is in flight while the scheduled animation waits out its delay: it must not complete during the
    // delay window
    expect(contentView.test.removingRenderableMap.count) == 1
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    expect(contentView.test.removingRenderableMap.count) == 1

    // then: the scheduled animation's completion finishes the removal after the delay and the duration
    expect(contentView.test.removingRenderableMap.count).toEventually(beEqual(to: 0), timeout: 2)
  }

  func test_reinsertRemovingRenderable() {
    // given: a compose view showing content with a transition that captures its insertion and removal completions
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var insertionCompletion: (() -> Void)?
    var removalCompletion: (() -> Void)?
    defer { insertionCompletion = nil } // breaks the cycle with the transition
    defer { removalCompletion = nil } // breaks the cycle with the transition
    let transition = RenderableTransition(
      insert: RenderableTransition.InsertTransition { renderable, context, completion in
        renderable.setFrame(context.targetFrame)
        insertionCompletion = completion
      },
      remove: RenderableTransition.RemoveTransition { renderable, context, completion in
        removalCompletion = completion
      }
    )

    contentView.setContent {
      ColorNode(.red)
        .transition(transition)
        .frame(width: 100, height: 100)
    }
    contentView.refresh(animated: false)

    // when: the content is removed with animation
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: before the removal completion, the renderable is still in the removingRenderableMap
    expect(contentView.test.removingRenderableMap.count) == 1

    // when: reinsert the renderable
    contentView.setContent {
      ColorNode(.red)
        .frame(width: 100, height: 100)
    }
    contentView.refresh(animated: true)

    // then: the renderable is not in the removingRenderableMap
    expect(contentView.test.removingRenderableMap.count) == 0

    removalCompletion?()
    insertionCompletion?()
  }

  func test_removeDuringInsertTransition_doesNotCallDidInsert() {
    // given: a compose view showing content with an insert-only transition, the insert transition still in flight
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var insertionCompletion: (() -> Void)?
    defer { insertionCompletion = nil } // breaks the cycle with the transition
    let transition = RenderableTransition(
      insert: RenderableTransition.InsertTransition { renderable, context, completion in
        renderable.setFrame(context.targetFrame)
        insertionCompletion = completion
      },
      remove: nil
    )

    var didInsert = false
    contentView.setContent {
      ColorNode(.red)
        .onInsert { _, _ in
          didInsert = true
        }
        .transition(transition)
        .frame(width: 100, height: 100)
    }
    contentView.refresh(animated: true)
    expect(didInsert) == false
    expect(contentView.test.insertingRenderableTransitionCompletionMap.count) == 1

    // when: remove the renderable while its insert transition is still in flight
    // the transition has no remove transition, so the renderable is removed (and pooled) immediately.
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: the pending insert completion is cancelled
    expect(contentView.test.insertingRenderableTransitionCompletionMap.count) == 0

    // when: the insert transition completes late
    // the renderable is no longer inserted (it may even be pooled or serving a different item by now).
    insertionCompletion?()

    // then: `didInsert` must not be called
    expect(didInsert) == false
  }

  func test_reinsertDuringInsertTransition_staleInsertCompletionIsIgnored() {
    // given: a compose view showing content with an insert-only transition, the first insert transition still in flight
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var insertionCompletions: [() -> Void] = []
    defer { insertionCompletions = [] } // breaks the cycle with the transition
    let transition = RenderableTransition(
      insert: RenderableTransition.InsertTransition { renderable, context, completion in
        renderable.setFrame(context.targetFrame)
        insertionCompletions.append(completion)
      },
      remove: nil
    )

    var didInsertCount = 0
    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .onInsert { _, _ in
          didInsertCount += 1
        }
        .transition(transition)
        .frame(width: 100, height: 100)
    }

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)
    expect(insertionCompletions.count) == 1

    // when: remove the renderable while its insert transition is still in flight, then re-insert it
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: a second insert transition is started
    expect(insertionCompletions.count) == 2

    // when: the first insert transition's completion is called
    insertionCompletions[0]()

    // then: the first completion is stale (its insertion was cancelled by the removal), so it must not call `didInsert`
    expect(didInsertCount) == 0

    // when: the second insert transition's completion is called
    insertionCompletions[1]()

    // then: the second completion is current, so it calls `didInsert`
    expect(didInsertCount) == 1
  }

  func test_reinsertRemovingRenderable_removeTransitionResidueIsReset() {
    // given: a compose view showing content with a residue-leaving remove transition
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var removedLayer: CALayer?
    // a remove transition that leaves presentation residue (a faded-out model opacity and an in-flight animation)
    // and supplies a `resetForReuse` that undoes both.
    let transition = RenderableTransition(
      insert: nil,
      remove: RenderableTransition.RemoveTransition(
        animatedKeyPaths: ["opacity"],
        animate: { renderable, _, _ in
          renderable.layer.opacity = 0
          // an explicit duration so that the animation isn't completed (and removed) immediately by the render
          // pass's zero-duration transaction.
          let animation = CABasicAnimation(keyPath: "opacity")
          animation.duration = 1
          renderable.layer.add(animation, forKey: "fade")
          removedLayer = renderable.layer
        },
        resetForReuse: { renderable in
          renderable.layer.opacity = 1
        }
      )
    )

    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .transition(transition)
        .frame(width: 100, height: 100)
    }

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)

    // when: the content is removed with animation
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: the remove transition is in flight, with its residue on the renderable's layer
    expect(contentView.test.removingRenderableMap.count) == 1
    expect(removedLayer?.opacity) == 0
    expect(removedLayer?.animation(forKey: "fade")) != nil

    // when: an unrelated animation is added and the renderable is re-inserted without animation
    // an animation the transition didn't add, e.g. a persistent content animation owned by the renderable
    let spinAnimation = CABasicAnimation(keyPath: "transform.rotation.z")
    spinAnimation.duration = 60
    removedLayer?.add(spinAnimation, forKey: "spin")

    // re-inserting the renderable without animation cancels the removal and revives the renderable.
    // there is no insert transition to take over the remove transition's residue, so the revival undoes it via the
    // remove transition's `resetForReuse`: the model opacity is restored and the in-flight remove animation is removed,
    // so the renderable snaps cleanly to its resting state instead of gliding around it.
    // animations the transition didn't add are left alone.
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)

    // then: the residue is reset and the unrelated animation is left alone
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(removedLayer?.opacity) == 1
    expect(removedLayer?.animation(forKey: "fade")) == nil
    expect(removedLayer?.animation(forKey: "spin")) != nil
  }

  /// Makes a transition whose removal animates opacity and leaves residue (a faded-out model opacity and an
  /// in-flight "fade" animation) that its `resetForReuse` undoes, paired with an insert transition that doesn't
  /// animate opacity but declares the given taken-over key paths.
  private func makeResidueTransition(takesOverKeyPaths: Set<String>,
                                     removedLayer: @escaping (CALayer) -> Void,
                                     insertTransitionDidRun: @escaping (RenderableTransition.InsertTransition.Context) -> Void,
                                     prepareForTakeover: ((Renderable) -> Void)? = nil) -> RenderableTransition
  {
    RenderableTransition(
      insert: RenderableTransition.InsertTransition(takesOverKeyPaths: takesOverKeyPaths, prepareForTakeover: prepareForTakeover) { renderable, context, completion in
        renderable.setFrame(context.targetFrame)
        insertTransitionDidRun(context)
        completion()
      },
      remove: RenderableTransition.RemoveTransition(
        animatedKeyPaths: ["opacity"],
        animate: { renderable, _, _ in
          renderable.layer.opacity = 0
          // an explicit duration so that the animation isn't completed (and removed) immediately by the render pass's
          // zero-duration transaction.
          let animation = CABasicAnimation(keyPath: "opacity")
          animation.duration = 1
          renderable.layer.add(animation, forKey: "fade")
          removedLayer(renderable.layer)
        },
        resetForReuse: { renderable in
          renderable.layer.opacity = 1
        }
      )
    )
  }

  func test_reinsertRemovingRenderable_insertTransitionTakesOver_residueIsLeft() {
    // given: a compose view showing content with a residue-leaving transition whose insert takes over the removal's key path
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var removedLayer: CALayer?
    var insertTransitionRunCount = 0
    var insertContext: RenderableTransition.InsertTransition.Context?
    let transition = makeResidueTransition(
      takesOverKeyPaths: ["opacity"],
      removedLayer: { removedLayer = $0 },
      insertTransitionDidRun: {
        insertTransitionRunCount += 1
        insertContext = $0
      }
    )

    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .transition(transition)
        .frame(width: 100, height: 100)
    }

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)

    // when: the content is removed with animation
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: the remove transition is in flight, with its residue on the renderable's layer
    expect(contentView.test.removingRenderableMap.count) == 1
    expect(removedLayer?.opacity) == 0
    expect(removedLayer?.animation(forKey: "fade")) != nil

    // when: re-insert the renderable with animation
    // the removal is cancelled, the renderable is revived, and the insert transition runs. the insert transition takes
    // over every key path the remove transition animates, so the remove transition's residue (the in-flight animation
    // and the faded-out model opacity) is left untouched for it to continue from. this insert transition doesn't touch
    // opacity, so the residue stays.
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: the residue stays and the insert transition ran
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(removedLayer?.opacity) == 0
    expect(removedLayer?.animation(forKey: "fade")) != nil
    expect(insertTransitionRunCount) == 1

    // then: a taking-over insert receives the revival position, even when the taken-over residue doesn't animate position
    expect(insertContext?.revivalPosition) == CGPoint(x: 50, y: 50)
  }

  func test_reinsertRemovingRenderable_insertTransitionDoesNotTakeOver_residueIsReset() {
    // given: a compose view showing content with a residue-leaving transition whose insert does not take over the
    // removal's key path
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var removedLayer: CALayer?
    var insertTransitionRunCount = 0
    var insertContext: RenderableTransition.InsertTransition.Context?
    // the insert transition takes over a different key path than the one the remove transition animates,
    // e.g. a slide insert reviving an opacity removal
    let transition = makeResidueTransition(
      takesOverKeyPaths: ["position"],
      removedLayer: { removedLayer = $0 },
      insertTransitionDidRun: {
        insertTransitionRunCount += 1
        insertContext = $0
      }
    )

    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .transition(transition)
        .frame(width: 100, height: 100)
    }

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)

    // when: the content is removed with animation
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: the remove transition is in flight, with its residue on the renderable's layer
    expect(contentView.test.removingRenderableMap.count) == 1
    expect(removedLayer?.opacity) == 0
    expect(removedLayer?.animation(forKey: "fade")) != nil

    // when: re-insert the renderable with animation
    // the removal is cancelled, the renderable is revived, and the insert transition runs. the insert transition
    // doesn't take over the removal's animated key path ("opacity"), so the remove transition's `resetForReuse` undoes
    // the residue first and the renderable is fully visible.
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: the residue is reset and the insert transition ran
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(removedLayer?.opacity) == 1
    expect(removedLayer?.animation(forKey: "fade")) == nil
    expect(insertTransitionRunCount) == 1

    // then: a reset revival provides no revival position: the insert starts fresh
    expect(insertContext?.revivalPosition) == nil
  }

  func test_reinsertRemovingRenderable_insertTransitionTakesOver_preparesTheRenderableBeforeTheContentUpdate() {
    // given: a compose view with content whose insert transition prepares a renderable it takes over
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var events: [String] = []
    let transition = makeResidueTransition(
      takesOverKeyPaths: ["opacity"],
      removedLayer: { _ in events.append("remove") },
      insertTransitionDidRun: { _ in events.append("insert") },
      prepareForTakeover: { renderable in
        events.append("prepare at opacity \(renderable.layer.opacity)")
      }
    )

    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .onUpdate { _, _ in
          events.append("update")
        }
        .transition(transition)
        .frame(width: 100, height: 100)
    }

    // when: the content is inserted with animation
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: a fresh insertion isn't prepared
    expect(events) == ["update", "insert"]

    // when: the content is removed, then re-inserted with animation
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    events = []
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: the revived renderable is prepared once, from the removal's untouched residue, before the content update
    // and the insert transition
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(events) == ["prepare at opacity 0.0", "update", "insert"]
  }

  func test_reinsertRemovingRenderable_insertTransitionDoesNotTakeOver_skipsThePreparation() {
    // given: a compose view with content whose insert transition prepares a renderable it takes over, but doesn't take
    // over the removal's key path
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var removedLayer: CALayer?
    var prepareCount = 0
    let transition = makeResidueTransition(
      takesOverKeyPaths: ["position"],
      removedLayer: { removedLayer = $0 },
      insertTransitionDidRun: { _ in },
      prepareForTakeover: { _ in
        prepareCount += 1
      }
    )

    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .transition(transition)
        .frame(width: 100, height: 100)
    }

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    expect(removedLayer?.opacity) == 0

    // when: re-insert the renderable with animation
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: the removal is reset instead, without the preparation
    expect(contentView.test.removingRenderableMap.count) == 0
    expect(removedLayer?.opacity) == 1
    expect(prepareCount) == 0
  }

  func test_reinsertRemovingRenderable_slideTransition_insertComposesWithInFlightRemoval() throws {
    // given: a compose view showing content with a slow slide transition
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .transition(.slide(from: .left, timing: .linear(duration: 10)))
        .frame(width: 100, height: 100)
    }

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)

    // when: the content is removed with animation
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: the remove transition is in flight: a single additive animation sliding the renderable out
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)
    expect(layer.basicAnimations(forKeyPath: "position").count) == 1

    // when: revive the renderable with an animated insert
    // the slide insert takes over the in-flight removal by composing additively with it. the leftover remove animation
    // is kept, the insert stacks its own animation on top, and the insert's starting delta exactly compensates the
    // model position change, so the rendered position is continuous at the revival instant.
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: the insert animation stacks on the kept remove animation and the rendered position is continuous
    expect(layer.basicAnimations(forKeyPath: "position").count) == 2
    expect(layer.position) == layer.position(from: CGRect(x: 0, y: 0, width: 100, height: 100))
  }

  func test_reinsertRemovingRenderable_keepsTheTransformThatTheNodeSet() throws {
    // given: a compose view showing content with a slow opacity transition, which its node rotates when it first
    // inserts it
    let rotation = CATransform3DMakeRotation(CGFloat.pi / 6, 0, 0, 1)
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    var insertOldFrames: [CGRect] = []
    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .transition(.opacity(timing: .linear(duration: 10)))
        .willInsert { renderable, context in
          if insertOldFrames.isEmpty {
            renderable.layer.transform = rotation
          }
          insertOldFrames.append(context.oldFrame)
        }
        .frame(width: 100, height: 100)
    }

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)

    // when: the content is removed with animation, and revived while its removal is in flight
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: the revived renderable keeps the rotation that its node set, at its frame, and its insertion hands out its
    // frame before the rotation as the old frame
    expect(CATransform3DEqualToTransform(layer.transform, rotation)) == true
    expect(layer.hasFrame(CGRect(x: 0, y: 0, width: 100, height: 100))) == true
    expect(insertOldFrames) == [CGRect(x: 0, y: 0, width: 100, height: 100), CGRect(x: 0, y: 0, width: 100, height: 100)]
  }

  func test_reinsertRemovingRenderable_scaleTransition_insertContinuesFromTheRemovalScale() throws {
    // given: a compose view showing content with a slow scale transition, and a test assertion failure handler
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .transition(.scale(timing: .linear(duration: 10)))
        .frame(width: 100, height: 100)
    }

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)

    // when: the content is removed with animation
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: the removal holds its end scale in the model transform
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)
    expect(layer.value(forKeyPath: "transform.scale") as? CGFloat) == 0

    // when: the content is revived while its removal is in flight
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: the insertion takes the model transform back to identity without asserting, and continues from the
    // removal's scale with an additive animation on top of the removal's
    expect(assertionMessages) == []
    expect(CATransform3DIsIdentity(layer.transform)) == true
    let scaleAnimations = layer.basicAnimations(forKeyPath: "transform.scale")
    expect(scaleAnimations.count) == 2
    expect(scaleAnimations.last?.fromValue as? CGFloat) == -1
    expect(scaleAnimations.last?.isAdditive) == true
  }

  func test_reinsertRemovingRenderable_crossSideSlideTransition_insertContinuesFromRemovalPosition() throws {
    // given: a compose view showing content with a slow cross-side slide transition
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .transition(.slide(from: .left, to: .right, timing: .linear(duration: 10)))
        .frame(width: 100, height: 100)
    }

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)

    // when: the content is removed with animation
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: the remove transition is in flight, sliding the renderable out to the right: the model position is off-screen
    // right, with a single additive animation holding the rendered position
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)
    expect(layer.basicAnimations(forKeyPath: "position").count) == 1
    let removalPosition = layer.position
    expect(removalPosition.x) > 100

    // when: revive the renderable with an animated insert
    // the insert anchors its offset to the removal's model position, so the offset cancels the model change and the
    // rendered position is continuous at the revival instant, even though the transition's entry side differs from its
    // exit side. the leftover exit offset keeps decaying on top.
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: the insert animation stacks on the kept remove animation and the rendered position is continuous
    let targetFrame = CGRect(x: 0, y: 0, width: 100, height: 100)
    let animations = layer.basicAnimations(forKeyPath: "position")
    expect(animations.count) == 2
    expect(layer.position) == layer.position(from: targetFrame)

    // then: the insert's offset starts from the removal's model position, towards the target: the revival re-enters from
    // where the removal left it (the exit side), not from the configured entry side
    let insertAnimation = try unwrap(animations.last)
    expect(insertAnimation.fromValue as? CGPoint) == removalPosition - layer.position(from: targetFrame)
    expect(insertAnimation.toValue as? CGPoint) == .zero
  }

  func test_reinsertRemovingRenderable_crossSideSlideTransition_renderedPositionIsContinuous() throws {
    // given: a hosted compose view showing content with a slow cross-side slide transition, in a new turn of the run loop,
    // so its animations begin when they're added
    RunLoop.main.run(until: Date())
    let window = TestWindow()
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    window.contentView().addSubview(contentView)

    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .transition(.slide(from: .left, to: .right, timing: .linear(duration: 10)))
        .frame(width: 100, height: 100)
    }

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)

    // when: the content is removed with animation and then revived mid-flight
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)

    // let the removal render, so the presentation is mid-flight
    expect(layer.presentation()).toEventuallyNot(beNil())
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
    let positionBefore = try unwrap(layer.presentation()).position

    // revive mid-flight and let the revival commit
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    let positionAfter = try unwrap(layer.presentation()).position

    // then: the rendered position is continuous at the revival: the 10s linear motion drifts a few points between the
    // samples, far from the content-width jump a restart from the entry side would show
    expect(abs(positionAfter.x - positionBefore.x)) < 25
    expect(abs(positionAfter.y - positionBefore.y)) < 5
  }

  func test_reinsertRemovingRenderable_opacityTransition_insertRetargetsFromInFlightState() throws {
    // given: a compose view showing content with a slow opacity transition
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    let makeContent: () -> ComposeContent = {
      ColorNode(.red)
        .transition(.opacity(timing: .linear(duration: 10)))
        .frame(width: 100, height: 100)
    }

    contentView.setContent(content: makeContent)
    contentView.refresh(animated: false)

    // when: the content is removed with animation
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: the remove transition is in flight: a single additive animation fading the rendered opacity from 1 towards
    // the model value 0
    let layer = try unwrap(contentView.test.removingRenderableMap.values.first?.renderable.layer)
    expect(layer.opacity) == 0
    let removeAnimationKey = try unwrap(
      layer.animationKeys()?.first { (layer.animation(forKey: $0) as? CABasicAnimation)?.keyPath == "opacity" }
    )
    let removeAnimation = try unwrap(layer.animation(forKey: removeAnimationKey) as? CABasicAnimation)

    // when: re-date the in-flight animation to halfway through (so the rendered opacity is 0.5) and revive the
    // renderable with an animated insert
    // the copy shares the original's animation delegate, whose deferred callbacks would fire once per animation
    // instance and trip the delegate's double-callback assertion, so detach it from the copy.
    // removing the original relies on Core Animation deferring `animationDidStop`: a synchronous callback would
    // complete the removal here and detach the renderable before the revival.
    let halfwayAnimation = try unwrap(removeAnimation.copy() as? CABasicAnimation)
    halfwayAnimation.delegate = nil
    halfwayAnimation.beginTime = layer.currentTime - 5
    layer.removeAnimation(forKey: removeAnimationKey)
    layer.add(halfwayAnimation, forKey: removeAnimationKey)

    // the insert transition takes over the in-flight state.
    // if the revival had reset the opacity to 1 before the insert transition ran, the layer would jump to full opacity.
    contentView.setContent(content: makeContent)
    contentView.refresh(animated: true)

    // then: one animation fades it in from the halfway state
    try layer.expectOneFade(from: 0.5, to: 1, duration: 10)

    expect(contentView.test.removingRenderableMap.count) == 0
  }

  func test_opacityTransition_overAKeptAnimation_keepsTheContentUntilTheFadeEnds() throws {
    // given: content with an animation that has ended and stays on its layer
    let window = TestWindow()
    var isShown = true
    var layer: CALayer?
    let view = ComposeView {
      if isShown {
        LayerNode()
          .willInsert { renderable, _ in layer = renderable.layer }
          .transition(.opacity(timing: .linear(duration: 20)))
          .frame(50)
      }
    }
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    window.contentView().addSubview(view)
    view.refresh(animated: false)
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0.5
    animation.toValue = 1
    animation.duration = 0.1
    animation.beginTime = CACurrentMediaTime() - 1
    animation.fillMode = .forwards
    animation.isRemovedOnCompletion = false
    try layer.unwrap().add(animation, forKey: "kept")

    // when: the content fades out
    isShown = false
    view.refresh(animated: true)
    CATransaction.flush()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))

    // then: it's still there
    expect(view.test.removingRenderableMap.count) == 1
    expect(layer?.superlayer) != nil
  }

  func test_opacityTransition_interrupted_removesAndInsertsOnce() {
    let fadeIn = RenderableTransition.opacity(timing: .linear(duration: 0.15), options: .insert)
    for (name, transition) in [("both", RenderableTransition.opacity(timing: .linear(duration: 0.15))), ("in", fadeIn), ("out", .opacity(timing: .linear(duration: 0.15), options: .remove))] {
      for (shows, expectedEvents) in [
        ([true], ["insert"]),
        ([true, false], ["remove"]),
        ([true, false, true], ["insert"]),
        ([true, false, true, false], ["remove"]),
        ([true, false, true, false, true], ["insert"]),
      ] {
        // given: a view on screen with content that fades in and out
        let window = TestWindow()
        #if canImport(AppKit)
        window.orderFront(nil)
        defer {
          window.orderOut(nil)
        }
        #else
        window.isHidden = false
        #endif
        var isShown = false
        var events: [String] = []
        var layer: CALayer?
        let view = ComposeView {
          if isShown {
            LayerNode()
              .willInsert { renderable, _ in layer = renderable.layer }
              .onInsert { _, _ in events.append("insert") }
              .onRemove { _, _ in events.append("remove") }
              .transition(transition)
              .frame(50)
          }
        }
        view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        window.contentView().addSubview(view)
        view.refresh(animated: false)
        let message = "\(name), \(shows)"

        // when: it's shown and hidden before each fade ends, in a time that only the test moves
        let viewLayer = view.layer()
        viewLayer.timeOffset = viewLayer.convertTime(CACurrentMediaTime(), from: nil)
        viewLayer.speed = 0
        for show in shows {
          isShown = show
          view.refresh(animated: true)
          CATransaction.flush()
          viewLayer.timeOffset += 0.02
          RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }

        // then: no fade has ended
        if name == "both" {
          expect(events, message) == []
        }

        // when: the time goes on
        viewLayer.beginTime = CACurrentMediaTime() - viewLayer.timeOffset
        viewLayer.timeOffset = 0
        viewLayer.speed = 1
        CATransaction.flush()

        // then: only the last one completes, once, and a view that is shown again stays
        expect(events.last, message).toEventually(beEqual(to: expectedEvents.last), timeout: 5)
        expect(view.test.removingRenderableMap.count, message).toEventually(beEqual(to: 0), timeout: 5)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        if name == "both" {
          expect(events, message) == expectedEvents
        }
        expect(layer?.superlayer != nil, message) == shows.last
      }
    }
  }

  func test_reinsertRemovingRenderable_ignoresIsFixed() {
    // Like `test_reinsertRemovingRenderable`, but the renderable is re-inserted with a *fixed* id of the same string.
    // Render identity is the id string only (ignoring isFixed), so the re-inserted item must match the renderable
    // parked in `removingRenderableMap` (keyed by that same string) and cancel its removal, not leave it stranded and
    // create a new one.

    // given: a compose view rendering a node id'd "x" (non-fixed) with a remove transition
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var removalCompletion: (() -> Void)?
    defer { removalCompletion = nil } // breaks the cycle with the transition
    let transition = RenderableTransition(
      insert: RenderableTransition.InsertTransition { renderable, context, completion in
        renderable.setFrame(context.targetFrame)
        completion()
      },
      remove: RenderableTransition.RemoveTransition { _, _, completion in
        removalCompletion = completion
      }
    )

    contentView.setContent {
      ColorNode(.red).id("x").transition(transition)
    }
    contentView.refresh(animated: false)

    // when: remove it
    contentView.setContent {
      Empty()
    }
    contentView.refresh(animated: true)

    // then: with a remove transition, it parks in the removing map under id "x" (non-fixed)
    expect(contentView.test.removingRenderableMap.count) == 1

    // when: re-insert the same string id, but fixed
    contentView.setContent {
      ColorNode(.red).fixedId("x").transition(transition)
    }
    contentView.refresh(animated: true)

    // then: the parked renderable was matched by its string id and revived, despite the isFixed difference
    expect(contentView.test.removingRenderableMap.count) == 0

    removalCompletion?()
  }

  func test_removeTransition_resetsForReuseWithoutImplicitAnimations() throws {
    // given: a view on screen whose reusable node is being removed. its remove callback animates another layer, and
    // the resets of the node and its transition change a sublayer
    let window = TestWindow()
    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    contentView.renderablePool = RenderablePool()
    window.contentView().addSubview(contentView)
    var removalCompletion: (() -> Void)?
    defer { removalCompletion = nil } // breaks the cycle with the transition
    let sublayer = CALayer()
    let transition = RenderableTransition(
      insert: nil,
      remove: RenderableTransition.RemoveTransition(
        animate: { _, _, completion in removalCompletion = completion },
        resetForReuse: { _ in sublayer.borderWidth = 2 }
      )
    )
    var otherLayer: CALayer?
    var showsNode = true
    contentView.setContent {
      ColorNode(.red).onUpdate { renderable, _ in otherLayer = renderable.layer }
      if showsNode {
        ColorNode(.blue)
          .transition(transition)
          .onInsert { renderable, _ in renderable.layer.addSublayer(sublayer) }
          .onRemove { _, _ in
            // without a duration, the animation takes the transaction's, which is zero with implicit animations off
            let animation = CABasicAnimation(keyPath: "shadowRadius")
            animation.fromValue = 1
            otherLayer?.add(animation, forKey: "shadow")
          }
          .onResetForReuse { _ in sublayer.cornerRadius = 3 }
      }
    }
    contentView.refresh(animated: false)
    RunLoop.main.run(until: Date())
    showsNode = false
    contentView.refresh(animated: true)
    let animationDuration = CATransaction.animationDuration()
    expect(CATransaction.disableActions()) == false
    expect(animationDuration) > 0

    // when: the transition completes
    try removalCompletion.unwrap()()

    // then: the resets' changes are set at once
    expect(sublayer.cornerRadius) == 3
    expect(sublayer.borderWidth) == 2
    expect(sublayer.animationKeys()) == nil

    // then: the remove callback's animation plays
    expect(otherLayer?.animationKeys()) == ["shadow"]

    // then: implicit animations are back on
    expect(CATransaction.disableActions()) == false
    expect(CATransaction.animationDuration()) == animationDuration
  }

  func test_insertTransition_viewReleasedBeforeItCompletes_callsOnInsert() throws {
    // given: a compose view whose node is being inserted, with a transition that hasn't completed
    weak var weakContentView: ComposeView?
    var insertionCompletion: (() -> Void)?
    defer { insertionCompletion = nil } // breaks the cycle with the transition
    var didInsertCount = 0
    let transition = RenderableTransition(
      insert: RenderableTransition.InsertTransition { renderable, context, completion in
        renderable.setFrame(context.targetFrame)
        insertionCompletion = completion
      },
      remove: nil
    )
    autoreleasepool {
      let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
      weakContentView = contentView
      contentView.setContent {
        ColorNode(.red)
          .transition(transition)
          .onInsert { _, _ in
            didInsertCount += 1
          }
      }
      contentView.refresh(animated: true)
      expect(didInsertCount) == 0

      // when: the view is released before the insertion completes, at the end of the scope
    }

    // then: the insertion in flight doesn't keep the view
    expect(weakContentView) == nil

    // when: the insertion completes
    try insertionCompletion.unwrap()()

    // then: the insert callback still runs
    expect(didInsertCount) == 1
  }

  func test_removeTransition_viewReleasedBeforeItCompletes_deallocatesTheView() throws {
    // given: a compose view whose node is being removed, with a transition that hasn't completed
    weak var weakContentView: ComposeView?
    var removalCompletion: (() -> Void)?
    defer { removalCompletion = nil } // breaks the cycle with the transition
    var didRemoveCount = 0
    let transition = RenderableTransition(
      insert: nil,
      remove: RenderableTransition.RemoveTransition { _, _, completion in
        removalCompletion = completion
      }
    )
    autoreleasepool {
      let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
      weakContentView = contentView
      contentView.setContent {
        ColorNode(.red)
          .transition(transition)
          .onRemove { _, _ in
            didRemoveCount += 1
          }
      }
      contentView.refresh(animated: false)
      contentView.setContent {
        Empty()
      }
      contentView.refresh(animated: true)
      expect(contentView.test.removingRenderableMap.count) == 1

      // when: the view is released before the removal completes, at the end of the scope
    }

    // then: the removal in flight doesn't keep the view
    expect(weakContentView) == nil

    // when: the removal completes
    try removalCompletion.unwrap()()

    // then: there's no removal left to finish, since the view is gone
    expect(didRemoveCount) == 0
  }
}
