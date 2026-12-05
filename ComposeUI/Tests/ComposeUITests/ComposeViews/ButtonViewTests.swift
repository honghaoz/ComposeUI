//
//  ButtonViewTests.swift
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTiTest

@testable import ComposeUI

final class ButtonViewTests: XCTestCase {

  func test_buttonState() {
    // given: a button view
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    // then: the initial button state is normal
    expect(buttonView.buttonTest.buttonState) == .normal
  }

  func test_singleTapMode_singleTap() {
    // given: a button view configured with a tap counter
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var tapCount = 0
    buttonView.configure(
      content: { _, _ in Empty() },
      onTap: {
        tapCount += 1
      }
    )

    var state = GestureRecognizer.State.possible
    #if canImport(UIKit)
    buttonView.buttonTest.pressGestureRecognizer.override(
      locationInView: { view in
        CGPoint(x: 10, y: 10)
      },
      state: {
        state
      }
    )
    #endif

    // when: press down
    state = .began
    #if canImport(UIKit)
    buttonView.buttonTest.press()
    #endif
    #if canImport(AppKit)
    buttonView.buttonTest.handlePress(with: state)
    #endif

    // then: the button is pressed and no tap is triggered
    expect(buttonView.buttonTest.buttonState) == .pressed
    expect(tapCount) == 0

    // when: press up
    state = .ended
    #if canImport(UIKit)
    buttonView.buttonTest.press()
    #endif
    #if canImport(AppKit)
    buttonView.buttonTest.handlePress(with: state)
    #endif

    // then: the button returns to normal and the tap block is triggered
    expect(buttonView.buttonTest.buttonState) == .normal
    expect(tapCount) == 1 // first up triggers the tap block

    // when: press down again
    state = .began
    #if canImport(UIKit)
    buttonView.buttonTest.press()
    #endif
    #if canImport(AppKit)
    buttonView.buttonTest.handlePress(with: state)
    #endif

    // then: the button is pressed and the tap count is unchanged
    expect(buttonView.buttonTest.buttonState) == .pressed
    expect(tapCount) == 1

    // when: press up again
    state = .ended
    #if canImport(UIKit)
    buttonView.buttonTest.press()
    #endif
    #if canImport(AppKit)
    buttonView.buttonTest.handlePress(with: state)
    #endif

    // then: the button returns to normal and the tap block is triggered again
    expect(buttonView.buttonTest.buttonState) == .normal
    expect(tapCount) == 2 // second up triggers the tap block
  }

  func test_doubleTapMode_singleTap() {
    // given: a button view configured with tap and double tap counters and a short double tap interval
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var tapCount = 0
    var doubleTapCount = 0
    buttonView.configure(
      content: { _, _ in Empty() },
      onTap: {
        tapCount += 1
      },
      onDoubleTap: {
        doubleTapCount += 1
      }
    )

    var state = GestureRecognizer.State.possible
    #if canImport(UIKit)
    buttonView.buttonTest.pressGestureRecognizer.override(
      locationInView: { view in
        CGPoint(x: 10, y: 10)
      },
      state: {
        state
      }
    )
    #endif

    buttonView.doubleTapInterval = 0.01

    // when: press down
    state = .began
    #if canImport(UIKit)
    buttonView.buttonTest.press()
    #endif
    #if canImport(AppKit)
    buttonView.buttonTest.handlePress(with: state)
    #endif

    // then: the button is pressed and no blocks are triggered
    expect(buttonView.buttonTest.buttonState) == .pressed
    expect(tapCount) == 0
    expect(doubleTapCount) == 0

    // when: press up
    state = .ended
    #if canImport(UIKit)
    buttonView.buttonTest.press()
    #endif
    #if canImport(AppKit)
    buttonView.buttonTest.handlePress(with: state)
    #endif

    // then: the tap block is not triggered immediately, only after the double tap window passes
    expect(buttonView.buttonTest.buttonState) == .normal
    expect(tapCount) == 0 // first up does not trigger the tap block
    expect(doubleTapCount) == 0

    expect(tapCount).toEventually(beEqual(to: 1)) // single tap block is triggered later
  }

