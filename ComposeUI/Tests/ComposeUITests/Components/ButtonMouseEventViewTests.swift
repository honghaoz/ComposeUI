//
//  ButtonMouseEventViewTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 7/21/25.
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

import ChouTiTest

@testable import ComposeUI

class ButtonMouseEventViewTests: XCTestCase {

  func test_hoverState_mouseEntered() {
    // given: a button's mouse event view that is not hovering
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView
    let event = createMouseEvent()

    expect(mouseEventView.isHovering) == false

    // when: simulating mouse entered
    mouseEventView.mouseEntered(with: event)

    // then: the view is hovering
    expect(mouseEventView.isHovering) == true
  }

  func test_hoverState_mouseExited() {
    // given: a button's mouse event view that is hovering after mouse entered first
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView
    let event = createMouseEvent()

    mouseEventView.mouseEntered(with: event)
    expect(mouseEventView.isHovering) == true

    // when: simulating mouse exited
    mouseEventView.mouseExited(with: event)

    // then: the view is not hovering
    expect(mouseEventView.isHovering) == false
  }

  func test_hoverState_mouseMoved() {
    // given: a button's mouse event view that is not hovering
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView
    let event = createMouseEvent()

    expect(mouseEventView.isHovering) == false

    // when: simulating mouse moved
    mouseEventView.mouseMoved(with: event)

    // then: the mouse move sets hovering to true
    expect(mouseEventView.isHovering) == true
  }

  func test_pressGestureRecognizer_mouseDown() {
    // given: a button's mouse event view in the possible state
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView
    let event = createMouseEvent()

    expect(mouseEventView.state) == .possible

    // when: simulating mouse down
    mouseEventView.mouseDown(with: event)

    // then: the gesture state is began
    expect(mouseEventView.state) == .began
  }

  func test_pressGestureRecognizer_mouseDragged() {
    // given: a button's mouse event view
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView
    let event = createMouseEvent()

    // when: simulating mouse down then mouse dragged
    mouseEventView.mouseDown(with: event)
    mouseEventView.mouseDragged(with: event)

    // then: the gesture state is changed
    expect(mouseEventView.state) == .changed
  }

  func test_pressGestureRecognizer_mouseUp() {
    // given: a button's mouse event view
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView
    let event = createMouseEvent()

    // when: simulating mouse down then mouse up
    mouseEventView.mouseDown(with: event)
    mouseEventView.mouseUp(with: event)

    // then: the gesture state is ended
    expect(mouseEventView.state) == .ended
  }

  func test_pressGestureRecognizer_cancel() {
    // given: a button's mouse event view
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView

    // when: cancelling the gesture
    mouseEventView.cancel()

    // then: the gesture state is cancelled
    expect(mouseEventView.state) == .cancelled
  }

  func test_location_isWhereTheEventHappened() {
    // given: a button in a window that the mouse is off
    let buttonView = makeButtonInWindowAwayFromTheMouse()
    let mouseEventView = buttonView.buttonTest.mouseEventView

    // when: the mouse goes down on the button, is dragged, and is released, each at a point of its own
    mouseEventView.mouseDown(with: createMouseEvent(at: CGPoint(x: 10, y: 5), in: buttonView))
    let downLocation = mouseEventView.location(in: buttonView)
    mouseEventView.mouseDragged(with: createMouseEvent(at: CGPoint(x: 150, y: 20), in: buttonView))
    let dragLocation = mouseEventView.location(in: buttonView)
    mouseEventView.mouseUp(with: createMouseEvent(at: CGPoint(x: 90, y: 35), in: buttonView))
    let upLocation = mouseEventView.location(in: buttonView)

    // then: each location is where the event happened, not where the mouse is
    expect(downLocation) == CGPoint(x: 10, y: 5)
    expect(dragLocation) == CGPoint(x: 150, y: 20)
    expect(upLocation) == CGPoint(x: 90, y: 35)
  }

  func test_location_inView_nilView() {
    // given: a button's mouse event view
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView

    // when: getting the location in a nil view
    let location = mouseEventView.location(in: nil)

    // then: the location is zero
    expect(location) == .zero
  }

