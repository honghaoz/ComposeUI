//
//  ButtonNodeTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 4/6/25.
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

#if canImport(UIKit)
import UIKit.UIGestureRecognizerSubclass
#endif

import ChouTi

import ChouTiTest

@testable import ComposeUI

class ButtonNodeTests: XCTestCase {

  func test_init() throws {
    // then: button nodes can be created with both content closure variants
    _ = ButtonNode(content: { state in ColorNode(.red) }, onTap: {})
    _ = ButtonNode(content: { state, contentView in ColorNode(.red) }, onTap: {})
  }

  func test_id() throws {
    // then: the id is "B"
    expect(ButtonNode(content: { state in ColorNode(.red) }, onTap: {}).id.id) == "B"
  }

  func test_size() throws {
    // then: the default size is zero
    expect(ButtonNode(content: { state in ColorNode(.red) }, onTap: {}).size) == .zero
  }

  func test_layout() throws {
    // given: a layout context
    let context = ComposeNodeLayoutContext(scaleFactor: 1)

    // given: a button node with flexible size content
    do {
      var node = ButtonNode(
        content: { state in
          switch state {
          case .normal:
            ColorNode(.red)
          case .hovered:
            ColorNode(.red)
          case .pressed:
            ColorNode(.red)
          case .selected:
            ColorNode(.red)
          case .disabled:
            ColorNode(.red)
          }
        },
        onTap: {}
      )

      // when: laying out in a 100x100 container
      let sizing = node.layout(containerSize: CGSize(width: 100, height: 100), context: context)

      // then: the sizing and size are flexible
      expect(sizing) == ComposeNodeSizing(width: .flexible, height: .flexible)
      expect(node.size) == CGSize(width: 100, height: 100)
    }

    // given: a button node with fixed size content
    do {
      var node = ButtonNode(
        content: { state in
          switch state {
          case .normal:
            ColorNode(.red).frame(width: 50, height: 20)
          case .hovered:
            ColorNode(.red)
          case .pressed:
            ColorNode(.red)
          case .selected:
            ColorNode(.red)
          case .disabled:
            ColorNode(.red)
          }
        },
        onTap: {}
      )

      // when: laying out in a 100x100 container
      let sizing = node.layout(containerSize: CGSize(width: 100, height: 100), context: context)

      // then: the sizing and size are fixed to the content size
      expect(sizing) == ComposeNodeSizing(width: .fixed(50), height: .fixed(20))
      expect(node.size) == CGSize(width: 50, height: 20)
    }
  }