  func test_doubleTapMode_doubleTap() {
    // given: a button view configured with tap and double tap counters and a short double tap interval
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var tapCount = 0
    var doubleTapCount = 0
    buttonView.configure(
      content: { _, _ in Empty() },
      onTap: {
        tapCount += 1
      },
      onDoubleTap: {
        doubleTapCount += 1
      }
    )

    var state = GestureRecognizer.State.possible
    #if canImport(UIKit)
    buttonView.buttonTest.pressGestureRecognizer.override(
      locationInView: { view in
        CGPoint(x: 10, y: 10)
      },
      state: {
        state
      }
    )
    #endif

    buttonView.doubleTapInterval = 0.01

    // when: first press down
    state = .began
    #if canImport(UIKit)
    buttonView.buttonTest.press()
    #endif
    #if canImport(AppKit)
    buttonView.buttonTest.handlePress(with: state)
    #endif

    // then: the button is pressed and no blocks are triggered
    expect(buttonView.buttonTest.buttonState) == .pressed
    expect(tapCount) == 0
    expect(doubleTapCount) == 0

    // when: first press up
    state = .ended
    #if canImport(UIKit)
    buttonView.buttonTest.press()
    #endif
    #if canImport(AppKit)
    buttonView.buttonTest.handlePress(with: state)
    #endif

    // then: the button returns to normal and no blocks are triggered yet
    expect(buttonView.buttonTest.buttonState) == .normal
    expect(tapCount) == 0
    expect(doubleTapCount) == 0

    // when: second press down within the double tap interval
    state = .began
    #if canImport(UIKit)
    buttonView.buttonTest.press()
    #endif
    #if canImport(AppKit)
    buttonView.buttonTest.handlePress(with: state)
    #endif

    // then: the button is pressed and no blocks are triggered
    expect(buttonView.buttonTest.buttonState) == .pressed
    expect(tapCount) == 0
    expect(doubleTapCount) == 0

    // when: second press up
    state = .ended
    #if canImport(UIKit)
    buttonView.buttonTest.press()
    #endif
    #if canImport(AppKit)
    buttonView.buttonTest.handlePress(with: state)
    #endif

    // then: the double tap block is triggered, not the tap block
    expect(buttonView.buttonTest.buttonState) == .normal
    expect(tapCount) == 0
    expect(doubleTapCount) == 1 // second up triggers the double tap block
  }

  // MARK: - Selected

  func test_isSelected() {
    // given: a button view that records the states its content shows
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    var states: [ButtonState] = []
    buttonView.configure(content: { state, _ in
      states.append(state)
      return Empty()
    }, onTap: {})
    let press = makePress(buttonView)
    buttonView.refresh(animated: false)
    expect(states.last) == .normal

    // when: select it
    buttonView.isSelected = true

    // then: it shows the selected state in the next refresh
    expect(buttonView.buttonTest.shownState) == .selected
    expect(states.last) == .normal
    buttonView.refresh(animated: false)
    expect(states.last) == .selected

    // when: press it
    press(.began)

    // then: it shows the pressed state at once
    expect(states.last) == .pressed

    // when: release it
    press(.ended)

    // then: it shows the selected state again at once
    expect(states.last) == .selected
    expect(buttonView.buttonTest.buttonState) == .normal

    // when: deselect it
    buttonView.isSelected = false
    buttonView.refresh(animated: false)

    // then: it shows the normal state
    expect(states.last) == .normal
  }

  func test_isSelected_accessibility() {
    // given: a button view
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    // when: select it, then deselect it
    buttonView.isSelected = true

    // then: assistive technologies read it as selected while it's selected
    #if canImport(UIKit)
    expect(buttonView.accessibilityTraits.contains(.selected)) == true
    expect(buttonView.accessibilityTraits.contains(.button)) == true
    #endif
    #if canImport(AppKit)
    expect(buttonView.isAccessibilitySelected()) == true
    #endif

    buttonView.isSelected = false

    #if canImport(UIKit)
    expect(buttonView.accessibilityTraits.contains(.selected)) == false
    expect(buttonView.accessibilityTraits.contains(.button)) == true
    #endif
    #if canImport(AppKit)
    expect(buttonView.isAccessibilitySelected()) == false
    #endif
  }

  // MARK: - Pressed State After Tap

