//
//  ButtonView+PressBehaviorTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/13/26.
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTiTest

@testable import ComposeUI

/// Pins what a button does today where the table of `ButtonView_EveryInputTests` doesn't tell: with inputs that follow
/// one another, where a press counts, when the handlers are called and what the content is made for.
final class ButtonView_PressBehaviorTests: XCTestCase {

  // MARK: - Where A Press Counts

  func test_press_nearTheButton() {
    // given: a 100 by 100 button with a press down
    let button = TestButton(.plain)
    button.press(.began)
    #if canImport(UIKit)
    // a touch stays a press up to 70 points off the button, as with a `UIButton`
    let distance: CGFloat = 70
    #endif
    #if canImport(AppKit)
    // a click stays a press on the button only
    let distance: CGFloat = 0
    #endif

    // when: the press moves past the distance that it stays a press for
    button.press(.changed, at: CGPoint(x: 50, y: 100 + distance + 1))

    // then: the button shows its normal state
    expect(button.shownState) == .normal

    // when: the press moves back within the distance
    button.press(.changed, at: CGPoint(x: 50, y: 100 + distance - 1))

    // then: the button shows its pressed state
    expect(button.shownState) == .pressed

    // when: the press is released there
    button.press(.ended, at: CGPoint(x: 50, y: 100 + distance - 1))

    // then: the button is tapped
    expect(button.tapCount) == 1

    // when: another press is released past the distance
    button.press(.began)
    button.press(.ended, at: CGPoint(x: 50, y: 100 + distance + 1))

    // then: the button isn't tapped
    expect(button.tapCount) == 1
    expect(button.shownState) == .normal
  }

  // MARK: - Disabled

  func test_disabled_takesNoInput() {
    var inputs: [(name: String, send: (TestButton) -> Void)] = [
      ("press", {
        $0.press(.began)
        $0.press(.ended)
      }),
      ("double press", {
        for _ in 0 ..< 2 {
          $0.press(.began)
          $0.press(.ended)
        }
      }),
      ("press that moves off the button and back", {
        $0.press(.began)
        $0.press(.changed, at: TestButton.pointOffButton)
        $0.press(.changed)
        $0.press(.ended)
      }),
      ("press that is cancelled", {
        $0.press(.began)
        $0.press(.cancelled)
      }),
    ]
    #if canImport(AppKit)
    inputs += [
      ("pointer", { $0.hover(true) }),
      ("key equivalent", { $0.pressKeyEquivalent() }),
      ("accessibility press", { expect($0.view.accessibilityPerformPress()) == false }),
    ]
    #endif
    for setup in TestButton.Setup.allCases {
      for input in inputs {
        // given: a disabled button
        let button = TestButton(setup)
        button.view.isEnabled = false
        button.view.refresh(animated: false)

        // when: it gets an input
        let outcome = button.outcome { input.send(button) }

        // then: it shows its disabled state all along, and calls no handler
        expect(outcome, "\(setup), \(input.name)") == "disabled"
        expect(button.madeStates, "\(setup), \(input.name)") == [.disabled]
      }
    }
  }

  func test_disabled_endsWhatTheButtonDoes() {
    var phases: [(name: String, setup: TestButton.Setup, enter: (TestButton) -> Void)] = [
      ("press", .plain, { $0.press(.began) }),
      ("press off the button", .plain, {
        $0.press(.began)
        $0.press(.changed, at: TestButton.pointOffButton)
      }),
      ("pressed state kept after a tap", .keepsPressedState, {
        $0.press(.began)
        $0.press(.ended)
      }),
      ("tap that waits for a second press", .doubleTap, {
        $0.press(.began)
        $0.press(.ended)
      }),
      ("second press", .doubleTap, {
        $0.press(.began)
        $0.press(.ended)
        $0.press(.began)
      }),
    ]
    #if canImport(AppKit)
    phases.append(("key equivalent's press", .plain, { $0.pressKeyEquivalent() }))
    #endif
    for phase in phases {
      // given: a button in a phase
      let button = TestButton(phase.setup)
      phase.enter(button)

      // when: the button is disabled
      let outcome = button.outcome {
        button.view.isEnabled = false
        button.view.refresh(animated: false)
      }

      // then: it shows its disabled state, and calls no handler later
      expect(outcome, phase.name) == "disabled"

      // when: the button is enabled, and a press that may still be down is released
      let enabledOutcome = button.outcome {
        button.view.isEnabled = true
        button.view.refresh(animated: false)
        button.press(.ended)
      }

      // then: the release isn't a tap, since its press ended when the button was disabled
      #if canImport(UIKit)
      expect(enabledOutcome, phase.name) == "normal"
      #endif
      #if canImport(AppKit)
      // the pointer is on the button with the release
      expect(enabledOutcome, phase.name) == "hovered"
      #endif

      // when: the button is pressed
      let pressOutcome = button.outcome {
        button.press(.began)
        button.press(.ended)
      }

      // then: it's tapped
      expect(pressOutcome.contains("tap"), phase.name) == true
    }
  }

  func test_disabled_showsOverTheOtherStates() {
    // given: a selected button
    let button = TestButton(.plain)
    button.view.isSelected = true
    button.view.refresh(animated: false)
    expect(button.shownState) == .selected

    // when: it's disabled
    button.view.isEnabled = false

    // then: it shows its disabled state in the next refresh
    expect(button.shownState) == .selected
    button.view.refresh(animated: false)
    expect(button.shownState) == .disabled

    // when: it's enabled
    button.view.isEnabled = true
    button.view.refresh(animated: false)

    // then: it shows its selected state
    expect(button.shownState) == .selected
  }

