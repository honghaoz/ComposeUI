//
//  TestButton.swift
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

@testable import ComposeUI

/// A button view on a clock that the test moves, which shows a color for each state and tells what it does.
final class TestButton {

  /// How a button is set up.
  enum Setup: CaseIterable {

    /// A tap handler only.
    case plain

    /// A tap handler, and the pressed state kept for 5 seconds after a tap.
    case keepsPressedState

    /// A tap handler and a double tap handler, which waits 3 seconds for a second press.
    case doubleTap

    /// A tap handler and a double tap handler, and the pressed state kept after a tap, so the button detects no double
    /// tap.
    case doubleTapAndKeepsPressedState

    var hasDoubleTap: Bool {
      switch self {
      case .plain,
           .keepsPressedState:
        return false
      case .doubleTap,
           .doubleTapAndKeepsPressedState:
        return true
      }
    }

    var keepsPressedState: Bool {
      switch self {
      case .plain,
           .doubleTap:
        return false
      case .keepsPressedState,
           .doubleTapAndKeepsPressedState:
        return true
      }
    }

    /// Whether the button waits for a second tap, which a button that keeps its pressed state after a tap doesn't.
    var detectsDoubleTap: Bool {
      hasDoubleTap && !keepsPressedState
    }
  }

  /// The most waits that an outcome runs, which is more than an input sets off in a button that works.
  static let waitLimit = 100

  /// A point on the button.
  static let pointOnButton = CGPoint(x: 10, y: 10)

  /// A point far off the button, past the distance that a touch stays a press for.
  static let pointOffButton = CGPoint(x: 500, y: 500)