  func test_hoverHandler_callback() {
    // given: a button's mouse event view with a hover handler recording callbacks
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView

    var hoverCallbackCount = 0
    var lastHoverState: Bool?

    mouseEventView.hoverHandler = { _, isHovering in
      hoverCallbackCount += 1
      lastHoverState = isHovering
    }

    let event = createMouseEvent()

    // when: simulating hover by mouse entered
    mouseEventView.mouseEntered(with: event)

    // then: the handler reports hovering
    expect(hoverCallbackCount) == 1
    expect(lastHoverState) == true

    // when: simulating mouse exited
    mouseEventView.mouseExited(with: event)

    // then: the handler reports not hovering
    expect(hoverCallbackCount) == 2
    expect(lastHoverState) == false
  }

  func test_pressHandler_callback() {
    // given: a button's mouse event view with a press handler recording callbacks
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView

    var pressCallbackCount = 0
    var lastState: GestureRecognizer.State?

    mouseEventView.pressHandler = { view in
      pressCallbackCount += 1
      lastState = view.state
    }

    let event = createMouseEvent()

    // when: simulating a press sequence with mouse down
    mouseEventView.mouseDown(with: event)

    // then: the handler reports began
    expect(pressCallbackCount) == 1
    expect(lastState) == .began

    // when: simulating mouse dragged
    mouseEventView.mouseDragged(with: event)

    // then: the handler reports changed
    expect(pressCallbackCount) == 2
    expect(lastState) == .changed

    // when: simulating mouse up
    mouseEventView.mouseUp(with: event)

    // then: the handler reports ended
    expect(pressCallbackCount) == 3
    expect(lastState) == .ended
  }

  func test_inheritedMouseEventView_behavior() {
    // given: a button's mouse event view
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView

    // Test that it's a subclass of MouseEventView
//    expect(mouseEventView).to(beAnInstanceOf(MouseEventView.self))

    // then: the inherited properties are configured
    expect(mouseEventView.mouseDownCanMoveWindow) == false
    expect(mouseEventView.acceptsFirstMouse(for: nil)) == true
  }

  func test_stateTransitions_sequence() {
    // given: a button's mouse event view in the possible state, for a complete interaction sequence
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView
    let event = createMouseEvent()

    expect(mouseEventView.state) == .possible

    // when: simulating mouse down
    mouseEventView.mouseDown(with: event)

    // then: the gesture state is began
    expect(mouseEventView.state) == .began

    // when: simulating mouse dragged
    mouseEventView.mouseDragged(with: event)

    // then: the gesture state is changed
    expect(mouseEventView.state) == .changed

    // when: simulating mouse up
    mouseEventView.mouseUp(with: event)

    // then: the gesture state is ended
    expect(mouseEventView.state) == .ended
  }

  func test_click_handledAfterTheMouseMovedOn() {
    // given: a button in a window that the mouse is off already
    var tapCount = 0
    let buttonView = makeButtonInWindowAwayFromTheMouse(onTap: { tapCount += 1 })
    let mouseEventView = buttonView.buttonTest.mouseEventView

    // when: the button gets the events of a click on it
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    mouseEventView.mouseDown(with: event)
    mouseEventView.mouseUp(with: event)

    // then: the button is tapped
    expect(tapCount) == 1
  }

  func test_mousePress_movesThePointerWithIt() {
    // given: a button in a window, with the pointer on its mouse event view
    var tapCount = 0
    let buttonView = makeButtonInWindowAwayFromTheMouse(onTap: { tapCount += 1 })
    let mouseEventView = buttonView.buttonTest.mouseEventView
    let eventOnButton = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    let eventOffButton = createMouseEvent(at: CGPoint(x: 50, y: 300), in: buttonView)
    mouseEventView.mouseEntered(with: eventOnButton)
    expect(buttonView.buttonTest.shownState) == .hovered

    // when: the mouse goes down, and is dragged off the button
    mouseEventView.mouseDown(with: eventOnButton)
    mouseEventView.mouseDragged(with: eventOffButton)

    // then: the pointer is off the button, as the press is
    expect(mouseEventView.isHovering) == false

    // when: the mouse is dragged back onto the button
    mouseEventView.mouseDragged(with: eventOnButton)

    // then: the pointer is on the button, and the button shows the press again
    expect(mouseEventView.isHovering) == true
    expect(buttonView.buttonTest.shownState) == .pressed

    // when: the mouse is released off the button
    mouseEventView.mouseUp(with: eventOffButton)

    // then: the button shows its normal state, not its hovered one, and isn't tapped
    expect(buttonView.buttonTest.shownState) == .normal
    expect(tapCount) == 0
  }