  func test_disabled_leavesTouchesAndClicksToTheViewBehind() {
    // given: a button in front of another view, in a view
    let button = TestButton(.plain)
    let outerView = View(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
    let viewBehind = View(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
    outerView.addSubview(viewBehind)
    outerView.addSubview(button.view)
    func hitView() -> View? {
      #if canImport(UIKit)
      return outerView.hitTest(CGPoint(x: 50, y: 50), with: nil)
      #endif
      #if canImport(AppKit)
      return outerView.hitTest(CGPoint(x: 50, y: 50))
      #endif
    }
    expect(hitView()?.isDescendant(of: button.view)) == true

    // when: the button is disabled
    button.view.isEnabled = false

    // then: the view behind it is hit instead
    expect(hitView()) === viewBehind

    // when: the button is enabled
    button.view.isEnabled = true

    // then: the button is hit again
    expect(hitView()?.isDescendant(of: button.view)) == true
  }

  #if canImport(AppKit)
  func test_disabled_keepsThePointer() {
    // given: a disabled button
    let button = TestButton(.plain)
    button.view.isEnabled = false
    button.view.refresh(animated: false)

    // when: the pointer moves onto it, and it's enabled
    button.hover(true)
    expect(button.shownState) == .disabled
    button.view.isEnabled = true
    button.view.refresh(animated: false)

    // then: it shows its hovered state
    expect(button.shownState) == .hovered
  }

  func test_disabled_leavesTheKeyEquivalent() {
    // given: a button with a key equivalent, and a key event for it
    let button = TestButton(.plain)
    var askedCount = 0
    button.view.shouldPerformKeyEquivalent = { _ in
      askedCount += 1
      return true
    }
    let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, characters: "a", charactersIgnoringModifiers: "a", isARepeat: false, keyCode: 0) ?? NSEvent()

    // when: the button is disabled, and gets the event
    button.view.isEnabled = false
    let isHandled = button.view.performKeyEquivalent(with: event)

    // then: it leaves the event to other views
    expect(isHandled) == false
    expect(askedCount) == 0

    // given: another button in the disabled one, which takes the key
    let innerButton = TestButton(.plain)
    innerButton.view.shouldPerformKeyEquivalent = { _ in true }
    button.view.addSubview(innerButton.view)

    // when: the disabled button gets the event
    let isHandledInside = button.view.performKeyEquivalent(with: event)

    // then: the button in it doesn't get the event, as it gets no click
    expect(isHandledInside) == false
    expect(innerButton.tapCount) == 0

    // when: the button is enabled, doesn't take the key, and gets the event
    button.view.isEnabled = true
    button.view.shouldPerformKeyEquivalent = nil
    let isHandledByInnerButton = button.view.performKeyEquivalent(with: event)

    // then: the button in it takes the key
    expect(isHandledByInnerButton) == true
    expect(innerButton.tapCount) == 1
  }
  #endif

  // MARK: - Gesture Recognizers

  #if canImport(UIKit) && !os(tvOS)
  func test_gestureOfViewAroundTheButton_takesTheTouch() {
    for state in [GestureRecognizer.State.began, .changed] {
      for isParent in [true, false] {
        for setup in TestButton.Setup.allCases {
          let name = "\(state.rawValue), of the parent: \(isParent), \(setup)"

          // given: a button with a press down, in a view in another view, one of which has a pan
          let button = TestButton(setup)
          let (pan, setPanState) = makePan()
          let parent = UIView()
          let outerView = UIView()
          outerView.addSubview(parent)
          parent.addSubview(button.view)
          (isParent ? parent : outerView).addGestureRecognizer(pan)
          let cancels = GestureCancelRecorder(button.view.buttonTest.pressGestureRecognizer)
          let touch = MockTouch(of: [button.view.buttonTest.pressGestureRecognizer, pan])
          button.view.buttonTest.pressGestureRecognizer.touch = touch
          button.press(.began)

          // when: the press moves, before the pan begins
          button.press(.changed)

          // then: the press goes on
          expect(cancels.count, name) == 0
          expect(button.shownState, name) == .pressed

          // when: the pan takes the touch, and the press moves
          setPanState(state)
          button.press(.changed)

          // then: the button cancels the press
          expect(cancels.count, name) == 1

          // when: the press is cancelled
          let outcome = button.outcome { button.press(.cancelled) }

          // then: the button shows its normal state, and isn't tapped
          expect(outcome, name) == "normal"
          expect(button.tapCount, name) == 0
        }
      }
    }
  }

  func test_gestureOfViewAroundTheButton_takesTheTouchJustBeforeTheRelease() {
    for setup in [TestButton.Setup.plain, .doubleTap] {
      // given: a button with a press down, on a view with a pan
      let button = TestButton(setup)
      let (pan, setPanState) = makePan()
      let parent = UIView()
      parent.addSubview(button.view)
      parent.addGestureRecognizer(pan)
      let touch = MockTouch(of: [pan])
      button.view.buttonTest.pressGestureRecognizer.touch = touch
      button.press(.began)

      // when: the pan takes the touch, and the press is released without a move in between
      setPanState(.changed)
      let outcome = button.outcome { button.press(.ended) }

      // then: the button isn't tapped
      expect(outcome, "\(setup)") == "normal"
    }

    // given: a button with the second press of a double tap down, on a view with a pan
    let button = TestButton(.doubleTap)
    let (pan, setPanState) = makePan()
    let parent = UIView()
    parent.addSubview(button.view)
    parent.addGestureRecognizer(pan)
    button.press(.began)
    button.press(.ended)
    let touch = MockTouch(of: [pan])
    button.view.buttonTest.pressGestureRecognizer.touch = touch
    button.press(.began)

    // when: the pan takes the touch, and the press is released
    setPanState(.changed)
    let outcome = button.outcome { button.press(.ended) }

    // then: the first press is a tap, as when a second press is cancelled
    expect(outcome) == "normal, tap"
    expect(button.doubleTapCount) == 0
  }

  func test_gesture_thatLeavesTheButtonItsTouch() {
    let cases: [(name: String, state: GestureRecognizer.State, cancelsTouches: Bool, hasTouch: Bool, isOfButton: Bool)] = [
      ("pan that doesn't cancel touches", .changed, false, true, false),
      ("pan that hasn't begun", .possible, true, true, false),
      ("pan that ended", .ended, true, true, false),
      ("pan that failed", .failed, true, true, false),
      ("pan of another finger", .changed, true, false, false),
      ("pan of the button", .changed, true, true, true),
    ]
    for testCase in cases {
      // given: a button with a press down, and a pan
      let button = TestButton(.plain)
      let parent = UIView()
      parent.addSubview(button.view)
      let (pan, setPanState) = makePan()
      pan.cancelsTouchesInView = testCase.cancelsTouches
      (testCase.isOfButton ? button.view : parent).addGestureRecognizer(pan)
      let touch = MockTouch(of: testCase.hasTouch ? [pan] : [])
      button.view.buttonTest.pressGestureRecognizer.touch = touch
      let cancels = GestureCancelRecorder(button.view.buttonTest.pressGestureRecognizer)
      button.press(.began)

      // when: the pan is in the state, and the press moves and is released
      setPanState(testCase.state)
      button.press(.changed)
      button.press(.ended)

      // then: the button is tapped
      expect(cancels.count, testCase.name) == 0
      expect(button.tapCount, testCase.name) == 1
    }
  }

  func test_gesture_pressOfAButtonAroundTheButton() {
    // given: a button in another button, such as one in a row that is a button too, with the same touch down on both
    let outerButton = TestButton(.plain)
    let button = TestButton(.plain)
    outerButton.view.addSubview(button.view)
    let cancels = GestureCancelRecorder(button.view.buttonTest.pressGestureRecognizer)
    let touch = MockTouch(of: [outerButton.view.buttonTest.pressGestureRecognizer, button.view.buttonTest.pressGestureRecognizer])
    button.view.buttonTest.pressGestureRecognizer.touch = touch
    outerButton.press(.began)
    button.press(.began)

    // when: the touch moves a little, and is released
    outerButton.press(.changed)
    button.press(.changed)
    button.press(.ended)

    // then: the button is tapped, since the outer button's press doesn't take the touch
    expect(cancels.count) == 0
    expect(button.tapCount) == 1
  }

  func test_gestureOfViewAroundTheButton_takesTheTouchBeforeThePressShows() {
    // given: a button with a press that waits to show, on a view with a pan
    let button = TestButton(.plain, pressedStateDelay: 2)
    let (pan, setPanState) = makePan()
    let parent = UIView()
    parent.addSubview(button.view)
    parent.addGestureRecognizer(pan)
    let touch = MockTouch(of: [pan])
    button.view.buttonTest.pressGestureRecognizer.touch = touch
    let cancels = GestureCancelRecorder(button.view.buttonTest.pressGestureRecognizer)
    button.press(.began)

    // when: the pan takes the touch, and the wait ends before the press moves
    setPanState(.changed)
    button.clock.advance(by: 2)

    // then: the button cancels the press instead of showing it
    expect(cancels.count) == 1
    expect(button.madeStates) == []
  }

  func test_pressGestureRecognizer_touch() {
    // given: a button's press gesture recognizer
    let pressGestureRecognizer = ButtonPressGestureRecognizer()
    let touch = UITouch()
    let otherTouch = UITouch()

    // when: a finger goes down, and then another one
    pressGestureRecognizer.touchesBegan([touch], with: UIEvent())
    pressGestureRecognizer.touchesBegan([otherTouch], with: UIEvent())

    // then: the press has the touch of the first finger
    expect(pressGestureRecognizer.touch) === touch

    // when: the gesture ends, and UIKit resets the gesture recognizer for the next one
    pressGestureRecognizer.reset()

    // then: the press has no touch
    expect(pressGestureRecognizer.touch) == nil
  }

  /// Makes a pan gesture recognizer with a state that the test sets.
  ///
  /// - Returns: The gesture recognizer, and the block that sets its state.
  private func makePan() -> (pan: UIPanGestureRecognizer, setState: (GestureRecognizer.State) -> Void) {
    let pan = UIPanGestureRecognizer()
    var state = GestureRecognizer.State.possible
    pan.override(locationInView: { _ in .zero }, state: { state })
    return (pan, { state = $0 })
  }

  func test_gestureRecognizer_ofViewAroundTheButton() {
    func tap(taps: Int = 1, touches: Int = 1) -> UITapGestureRecognizer {
      let recognizer = UITapGestureRecognizer()
      recognizer.numberOfTapsRequired = taps
      recognizer.numberOfTouchesRequired = touches
      return recognizer
    }

    // given: a button in a view in another view, next to a sibling, with a view in it
    let button = TestButton(.plain)
    let outerView = UIView()
    let parent = UIView()
    let sibling = UIView()
    let innerView = UIView()
    outerView.addSubview(parent)
    parent.addSubview(button.view)
    parent.addSubview(sibling)
    button.view.addSubview(innerView)

    let cases: [(name: String, recognizer: UIGestureRecognizer, view: UIView?, isAllowed: Bool)] = [
      ("tap of the parent", tap(), parent, false),
      ("tap of a view further out", tap(), outerView, false),
      ("double tap of the parent", tap(taps: 2), parent, true),
      ("two-finger tap of the parent", tap(touches: 2), parent, true),
      ("long press of the parent", UILongPressGestureRecognizer(), parent, true),
      ("pan of the parent", UIPanGestureRecognizer(), parent, true),
      ("tap of the button", tap(), button.view, true),
      ("tap of a view in the button", tap(), innerView, true),
      ("tap of a sibling", tap(), sibling, true),
      ("tap of no view", tap(), nil, true),
    ]
    for testCase in cases {
      testCase.view?.addGestureRecognizer(testCase.recognizer)

      // when: UIKit asks whether the gesture recognizer can recognize along with the button's press
      let press = button.view.buttonTest.pressGestureRecognizer
      let isAllowed = press.delegate?.gestureRecognizer?(press, shouldRecognizeSimultaneouslyWith: testCase.recognizer)

      // then: only a single tap of a view around the button can't, since the tap is the button's
      expect(isAllowed, testCase.name) == testCase.isAllowed
    }

    // given: another gesture recognizer with the button as its delegate, and a tap of the parent
    let otherRecognizer = UIPanGestureRecognizer()
    otherRecognizer.delegate = button.view
    let parentTap = tap()
    parent.addGestureRecognizer(parentTap)

    // when: UIKit asks whether the tap can recognize along with that gesture recognizer
    let isAllowed = otherRecognizer.delegate?.gestureRecognizer?(otherRecognizer, shouldRecognizeSimultaneouslyWith: parentTap)

    // then: it can, since only the button's press blocks a tap
    expect(isAllowed) == true
  }
  #endif

  // MARK: - Scroll View

  #if canImport(UIKit)
  func test_press_onAScrollingScrollView() {
    for isDragging in [true, false] {
      // given: a button on a scroll view that is dragged, or that slows down
      let button = TestButton(.plain)
      let scrollView = MockScrollView()
      scrollView.addSubview(button.view)
      scrollView.mockIsDragging = isDragging
      scrollView.mockIsDecelerating = !isDragging
      let cancels = GestureCancelRecorder(button.view.buttonTest.pressGestureRecognizer)

      // when: a press goes down on the button
      button.press(.began)

      // then: the button cancels the press, and doesn't show its pressed state
      expect(cancels.count, "dragged: \(isDragging)") == 1
      expect(button.shownState, "dragged: \(isDragging)") == .normal

      // when: the press is cancelled
      let outcome = button.outcome { button.press(.cancelled) }

      // then: nothing is called
      expect(outcome, "dragged: \(isDragging)") == "normal"
    }
  }

  func test_press_movesWhileItsScrollViewScrolls() {
    // given: a button on a scroll view, with a press down
    let button = TestButton(.plain)
    let scrollView = MockScrollView()
    scrollView.addSubview(button.view)
    let cancels = GestureCancelRecorder(button.view.buttonTest.pressGestureRecognizer)
    button.press(.began)
    expect(cancels.count) == 0

    // when: the scroll view begins to drag, and the press moves
    scrollView.mockIsDragging = true
    button.press(.changed)

    // then: the button cancels the press, and shows its pressed state until the press is cancelled
    expect(cancels.count) == 1
    expect(button.shownState) == .pressed

    // when: the press is cancelled
    let outcome = button.outcome { button.press(.cancelled) }

    // then: the button shows its normal state, and nothing is called
    expect(outcome) == "normal"
  }

  func test_pressThatWaitsToShow_movesWhileItsScrollViewScrolls() {
    // given: a button on a scroll view, with a press that waits to show
    let button = TestButton(.plain, pressedStateDelay: 2)
    let scrollView = MockScrollView()
    scrollView.addSubview(button.view)
    let cancels = GestureCancelRecorder(button.view.buttonTest.pressGestureRecognizer)
    button.press(.began)
    button.clock.advance(by: 1)

    // when: the scroll view begins to drag, and the press moves
    scrollView.mockIsDragging = true
    button.press(.changed)

    // then: the button cancels the press
    expect(cancels.count) == 1

    // when: the press is cancelled
    let outcome = button.outcome { button.press(.cancelled) }

    // then: the button never showed the press, and nothing is called
    expect(outcome) == "normal"
    expect(button.madeStates) == []
  }

  func test_pressThatWaitsToShow_delayEndsWhileItsScrollViewScrolls() {
    // given: a button on a scroll view that begins to drag while a press waits to show
    let button = TestButton(.plain, pressedStateDelay: 2)
    let scrollView = MockScrollView()
    scrollView.addSubview(button.view)
    let cancels = GestureCancelRecorder(button.view.buttonTest.pressGestureRecognizer)
    button.press(.began)
    scrollView.mockIsDragging = true

    // when: the delay ends before the press moves
    button.clock.advance(by: 2)

    // then: the button cancels the press
    expect(cancels.count) == 1

    // when: the press is cancelled
    let outcome = button.outcome { button.press(.cancelled) }

    // then: the button never showed the press, and nothing is called
    expect(outcome) == "normal"
    expect(button.madeStates) == []
  }
  #endif

  // MARK: - Handlers And Content

  func test_handlers_areCalledAfterTheStateChanges() {
    let shownStateAtTap: [TestButton.Setup: ButtonState] = [
      .plain: .normal,
      .keepsPressedState: .pressed,
      .doubleTap: .normal,
      .doubleTapAndKeepsPressedState: .pressed,
    ]
    for setup in TestButton.Setup.allCases {
      // given: a button
      let button = TestButton(setup)

      // when: it's tapped, and every wait ends
      button.press(.began)
      button.press(.ended)
      button.clock.advance(by: 100)

      // then: when the tap handler was called, the button already showed the state that follows the tap
      expect(button.tapCount, "\(setup)") == 1
      expect(button.shownStatesAtHandlers, "\(setup)") == [shownStateAtTap[setup]]
    }

    // given: a button with a double tap handler
    let button = TestButton(.doubleTap)

    // when: it's tapped twice
    button.press(.began)
    button.press(.ended)
    button.press(.began)
    button.press(.ended)

    // then: when the double tap handler was called, the button already showed its normal state
    expect(button.doubleTapCount) == 1
    expect(button.shownStatesAtHandlers) == [.normal]

    #if canImport(AppKit)
    // given: a button
    let keyButton = TestButton(.plain)

    // when: a key equivalent presses it
    keyButton.pressKeyEquivalent()

    // then: when the tap handler was called, the button already showed its pressed state
    expect(keyButton.shownStatesAtHandlers) == [.pressed]
    #endif
  }

  func test_content_isMadeOnceForEachChangeOfTheShownState() {
    for setup in TestButton.Setup.allCases {
      // given: a button
      let button = TestButton(setup)

      // when: it's tapped, and every wait ends
      button.press(.began)
      button.press(.ended)
      button.clock.advance(by: 100)

      // then: the content was made for the pressed state and for the normal state, once each
      expect(button.madeStates, "\(setup)") == [.pressed, .normal]
    }

    // a second press shows nothing new on a button that still shows the pressed state of the first one
    let madeStates: [TestButton.Setup: [ButtonState]] = [
      .plain: [.pressed, .normal, .pressed, .normal],
      .keepsPressedState: [.pressed, .normal],
      .doubleTap: [.pressed, .normal, .pressed, .normal],
      .doubleTapAndKeepsPressedState: [.pressed, .normal],
    ]
    for setup in TestButton.Setup.allCases {
      // given: a button
      let button = TestButton(setup)

      // when: it's tapped twice, a second apart, and every wait ends
      button.press(.began)
      button.press(.ended)
      button.clock.advance(by: 1)
      button.press(.began)
      button.press(.ended)
      button.clock.advance(by: 100)

      // then: the content was made once for each change of the state that the button shows
      expect(button.madeStates, "\(setup)") == madeStates[setup]
    }
  }

  // MARK: - More Than One Input

  func test_viewReusedDuringAPress_theReleaseTapsNothing() {
    // given: a button with a press down, whose view starts showing another button, with its own tap handler
    let button = TestButton(.plain)
    button.press(.began)
    var newButtonTapCount = 0
    button.view.resetInput()
    button.view.configure(content: { _, _ in Empty() }, onTap: { newButtonTapCount += 1 })
    button.view.refresh(animated: false)

    // when: the press is released
    button.press(.ended)

    // then: nothing is called, since the press began on the button before it
    expect(newButtonTapCount) == 0
    expect(button.tapCount) == 0

    // when: the new button is tapped
    button.press(.began)
    button.press(.ended)

    // then: its tap handler is called
    expect(newButtonTapCount) == 1
    expect(button.tapCount) == 0
  }

  func test_pressBeginsAgainDuringAPress_isAFirstPress() {
    // given: a button with a double tap handler, and a press that went down a second ago
    let button = TestButton(.doubleTap)
    button.press(.began)
    button.clock.advance(by: 1)

    // when: the press begins again without having ended, and is released
    button.press(.began)
    let outcome = button.outcome { button.press(.ended) }

    // then: it's a tap, not a double tap, which waits for a second press from when the press began again
    expect(outcome) == "normal | +3s tap"

    // when: a press begins twice without having ended, and is cancelled
    button.press(.began)
    button.press(.began)
    let cancelOutcome = button.outcome { button.press(.cancelled) }

    // then: nothing is called, since no tap came before it
    expect(cancelOutcome) == "normal"
  }

  func test_secondPressBeginsAgain_staysASecondPress() {
    // given: a button with a double tap handler, tapped once, with a second press down
    let button = TestButton(.doubleTap)
    button.press(.began)
    button.press(.ended)
    button.press(.began)

    // when: the second press begins again without having ended
    button.press(.began)

    // then: no wait runs, since it stays a second press
    expect(button.clock.hasScheduledWork) == false

    // when: the press is released
    let outcome = button.outcome { button.press(.ended) }

    // then: the double tap handler is called
    expect(outcome) == "normal, double tap"
  }

  func test_secondPress_thatFails_callsTheFirstTap() {
    let failures: [(name: String, fail: (TestButton) -> Void)] = [
      ("released off the button", { $0.press(.ended, at: TestButton.pointOffButton) }),
      ("cancelled", { $0.press(.cancelled) }),
      ("failed", { $0.press(.failed) }),
    ]
    for failure in failures {
      // given: a button with a double tap handler, tapped once, with a second press down during the wait
      let button = TestButton(.doubleTap)
      button.press(.began)
      button.press(.ended)
      button.clock.advance(by: 1)
      button.press(.began)

      // when: the second press fails
      let outcome = button.outcome { failure.fail(button) }

      // then: the tap handler is called at once, for the first press, with the button in its normal state, and the
      // double tap handler isn't called
      expect(outcome, failure.name) == "normal, tap"
      expect(button.tapCount, failure.name) == 1
      expect(button.doubleTapCount, failure.name) == 0
      expect(button.shownStatesAtHandlers, failure.name) == [.normal]

      // when: the button is tapped again
      button.press(.began)
      let nextOutcome = button.outcome { button.press(.ended) }

      // then: the tap waits for a second press, as a first tap does
      expect(nextOutcome, failure.name) == "normal | +3s tap"
    }
  }

  func test_doubleTapHandler_removedDuringTheFirstPress() {
    // given: a button with a double tap handler and a press down
    let button = TestButton(.doubleTap)
    button.press(.began)

    // when: the handler is removed, and the press is released during the wait for a second press
    button.view.onDoubleTap = nil
    let outcome = button.outcome { button.press(.ended) }

    // then: the tap handler is called at once
    expect(outcome) == "normal, tap"
  }

  func test_doubleTapHandler_removedDuringTheWait() {
    // given: a button whose tap waits for a second press
    let button = TestButton(.doubleTap)
    button.press(.began)
    button.press(.ended)
    button.clock.advance(by: 1)

    // when: the handler is removed, and a second press goes down and stays down past the time of the wait
    button.view.onDoubleTap = nil
    let outcome = button.outcome { button.press(.began) }

    // then: the tap that waited isn't called, and the button goes on showing the press
    expect(outcome) == "pressed"

    // when: the press is released
    let releaseOutcome = button.outcome { button.press(.ended) }

    // then: the release is the only tap
    expect(releaseOutcome) == "normal, tap"
    expect(button.tapCount) == 1
  }

  func test_doubleTapHandler_removedDuringTheSecondPress() {
    // given: a button with a double tap handler and a second press down
    let button = TestButton(.doubleTap)
    button.press(.began)
    button.press(.ended)
    button.press(.began)

    // when: the handler is removed, and the press is released
    button.view.onDoubleTap = nil
    let outcome = button.outcome { button.press(.ended) }

    // then: the tap handler is called once
    expect(outcome) == "normal, tap"
  }

  func test_doubleTapHandler_setDuringAPress() {
    // given: a button without a double tap handler, with a press down
    let button = TestButton(.plain)
    button.press(.began)

    // when: a double tap handler is set, and the press is released
    button.view.onDoubleTap = {}
    let outcome = button.outcome { button.press(.ended) }

    // then: the tap handler is called at once, since no wait for a second press began with the press
    expect(outcome) == "normal, tap"
  }

  func test_pressedStateDuration_setWhileTheButtonTellsADoubleTap() {
    // given: a button with a double tap handler and a first press down
    let button = TestButton(.doubleTap)
    button.press(.began)

    // when: the button starts to keep its pressed state after a tap, and the press is released during the wait for a
    // second press
    button.view.pressedStateDurationAfterTap = 5
    let outcome = button.outcome { button.press(.ended) }

    // then: the tap handler is called at once, and the button keeps its pressed state
    expect(outcome) == "pressed, tap | +5s normal"

    // given: a button whose tap waits for a second press
    let waitingButton = TestButton(.doubleTap)
    waitingButton.press(.began)
    waitingButton.press(.ended)

    // when: the button starts to keep its pressed state after a tap, and the wait ends
    waitingButton.view.pressedStateDurationAfterTap = 5
    let waitingOutcome = waitingButton.outcome {}

    // then: the tap that waited is called when the wait ends, and the button keeps its pressed state from then
    expect(waitingOutcome) == "normal | +3s pressed, tap | +8s normal"

    // given: a button with a second press down
    let secondPressButton = TestButton(.doubleTap)
    secondPressButton.press(.began)
    secondPressButton.press(.ended)
    secondPressButton.press(.began)

    // when: the button starts to keep its pressed state after a tap, and the press is released
    secondPressButton.view.pressedStateDurationAfterTap = 5
    let secondPressOutcome = secondPressButton.outcome { secondPressButton.press(.ended) }

    // then: the release is a tap, not a double tap
    expect(secondPressOutcome) == "pressed, tap | +5s normal"
  }

  func test_pressedStateDuration_setDuringTheWait_thenASecondPress() {
    // given: a button whose tap waits for a second press
    let button = TestButton(.doubleTap)
    button.press(.began)
    button.press(.ended)
    button.clock.advance(by: 1)

    // when: the button starts to keep its pressed state after a tap, and a second press goes down and stays down past
    // the time of the wait
    button.view.pressedStateDurationAfterTap = 5
    let outcome = button.outcome { button.press(.began) }

    // then: the tap that waited isn't called, and the button goes on showing the press
    expect(outcome) == "pressed"

    // when: the press is released
    let releaseOutcome = button.outcome { button.press(.ended) }

    // then: the release is the only tap, and the button keeps its pressed state after it
    expect(releaseOutcome) == "pressed, tap | +5s normal"
    expect(button.tapCount) == 1
  }

  func test_pressedStateDuration_removedDuringAPress() {
    // given: a button with a double tap handler, which keeps its pressed state after a tap, with a press down
    let button = TestButton(.doubleTapAndKeepsPressedState)
    button.press(.began)

    // when: the button stops keeping its pressed state after a tap, and the press is released
    button.view.pressedStateDurationAfterTap = nil
    let outcome = button.outcome { button.press(.ended) }

    // then: the tap handler is called at once, since no wait for a second press began with the press
    expect(outcome) == "normal, tap"
  }

  func test_pressedStateDuration_removedWhileTheButtonKeepsItsPressedState_theNextTapEndsIt() {
    // given: a tapped button that keeps its pressed state
    let button = TestButton(.keepsPressedState)
    button.press(.began)
    button.press(.ended)
    expect(button.shownState) == .pressed

    // when: the button stops keeping its pressed state after a tap, and is tapped again
    button.view.pressedStateDurationAfterTap = nil
    button.press(.began)
    let outcome = button.outcome { button.press(.ended) }

    // then: the pressed state kept by the first tap ends with the second one
    expect(outcome) == "normal, tap"

    #if canImport(AppKit)
    // given: another tapped button that keeps its pressed state
    let otherButton = TestButton(.keepsPressedState)
    otherButton.press(.began)
    otherButton.press(.ended)

    // when: the button stops keeping its pressed state after a tap, and an assistive press taps it without a press
    otherButton.view.pressedStateDurationAfterTap = nil
    let otherOutcome = otherButton.outcome { _ = otherButton.view.accessibilityPerformPress() }

    // then: the pressed state kept by the first tap ends with the second one
    expect(otherOutcome) == "normal, tap"
    #endif
  }

  func test_pressThatEnded_leavesTheButtonAsNew() {
    typealias Steps = (name: String, run: (TestButton) -> Void)
    func tap(_ button: TestButton) {
      button.press(.began)
      button.press(.ended)
    }

    let endings: [Steps] = [
      ("a press was cancelled", { button in
        button.press(.began)
        button.clock.advance(by: 1)
        button.press(.cancelled)
      }),
      ("a press was released off the button", { button in
        button.press(.began)
        button.clock.advance(by: 1)
        button.press(.ended, at: TestButton.pointOffButton)
      }),
      ("the view was reused during a press", { button in
        button.press(.began)
        button.clock.advance(by: 1)
        button.reuseView()
      }),
      ("a tap, and its waits ended", { button in
        tap(button)
        button.clock.advance(by: 100)
      }),
    ]
    // what leaves the wait for a second press behind, on a button with a double tap handler
    let doubleTapEndings: [Steps] = [
      ("a double tap", { button in
        tap(button)
        button.clock.advance(by: 1)
        tap(button)
      }),
      ("a second press was cancelled", { button in
        tap(button)
        button.clock.advance(by: 1)
        button.press(.began)
        button.press(.cancelled)
      }),
      ("the view was reused while a tap waited", { button in
        tap(button)
        button.clock.advance(by: 1)
        button.reuseView()
      }),
    ]
    // what leaves the pressed state kept after a tap behind, on a button that keeps it
    let keptPressedStateEndings: [Steps] = [
      ("a press during the kept pressed state was cancelled", { button in
        tap(button)
        button.clock.advance(by: 1)
        button.press(.began)
        button.press(.cancelled)
      }),
      ("the view was reused during the kept pressed state", { button in
        tap(button)
        button.clock.advance(by: 1)
        button.reuseView()
      }),
    ]
    let nextInputs: [(name: String, send: (TestButton) -> Void)] = [
      ("nothing", { _ in }),
      ("a press goes down", { $0.press(.began) }),
      ("a tap", tap),
      ("a release", { $0.press(.ended) }),
    ]

    let cases: [(setup: TestButton.Setup, endings: [Steps])] = [
      (.doubleTap, endings + doubleTapEndings),
      (.keepsPressedState, endings + keptPressedStateEndings),
    ]
    for (setup, endings) in cases {
      for ending in endings {
        for nextInput in nextInputs {
          // given: a button whose press ended, and a new button
          let button = TestButton(setup)
          ending.run(button)
          let newButton = TestButton(setup)

          // when: the same input comes to both
          let outcome = button.outcome { nextInput.send(button) }
          let newOutcome = newButton.outcome { nextInput.send(newButton) }

          // then: they do the same
          expect(outcome, "\(nextInput.name) after \(ending.name), \(setup)") == newOutcome
        }
      }
    }
  }

  func test_reuseAndSelection_showAtTheNextRefresh() {
    // given: a button with a press down
    let button = TestButton(.plain)
    button.press(.began)

    // when: its view starts showing another button
    button.view.resetInput()

    // then: the content isn't made again before the view refreshes for the other button
    expect(button.madeStates) == [.pressed]
    expect(button.shownState) == .pressed

    // when: the view refreshes
    button.view.refresh(animated: false)

    // then: the button shows its normal state
    expect(button.shownState) == .normal

    // when: the button is selected
    button.view.isSelected = true

    // then: the content isn't made again before the view refreshes
    expect(button.madeStates) == [.pressed, .normal]
    expect(button.shownState) == .normal

    // when: the view refreshes
    button.view.refresh(animated: false)

    // then: the button shows its selected state
    expect(button.shownState) == .selected
  }

  func test_buttonReleasedDuringAWait() {
    for setup in [TestButton.Setup.keepsPressedState, .doubleTap] {
      // given: a tapped button that keeps its pressed state, or whose tap waits for a second press, and is released
      var tapCount = 0
      var clock: ManualClock?
      weak var view: ButtonView?
      autoreleasepool {
        let button = TestButton(setup, onTap: { tapCount += 1 })
        button.press(.began)
        button.press(.ended)
        clock = button.clock
        view = button.view
      }
      let tapCountBefore = tapCount
      expect(view, "\(setup)") == nil

      // when: the wait ends
      clock?.advance(by: 100)

      // then: nothing is called
      expect(tapCount, "\(setup)") == tapCountBefore
    }
  }

  // MARK: - Scheduler

  func test_doubleTapWait_thatEndsInAPhaseWithoutOne_asserts() {
    // given: a button with a double tap handler, on a scheduler that runs work also after it's cancelled, which a
    // scheduler mustn't
    var messages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in messages.append(message) }
    defer { Assert.resetTestAssertionFailureHandler() }
    let button = TestButton(.doubleTap)
    button.view.buttonTest.scheduler = CancelIgnoringScheduler(clock: button.clock)

    // when: a press is cancelled, and the wait that it started ends all the same
    button.press(.began)
    button.press(.cancelled)
    button.clock.advance(by: 3)

    // then: the button asserts, and does nothing
    expect(messages) == ["the wait for a second press ended without a press"]
    expect(button.tapCount) == 0
    expect(button.shownState) == .normal

    // when: a second press is down, and the wait that it ended ends all the same
    messages = []
    button.press(.began)
    button.press(.ended)
    button.press(.began)
    button.clock.advance(by: 3)

    // then: the button asserts
    expect(messages) == ["the wait for a second press ended during a press that isn't a first one"]

    // when: the press is released
    button.press(.ended)

    // then: it's a double tap, since the press stayed a second press
    expect(button.tapCount) == 0
    expect(button.doubleTapCount) == 1
  }