  let view = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))

  /// The clock that the button's waits run on.
  let clock = ManualClock()

  /// The number of times that the tap handler was called.
  private(set) var tapCount = 0

  /// The number of times that the double tap handler was called.
  private(set) var doubleTapCount = 0

  /// The states that the content was made for, since the button was made.
  private(set) var madeStates: [ButtonState] = []

  /// The state that the button showed each time it called a handler.
  private(set) var shownStatesAtHandlers: [ButtonState?] = []

  #if canImport(UIKit)
  private var pressState = GestureRecognizer.State.possible
  private var pressPoint = TestButton.pointOnButton
  #endif

  /// Makes a button view that is laid out and shows its normal state.
  ///
  /// - Parameters:
  ///   - setup: How the button is set up.
  ///   - pressedStateDelay: How long a press waits before it shows.
  ///   - onTap: A block that the tap handler calls, also once the test button is gone.
  init(_ setup: Setup, pressedStateDelay: TimeInterval? = nil, onTap: (() -> Void)? = nil) {
    view.buttonTest.scheduler = clock
    view.doubleTapInterval = Constants.doubleTapWait
    view.pressedStateDurationAfterTap = setup.keepsPressedState ? Constants.pressedStateDuration : nil
    view.pressedStateDelay = pressedStateDelay
    view.configure(
      content: { [weak self] state, _ in
        self?.madeStates.append(state)
        return ColorNode(Self.color(of: state))
      },
      onTap: { [weak self] in
        self?.handlerCalled()
        self?.tapCount += 1
        onTap?()
      },
      onDoubleTap: setup.hasDoubleTap ? { [weak self] in
        self?.handlerCalled()
        self?.doubleTapCount += 1
      } : nil
    )
    #if canImport(UIKit)
    view.buttonTest.pressGestureRecognizer.override(
      locationInView: { [weak self] _ in self?.pressPoint ?? .zero },
      state: { [weak self] in self?.pressState ?? .possible }
    )
    #endif
    view.refresh(animated: false)
    madeStates = []
  }

  /// The state that the button shows, by the color that it renders.
  var shownState: ButtonState? {
    let color = view.contentContainerView.layer().sublayers?.first?.backgroundColor
    return Constants.states.first { Self.color(of: $0).cgColor == color }
  }

  // MARK: - Inputs

  /// Moves a press on the button to a state.
  ///
  /// - Parameters:
  ///   - state: The press's state.
  ///   - point: Where the press is, in the button's coordinates.
  func press(_ state: GestureRecognizer.State, at point: CGPoint = TestButton.pointOnButton) {
    #if canImport(UIKit)
    pressState = state
    pressPoint = point
    view.buttonTest.press()
    #endif
    #if canImport(AppKit)
    view.buttonTest.handlePress(with: state, at: point)
    #endif
  }

  /// Makes the view start showing another button, as a view from the pool does, and refreshes it.
  func reuseView() {
    view.resetInput()
    view.refresh(animated: false)
  }

  #if canImport(AppKit)
  /// Moves the pointer onto the button or off it.
  ///
  /// - Parameter isHovering: Whether the pointer is on the button.
  func hover(_ isHovering: Bool) {
    if isHovering {
      view.buttonTest.mouseEventView.mouseEntered(with: makeMouseEvent())
    } else {
      view.buttonTest.mouseEventView.mouseExited(with: makeMouseEvent())
    }
  }

  /// Presses the button with a key equivalent that it accepts.
  ///
  /// - Parameter isARepeat: Whether the key event is a repeat of a held key.
  func pressKeyEquivalent(isARepeat: Bool = false) {
    view.shouldPerformKeyEquivalent = { _ in true }
    _ = view.performKeyEquivalent(with: makeKeyEvent(isARepeat: isARepeat))
  }
  #endif

  // MARK: - Outcome

  /// Sends an input, lets every wait end, and tells what the button did, as text.
  ///
  /// The text starts with the state that the button shows right after the input, and the handlers that the input
  /// called: `"normal, tap"`. Then, for each wait that ends with a change, comes the time since the input, the state if
  /// it changed, and the handlers called: `"pressed | +2s tap | +7s normal"` is a button that shows its pressed state
  /// right after the input, calls its tap handler 2 seconds later, and shows its normal state 7 seconds after the
  /// input. The text ends with `"still waiting"` when work is still scheduled after `waitLimit` waits.
  ///
  /// - Parameter input: The block that sends the input.
  /// - Returns: The text.
  func outcome(of input: () -> Void) -> String {
    let start = clock.now
    var taps = tapCount
    var doubleTaps = doubleTapCount

    // the handlers that the button called since the last look
    func newCalls() -> [String] {
      let calls = Array(repeating: "tap", count: tapCount - taps)
        + Array(repeating: "double tap", count: doubleTapCount - doubleTaps)
      taps = tapCount
      doubleTaps = doubleTapCount
      return calls
    }

    input()
    var state = shownState
    var parts = [([Self.name(of: state)] + newCalls()).joined(separator: ", ")]

    var waitsLeft = Self.waitLimit
    while waitsLeft > 0, clock.advanceToNextWork() {
      waitsLeft -= 1

      var changes = newCalls()
      if shownState != state {
        state = shownState
        changes.insert(Self.name(of: state), at: 0)
      }
      if !changes.isEmpty {
        parts.append("+\(Self.seconds(clock.now - start))s " + changes.joined(separator: ", "))
      }
    }
    if clock.hasScheduledWork {
      // a wait that schedules itself again never ends, so the text ends here instead of the test hanging
      parts.append("still waiting")
    }
    return parts.joined(separator: " | ")
  }

  /// Records the state that the button shows as it calls a handler.
  private func handlerCalled() {
    shownStatesAtHandlers.append(shownState)
  }

  private static func name(of state: ButtonState?) -> String {
    state.map { "\($0)" } ?? "unknown"
  }

  /// A time in seconds without the digits that adding up times leaves, such as `0.1` for `0.10000000000000009`.
  private static func seconds(_ time: TimeInterval) -> String {
    String(format: "%g", (time * 1e6).rounded() / 1e6)
  }

  private static func color(of state: ButtonState) -> Color {
    switch state {
    case .normal:
      return .red
    case .hovered:
      return .yellow
    case .pressed:
      return .blue
    case .selected:
      return .green
    case .disabled:
      return .gray
    }
  }

  // MARK: - Constants

  private enum Constants {

    /// The time that a button with a double tap handler waits for a second press, in seconds.
    static let doubleTapWait: TimeInterval = 3

    /// The time that a button keeps its pressed state after a tap, in seconds, when it keeps it.
    static let pressedStateDuration: TimeInterval = 5

    static let states: [ButtonState] = [.normal, .hovered, .pressed, .selected, .disabled]
  }
}

#if canImport(AppKit)
/// Makes a mouse event, for a view that takes any of them as the kind that its method is for.
///
/// - Returns: The event.
private func makeMouseEvent() -> NSEvent {
  NSEvent.mouseEvent(
    with: .leftMouseDown,
    location: .zero,
    modifierFlags: [],
    timestamp: 0,
    windowNumber: 0,
    context: nil,
    eventNumber: 0,
    clickCount: 1,
    pressure: 1
  ) ?? NSEvent()
}

/// Makes a key down event.
///
/// - Parameter isARepeat: Whether the event is a repeat of a held key.
/// - Returns: The event.
private func makeKeyEvent(isARepeat: Bool) -> NSEvent {
  NSEvent.keyEvent(
    with: .keyDown,
    location: .zero,
    modifierFlags: [],
    timestamp: 0,
    windowNumber: 0,
    context: nil,
    characters: "a",
    charactersIgnoringModifiers: "a",
    isARepeat: isARepeat,
    keyCode: 0
  ) ?? NSEvent()
}
#endif
