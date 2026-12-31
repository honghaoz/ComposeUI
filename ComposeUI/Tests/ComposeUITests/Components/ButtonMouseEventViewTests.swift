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
    let buttonView = makeButtonInWindowAwayFromTheMouse().view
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
    let button = makeButtonInWindowAwayFromTheMouse()
    let buttonView = button.view
    let mouseEventView = buttonView.buttonTest.mouseEventView

    // when: the button gets the events of a click on it
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    mouseEventView.mouseDown(with: event)
    mouseEventView.mouseUp(with: event)

    // then: the button is tapped
    expect(button.tapCount) == 1
  }

  func test_mousePress_movesThePointerWithIt() {
    // given: a button in a window, with the pointer on its mouse event view
    let button = makeButtonInWindowAwayFromTheMouse()
    let buttonView = button.view
    let mouseEventView = buttonView.buttonTest.mouseEventView
    let eventOnButton = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    let eventOffButton = createMouseEvent(at: CGPoint(x: 50, y: 300), in: buttonView)
    mouseEventView.mouseEntered(with: eventOnButton)
    expect(button.shownState) == .hovered

    // when: the mouse goes down, and is dragged off the button
    mouseEventView.mouseDown(with: eventOnButton)
    mouseEventView.mouseDragged(with: eventOffButton)

    // then: the pointer is off the button, as the press is
    expect(mouseEventView.isHovering) == false

    // when: the mouse is dragged back onto the button
    mouseEventView.mouseDragged(with: eventOnButton)

    // then: the pointer is on the button, and the button shows the press again
    expect(mouseEventView.isHovering) == true
    expect(button.shownState) == .pressed

    // when: the mouse is released off the button
    mouseEventView.mouseUp(with: eventOffButton)

    // then: the button shows its normal state, not its hovered one, and isn't tapped
    expect(button.shownState) == .normal
    expect(button.tapCount) == 0
  }

  func test_mousePress_buttonLeavesItsWindow() throws {
    for isDragged in [false, true] {
      for removesParent in [false, true] {
        let name = "dragged: \(isDragged), removes the parent: \(removesParent)"

        // given: a button in a window, with the pointer on it and the mouse down
        let button = makeButtonInWindowAwayFromTheMouse()
        let buttonView = button.view
        let mouseEventView = buttonView.buttonTest.mouseEventView
        let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
        mouseEventView.mouseEntered(with: event)
        mouseEventView.mouseDown(with: event)
        if isDragged {
          mouseEventView.mouseDragged(with: event)
        }
        expect(button.shownState, name) == .pressed

        // when: the button or its parent is removed from the window
        let parent = try buttonView.superview.unwrap()
        let contentView = try parent.superview.unwrap()
        (removesParent ? parent : buttonView).removeFromSuperview()

        // then: the press ends without a tap, since AppKit doesn't send the release to a view without a window
        expect(button.shownState, name) == .normal
        expect(button.tapCount, name) == 0

        // when: the button is back in the window, and is clicked
        if removesParent {
          contentView.addSubview(parent)
        } else {
          parent.addSubview(buttonView)
        }
        expect(button.shownState, name) == .normal
        mouseEventView.mouseDown(with: event)
        mouseEventView.mouseUp(with: event)

        // then: the button is tapped
        expect(button.tapCount, name) == 1
      }
    }
  }

  func test_mousePress_buttonMovesToAnotherWindow() {
    // given: a button in a window, with the pointer on it and the mouse down
    let button = makeButtonInWindowAwayFromTheMouse()
    let buttonView = button.view
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    buttonView.buttonTest.mouseEventView.mouseEntered(with: event)
    buttonView.buttonTest.mouseEventView.mouseDown(with: event)

    // when: the button moves to another window
    let otherWindow = TestWindow()
    otherWindow.contentView?.addSubview(buttonView)

    // then: the press ends without a tap, since the other window doesn't get the release
    expect(buttonView.window) === otherWindow
    expect(button.shownState) == .normal
    expect(button.tapCount) == 0
  }

  func test_mousePress_buttonMovesInItsWindow() throws {
    // given: a button in a window, with the mouse down on it
    let button = makeButtonInWindowAwayFromTheMouse()
    let buttonView = button.view
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    buttonView.buttonTest.mouseEventView.mouseDown(with: event)

    // when: the button moves to another parent in the window
    let otherParent = NSView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
    try buttonView.window.unwrap().contentView?.addSubview(otherParent)
    otherParent.addSubview(buttonView)

    // then: the press goes on
    expect(button.shownState) == .pressed

    // when: the mouse is released
    buttonView.buttonTest.mouseEventView.mouseUp(with: event)

    // then: the button is tapped
    expect(button.tapCount) == 1
  }

  func test_mousePress_secondPressOfAButtonThatLeavesItsWindow() {
    // given: a button with a double tap handler in a window, with the second press of a double tap down
    let button = makeButtonInWindowAwayFromTheMouse(.doubleTap)
    let buttonView = button.view
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    buttonView.buttonTest.mouseEventView.mouseDown(with: event)
    buttonView.buttonTest.mouseEventView.mouseUp(with: event)
    buttonView.buttonTest.mouseEventView.mouseDown(with: event)

    // when: the button is removed from the window
    buttonView.removeFromSuperview()

    // then: the first press is a tap, as when a second press is cancelled
    expect(button.tapCount) == 1
    expect(button.doubleTapCount) == 0
    expect(button.shownState) == .normal
  }

  func test_click_staysWithTheButton() throws {
    // given: a button in a view that records the mouse events it gets
    let button = makeButtonInWindowAwayFromTheMouse()
    let outerView = EventRecordingView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
    try button.view.superview.unwrap().addSubview(outerView)
    outerView.addSubview(button.view)
    let mouseEventView = button.view.buttonTest.mouseEventView
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: button.view)

    // when: the mouse clicks the button, with a drag
    mouseEventView.mouseDown(with: event)
    mouseEventView.mouseDragged(with: event)
    mouseEventView.mouseUp(with: event)

    // then: only the button gets the click
    expect(button.tapCount) == 1
    expect(outerView.events) == []

    // when: the right mouse button goes down on the button
    mouseEventView.rightMouseDown(with: event)

    // then: the outer view gets it, such as for a menu
    expect(outerView.events) == ["right mouse down"]
  }

  func test_click_throughAViewOverTheButton() throws {
    for makeCover in [{ ClickThroughView() }, { ClickThroughImageView() }] as [() -> NSView] {
      // given: a button under a view that takes no clicks itself
      let button = makeButtonInWindowAwayFromTheMouse()
      let cover = makeCover()
      let name = "\(type(of: cover))"
      let parent = try button.view.superview.unwrap()
      cover.frame = button.view.frame
      parent.addSubview(cover)
      let mouse = try makeMouse(on: button.view)
      expect(mouse.clickedView, name) === cover

      // when: the mouse goes down on the view, and is dragged off it
      mouse.down()
      expect(button.shownState, name) == .pressed
      mouse.drag(to: mouse.offButton)

      // then: the button doesn't show the press
      expect(button.shownState, name) == .normal

      // when: the mouse is dragged back
      mouse.drag(to: mouse.onButton)

      // then: the button shows the press again
      expect(button.shownState, name) == .pressed

      // when: the mouse is dragged off the button again, and released there
      mouse.drag(to: mouse.offButton)
      mouse.up(at: mouse.offButton)

      // then: the press ends without a tap
      expect(button.shownState, name) == .normal
      expect(button.tapCount, name) == 0

      // when: the mouse is released off the button without a drag before it
      mouse.down()
      mouse.up(at: mouse.offButton)

      // then: the press ends without a tap too
      expect(button.shownState, name) == .normal
      expect(button.tapCount, name) == 0

      // when: the view is clicked
      mouse.down()
      mouse.up(at: mouse.onButton)

      // then: the button is tapped once
      expect(button.tapCount, name) == 1
      expect(button.shownState, name) != .pressed
    }
  }

  func test_click_throughAView_onAButtonThatIsNotInteractive() throws {
    // given: a button in a compose view, under a view that takes no clicks itself
    var isInteractive = false
    let button = makeButtonInWindowAwayFromTheMouse()
    let frame = button.view.frame
    let parent = try button.view.superview.unwrap()
    let cover = ClickThroughView(frame: CGRect(origin: .zero, size: frame.size))
    let composeView = ComposeView {
      ZStack {
        ViewNode(button.view).interactive(isInteractive)
        ViewNode(cover)
      }
    }
    composeView.frame = frame
    parent.addSubview(composeView)
    composeView.refresh(animated: false)
    let mouse = try makeMouse(on: button.view)
    expect(mouse.clickedView) === cover

    // when: the view is clicked
    mouse.down()
    expect(button.shownState) == .normal
    mouse.up(at: mouse.onButton)

    // then: the button isn't tapped
    expect(button.tapCount) == 0

    // when: the view is clicked with the button interactive
    isInteractive = true
    composeView.refresh(animated: false)
    mouse.down()
    mouse.up(at: mouse.onButton)

    // then: the button is tapped
    expect(button.tapCount) == 1
  }

  func test_click_throughAViewThatLeavesDuringThePress() throws {
    // given: a button with the mouse down on it, through a view over it
    let button = makeButtonInWindowAwayFromTheMouse()
    let cover = ClickThroughView(frame: button.view.frame)
    try button.view.superview.unwrap().addSubview(cover)
    let mouse = try makeMouse(on: button.view)
    mouse.down()
    expect(button.shownState) == .pressed

    // when: the view is removed, and the mouse is released off the button
    cover.removeFromSuperview()
    mouse.up(at: mouse.offButton)

    // then: the press ends without a tap
    expect(button.shownState) == .normal
    expect(button.tapCount) == 0
  }

  func test_click_throughAViewOverAButtonThatLeavesDuringThePress() throws {
    // given: a button with the mouse down on it, through a view over it
    let button = makeButtonInWindowAwayFromTheMouse()
    let cover = ClickThroughView(frame: button.view.frame)
    let parent = try button.view.superview.unwrap()
    parent.addSubview(cover)
    let mouse = try makeMouse(on: button.view)
    mouse.down()

    // when: the button is removed, comes back, and the mouse is released on it
    button.view.removeFromSuperview()
    parent.addSubview(button.view)
    mouse.drag(to: mouse.onButton)
    mouse.up(at: mouse.onButton)

    // then: the press ended with the removal, so the release isn't a tap
    expect(button.shownState) != .pressed
    expect(button.tapCount) == 0
  }

  func test_doubleClick_throughAViewThatStopsTakingClicks() throws {
    // given: a button that was clicked through a view over it, which takes no clicks from then on
    let button = makeButtonInWindowAwayFromTheMouse()
    let cover = ClickThroughView(frame: button.view.frame)
    try button.view.superview.unwrap().addSubview(cover)
    let mouse = try makeMouse(on: button.view)
    mouse.down()
    mouse.up(at: mouse.onButton)
    expect(button.tapCount) == 1
    cover.ignoreHitTest = true
    expect(mouse.clickedView) !== cover

    // when: the mouse goes down again, as the second click of a double click, which AppKit sends to the same view
    mouse.down(clickCount: 2)

    // then: the button shows the press
    expect(button.shownState) == .pressed

    // when: the mouse is released off the button
    mouse.up(at: mouse.offButton)

    // then: the press ends without a tap
    expect(button.shownState) == .normal
    expect(button.tapCount) == 1
  }

  func test_click_throughAViewThatTakesTheRelease() throws {
    for isInAnotherWindow in [false, true] {
      // given: a button with the mouse down on it, through a view that tracks the mouse itself until the release
      let name = "isInAnotherWindow: \(isInAnotherWindow)"
      let button = makeButtonInWindowAwayFromTheMouse()
      let cover = MouseTrackingView(frame: button.view.frame)
      try button.view.superview.unwrap().addSubview(cover)
      let mouse = try makeMouse(on: button.view)
      mouse.postUp(at: mouse.offButton)
      mouse.down()
      expect(cover.releaseCount, name) == 1
      expect(button.tapCount, name) == 0

      // when: the mouse goes down somewhere else, and is released where the button is in its window
      let otherButton = makeButtonInWindowAwayFromTheMouse()
      let otherMouse = try isInAnotherWindow ? makeMouse(on: otherButton.view) : mouse
      otherMouse.down(at: otherMouse.offButton)

      // then: the button's press ends
      expect(button.shownState, name) == .normal

      otherMouse.up(at: mouse.onButton)

      // then: the button isn't tapped
      expect(button.tapCount, name) == 0
      expect(button.shownState, name) == .normal

      // when: the button is clicked through the view again, which leaves the release to AppKit now
      cover.tracksMouse = false
      mouse.down()
      expect(button.shownState, name) == .pressed
      mouse.up(at: mouse.onButton)

      // then: the button is tapped once
      expect(button.tapCount, name) == 1
    }
  }

  func test_click_onAButtonOverTheButton() throws {
    // given: a button under another button, each in a container
    let bottomButton = makeButtonInWindowAwayFromTheMouse()
    let topButton = TestButton(.plain)
    topButton.view.frame = bottomButton.view.frame
    let topContainer = HitTestView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
    topContainer.addSubview(topButton.view)
    try bottomButton.view.window.unwrap().contentView?.addSubview(topContainer)
    let mouse = try makeMouse(on: bottomButton.view)

    // when: the buttons are clicked
    mouse.down()

    // then: only the top button is pressed
    expect(topButton.shownState) == .pressed
    expect(bottomButton.shownState) == .normal

    // when: the mouse is released
    mouse.up(at: mouse.onButton)

    // then: only the top button is tapped
    expect(topButton.tapCount) == 1
    expect(bottomButton.tapCount) == 0

    // when: the second click of a double click comes, which AppKit sends to the top button also when that takes no
    // clicks any more, and the top button leaves before the release
    topContainer.takesClicks = false
    mouse.down(clickCount: 2)
    expect(bottomButton.shownState) == .normal
    topContainer.removeFromSuperview()
    mouse.up(at: mouse.offButton)

    // then: no button stays pressed or is tapped
    expect(topButton.shownState) == .normal
    expect(topButton.tapCount) == 1
    expect(bottomButton.shownState) == .normal
    expect(bottomButton.tapCount) == 0
  }

  func test_mouseDragAndRelease_withoutAPress() {
    // given: a button that isn't pressed
    let button = makeButtonInWindowAwayFromTheMouse()
    let mouseEventView = button.view.buttonTest.mouseEventView
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: button.view)
    let state = mouseEventView.state

    // when: it gets a drag and a release
    mouseEventView.mouseDragged(with: event)
    mouseEventView.mouseUp(with: event)

    // then: nothing happens
    expect(mouseEventView.state) == state
    expect(button.shownState) == .normal
    expect(button.tapCount) == 0
  }

  func test_controlClick_opensTheMenuOfTheButton() throws {
    // given: a button in a view, each of which may have a menu, and a record of the menus that open
    let button = makeButtonInWindowAwayFromTheMouse()
    let outerView = try button.view.superview.unwrap()
    let mouseEventView = button.view.buttonTest.mouseEventView
    let menu = NSMenu()
    var openedMenus: [(menu: NSMenu, view: NSView)] = []
    let open: @convention(block) (AnyObject, NSMenu, NSEvent, NSView) -> Void = { _, menu, _, view in
      openedMenus.append((menu, view))
    }
    let method = try class_getClassMethod(NSMenu.self, #selector(NSMenu.popUpContextMenu(_:with:for:))).unwrap()
    let implementation = imp_implementationWithBlock(open)
    let originalImplementation = method_setImplementation(method, implementation)
    defer {
      method_setImplementation(method, originalImplementation)
      imp_removeBlock(implementation)
    }
    func click(_ modifierFlags: NSEvent.ModifierFlags) {
      let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: button.view, modifierFlags: modifierFlags)
      mouseEventView.mouseDown(with: event)
      mouseEventView.mouseUp(with: event)
    }

    // when: a button with a menu is clicked with the Control key down
    button.view.menu = menu
    click(.control)

    // then: its menu opens, and the button isn't pressed
    expect(openedMenus.count) == 1
    expect(openedMenus.first?.menu) === menu
    expect(openedMenus.first?.view) === button.view
    expect(button.tapCount) == 0
    expect(button.madeStates.contains(.pressed)) == false

    // when: it's clicked without the Control key
    click([])

    // then: the button is tapped
    expect(openedMenus.count) == 1
    expect(button.tapCount) == 1

    // when: only the view around the button has a menu, and the button is clicked with the Control key down
    button.view.menu = nil
    outerView.menu = menu
    click(.control)

    // then: the button is tapped, as an `NSButton` is
    expect(openedMenus.count) == 1
    expect(button.tapCount) == 2
  }

  func test_click_leavesTheKeyboardFocus() throws {
    // given: a list that scrolls, with a text field that has the keyboard focus, and a button
    let textField = NSTextField(string: "text")
    var tapCount = 0
    var buttonView: ButtonView?
    let list = ComposeView {
      VStack {
        ViewNode(textField)
          .frame(width: .flexible, height: 40)
        ButtonNode(content: { _ in ColorNode(.red) }, onTap: { tapCount += 1 })
          .onUpdate { item, _ in buttonView = item.view as? ButtonView }
          .frame(width: .flexible, height: 40)
        ColorNode(.gray)
          .frame(width: .flexible, height: 1000)
      }
    }
    list.frame = CGRect(x: 0, y: 0, width: 200, height: 200)
    let window = TestWindow()
    window.contentView?.addSubview(list)
    list.refresh(animated: false)
    window.makeFirstResponder(textField)
    let firstResponder = try window.firstResponder.unwrap()
    expect((firstResponder as? NSView)?.isDescendant(of: textField)) == true

    // when: the mouse clicks the button
    let button = try buttonView.unwrap()
    let event = createMouseEvent(at: CGPoint(x: 10, y: 10), in: button)
    button.buttonTest.mouseEventView.mouseDown(with: event)
    button.buttonTest.mouseEventView.mouseUp(with: event)

    // then: the button is tapped, and the text field keeps the focus
    expect(tapCount) == 1
    expect(window.firstResponder) === firstResponder
  }

  func test_pointer_buttonLeavesItsWindow() {
    // given: a button in a window, with the pointer on it
    let button = makeButtonInWindowAwayFromTheMouse()
    let buttonView = button.view
    buttonView.buttonTest.mouseEventView.mouseEntered(with: createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView))
    expect(button.shownState) == .hovered

    // when: the button is removed from the window
    buttonView.removeFromSuperview()

    // then: the button shows its normal state, since AppKit doesn't tell a view without a window that the pointer left
    expect(button.shownState) == .normal
  }

  func test_mousePress_accessibilityPressRemovesTheButton() {
    // given: a button that its tap handler removes from its window, with the mouse down on it
    weak var view: ButtonView?
    let button = makeButtonInWindowAwayFromTheMouse(onTap: { view?.removeFromSuperview() })
    view = button.view
    button.view.buttonTest.mouseEventView.mouseDown(with: createMouseEvent(at: CGPoint(x: 50, y: 20), in: button.view))

    // when: an assistive technology presses the button
    _ = button.view.accessibilityPerformPress()

    // then: the button is tapped once, and the press of the mouse ends with the removal
    expect(button.tapCount) == 1
    expect(button.shownState) == .normal
  }

  func test_tapThatWaits_buttonLeavesItsWindow() {
    // given: a button with a double tap handler in a window, tapped once, whose tap waits for a second press
    let button = makeButtonInWindowAwayFromTheMouse(.doubleTap)
    let buttonView = button.view
    let event = createMouseEvent(at: CGPoint(x: 50, y: 20), in: buttonView)
    buttonView.buttonTest.mouseEventView.mouseDown(with: event)
    buttonView.buttonTest.mouseEventView.mouseUp(with: event)

    // when: the button is removed from the window, and the wait ends
    buttonView.removeFromSuperview()
    expect(button.tapCount) == 0
    button.clock.advance(by: 10)

    // then: the button is tapped, since no press was down
    expect(button.tapCount) == 1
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
  /// - Parameters:
  ///   - setup: How the button is set up.
  ///   - onTap: A block that the tap handler calls.
  /// - Returns: The button, 100 by 100 points.
  private func makeButtonInWindowAwayFromTheMouse(_ setup: TestButton.Setup = .plain, onTap: (() -> Void)? = nil) -> TestButton {
    let button = TestButton(setup, onTap: onTap)
    button.view.frame.origin = CGPoint(x: 60, y: 80)

    let parent = NSView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
    parent.addSubview(button.view)
    let window = TestWindow()
    window.contentView?.addSubview(parent)
    let mouseLocation = NSEvent.mouseLocation
    window.setFrameOrigin(CGPoint(x: mouseLocation.x + 1000, y: mouseLocation.y + 1000))
    addTeardownBlock {
      // a view doesn't keep its window, so the window stays until the test ends
      withExtendedLifetime(window) {}
    }
    return button
  }

  /// Makes a mouse that clicks a button in a window.
  private func makeMouse(on button: ButtonView) throws -> Mouse {
    let window = try button.window.unwrap()
    // AppKit handles no click on a window that isn't on screen
    window.orderFront(nil)
    addTeardownBlock {
      window.orderOut(nil)
    }
    window.contentView?.layoutSubtreeIfNeeded()
    return Mouse(on: button, in: window)
  }
}