  // MARK: - Pointer

  #if canImport(AppKit)
  func test_pointer_duringAPress() {
    // given: a button under the pointer, with a press down
    let button = TestButton(.plain)
    button.hover(true)
    button.press(.began)
    expect(button.shownState) == .pressed

    // when: the pointer moves off the button, with the press still down on it
    button.hover(false)

    // then: the button shows its pressed state
    expect(button.shownState) == .pressed

    // when: the press moves off the button
    button.press(.changed, at: TestButton.pointOffButton)

    // then: the button shows its normal state
    expect(button.shownState) == .normal

    // when: the pointer moves onto the button, with the press still down off it
    button.hover(true)

    // then: the button goes on showing its normal state, not its hovered one, since the press is down
    expect(button.shownState) == .normal

    // when: the press moves onto the button, and is released
    button.press(.changed)
    button.press(.ended)

    // then: the button is tapped, and shows its hovered state
    expect(button.tapCount) == 1
    expect(button.shownState) == .hovered

    // when: the pointer moves off the button
    button.hover(false)

    // then: the button shows its normal state, and its content was made once for each change
    expect(button.shownState) == .normal
    expect(button.madeStates) == [.hovered, .pressed, .normal, .pressed, .hovered, .normal]
  }

  func test_pointer_pressMovesOffTheButtonAndBack_showsNoHoveredState() {
    // the button is told of the pointer apart from the press, so a change of the pointer comes before or after the
    // press's move, on the way off the button and on the way back
    for pointerLeavesFirst in [true, false] {
      for pointerComesBackFirst in [true, false] {
        // given: a button under the pointer, with a press down
        let button = TestButton(.plain)
        button.hover(true)
        button.press(.began)
        let leave = [{ button.hover(false) }, { button.press(.changed, at: TestButton.pointOffButton) }]
        let comeBack = [{ button.hover(true) }, { button.press(.changed) }]
        let name = "the pointer leaves first: \(pointerLeavesFirst), comes back first: \(pointerComesBackFirst)"

        // when: the press and the pointer move off the button
        (pointerLeavesFirst ? leave : leave.reversed()).forEach { $0() }

        // then: the button shows its normal state
        expect(button.shownState, name) == .normal

        // when: they move back onto it
        (pointerComesBackFirst ? comeBack : comeBack.reversed()).forEach { $0() }

        // then: the button shows its pressed state, without its hovered state in between
        expect(button.shownState, name) == .pressed
        expect(button.madeStates, name) == [.hovered, .pressed, .normal, .pressed]
      }
    }
  }