  func test_pressedStateDurationAfterTap() {
    // given: a selected button view that keeps its pressed state after a tap, and records the states its content shows
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    var tapCount = 0
    var states: [ButtonState] = []
    buttonView.configure(content: { state, _ in
      states.append(state)
      return Empty()
    }, onTap: { tapCount += 1 })
    buttonView.isSelected = true
    buttonView.pressedStateDurationAfterTap = 0.05
    buttonView.refresh(animated: false)
    let press = makePress(buttonView)

    // when: tap it
    press(.began)
    press(.ended)

    // then: the tap is called, and the button keeps showing the pressed state without showing another state in between
    expect(tapCount) == 1
    expect(buttonView.buttonTest.buttonState) == .normal
    expect(buttonView.buttonTest.shownState) == .pressed
    expect(states.suffix(1)) == [.pressed]
    expect(states.filter { $0 == .pressed }.count) == 1

    // then: it shows its selected state after the duration
    expect(buttonView.buttonTest.shownState).toEventually(beEqual(to: .selected))
    expect(states.last) == .selected
  }

  func test_pressedStateDurationAfterTap_tapAgain() {
    // given: a button view that keeps its pressed state after a tap, tapped once
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    var states: [ButtonState] = []
    buttonView.configure(content: { state, _ in
      states.append(state)
      return Empty()
    }, onTap: {})
    buttonView.pressedStateDurationAfterTap = 0.2
    let press = makePress(buttonView)
    press(.began)
    press(.ended)

    // when: tap it again while it keeps the pressed state
    press(.began)
    press(.ended)

    // then: it keeps showing the pressed state, and ends it once
    expect(buttonView.buttonTest.shownState) == .pressed
    expect(buttonView.buttonTest.shownState).toEventually(beEqual(to: .normal))
    expect(states.filter { $0 == .normal }.count) == 1
  }

  func test_pressedStateDurationAfterTap_none() {
    for duration in [nil, 0] as [TimeInterval?] {
      // given: a button view that doesn't keep its pressed state after a tap
      let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
      buttonView.configure(content: { _, _ in Empty() }, onTap: {})
      buttonView.pressedStateDurationAfterTap = duration
      let press = makePress(buttonView)

      // when: tap it
      press(.began)
      press(.ended)

      // then: it shows the normal state at once
      expect(buttonView.buttonTest.shownState, "\(String(describing: duration))") == .normal
    }
  }

  func test_pressedStateDurationAfterTap_cancelledPress() {
    // given: a button view that keeps its pressed state after a tap
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    var tapCount = 0
    buttonView.configure(content: { _, _ in Empty() }, onTap: { tapCount += 1 })
    buttonView.pressedStateDurationAfterTap = 1
    let press = makePress(buttonView)

    // when: a press is cancelled, so it isn't a tap
    press(.began)
    press(.cancelled)

    // then: it shows the normal state at once
    expect(tapCount) == 0
    expect(buttonView.buttonTest.shownState) == .normal
  }