  func test_renderableItems() throws {
    // given: a laid out button node with platform-specific configurations
    let context = ComposeNodeLayoutContext(scaleFactor: 1)
    var node = ButtonNode(content: { state in ColorNode(.red) }, onTap: {})
    #if canImport(UIKit) && !os(tvOS) && !os(visionOS)
    node = node.hapticFeedbackStyle(.heavy)
    #endif
    #if canImport(AppKit)
    node = node.shouldPerformKeyEquivalent { _ in false }
    #endif
    _ = node.layout(containerSize: CGSize(width: 100, height: 100), context: context)

    // when: visible bounds intersects with the node's frame
    do {
      let visibleBounds = CGRect(x: 0, y: 0, width: 100, height: 50)
      let items = node.renderableItems(in: visibleBounds)

      // then: a single button item is provided with the expected id, frame, and behaviors
      expect(items.count) == 1

      let item = items[0]
      expect(item.id.id) == "B"
      expect(item.frame) == CGRect(x: 0, y: 0, width: 100, height: 100)

      // make
      do {
        let renderable = item.make(RenderableMakeContext(initialFrame: CGRect(x: 1, y: 2, width: 3, height: 4), contentView: nil))
        expect(renderable.view?.frame) == CGRect(x: 1, y: 2, width: 3, height: 4)
      }

      expect(item.willInsert) == nil
      expect(item.didInsert) == nil
      expect(item.willUpdate) == nil

      // update
      do {
        // normal update
        do {
          let contentView = ComposeView()
          let renderable = item.make(RenderableMakeContext(initialFrame: CGRect(x: 1, y: 2, width: 3, height: 4), contentView: contentView))

          let context = RenderableUpdateContext(updateType: .refresh, oldFrame: .zero, newFrame: .zero, previousRenderBounds: .zero, renderBounds: .zero, animationTiming: nil, contentView: contentView, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision.disabled)
          item.update(renderable, context)
          let view = try (renderable.view as? ButtonView).unwrap()
          let viewLookup = DynamicLookup(view)
          expect(viewLookup.property("onTap")) != nil
          expect(viewLookup.property("onDoubleTap")) == nil
          #if canImport(UIKit) && !os(tvOS) && !os(visionOS)
          expect(viewLookup.property("hapticFeedbackStyle")) != nil
          #endif
          #if canImport(AppKit)
          expect(viewLookup.property("shouldPerformKeyEquivalent")) != nil
          #endif
        }

        // conditional update
        do {
          let contentView = ComposeView()
          let renderable = item.make(RenderableMakeContext(initialFrame: CGRect(x: 1, y: 2, width: 3, height: 4), contentView: contentView))

          // when: updating for a scroll
          do {
            let context = RenderableUpdateContext(updateType: .boundsChange, oldFrame: .zero, newFrame: .zero, previousRenderBounds: visibleBounds, renderBounds: visibleBounds.offsetBy(dx: 0, dy: 20), animationTiming: nil, contentView: contentView, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision.disabled)
            item.update(renderable, context)
            let view = try (renderable.view as? ButtonView).unwrap()
            let viewLookup = DynamicLookup(view)

            // then: scrolling does not configure the button
            expect(viewLookup.property("onTap")) == nil
          }

          // when: updating for a viewport resize
          do {
            let context = RenderableUpdateContext(updateType: .boundsChange, oldFrame: .zero, newFrame: .zero, previousRenderBounds: visibleBounds.offsetBy(dx: 0, dy: 20), renderBounds: CGRect(x: 0, y: 20, width: 100, height: 60), animationTiming: nil, contentView: contentView, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision.disabled)
            item.update(renderable, context)
            let view = try (renderable.view as? ButtonView).unwrap()
            let viewLookup = DynamicLookup(view)

            // then: bounds changes do not configure the button
            expect(viewLookup.property("onTap")) == nil
          }
        }
      }

      expect(item.willRemove) == nil
      expect(item.didRemove) == nil
      expect(item.transition) == nil
      expect(item.animationTiming) == nil
    }

    // when: visible bounds does not intersect with the node's frame
    do {
      let visibleBounds = CGRect(x: 0, y: 100, width: 100, height: 100)
      let items = node.renderableItems(in: visibleBounds)

      // then: no items are provided
      expect(items.count) == 0
    }
  }

  func test_update_skipsBoundsChanges() throws {
    // given: a configured button and a replacement configuration
    let frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    let button = ButtonView(frame: frame)
    var action = ""
    button.configure(
      content: { _, _ in
        ColorNode(.red)
      },
      onTap: {
        action = "old tap"
      },
      onDoubleTap: {
        action = "old double tap"
      }
    )
    button.refresh(animated: false)

    let layer = try (button.contentContainerView.layer().sublayers?.first).unwrap()
    var node = ButtonNode(
      content: { _ in
        ColorNode(.blue)
      },
      onTap: {
        action = "new tap"
      }
    )
    .onDoubleTap { action = "new double tap" }
    _ = node.layout(containerSize: frame.size, context: ComposeNodeLayoutContext(scaleFactor: 1))
    let item = try node.renderableItems(in: frame).first.unwrap()
    let renderable = Renderable.view(button)

    for renderBounds in [frame.offsetBy(dx: 0, dy: 20), CGRect(x: 0, y: 0, width: 100, height: 60)] {
      // when: scrolling or resizing without an explicit refresh
      item.update(renderable, RenderableUpdateContext(updateType: .boundsChange, oldFrame: frame, newFrame: frame, previousRenderBounds: frame, renderBounds: renderBounds, animationTiming: nil, contentView: nil, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision.disabled))
      button.setNeedsLayout()
      button.layoutIfNeeded()
      button.onDoubleTap?()

      // then: the existing content and handler remain installed
      expect(layer.backgroundColor) == Color.red.cgColor
      expect(action) == "old double tap"
    }

    // when: explicitly refreshing the configuration
    item.update(renderable, RenderableUpdateContext(updateType: .refresh, oldFrame: frame, newFrame: frame, previousRenderBounds: .zero, renderBounds: .zero, animationTiming: nil, contentView: nil, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision.disabled))
    button.onDoubleTap?()

    // then: the new content and handler replace the prior configuration
    expect(layer.backgroundColor).toEventually(beEqual(to: Color.blue.cgColor))
    expect(action) == "new double tap"
    expect(button.contentContainerView.layer().sublayers?.first) === layer
  }