  func test_pointer_pressMovesOffAButtonUnderThePointer() {
    // given: a button under the pointer, with a press down
    let button = TestButton(.plain)
    button.hover(true)
    button.press(.began)

    // when: the press moves off the button, before the pointer is told to have left it
    button.press(.changed, at: TestButton.pointOffButton)

    // then: the button shows its normal state, not its hovered one
    expect(button.shownState) == .normal

    // when: the press is released off the button
    button.press(.ended, at: TestButton.pointOffButton)

    // then: the button shows its normal state, not its hovered one, since the pointer left the button with the press
    expect(button.shownState) == .normal

    // when: the pointer is told to have left the button, as AppKit tells it once the press is released
    button.hover(false)

    // then: the button still shows its normal state, and made its content once for each change
    expect(button.shownState) == .normal
    expect(button.madeStates) == [.hovered, .pressed, .normal]

    // when: the pointer moves back onto the button
    button.hover(true)

    // then: the button shows its hovered state
    expect(button.shownState) == .hovered
  }

  func test_pointer_pressIsReleasedOffTheButton_withoutAMove() {
    // given: a button under the pointer, with a press down
    let button = TestButton(.plain)
    button.hover(true)
    button.press(.began)

    // when: the press is released off the button, and the button wasn't told that it moved there
    button.press(.ended, at: TestButton.pointOffButton)

    // then: the button shows its normal state, not its hovered one, and isn't tapped
    expect(button.shownState) == .normal
    expect(button.tapCount) == 0
  }