// MARK: - Test Utilities

/// A view that records the mouse events that it gets.
private final class EventRecordingView: NSView {

  private(set) var events: [String] = []

  override func mouseDown(with event: NSEvent) {
    events.append("mouse down")
  }

  override func mouseDragged(with event: NSEvent) {
    events.append("mouse dragged")
  }

  override func mouseUp(with event: NSEvent) {
    events.append("mouse up")
  }

  override func rightMouseDown(with event: NSEvent) {
    events.append("right mouse down")
  }
}

/// A view that passes the clicks on it on, as `NSView` does.
private final class ClickThroughView: NSView {

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
    // the test runner's app isn't active
    true
  }
}

/// An image view that passes the clicks on it on, as `NSImageView` does.
private final class ClickThroughImageView: NSImageView {

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
    // the test runner's app isn't active
    true
  }
}

/// A view that passes a click on, and then takes the release itself, as a view that drags its window does.
private final class MouseTrackingView: NSView {

  /// Whether the view takes the release.
  var tracksMouse = true

  /// How many releases the view took.
  private(set) var releaseCount = 0

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
    true
  }

  override func mouseDown(with event: NSEvent) {
    super.mouseDown(with: event)
    if tracksMouse, window?.nextEvent(matching: .leftMouseUp, until: Date(timeIntervalSinceNow: 1), inMode: .eventTracking, dequeue: true) != nil {
      releaseCount += 1
    }
  }
}