  func test_boundsChange_preservesPressedContentAndNormalMeasurement() throws {
    // given: a button with separate normal measurement and state-specific appearance
    var text = "Initial"
    var generation = 1
    var tappedGeneration = 0
    var renderedButton: ButtonView?
    var colorLayer: CALayer?
    var textView: BaseTextView?

    let contentView = ComposeView {
      let configuration = generation
      ButtonNode(
        content: { state in
          VStack {
            ColorNode(state == .pressed ? (configuration == 1 ? .blue : .black) : .red)
              .frame(width: .flexible, height: 20)
              .onUpdate { item, _ in colorLayer = item.layer }
            TextNode(text, font: .systemFont(ofSize: 12))
              .frame(width: .flexible, height: state == .pressed ? 50 : 30)
              .onUpdate { item, _ in textView = item.view as? BaseTextView }
          }
        },
        onTap: { tappedGeneration = configuration }
      )
      .onUpdate { item, _ in renderedButton = item.view as? ButtonView }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 240, height: 150)

    contentView.refresh(animated: false)

    expect(textView?.attributedString.string).toEventually(beEqual(to: "Initial"))
    let button = try renderedButton.unwrap()
    let originalLayer = try colorLayer.unwrap()
    let originalTextView = try textView.unwrap()
    expect(button.frame.size) == CGSize(width: 240, height: 50)
    expect(originalLayer.backgroundColor) == Color.red.cgColor
    #if canImport(UIKit)
    var pressState = GestureRecognizer.State.possible
    let recognizer = button.buttonTest.pressGestureRecognizer
    recognizer.override(
      locationInView: { view in CGPoint(x: 10, y: 10) },
      state: { pressState }
    )
    #endif
    #if canImport(AppKit)
    let mouseEventView = button.buttonTest.mouseEventView
    #endif

    // when: a local press changes the button state
    #if canImport(UIKit)
    pressState = .began
    button.buttonTest.press()
    #endif
    #if canImport(AppKit)
    button.buttonTest.handlePress(with: .began)
    #endif

    // then: the actual appearance changes without changing the normal-state measurement
    expect(button.buttonTest.buttonState) == .pressed
    expect(originalLayer.backgroundColor) == Color.blue.cgColor
    expect(originalTextView.frame.height) == 50
    expect(button.frame.height) == 50

    // when: external configuration changes and the parent only resizes
    text = "Updated"
    generation = 2
    contentView.frame.size.width = 120
    contentView.setNeedsLayout()
    contentView.layoutIfNeeded()
    button.setNeedsLayout()
    button.layoutIfNeeded()

    // then: pressed content and interaction identity survive while the frame reflows
    expect(renderedButton) === button
    expect(colorLayer) === originalLayer
    expect(textView) === originalTextView
    expect(button.buttonTest.buttonState) == .pressed
    expect(button.frame.size) == CGSize(width: 120, height: 50)
    expect(originalTextView.frame.size) == CGSize(width: 120, height: 50)
    expect(originalTextView.attributedString.string) == "Initial"
    expect(originalLayer.backgroundColor) == Color.blue.cgColor
    #if canImport(UIKit)
    expect(button.buttonTest.pressGestureRecognizer) === recognizer
    expect(recognizer.state) == .began
    #endif
    #if canImport(AppKit)
    expect(button.buttonTest.mouseEventView) === mouseEventView
    #endif
    let oldTap = try (DynamicLookup(button).property("onTap") as? (() -> Void)).unwrap()
    oldTap()
    expect(tappedGeneration) == 1

    // when: the parent explicitly refreshes with the same button id and size
    contentView.refresh(animated: false)
    button.setNeedsLayout()
    button.layoutIfNeeded()

    // then: refreshed content uses the current local state and preserves the button view
    expect(renderedButton) === button
    expect(button.frame.size) == CGSize(width: 120, height: 50)
    expect(button.buttonTest.buttonState) == .pressed
    expect(originalTextView.attributedString.string) == "Updated"
    expect(originalLayer.backgroundColor) == Color.black.cgColor
    #if canImport(AppKit)
    expect(originalTextView.string) == "Updated"
    #endif
    #if canImport(UIKit)
    expect(originalTextView.attributedText.string) == "Updated"
    #endif

    // when: the local press ends after the parent refresh
    #if canImport(UIKit)
    pressState = .ended
    button.buttonTest.press()
    #endif
    #if canImport(AppKit)
    button.buttonTest.handlePress(with: .ended)
    #endif

    // then: normal appearance is restored and the new tap handler runs
    expect(button.buttonTest.buttonState) == .normal
    expect(originalLayer.backgroundColor) == Color.red.cgColor
    expect(originalTextView.frame.height) == 30
    expect(originalTextView.attributedString.string) == "Updated"
    expect(tappedGeneration) == 2
  }