  func test_pointer_pressComesBackOntoTheButton_afterThePointerIsToldToHaveLeft() {
    // given: a button under the pointer, with a press that moved off it, and the pointer told to have left, as AppKit
    // can tell it during a press
    let button = TestButton(.plain)
    button.hover(true)
    button.press(.began)
    button.press(.changed, at: TestButton.pointOffButton)
    button.hover(false)

    // when: the press moves back onto the button and is released, and the pointer isn't told to have entered
    button.press(.changed)
    button.press(.ended)

    // then: the button is tapped and shows its hovered state, since the pointer came back with the press
    expect(button.tapCount) == 1
    expect(button.shownState) == .hovered

    // when: the pointer leaves the button
    button.hover(false)

    // then: the button shows its normal state
    expect(button.shownState) == .normal
  }

  func test_pointer_pressComesBackOntoTheButton_atItsRelease() {
    // given: a button under the pointer, with a press that moved off it
    let button = TestButton(.plain)
    button.hover(true)
    button.press(.began)
    button.press(.changed, at: TestButton.pointOffButton)

    // when: the press is released on the button, and the button wasn't told that it moved back there
    button.press(.ended)

    // then: the button is tapped, and shows its hovered state, also when the tap handler is called
    expect(button.tapCount) == 1
    expect(button.shownState) == .hovered
    expect(button.shownStatesAtHandlers) == [.hovered]
  }