  func test_mousePress_buttonLeavesItsWindow() throws {
    for isDragged in [false, true] {
      for removesParent in [false, true] {
        let name = "dragged: \(isDragged), removes the parent: \(removesParent)"

        // given: a button in a window, with the pointer on it and the mouse down
        var tapCount = 0
        let buttonView = makeButtonInWindowAwayFromTheMouse(onTap: { tapCount += 1 })
        let mouseEventView = buttonView.buttonTest.mouseEventView
        let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
        mouseEventView.mouseEntered(with: event)
        mouseEventView.mouseDown(with: event)
        if isDragged {
          mouseEventView.mouseDragged(with: event)
        }
        expect(buttonView.buttonTest.shownState, name) == .pressed

        // when: the button or its parent is removed from the window
        let parent = try buttonView.superview.unwrap()
        let contentView = try parent.superview.unwrap()
        (removesParent ? parent : buttonView).removeFromSuperview()

        // then: the press ends without a tap, since AppKit doesn't send the release to a view without a window
        expect(buttonView.buttonTest.shownState, name) == .normal
        expect(tapCount, name) == 0

        // when: the button is back in the window, and is clicked
        if removesParent {
          contentView.addSubview(parent)
        } else {
          parent.addSubview(buttonView)
        }
        expect(buttonView.buttonTest.shownState, name) == .normal
        mouseEventView.mouseDown(with: event)
        mouseEventView.mouseUp(with: event)

        // then: the button is tapped
        expect(tapCount, name) == 1
      }
    }
  }

  func test_mousePress_buttonMovesToAnotherWindow() {
    // given: a button in a window, with the pointer on it and the mouse down
    var tapCount = 0
    let buttonView = makeButtonInWindowAwayFromTheMouse(onTap: { tapCount += 1 })
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    buttonView.buttonTest.mouseEventView.mouseEntered(with: event)
    buttonView.buttonTest.mouseEventView.mouseDown(with: event)

    // when: the button moves to another window
    let otherWindow = TestWindow()
    otherWindow.contentView?.addSubview(buttonView)

    // then: the press ends without a tap, since the other window doesn't get the release
    expect(buttonView.window) === otherWindow
    expect(buttonView.buttonTest.shownState) == .normal
    expect(tapCount) == 0
  }

  func test_mousePress_buttonMovesInItsWindow() throws {
    // given: a button in a window, with the mouse down on it
    var tapCount = 0
    let buttonView = makeButtonInWindowAwayFromTheMouse(onTap: { tapCount += 1 })
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    buttonView.buttonTest.mouseEventView.mouseDown(with: event)

    // when: the button moves to another parent in the window
    let otherParent = NSView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
    try buttonView.window.unwrap().contentView?.addSubview(otherParent)
    otherParent.addSubview(buttonView)

    // then: the press goes on
    expect(buttonView.buttonTest.shownState) == .pressed

    // when: the mouse is released
    buttonView.buttonTest.mouseEventView.mouseUp(with: event)

    // then: the button is tapped
    expect(tapCount) == 1
  }

  func test_mousePress_secondPressOfAButtonThatLeavesItsWindow() {
    // given: a button with a double tap handler in a window, with the second press of a double tap down
    var tapCount = 0
    var doubleTapCount = 0
    let buttonView = makeButtonInWindowAwayFromTheMouse(onTap: { tapCount += 1 })
    buttonView.buttonTest.scheduler = ManualClock()
    buttonView.onDoubleTap = { doubleTapCount += 1 }
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    buttonView.buttonTest.mouseEventView.mouseDown(with: event)
    buttonView.buttonTest.mouseEventView.mouseUp(with: event)
    buttonView.buttonTest.mouseEventView.mouseDown(with: event)

    // when: the button is removed from the window
    buttonView.removeFromSuperview()

    // then: the first press is a tap, as when a second press is cancelled
    expect(tapCount) == 1
    expect(doubleTapCount) == 0
    expect(buttonView.buttonTest.shownState) == .normal
  }

  func test_pointer_buttonLeavesItsWindow() {
    // given: a button in a window, with the pointer on it
    let buttonView = makeButtonInWindowAwayFromTheMouse()
    buttonView.buttonTest.mouseEventView.mouseEntered(with: createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView))
    expect(buttonView.buttonTest.shownState) == .hovered

    // when: the button is removed from the window
    buttonView.removeFromSuperview()