  func test_refresh_updatesDoubleTapHandler() throws {
    // given: a mounted button with a captured double tap action
    var generation = 1
    var tappedGeneration = 0
    var renderedButton: ButtonView?
    let contentView = ComposeView {
      let configuration = generation
      ButtonNode(content: { _ in ColorNode(configuration == 1 ? .red : .blue) }, onTap: {})
        .onDoubleTap { tappedGeneration = configuration }
        .onUpdate { item, _ in renderedButton = item.view as? ButtonView }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    contentView.refresh(animated: false)
    let button = try renderedButton.unwrap()
    button.setNeedsLayout()
    button.layoutIfNeeded()
    let layer = try (button.contentContainerView.layer().sublayers?.first).unwrap()

    // when: new data is supplied without a refresh and the parent resizes
    generation = 2
    contentView.frame.size.width = 200
    contentView.setNeedsLayout()
    contentView.layoutIfNeeded()
    button.setNeedsLayout()
    button.layoutIfNeeded()
    button.onDoubleTap?()

    // then: content and the existing double tap action are kept
    expect(layer.backgroundColor) == Color.red.cgColor
    expect(tappedGeneration) == 1

    // when: the parent refreshes at the same size
    contentView.refresh(animated: false)
    button.onDoubleTap?()

    // then: content and the double tap action update on the same button
    expect(layer.backgroundColor).toEventually(beEqual(to: Color.blue.cgColor))
    expect(tappedGeneration) == 2
    expect(renderedButton) === button
    expect(button.frame.size) == CGSize(width: 200, height: 50)
  }

  func test_refresh_duringTheDoubleTapWait_keepsTheDoubleTap() throws {
    // given: a mounted button on a manual clock, with a double tap handler, tapped once
    var tapCount = 0
    var doubleTapCount = 0
    var renderedButton: ButtonView?
    let contentView = ComposeView {
      ButtonNode(content: { _ in ColorNode(.red) }, onTap: { tapCount += 1 })
        .onDoubleTap { doubleTapCount += 1 }
        .onUpdate { item, _ in renderedButton = item.view as? ButtonView }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    contentView.refresh(animated: false)
    let button = try renderedButton.unwrap()
    let clock = ManualClock()
    button.buttonTest.scheduler = clock
    button.doubleTapInterval = 0.05
    tap(button)

    // when: the parent refreshes during the wait, which sets the button's handlers again, and the button is tapped again
    contentView.refresh(animated: false)
    tap(button)

    // then: it's a double tap
    expect(doubleTapCount) == 1
    expect(tapCount) == 0

    // when: the button is tapped once, the parent refreshes during the wait, and the time of the wait passes
    tap(button)
    contentView.refresh(animated: false)
    clock.advance(by: 0.15)

    // then: the tap that waited is called
    expect(tapCount) == 1
    expect(doubleTapCount) == 1
  }

  func test_selected_pressedStateDurationAfterTap() throws {
    // given: a compose view with a button that may be selected and keep its pressed state after a tap
    var isSelected = true
    var duration: TimeInterval? = 0.4
    var renderedButton: ButtonView?
    let contentView = ComposeView {
      ButtonNode(content: { _ in ColorNode(.red) }, onTap: {})
        .selected(isSelected)
        .pressedStateDurationAfterTap(duration)
        .onUpdate { item, _ in renderedButton = item.view as? ButtonView }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

    // when: it renders
    contentView.refresh(animated: false)

    // then: the button has the settings
    let button = try renderedButton.unwrap()
    expect(button.isSelected) == true
    expect(button.pressedStateDurationAfterTap) == 0.4

    // when: it renders with other settings
    isSelected = false
    duration = nil
    contentView.refresh(animated: false)

    // then: the same button has them
    expect(renderedButton) === button
    expect(button.isSelected) == false
    expect(button.pressedStateDurationAfterTap) == nil
  }

  func test_pressedStateDelay() throws {
    // given: a compose view with a button whose press may wait before it shows
    var delay: TimeInterval? = 0.1
    var renderedButton: ButtonView?
    let contentView = ComposeView {
      ButtonNode(content: { _ in ColorNode(.red) }, onTap: {})
        .pressedStateDelay(delay)
        .onUpdate { item, _ in renderedButton = item.view as? ButtonView }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

    // when: it renders
    contentView.refresh(animated: false)

    // then: the button has the delay
    let button = try renderedButton.unwrap()
    expect(button.pressedStateDelay) == 0.1

    // when: it renders without a delay
    delay = nil
    contentView.refresh(animated: false)

    // then: the same button has none
    expect(renderedButton) === button
    expect(button.pressedStateDelay) == nil
  }

  func test_disabled() throws {
    // given: a compose view with a selected button that may be disabled
    var isDisabled = true
    var renderedButton: ButtonView?
    let contentView = ComposeView {
      ButtonNode(
        content: { state in
          switch state {
          case .disabled:
            ColorNode(.gray)
          case .selected:
            ColorNode(.green)
          case .normal,
               .hovered,
               .pressed:
            ColorNode(.red)
          }
        },
        onTap: {}
      )
      .selected(true)
      .disabled(isDisabled)
      .onUpdate { item, _ in renderedButton = item.view as? ButtonView }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

    // when: it renders
    contentView.refresh(animated: false)

    // then: the button is disabled, and shows it
    let button = try renderedButton.unwrap()
    expect(button.isEnabled) == false
    expect(renderedColor(of: button)) == Color.gray.cgColor

    // when: it renders enabled, and the button refreshes, as it does next in an app
    isDisabled = false
    contentView.refresh(animated: false)
    button.refresh(animated: false)

    // then: the same button is enabled, and shows its selected state
    expect(renderedButton) === button
    expect(button.isEnabled) == true
    expect(renderedColor(of: button)) == Color.green.cgColor
  }

  func test_disabled_measuresTheDisabledContent() {
    // given: a button whose content has another width when it's selected and when it's disabled
    let context = ComposeNodeLayoutContext(scaleFactor: 1)
    let makeNode = {
      ButtonNode(content: { state in ColorNode(.red).frame(width: state == .disabled ? 60 : (state == .selected ? 80 : 40), height: 20) }, onTap: {})
    }
    let cases: [(name: String, node: ButtonNode, width: CGFloat)] = [
      ("disabled", makeNode().disabled(true), 60),
      ("disabled, then enabled", makeNode().disabled(true).disabled(false), 40),
      ("selected, then disabled", makeNode().selected(true).disabled(true), 60),
      ("disabled, then selected", makeNode().disabled(true).selected(true), 60),
      ("selected and disabled, then enabled", makeNode().selected(true).disabled(true).disabled(false), 80),
    ]
    for testCase in cases {
      // when: it's laid out
      var node = testCase.node
      _ = node.layout(containerSize: CGSize(width: 200, height: 200), context: context)

      // then: it's measured in the state that it rests in
      expect(node.size, testCase.name) == CGSize(width: testCase.width, height: 20)
    }
  }

  func test_selected_measuresTheSelectedContent() {
    // given: a button whose content is wider when it's selected
    let context = ComposeNodeLayoutContext(scaleFactor: 1)
    let makeNode = { ButtonNode(content: { state in ColorNode(.red).frame(width: state == .selected ? 80 : 40, height: 20) }, onTap: {}) }

    // when: it's laid out selected, and selected then deselected
    var selected = makeNode().selected(true)
    _ = selected.layout(containerSize: CGSize(width: 200, height: 200), context: context)
    var deselected = makeNode().selected(true).selected(false)
    _ = deselected.layout(containerSize: CGSize(width: 200, height: 200), context: context)

    // then: it's measured in the state that it rests in
    expect(selected.size) == CGSize(width: 80, height: 20)
    expect(deselected.size) == CGSize(width: 40, height: 20)
  }

  func test_reusedButton_endsThePressedStateKeptAfterATap() throws {
    // given: a reusable button that keeps its pressed state for a minute after a tap, tapped
    var id = "first"
    var renderedButton: ButtonView?
    let contentView = ComposeView {
      let currentID = id
      ButtonNode(content: { state in ColorNode(Self.color(of: currentID, in: state)) }, onTap: {})
        .pressedStateDurationAfterTap(currentID == "first" ? 60 : nil)
        .id(currentID)
        .reuseId("button")
        .onUpdate { item, _ in renderedButton = item.view as? ButtonView }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    contentView.refresh(animated: false)
    let first = try renderedButton.unwrap()
    tap(first)
    expect(renderedColor(of: first)) == Self.color(of: "first", in: .pressed).cgColor

    // when: the parent replaces it with another button from the same pool
    id = "second"
    contentView.refresh(animated: false)

    // then: the new button shows its own content in its normal state
    let second = try renderedButton.unwrap()
    expect(second) === first
    expect(renderedColor(of: second)) == Self.color(of: "second", in: .normal).cgColor
  }

  func test_reusedButton_endsThePressThatWaitsToShow() throws {
    // given: a reusable button on a manual clock, with a press that waits to show
    var id = "first"
    var renderedButton: ButtonView?
    let contentView = ComposeView {
      let currentID = id
      ButtonNode(content: { state in ColorNode(Self.color(of: currentID, in: state)) }, onTap: {})
        .pressedStateDelay(2)
        .id(currentID)
        .reuseId("button")
        .onUpdate { item, _ in renderedButton = item.view as? ButtonView }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    contentView.refresh(animated: false)
    let first = try renderedButton.unwrap()
    let clock = ManualClock()
    first.buttonTest.scheduler = clock
    press(first, [.began])
    expect(clock.hasScheduledWork) == true
    expect(renderedColor(of: first)) == Self.color(of: "first", in: .normal).cgColor

    // when: the parent replaces it with another button from the same pool, and the time of the wait passes
    id = "second"
    contentView.refresh(animated: false)
    clock.advance(by: 2)

    // then: the new button shows its normal state
    let second = try renderedButton.unwrap()
    expect(second) === first
    expect(renderedColor(of: second)) == Self.color(of: "second", in: .normal).cgColor
  }

  func test_reusedButton_endsTheTapThatWaitsForADoubleTap() throws {
    // given: a reusable button on a manual clock, which waits for a double tap, tapped once
    var id = "first"
    var taps: [String] = []
    var renderedButton: ButtonView?
    let contentView = ComposeView {
      let currentID = id
      ButtonNode(content: { state in ColorNode(Self.color(of: currentID, in: state)) }, onTap: { taps.append(currentID) })
        .onDoubleTap {}
        .id(currentID)
        .reuseId("button")
        .onUpdate { item, _ in renderedButton = item.view as? ButtonView }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    contentView.refresh(animated: false)
    let first = try renderedButton.unwrap()
    let clock = ManualClock()
    first.buttonTest.scheduler = clock
    first.doubleTapInterval = 0.05
    tap(first)
    expect(taps) == []
    expect(renderedColor(of: first)) == Self.color(of: "first", in: .normal).cgColor

    // when: the parent replaces it with another button from the same pool while the tap waits
    id = "second"
    contentView.refresh(animated: false)

    // then: the new button shows its own content in its normal state
    let second = try renderedButton.unwrap()
    expect(second) === first
    expect(renderedColor(of: second)) == Self.color(of: "second", in: .normal).cgColor

    // when: the time of the double tap wait passes
    clock.advance(by: 0.15)

    // then: the waiting tap doesn't call the new button's tap handler
    expect(taps) == []
    expect(renderedColor(of: second)) == Self.color(of: "second", in: .normal).cgColor
  }

  func test_doubleTap() {
    // given: a compose view with a button node that has a double tap handler
    var view: ButtonView?
    let contentView = ComposeView {
      ButtonNode(
        content: { state in
          switch state {
          case .normal:
            ColorNode(.red)
          case .hovered:
            ColorNode(.red)
          case .pressed:
            ColorNode(.red)
          case .selected:
            ColorNode(.red)
          case .disabled:
            ColorNode(.red)
          }
        },
        onTap: {}
      )
      .onDoubleTap {}
      .onInsert { renderable, _ in
        view = renderable.view as? ButtonView
      }
    }

    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

    // when: the view is refreshed
    contentView.refresh()

    // then: the button view has the double tap handler set
    expect(try view.unwrap().onDoubleTap) != nil
  }

  // MARK: - Reuse Helpers

  /// The color of a button's content, which differs for each button and state.
  ///
  /// - Parameters:
  ///   - id: The button's id.
  ///   - state: The state that the content shows.
  /// - Returns: The color.
  private static func color(of id: String, in state: ButtonState) -> Color {
    switch (id, state) {
    case ("first", .pressed):
      return .blue
    case ("first", _):
      return .green
    case (_, .pressed):
      return .yellow
    default:
      return .red
    }
  }

  /// The color that a button's content shows.
  ///
  /// - Parameter button: The button view.
  /// - Returns: The color of its content's layer.
  private func renderedColor(of button: ButtonView) -> CGColor? {
    button.contentContainerView.layer().sublayers?.first?.backgroundColor
  }

  /// Taps a button view.
  ///
  /// - Parameter button: The button view.
  private func tap(_ button: ButtonView) {
    press(button, [.began, .ended])
  }

  /// Moves a press on a button view through states.
  ///
  /// - Parameters:
  ///   - button: The button view.
  ///   - states: The press's states, in order.
  private func press(_ button: ButtonView, _ states: [GestureRecognizer.State]) {
    #if canImport(UIKit)
    var pressState = GestureRecognizer.State.possible
    button.buttonTest.pressGestureRecognizer.override(
      locationInView: { _ in CGPoint(x: 10, y: 10) },
      state: { pressState }
    )
    for state in states {
      pressState = state
      button.buttonTest.press()
    }
    #endif
    #if canImport(AppKit)
    states.forEach { button.buttonTest.handlePress(with: $0) }
    #endif
  }
}