  func test_pointer_pressIsReleasedOffTheButton_afterThePointerIsToldToHaveEntered() {
    // given: a button with a press that moved off it, and the pointer told to have entered it all the same
    let button = TestButton(.plain)
    button.hover(true)
    button.press(.began)
    button.press(.changed, at: TestButton.pointOffButton)
    button.hover(true)

    // when: the press is released off the button
    button.press(.ended, at: TestButton.pointOffButton)

    // then: the button shows its normal state, since the pointer is where the press was released
    expect(button.shownState) == .normal
  }

  func test_pointer_viewReusedDuringAPress() {
    // given: a button under the pointer, whose view is reused during a press, while the mouse button is still held
    let button = TestButton(.plain)
    button.hover(true)
    button.press(.began)
    button.reuseView()

    // when: the press moves off the button, and is released there
    button.press(.changed, at: TestButton.pointOffButton)
    button.press(.ended, at: TestButton.pointOffButton)

    // then: the button shows its normal state, since the pointer is where the press was released
    expect(button.shownState) == .normal

    // given: a button under the pointer, whose view is reused during a press that moved off it
    let otherButton = TestButton(.plain)
    otherButton.hover(true)
    otherButton.press(.began)
    otherButton.press(.changed, at: TestButton.pointOffButton)
    otherButton.reuseView()

    // when: the press moves back onto the button, and is released there
    otherButton.press(.changed)
    otherButton.press(.ended)

    // then: the button shows its hovered state, since the pointer came back with the press, and the release isn't a tap
    expect(otherButton.shownState) == .hovered
    expect(otherButton.tapCount) == 0
  }