/// A view that can keep clicks from itself and its subviews.
private final class HitTestView: NSView {

  var takesClicks = true

  override func hitTest(_ point: NSPoint) -> NSView? {
    takesClicks ? super.hitTest(point) : nil
  }
}

/// The left mouse button, whose events go through the application, as a real one's do.
private struct Mouse {

  /// A point on the button, in the window's coordinates.
  let onButton: CGPoint

  /// A point off the button, in the window's coordinates.
  let offButton: CGPoint

  private let window: NSWindow

  /// - Parameters:
  ///   - button: The button.
  ///   - window: The button's window.
  init(on button: ButtonView, in window: NSWindow) {
    self.window = window
    onButton = button.convert(CGPoint(x: button.bounds.midX, y: button.bounds.midY), to: nil)
    offButton = button.convert(CGPoint(x: button.bounds.midX, y: button.bounds.maxY + 100), to: nil)
  }

  /// The view that a click on the button goes to.
  var clickedView: NSView? {
    window.contentView?.superview?.hitTest(onButton)
  }

  func down(clickCount: Int = 1) {
    send(.leftMouseDown, at: onButton, clickCount: clickCount)
  }

  func down(at point: CGPoint) {
    send(.leftMouseDown, at: point)
  }

  func drag(to point: CGPoint) {
    send(.leftMouseDragged, at: point)
  }