    // then: the button shows its normal state, since AppKit doesn't tell a view without a window that the pointer left
    expect(buttonView.buttonTest.shownState) == .normal
  }

  func test_mousePress_accessibilityPressRemovesTheButton() {
    // given: a button that its tap handler removes from its window, with the mouse down on it
    var tapCount = 0
    weak var button: ButtonView?
    let buttonView = makeButtonInWindowAwayFromTheMouse(onTap: {
      tapCount += 1
      button?.removeFromSuperview()
    })
    button = buttonView
    buttonView.buttonTest.mouseEventView.mouseDown(with: createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView))

    // when: an assistive technology presses the button
    _ = buttonView.accessibilityPerformPress()

    // then: the button is tapped once, and the press of the mouse ends with the removal
    expect(tapCount) == 1
    expect(buttonView.buttonTest.shownState) == .normal
  }

  func test_tapThatWaits_buttonLeavesItsWindow() {
    // given: a button with a double tap handler in a window, tapped once, whose tap waits for a second press
    var tapCount = 0
    let buttonView = makeButtonInWindowAwayFromTheMouse(onTap: { tapCount += 1 })
    let clock = ManualClock()
    buttonView.buttonTest.scheduler = clock
    buttonView.onDoubleTap = {}
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    buttonView.buttonTest.mouseEventView.mouseDown(with: event)
    buttonView.buttonTest.mouseEventView.mouseUp(with: event)

    // when: the button is removed from the window, and the wait ends
    buttonView.removeFromSuperview()
    expect(tapCount) == 0
    clock.advance(by: 10)

    // then: the button is tapped, since no press was down
    expect(tapCount) == 1
  }

  func test_multipleHoverEvents() {
    // given: a button's mouse event view that is not hovering
    let buttonView = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: {})

    let mouseEventView = buttonView.buttonTest.mouseEventView
    let event = createMouseEvent()

    expect(mouseEventView.isHovering) == false

    // when: simulating mouse entered
    mouseEventView.mouseEntered(with: event)

    // then: the view is hovering
    expect(mouseEventView.isHovering) == true

    // when: simulating mouse entered again
    mouseEventView.mouseEntered(with: event)

    // then: multiple enters maintain the hovering state
    expect(mouseEventView.isHovering) == true

    // when: simulating mouse exited
    mouseEventView.mouseExited(with: event)

    // then: the exit turns off hovering
    expect(mouseEventView.isHovering) == false

    // when: simulating mouse exited again
    mouseEventView.mouseExited(with: event)

    // then: multiple exits maintain the non-hovering state
    expect(mouseEventView.isHovering) == false
  }

  /// Makes a button in a parent view, in a window that is away from where the mouse is.
  ///
  /// - Parameter onTap: The button's tap handler.
  /// - Returns: The button, 100 by 40 points.
  private func makeButtonInWindowAwayFromTheMouse(onTap: @escaping () -> Void = {}) -> ButtonView {
    let buttonView = ButtonView(frame: CGRect(x: 60, y: 80, width: 100, height: 40))
    buttonView.configure(content: { _, _ in
      Text("Test Button")
    }, onTap: onTap)

    let parent = NSView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
    parent.addSubview(buttonView)
    let window = TestWindow()
    window.contentView?.addSubview(parent)
    let mouseLocation = NSEvent.mouseLocation
    window.setFrameOrigin(CGPoint(x: mouseLocation.x + 1000, y: mouseLocation.y + 1000))
    addTeardownBlock {
      // a view doesn't keep its window, so the window stays until the test ends
      withExtendedLifetime(window) {}
    }
    return buttonView
  }
}

// MARK: - Test Utilities

/// Makes a mouse event, for a view that takes any of them as the kind that its method is for.
///
/// - Parameters:
///   - point: Where the event happens, in the view's coordinates.
///   - view: The view, in a window.
/// - Returns: The event.
private func createMouseEvent(at point: CGPoint, in view: NSView) -> NSEvent {
  createMouseEvent(locationInWindow: view.convert(point, to: nil))
}

private func createMouseEvent(locationInWindow: CGPoint = CGPoint(x: 50, y: 50)) -> NSEvent {
  NSEvent.mouseEvent(
    with: .leftMouseDown,
    location: locationInWindow,
    modifierFlags: [],
    timestamp: 0,
    windowNumber: 0,
    context: nil,
    eventNumber: 0,
    clickCount: 1,
    pressure: 1.0
  ) ?? NSEvent()
}

#endif