  func test_pointer_selected() {
    // given: a selected button
    let button = TestButton(.plain)
    button.view.isSelected = true
    button.view.refresh(animated: false)

    // when: the pointer moves onto the button
    button.hover(true)

    // then: the button shows its selected state
    expect(button.shownState) == .selected

    // when: the button is deselected
    button.view.isSelected = false
    button.view.refresh(animated: false)

    // then: the button shows its hovered state
    expect(button.shownState) == .hovered
  }

  func test_pointer_leavesWhileTheButtonKeepsItsPressedState() {
    // given: a button under the pointer, tapped, which keeps its pressed state
    let button = TestButton(.keepsPressedState)
    button.hover(true)
    button.press(.began)
    button.press(.ended)
    expect(button.shownState) == .pressed

    // when: the pointer moves off the button, and every wait ends
    let outcome = button.outcome { button.hover(false) }

    // then: the button keeps its pressed state for its time, then shows its normal state, not its hovered one
    expect(outcome) == "pressed | +5s normal"
  }
  #endif

  // MARK: - Key Equivalent

  #if canImport(AppKit)
  func test_keyEquivalent_heldKey() {
    // given: a button
    let button = TestButton(.plain)

    // when: a key equivalent is held, which sends 5 key events, 0.06 seconds apart
    var tapCounts: [Int] = []
    for index in 0 ..< 5 {
      button.pressKeyEquivalent(isARepeat: index > 0)
      tapCounts.append(button.tapCount)
      button.clock.advance(by: 0.06)
    }
    button.clock.advance(by: 100)

    // then: each event taps the button at once, and the button shows one pressed state
    expect(tapCounts) == [1, 2, 3, 4, 5]
    expect(button.tapCount) == 5
    expect(button.madeStates) == [.pressed, .normal]

    // when: the key is pressed twice, 0.06 seconds apart
    button.pressKeyEquivalent()
    button.clock.advance(by: 0.06)
    let outcome = button.outcome { button.pressKeyEquivalent(isARepeat: true) }

    // then: the pressed state ends 0.1 seconds after the second event
    expect(outcome) == "pressed, tap | +0.1s normal"
  }

  func test_keyEquivalent_duringAPress() {
    // given: a button with a press down
    let button = TestButton(.plain)
    button.press(.began)

    // when: a key equivalent presses the button
    let outcome = button.outcome { button.pressKeyEquivalent() }

    // then: the button is tapped at once, and goes on showing the press that is still down
    expect(outcome) == "pressed, tap"

    // when: the press is released
    let releaseOutcome = button.outcome { button.press(.ended) }

    // then: the button is tapped again, since the press and the key are two inputs
    expect(releaseOutcome) == "normal, tap"
  }

  func test_keyEquivalent_andAPress_tapOnceEach() {
    // when a press begins and is released after a key equivalent, which shows the pressed state for 0.1 seconds
    let presses: [(name: String, begins: TimeInterval, isReleased: TimeInterval)] = [
      ("within the key's pressed state", 0.02, 0.06),
      ("from within the key's pressed state until after it", 0.04, 0.14),
    ]
    for press in presses {
      // given: a button pressed by a key equivalent
      let button = TestButton(.plain)
      button.pressKeyEquivalent()

      // when: a press goes down during the key's pressed state, and is released
      button.clock.advance(by: press.begins)
      button.press(.began)
      button.clock.advance(by: press.isReleased - press.begins)
      button.press(.ended)
      button.clock.advance(by: 1)

      // then: the press and the key tap the button once each, and it shows one pressed state
      expect(button.tapCount, press.name) == 2
      expect(button.madeStates, press.name) == [.pressed, .normal]
    }

    // given: a button with a press down, pressed by a key equivalent
    let button = TestButton(.plain)
    button.press(.began)
    button.pressKeyEquivalent()

    // when: the press is released before the key's pressed state ends
    button.clock.advance(by: 0.05)
    let outcome = button.outcome { button.press(.ended) }

    // then: the release taps the button too, and the pressed state ends with it, as with any tap
    expect(outcome) == "normal, tap"
    expect(button.tapCount) == 2
  }

  func test_keyEquivalent_nextInputEndsItsPressedState() {
    let inputs: [(name: String, apply: (TestButton) -> Void, expectedOutcome: String)] = [
      ("a press that moves off", {
        $0.press(.began)
        $0.press(.changed, at: TestButton.pointOffButton)
      }, "normal"),
      ("a press that's cancelled", {
        $0.press(.began)
        $0.press(.cancelled)
      }, "normal"),
      ("a tap", {
        $0.press(.began)
        $0.press(.ended)
      }, "normal, tap"),
      ("an accessibility press", { _ = $0.view.accessibilityPerformPress() }, "normal, tap"),
    ]
    for input in inputs {
      // given: a button that shows its pressed state for a key equivalent
      let button = TestButton(.plain)
      button.pressKeyEquivalent()
      button.clock.advance(by: 0.05)
      expect(button.shownState, input.name) == .pressed

      // when: another input comes before the pressed state ends
      let outcome = button.outcome { input.apply(button) }

      // then: the pressed state ends with that input, as the one kept after any tap does
      expect(outcome, input.name) == input.expectedOutcome
    }
  }

  func test_keyEquivalent_waitingTapEndsItsPressedState() {
    // given: a button with a tap that waits 3 seconds for a second press
    let button = TestButton(.doubleTap)
    button.press(.began)
    button.press(.ended)
    button.clock.advance(by: 2.95)

    // when: a key equivalent presses the button 0.05 seconds before the wait ends
    let outcome = button.outcome { button.pressKeyEquivalent() }

    // then: the key taps at once, and its pressed state ends with the tap that waited
    expect(outcome) == "pressed, tap | +0.05s normal, tap"
    expect(button.tapCount) == 2
    expect(button.doubleTapCount) == 0
  }