  func up(at point: CGPoint) {
    send(.leftMouseUp, at: point)
  }

  /// Queues a release, for a view that waits for it while it handles the mouse down.
  func postUp(at point: CGPoint) {
    NSApplication.shared.postEvent(makeEvent(.leftMouseUp, at: point), atStart: false)
  }

  private func send(_ type: NSEvent.EventType, at point: CGPoint, clickCount: Int = 1) {
    NSApplication.shared.sendEvent(makeEvent(type, at: point, clickCount: clickCount))
  }

  private func makeEvent(_ type: NSEvent.EventType, at point: CGPoint, clickCount: Int = 1) -> NSEvent {
    NSEvent.mouseEvent(
      with: type,
      location: point,
      modifierFlags: [],
      timestamp: ProcessInfo.processInfo.systemUptime,
      windowNumber: window.windowNumber,
      context: nil,
      eventNumber: 0,
      clickCount: clickCount,
      pressure: 1
    )! // swiftlint:disable:this force_unwrapping
  }
}

/// Makes a mouse event, for a view that takes any of them as the kind that its method is for.
///
/// - Parameters:
///   - point: Where the event happens, in the view's coordinates.
///   - view: The view, in a window.
///   - modifierFlags: The modifier keys that are down with the event.
/// - Returns: The event.
private func createMouseEvent(at point: CGPoint, in view: NSView, modifierFlags: NSEvent.ModifierFlags = []) -> NSEvent {
  createMouseEvent(locationInWindow: view.convert(point, to: nil), modifierFlags: modifierFlags)
}

private func createMouseEvent(locationInWindow: CGPoint = CGPoint(x: 50, y: 50), modifierFlags: NSEvent.ModifierFlags = []) -> NSEvent {
  NSEvent.mouseEvent(
    with: .leftMouseDown,
    location: locationInWindow,
    modifierFlags: modifierFlags,
    timestamp: 0,
    windowNumber: 0,
    context: nil,
    eventNumber: 0,
    clickCount: 1,
    pressure: 1.0
  ) ?? NSEvent()
}

#endif
