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
    // given: a button view that shows a color for each state
    let buttonView = makeButtonView()
    let press = makePress(buttonView)
    expect(shownColor(of: buttonView)) == Constants.normalColor.cgColor

    // when: select it
    buttonView.isSelected = true

    // then: it shows the selected state in the next refresh
    expect(shownColor(of: buttonView)) == Constants.normalColor.cgColor
    buttonView.refresh(animated: false)
    expect(shownColor(of: buttonView)) == Constants.selectedColor.cgColor

    // when: press it
    press(.began)

    // then: it shows the pressed state at once
    expect(shownColor(of: buttonView)) == Constants.pressedColor.cgColor

    // when: release it
    press(.ended)

    // then: it shows the selected state again at once
    expect(shownColor(of: buttonView)) == Constants.selectedColor.cgColor
    expect(buttonView.buttonTest.buttonState) == .normal

    // when: deselect it
    buttonView.isSelected = false
    buttonView.refresh(animated: false)

    // then: it shows the normal state
    expect(shownColor(of: buttonView)) == Constants.normalColor.cgColor
  }

  func test_isSelected_accessibility() {
    // given: a button view
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

    // when: select it
    buttonView.isSelected = true

    // then: assistive technologies read it as a selected button
    #if canImport(UIKit)
    expect(buttonView.accessibilityTraits.contains(.selected)) == true
    expect(buttonView.accessibilityTraits.contains(.button)) == true
    #endif
    #if canImport(AppKit)
    expect(buttonView.isAccessibilitySelected()) == true
    #endif

    // when: deselect it
    buttonView.isSelected = false

    // then: they read it as a button that isn't selected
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
    // given: a selected button view that keeps its pressed state after a tap
    var tapCount = 0
    var states: [ButtonState] = []
    let buttonView = makeButtonView(onTap: { tapCount += 1 }, onContent: { states.append($0) })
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
    expect(shownColor(of: buttonView)) == Constants.pressedColor.cgColor
    expect(states.filter { $0 == .pressed }.count) == 1

    // then: it shows its selected state after the duration
    expect(self.shownColor(of: buttonView)).toEventually(beEqual(to: Constants.selectedColor.cgColor))
  }

  func test_pressedStateDurationAfterTap_tapAgain() {
    // given: a button view that keeps its pressed state after a tap, tapped once
    var normalStateTime: UInt64?
    let buttonView = makeButtonView(onContent: { state in
      if state == .normal {
        normalStateTime = DispatchTime.now().uptimeNanoseconds
      }
    })
    buttonView.pressedStateDurationAfterTap = 0.3
    let press = makePress(buttonView)
    press(.began)
    press(.ended)

    // when: tap it again while it keeps the pressed state
    RunLoop.main.run(until: Date().addingTimeInterval(0.15))
    normalStateTime = nil
    let secondTapTime = DispatchTime.now().uptimeNanoseconds
    press(.began)
    press(.ended)

    // then: it shows the normal state once the second tap's duration ends, not the first's
    // a deadline can only be late, so this holds however long the main thread stalls
    expect(self.shownColor(of: buttonView)).toEventually(beEqual(to: Constants.normalColor.cgColor))
    expect(normalStateTime.map { $0 - secondTapTime } ?? 0) >= 300000000
  }

  func test_pressedStateDurationAfterTap_newPress() {
    // given: a button view that keeps its pressed state after a tap, tapped once
    var states: [ButtonState] = []
    let buttonView = makeButtonView(onContent: { states.append($0) })
    buttonView.pressedStateDurationAfterTap = 5
    let press = makePress(buttonView)
    press(.began)
    press(.ended)

    // when: a new press begins while the button keeps its pressed state
    states = []
    press(.began)

    // then: the content keeps showing the pressed state without a refresh
    expect(states) == []
    expect(shownColor(of: buttonView)) == Constants.pressedColor.cgColor

    // when: the new press is cancelled
    press(.cancelled)

    // then: the button shows the new press, which ended
    expect(shownColor(of: buttonView)) == Constants.normalColor.cgColor

    // when: tap it after it no longer keeps its pressed state after a tap
    press(.began)
    press(.ended)
    buttonView.pressedStateDurationAfterTap = nil
    press(.began)
    press(.ended)

    // then: the pressed state ends with the tap
    expect(shownColor(of: buttonView)) == Constants.normalColor.cgColor
  }

  func test_pressedStateDurationAfterTap_none() {
    for duration in [nil, 0] as [TimeInterval?] {
      // given: a button view that doesn't keep its pressed state after a tap
      let buttonView = makeButtonView()
      buttonView.pressedStateDurationAfterTap = duration
      let press = makePress(buttonView)

      // when: tap it
      press(.began)
      press(.ended)

      // then: it shows the normal state at once
      expect(shownColor(of: buttonView), "\(String(describing: duration))") == Constants.normalColor.cgColor
    }
  }

  func test_pressedStateDurationAfterTap_cancelledPress() {
    // given: a button view that keeps its pressed state after a tap
    var tapCount = 0
    let buttonView = makeButtonView(onTap: { tapCount += 1 })
    buttonView.pressedStateDurationAfterTap = 1
    let press = makePress(buttonView)

    // when: a press is cancelled, so it isn't a tap
    press(.began)
    press(.cancelled)

    // then: it shows the normal state at once
    expect(tapCount) == 0
    expect(shownColor(of: buttonView)) == Constants.normalColor.cgColor
  }

  func test_pressedStateDurationAfterTap_doubleTapMode() {
    // given: a button view that keeps its pressed state after a tap, and waits for a double tap before a tap
    var tapCount = 0
    var doubleTapCount = 0
    var states: [ButtonState] = []
    let buttonView = makeButtonView(onTap: { tapCount += 1 }, onContent: { states.append($0) })
    buttonView.onDoubleTap = { doubleTapCount += 1 }
    buttonView.doubleTapInterval = 0.05
    buttonView.pressedStateDurationAfterTap = 0.1
    let press = makePress(buttonView)

    // when: tap it once
    press(.began)
    press(.ended)

    // then: it keeps showing the pressed state from the release through the tap, and ends it once
    expect(shownColor(of: buttonView)) == Constants.pressedColor.cgColor
    expect(tapCount).toEventually(beEqual(to: 1))
    expect(self.shownColor(of: buttonView)).toEventually(beEqual(to: Constants.normalColor.cgColor))
    expect(states.filter { $0 == .pressed }.count) == 1

    // when: tap it twice
    press(.began)
    press(.ended)
    press(.began)
    press(.ended)

    // then: the double tap shows the normal state at once
    expect(doubleTapCount) == 1
    expect(shownColor(of: buttonView)) == Constants.normalColor.cgColor
  }

  func test_pressedStateDurationAfterTap_doubleTapMode_shorterThanTheDoubleTapWait() {
    // given: a button view that waits for a double tap longer than it keeps its pressed state after a tap
    var tapCount = 0
    var colorAtTap: CGColor?
    var normalStateTime: UInt64?
    var states: [ButtonState] = []
    weak var tappedButtonView: ButtonView?
    let buttonView = makeButtonView(
      onTap: {
        tapCount += 1
        colorAtTap = tappedButtonView.flatMap { self.shownColor(of: $0) }
      },
      onContent: { state in
        states.append(state)
        if state == .normal {
          normalStateTime = DispatchTime.now().uptimeNanoseconds
        }
      }
    )
    tappedButtonView = buttonView
    buttonView.onDoubleTap = {}
    buttonView.doubleTapInterval = 0.3
    buttonView.pressedStateDurationAfterTap = 0.05
    let press = makePress(buttonView)

    // when: tap it once
    normalStateTime = nil
    let pressTime = DispatchTime.now().uptimeNanoseconds
    press(.began)
    press(.ended)

    // then: it keeps showing the pressed state while the tap waits, past its duration, then for the tap's duration
    expect(tapCount).toEventually(beEqual(to: 1))
    expect(self.shownColor(of: buttonView)).toEventually(beEqual(to: Constants.normalColor.cgColor))
    expect(states.filter { $0 == .pressed }.count) == 1
    expect(colorAtTap) == Constants.pressedColor.cgColor
    // the tap comes after the double tap wait and the normal state after the tap's duration, both counted from the press,
    // and a deadline can only be late, so this holds however long the main thread stalls
    expect(normalStateTime.map { Int64($0) - Int64(pressTime) } ?? 0) >= 350000000
  }

  #if canImport(UIKit)
  func test_pressedStateDurationAfterTap_doubleTapMode_pressOnAScrollingScrollView() {
    // given: a button view on a scroll view, which waits for a double tap and keeps its pressed state after a tap
    var tapCount = 0
    let buttonView = makeButtonView(onTap: { tapCount += 1 })
    buttonView.onDoubleTap = {}
    buttonView.doubleTapInterval = 0.05
    buttonView.pressedStateDurationAfterTap = 0.05
    let scrollView = MockScrollView()
    scrollView.addSubview(buttonView)
    let press = makePress(buttonView)

    // when: tap it once, then press it again while the scroll view decelerates, before the tap
    press(.began)
    press(.ended)
    scrollView.mockIsDecelerating = true
    press(.began)
    press(.cancelled)

    // then: the press ends the wait, and the button shows its normal state
    expect(shownColor(of: buttonView)) == Constants.normalColor.cgColor
    RunLoop.main.run(until: Date().addingTimeInterval(0.15))
    expect(tapCount) == 0
    expect(shownColor(of: buttonView)) == Constants.normalColor.cgColor
  }
  #endif

  #if canImport(AppKit)
  func test_pressedStateDurationAfterTap_accessibilityPress() {
    // given: a button view that keeps its pressed state after a tap
    var tapCount = 0
    let buttonView = makeButtonView(onTap: { tapCount += 1 })
    buttonView.pressedStateDurationAfterTap = 0.05

    // when: an assistive technology presses it
    expect(buttonView.accessibilityPerformPress()) == true

    // then: it's tapped and keeps showing the pressed state, as with a click
    expect(tapCount) == 1
    expect(shownColor(of: buttonView)) == Constants.pressedColor.cgColor
    expect(self.shownColor(of: buttonView)).toEventually(beEqual(to: Constants.normalColor.cgColor))
  }
  #endif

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

  /// Makes a laid out button view that shows a color for each state.
  ///
  /// - Parameters:
  ///   - onTap: The tap handler.
  ///   - onContent: The block called with the state each time the content is made.
  /// - Returns: The button view.
  private func makeButtonView(onTap: @escaping () -> Void = {}, onContent: @escaping (ButtonState) -> Void = { _ in }) -> ButtonView {
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { state, _ in
      onContent(state)
      switch state {
      case .normal:
        return ColorNode(Constants.normalColor)
      case .hovered:
        return ColorNode(Constants.hoveredColor)
      case .pressed:
        return ColorNode(Constants.pressedColor)
      case .selected:
        return ColorNode(Constants.selectedColor)
      case .disabled:
        return ColorNode(Constants.disabledColor)
      }
    }, onTap: onTap)
    buttonView.refresh(animated: false)
    return buttonView
  }

  /// The color that a button view made by `makeButtonView` shows.
  ///
  /// - Parameter buttonView: The button view.
  /// - Returns: The color of its content's layer.
  private func shownColor(of buttonView: ButtonView) -> CGColor? {
    buttonView.contentContainerView.layer().sublayers?.first?.backgroundColor
  }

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

  // MARK: - Constants

  private enum Constants {

    static let normalColor = Color.red
    static let hoveredColor = Color.yellow
    static let pressedColor = Color.blue
    static let selectedColor = Color.green
    static let disabledColor = Color.gray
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

#if canImport(UIKit)
/// A scroll view whose deceleration can be set.
private final class MockScrollView: UIScrollView {

  var mockIsDecelerating = false

  override var isDecelerating: Bool {
    mockIsDecelerating
  }
}
#endif