  func test_keyEquivalent_keepsThePressedStateForTheLongerTime() {
    // how long a button keeps its pressed state after a tap, and what a key equivalent and a tap do then
    let durations: [(duration: TimeInterval, expectedKeyOutcome: String, expectedTapOutcome: String)] = [
      (0.05, "pressed, tap | +0.1s normal", "pressed, tap | +0.05s normal"),
      (0.1, "pressed, tap | +0.1s normal", "pressed, tap | +0.1s normal"),
      (0.2, "pressed, tap | +0.2s normal", "pressed, tap | +0.2s normal"),
    ]
    for (duration, expectedKeyOutcome, expectedTapOutcome) in durations {
      // given: a button that keeps its pressed state after a tap
      let button = TestButton(.plain)
      button.view.pressedStateDurationAfterTap = duration

      // when: a key equivalent presses the button
      let keyOutcome = button.outcome { button.pressKeyEquivalent() }

      // then: the pressed state stays for 0.1 seconds, or for the button's own time when that's longer
      expect(keyOutcome, "\(duration)") == expectedKeyOutcome

      // when: the button is tapped
      let tapOutcome = button.outcome {
        button.press(.began)
        button.press(.ended)
      }

      // then: the pressed state stays for the button's own time
      expect(tapOutcome, "\(duration)") == expectedTapOutcome
    }
  }

  func test_keyEquivalent_isNoPartOfADoubleTap() {
    // given: a button with a double tap handler
    let button = TestButton(.doubleTap)

    // when: a key equivalent presses the button twice
    button.pressKeyEquivalent()
    button.clock.advance(by: 0.05)
    button.pressKeyEquivalent()
    button.clock.advance(by: 1)

    // then: it's two taps, and the button still has its double tap handler
    expect(button.tapCount) == 2
    expect(button.doubleTapCount) == 0
    expect(button.view.onDoubleTap != nil) == true

    // when: the button is tapped twice, with a key equivalent's press between the taps
    button.press(.began)
    button.press(.ended)
    button.pressKeyEquivalent()
    button.press(.began)
    let outcome = button.outcome { button.press(.ended) }

    // then: the taps are a double tap, and the key tapped on its own
    expect(outcome) == "normal, double tap"
    expect(button.tapCount) == 3
  }

  func test_keyEquivalent_doubleTapHandlerSetDuringTheKeysPress() {
    // given: a button without a double tap handler, pressed by a key equivalent
    let button = TestButton(.plain)
    button.pressKeyEquivalent()

    // when: a double tap handler is set during the key's press, and the press ends
    button.view.onDoubleTap = {}
    button.clock.advance(by: 0.1)

    // then: the button keeps the handler, and the key's press is a tap
    expect(button.view.onDoubleTap != nil) == true
    expect(button.tapCount) == 1
  }

  func test_keyEquivalent_viewReusedDuringTheKeysPress() {
    // given: a button pressed by a key equivalent, whose view starts showing another button, with handlers of its own
    let button = TestButton(.plain)
    button.pressKeyEquivalent()
    var newButtonTapCount = 0
    button.view.resetInput()
    button.view.configure(content: { _, _ in Empty() }, onTap: { newButtonTapCount += 1 }, onDoubleTap: {})
    button.view.refresh(animated: false)

    // then: the key's press ended with the button before it, which it tapped
    expect(button.clock.hasScheduledWork) == false
    expect(button.view.buttonTest.shownState) == .normal
    expect(button.tapCount) == 1

    // when: the time of the key's press passes
    button.clock.advance(by: 1)

    // then: the new button isn't tapped, and has its own handler
    expect(newButtonTapCount) == 0
    expect(button.view.onDoubleTap != nil) == true
  }

  func test_keyEquivalent_doesNotKeepTheButton() {
    // given: a button pressed by a key equivalent
    var tapCount = 0
    var clock: ManualClock?
    weak var view: ButtonView?

    // when: the button is released during the key's press
    autoreleasepool {
      let button = TestButton(.plain, onTap: { tapCount += 1 })
      button.pressKeyEquivalent()
      clock = button.clock
      view = button.view
    }

    // then: it was tapped, and the view is gone
    expect(tapCount) == 1
    expect(view) == nil

    // when: the key's press would end
    clock?.advance(by: 0.1)

    // then: nothing more is called
    expect(tapCount) == 1
  }

  func test_keyEquivalent_tapHandlerDisablesTheButton() {
    // given: a button that its tap handler disables, such as one that starts some work
    weak var view: ButtonView?
    let button = TestButton(.plain, onTap: { view?.isEnabled = false })
    view = button.view

    // when: a key equivalent presses it twice
    button.pressKeyEquivalent()
    button.pressKeyEquivalent()
    button.view.refresh(animated: false)

    // then: it's tapped once, and shows its disabled state instead of the rest of the key's press
    expect(button.tapCount) == 1
    expect(button.shownState) == .disabled
    expect(button.clock.hasScheduledWork) == false
  }

  // MARK: - Assistive Press

  func test_accessibilityPress_duringAPress() {
    // given: a button with a press down
    let button = TestButton(.plain)
    button.press(.began)

    // when: an assistive technology presses the button
    let outcome = button.outcome { _ = button.view.accessibilityPerformPress() }

    // then: the button is tapped at once, and goes on showing the press that is still down
    expect(outcome) == "pressed, tap"

    // when: the press is released
    let releaseOutcome = button.outcome { button.press(.ended) }

    // then: the button is tapped again, since the press and the assistive press are two inputs
    expect(releaseOutcome) == "normal, tap"
    expect(button.madeStates) == [.pressed, .normal]
  }

  func test_accessibilityPress_isNoPartOfADoubleTap() {
    // given: a button with a double tap handler, tapped once, whose tap waits for a second press
    let button = TestButton(.doubleTap)
    button.press(.began)
    button.press(.ended)

    // when: an assistive technology presses the button, and the button is tapped again
    let outcome = button.outcome {
      _ = button.view.accessibilityPerformPress()
      button.press(.began)
      _ = button.view.accessibilityPerformPress()
      button.press(.ended)
    }

    // then: the two taps are a double tap, and each assistive press taps on its own
    expect(outcome) == "normal, tap, tap, double tap"
  }
  #endif
}

/// A scheduler that runs work also after it's cancelled, which a `DelayScheduler` mustn't do.
private struct CancelIgnoringScheduler: DelayScheduler {

  /// The clock that the work runs on.
  let clock: ManualClock

  var now: TimeInterval {
    clock.now
  }

  func schedule(after delay: TimeInterval, _ block: @escaping () -> Void) -> ScheduledWork {
    _ = clock.schedule(after: delay, block)
    return UncancellableWork()
  }

  private final class UncancellableWork: ScheduledWork {

    func cancel() {}
  }
}

#if canImport(UIKit)
/// Counts the times that a gesture is cancelled, which turns its recognizer off and on again.
private final class GestureCancelRecorder {

  /// The number of times that the gesture was cancelled.
  private(set) var count = 0

  private var observation: NSKeyValueObservation?

  init(_ gestureRecognizer: GestureRecognizer) {
    var isEnabled = gestureRecognizer.isEnabled
    observation = gestureRecognizer.observe(\.isEnabled, options: [.new]) { [weak self] _, change in
      guard let newValue = change.newValue else {
        return
      }
      if !isEnabled, newValue {
        self?.count += 1
      }
      isEnabled = newValue
    }
  }

  deinit {
    observation?.invalidate()
  }
}

/// A touch that gesture recognizers have, as the test sets.
private final class MockTouch: UITouch {

  private let mockGestureRecognizers: [UIGestureRecognizer]

  init(of gestureRecognizers: [UIGestureRecognizer]) {
    mockGestureRecognizers = gestureRecognizers
    super.init()
  }

  override var gestureRecognizers: [UIGestureRecognizer]? {
    mockGestureRecognizers
  }
}

/// A scroll view whose scrolling can be set.
private final class MockScrollView: UIScrollView {

  var mockIsDragging = false
  var mockIsDecelerating = false

  override var isDragging: Bool {
    mockIsDragging
  }

  override var isDecelerating: Bool {
    mockIsDecelerating
  }
}
#endif