  #if canImport(AppKit)
  func test_performKeyEquivalent_withoutHandler() {
    // given: a button view without a key equivalent handler
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in Empty() }, onTap: {})

    let keyEvent = createMockKeyEvent()

    // when: performing a key equivalent
    let result = buttonView.performKeyEquivalent(with: keyEvent)

    // then: it should return false and call super when no shouldPerformKeyEquivalent is set
    expect(result) == false
  }

  func test_performKeyEquivalent_handlerReturnsFalse() {
    // given: a button view with a tap counter and a key equivalent handler that returns false
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var tapCount = 0
    buttonView.configure(content: { _, _ in Empty() }, onTap: {
      tapCount += 1
    })

    var receivedEvent: NSEvent?
    buttonView.shouldPerformKeyEquivalent = { event in
      receivedEvent = event
      return false
    }

    // when: performing a key equivalent
    let keyEvent = createMockKeyEvent()
    let result = buttonView.performKeyEquivalent(with: keyEvent)

    // then: it returns false, the handler receives the event, and no tap is triggered
    expect(result) == false
    expect(receivedEvent) === keyEvent
    expect(tapCount) == 0 // should not trigger tap when handler returns false
  }

  func test_performKeyEquivalent_handlerReturnsTrue() {
    // given: a button view with a tap counter and a key equivalent handler that returns true
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var tapCount = 0
    buttonView.configure(content: { _, _ in Empty() }, onTap: {
      tapCount += 1
    })

    var receivedEvent: NSEvent?
    buttonView.shouldPerformKeyEquivalent = { event in
      receivedEvent = event
      return true
    }

    // when: performing a key equivalent
    let keyEvent = createMockKeyEvent()
    let result = buttonView.performKeyEquivalent(with: keyEvent)

    // then: it returns true and the handler receives the event
    expect(result) == true
    expect(receivedEvent) === keyEvent

    // should trigger button press sequence
    expect(buttonView.buttonTest.buttonState) == .pressed

    // wait for async completion
    expect(tapCount).toEventually(beEqual(to: 1))
    expect(buttonView.buttonTest.buttonState).toEventually(beEqual(to: .normal))
  }

  func test_performKeyEquivalent_withDoubleTap() {
    // given: a button view with tap and double tap counters and a key equivalent handler that returns true
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    var tapCount = 0
    var doubleTapCount = 0
    buttonView.configure(
      content: { _, _ in Empty() },
      onTap: { tapCount += 1 },
      onDoubleTap: { doubleTapCount += 1 }
    )

    buttonView.shouldPerformKeyEquivalent = { _ in true }

    let keyEvent = createMockKeyEvent()

    // when: first key equivalent
    let result1 = buttonView.performKeyEquivalent(with: keyEvent)

    // then: it returns true
    expect(result1) == true

    // when: second key equivalent, should be treated as separate tap for better UX
    // rapid keyboard shortcuts should not trigger double-tap behavior
    let result2 = buttonView.performKeyEquivalent(with: keyEvent)

    // then: it returns true
    expect(result2) == true

    // then: both taps fire and no double tap is triggered
    // wait for async completion
    expect(tapCount).toEventually(beEqual(to: 2))
    expect(doubleTapCount) == 0 // keyboard shortcuts should not trigger double-tap
  }

  func test_performKeyEquivalent_buttonStateSequence() {
    // given: a button view with a key equivalent handler that returns true, starting in the normal state
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in Empty() }, onTap: {})

    buttonView.shouldPerformKeyEquivalent = { _ in true }

    expect(buttonView.buttonTest.buttonState) == .normal

    // when: performing a key equivalent
    let keyEvent = createMockKeyEvent()
    let result = buttonView.performKeyEquivalent(with: keyEvent)

    // then: it returns true and the button goes through the pressed state
    expect(result) == true
    expect(buttonView.buttonTest.buttonState) == .pressed

    // Should return to normal after delay
    expect(buttonView.buttonTest.buttonState).toEventually(beEqual(to: .normal))
  }

  func test_performKeyEquivalent_multipleHandlerCalls() {
    // given: a button view with a key equivalent handler that returns true every other call
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in Empty() }, onTap: {})

    var handlerCallCount = 0
    buttonView.shouldPerformKeyEquivalent = { _ in
      handlerCallCount += 1
      return handlerCallCount % 2 == 0 // Return true every other call
    }

    let keyEvent = createMockKeyEvent()

    // when: first call
    let result1 = buttonView.performKeyEquivalent(with: keyEvent)

    // then: it should return false
    expect(result1) == false
    expect(handlerCallCount) == 1

    // when: second call
    let result2 = buttonView.performKeyEquivalent(with: keyEvent)

    // then: it should return true
    expect(result2) == true
    expect(handlerCallCount) == 2
  }
  #endif

  // MARK: - Helpers

  /// Makes a block that moves a press on a button to a state, inside the button.
  ///
  /// - Parameter buttonView: The button view.
  /// - Returns: The block, which takes the press's state.
  private func makePress(_ buttonView: ButtonView) -> (GestureRecognizer.State) -> Void {
    #if canImport(UIKit)
    var state = GestureRecognizer.State.possible
    buttonView.buttonTest.pressGestureRecognizer.override(
      locationInView: { _ in CGPoint(x: 10, y: 10) },
      state: { state }
    )
    return { newState in
      state = newState
      buttonView.buttonTest.press()
    }
    #endif
    #if canImport(AppKit)
    return { state in
      buttonView.buttonTest.handlePress(with: state)
    }
    #endif
  }
}

#if canImport(AppKit)
private func createMockKeyEvent() -> NSEvent {
  // Create a mock key event using keyDown type
  return NSEvent.keyEvent(
    with: .keyDown,
    location: CGPoint(x: 0, y: 0),
    modifierFlags: [],
    timestamp: 0,
    windowNumber: 0,
    context: nil,
    characters: "a",
    charactersIgnoringModifiers: "a",
    isARepeat: false,
    keyCode: 0
  ) ?? NSEvent()
}
#endif
