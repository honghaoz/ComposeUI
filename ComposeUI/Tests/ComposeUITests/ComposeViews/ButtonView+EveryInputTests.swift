//
//  ButtonView+EveryInputTests.swift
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

/// Pins what a button does today with each input in each phase of a press, whether or not it's meant, so that a change
/// to how `ButtonView` keeps its state shows as a changed outcome.
///
/// Each test is a table for one setup of a button: for each phase that the button can be in, what it does with each
/// input, as the text that `TestButton.outcome(of:)` returns. `"pressed | +2s tap | +7s normal"` is a button that shows
/// its pressed state right after the input, calls its tap handler 2 seconds later, and shows its normal state 7 seconds
/// after the input. The waits differ, so that the times tell them apart: 3 seconds for a second press, 5 seconds of
/// pressed state kept after a tap, and 0.1 seconds for a key equivalent's press.
///
/// Only a Mac has a pointer, key equivalents and an assistive technology's press, so the rows of those inputs and of
/// the phase of a key equivalent are checked on a Mac only.
final class ButtonView_EveryInputTests: XCTestCase {

  // MARK: - Every Input In Every Phase

  func test_everyInputInEveryPhase_plain() {
    // given: what a button with only a tap handler does with each input in each phase
    let outcomes: [Phase: [Input: String]] = [
      .noPress: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "normal, tap",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "normal",
        .viewIsReused: "normal",
        .selected: "selected",
        .pointerEnters: "hovered",
        .keyEquivalent: "pressed | +0.1s normal, tap",
        .accessibilityPress: "normal, tap",
      ],
      .pressDown: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "normal, tap",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "pressed",
        .viewIsReused: "normal",
        .selected: "pressed",
        .pointerEnters: "pressed",
        .keyEquivalent: "pressed | +0.1s normal, tap",
        .accessibilityPress: "normal, tap",
      ],
      .pressDownOffButton: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "normal, tap",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "normal",
        .viewIsReused: "normal",
        .selected: "selected",
        .pointerEnters: "hovered",
        .keyEquivalent: "pressed | +0.1s normal, tap",
        .accessibilityPress: "normal, tap",
      ],
      .keyEquivalentDown: [
        .pressBegins: "pressed | +0.1s normal, tap",
        .pressMovesOffButton: "normal | +0.1s tap",
        .pressMovesOntoButton: "pressed | +0.1s normal, tap",
        .pressEndsOnButton: "normal, tap | +0.1s tap",
        .pressEndsOffButton: "normal | +0.1s tap",
        .pressIsCancelled: "normal | +0.1s tap",
        .nothing: "pressed | +0.1s normal, tap",
        .viewIsReused: "normal | +0.1s tap",
        .selected: "pressed | +0.1s selected, tap",
        .pointerEnters: "pressed | +0.1s hovered, tap",
        .keyEquivalent: "pressed | +0.1s normal, tap | +0.1s tap",
        .accessibilityPress: "normal, tap | +0.1s tap",
      ],
    ]

    // then: a button in each phase does it
    check(.plain, outcomes)
  }

  func test_everyInputInEveryPhase_keepsPressedState() {
    // given: what a button that keeps its pressed state after a tap does with each input in each phase
    let outcomes: [Phase: [Input: String]] = [
      .noPress: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "pressed, tap | +5s normal",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "normal",
        .viewIsReused: "normal",
        .selected: "selected",
        .pointerEnters: "hovered",
        .keyEquivalent: "pressed | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +5s normal",
      ],
      .pressDown: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "pressed, tap | +5s normal",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "pressed",
        .viewIsReused: "normal",
        .selected: "pressed",
        .pointerEnters: "pressed",
        .keyEquivalent: "pressed | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +5s normal",
      ],
      .pressDownOffButton: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "pressed, tap | +5s normal",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "normal",
        .viewIsReused: "normal",
        .selected: "selected",
        .pointerEnters: "hovered",
        .keyEquivalent: "pressed | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +5s normal",
      ],
      .keepsPressedStateAfterATap: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "pressed | +4s normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "pressed, tap | +5s normal",
        .pressEndsOffButton: "pressed | +4s normal",
        .pressIsCancelled: "pressed | +4s normal",
        .nothing: "pressed | +4s normal",
        .viewIsReused: "normal",
        .selected: "pressed | +4s selected",
        .pointerEnters: "pressed | +4s hovered",
        .keyEquivalent: "pressed | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +5s normal",
      ],
      .keyEquivalentDown: [
        .pressBegins: "pressed | +0.1s tap | +5.1s normal",
        .pressMovesOffButton: "normal | +0.1s pressed, tap | +5.1s normal",
        .pressMovesOntoButton: "pressed | +0.1s tap | +5.1s normal",
        .pressEndsOnButton: "pressed, tap | +0.1s tap | +5.1s normal",
        .pressEndsOffButton: "normal | +0.1s pressed, tap | +5.1s normal",
        .pressIsCancelled: "normal | +0.1s pressed, tap | +5.1s normal",
        .nothing: "pressed | +0.1s tap | +5.1s normal",
        .viewIsReused: "normal | +0.1s pressed, tap | +5.1s normal",
        .selected: "pressed | +0.1s tap | +5.1s selected",
        .pointerEnters: "pressed | +0.1s tap | +5.1s hovered",
        .keyEquivalent: "pressed | +0.1s tap | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +0.1s tap | +5.1s normal",
      ],
    ]

    // then: a button in each phase does it
    check(.keepsPressedState, outcomes)
  }

  func test_everyInputInEveryPhase_doubleTap() {
    // given: what a button with a double tap handler does with each input in each phase
    let outcomes: [Phase: [Input: String]] = [
      .noPress: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "normal, tap",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "normal",
        .viewIsReused: "normal",
        .selected: "selected",
        .pointerEnters: "hovered",
        .keyEquivalent: "pressed | +0.1s normal, tap",
        .accessibilityPress: "normal, tap",
      ],
      .pressDown: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "normal | +2s tap",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "pressed",
        .viewIsReused: "normal",
        .selected: "pressed",
        .pointerEnters: "pressed",
        .keyEquivalent: "pressed | +0.1s normal, tap",
        .accessibilityPress: "normal, tap",
      ],
      .pressDownOffButton: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "normal | +2s tap",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "normal",
        .viewIsReused: "normal",
        .selected: "selected",
        .pointerEnters: "hovered",
        .keyEquivalent: "pressed | +0.1s normal, tap",
        .accessibilityPress: "normal, tap",
      ],
      .pressDownAfterTheDoubleTapWait: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "normal, tap",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "pressed",
        .viewIsReused: "normal",
        .selected: "pressed",
        .pointerEnters: "pressed",
        .keyEquivalent: "pressed | +0.1s normal, tap",
        .accessibilityPress: "normal, tap",
      ],
      .tapWaitsForASecondPress: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal | +2s tap",
        .pressMovesOntoButton: "pressed | +2s normal, tap",
        .pressEndsOnButton: "normal | +2s tap",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "normal | +2s tap",
        .viewIsReused: "normal",
        .selected: "selected | +2s tap",
        .pointerEnters: "hovered | +2s tap",
        .keyEquivalent: "pressed | +0.1s normal, tap",
        .accessibilityPress: "normal, tap",
      ],
      .secondPressDown: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "normal, double tap",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "pressed",
        .viewIsReused: "normal",
        .selected: "pressed",
        .pointerEnters: "pressed",
        .keyEquivalent: "pressed | +0.1s normal, tap",
        .accessibilityPress: "normal, tap",
      ],
      .keyEquivalentDown: [
        .pressBegins: "pressed | +0.1s normal, tap",
        .pressMovesOffButton: "normal | +0.1s tap",
        .pressMovesOntoButton: "pressed | +0.1s normal, tap",
        .pressEndsOnButton: "normal, tap | +0.1s tap",
        .pressEndsOffButton: "normal | +0.1s tap",
        .pressIsCancelled: "normal | +0.1s tap",
        .nothing: "pressed | +0.1s normal, tap",
        .viewIsReused: "normal | +0.1s tap",
        .selected: "pressed | +0.1s selected, tap",
        .pointerEnters: "pressed | +0.1s hovered, tap",
        .keyEquivalent: "pressed | +0.1s normal, tap | +0.1s tap",
        .accessibilityPress: "normal, tap | +0.1s tap",
      ],
    ]

    // then: a button in each phase does it
    check(.doubleTap, outcomes)
  }

  func test_everyInputInEveryPhase_doubleTapAndKeepsPressedState() {
    // given: what a button with a double tap handler, which keeps its pressed state after a tap, does with each input
    // in each phase
    let outcomes: [Phase: [Input: String]] = [
      .noPress: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "pressed, tap | +5s normal",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "normal",
        .viewIsReused: "normal",
        .selected: "selected",
        .pointerEnters: "hovered",
        .keyEquivalent: "pressed | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +5s normal",
      ],
      .pressDown: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "pressed | +2s tap | +7s normal",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "pressed",
        .viewIsReused: "normal",
        .selected: "pressed",
        .pointerEnters: "pressed",
        .keyEquivalent: "pressed | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +5s normal",
      ],
      .pressDownOffButton: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "pressed | +2s tap | +7s normal",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "normal",
        .viewIsReused: "normal",
        .selected: "selected",
        .pointerEnters: "hovered",
        .keyEquivalent: "pressed | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +5s normal",
      ],
      .pressDownAfterTheDoubleTapWait: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "pressed, tap | +5s normal",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "pressed",
        .viewIsReused: "normal",
        .selected: "pressed",
        .pointerEnters: "pressed",
        .keyEquivalent: "pressed | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +5s normal",
      ],
      .tapWaitsForASecondPress: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "pressed | +2s tap | +7s normal",
        .pressMovesOntoButton: "pressed | +2s tap | +7s normal",
        .pressEndsOnButton: "pressed | +2s tap | +7s normal",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "pressed | +2s tap | +7s normal",
        .viewIsReused: "normal",
        .selected: "pressed | +2s tap | +7s selected",
        .pointerEnters: "pressed | +2s tap | +7s hovered",
        .keyEquivalent: "pressed | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +5s normal",
      ],
      .secondPressDown: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "normal, double tap",
        .pressEndsOffButton: "normal",
        .pressIsCancelled: "normal",
        .nothing: "pressed",
        .viewIsReused: "normal",
        .selected: "pressed",
        .pointerEnters: "pressed",
        .keyEquivalent: "pressed | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +5s normal",
      ],
      .keepsPressedStateAfterATap: [
        .pressBegins: "pressed",
        .pressMovesOffButton: "pressed | +4s normal",
        .pressMovesOntoButton: "pressed",
        .pressEndsOnButton: "pressed, tap | +5s normal",
        .pressEndsOffButton: "pressed | +4s normal",
        .pressIsCancelled: "pressed | +4s normal",
        .nothing: "pressed | +4s normal",
        .viewIsReused: "normal",
        .selected: "pressed | +4s selected",
        .pointerEnters: "pressed | +4s hovered",
        .keyEquivalent: "pressed | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +5s normal",
      ],
      .keyEquivalentDown: [
        .pressBegins: "pressed | +0.1s tap | +5.1s normal",
        .pressMovesOffButton: "normal | +0.1s pressed, tap | +5.1s normal",
        .pressMovesOntoButton: "pressed | +0.1s tap | +5.1s normal",
        .pressEndsOnButton: "pressed, tap | +0.1s tap | +5.1s normal",
        .pressEndsOffButton: "normal | +0.1s pressed, tap | +5.1s normal",
        .pressIsCancelled: "normal | +0.1s pressed, tap | +5.1s normal",
        .nothing: "pressed | +0.1s tap | +5.1s normal",
        .viewIsReused: "normal | +0.1s pressed, tap | +5.1s normal",
        .selected: "pressed | +0.1s tap | +5.1s selected",
        .pointerEnters: "pressed | +0.1s tap | +5.1s hovered",
        .keyEquivalent: "pressed | +0.1s tap | +0.1s tap | +5.1s normal",
        .accessibilityPress: "pressed, tap | +0.1s tap | +5.1s normal",
      ],
    ]

    // then: a button in each phase does it
    check(.doubleTapAndKeepsPressedState, outcomes)
  }

  // MARK: - A Press In Another State

  func test_pressIsPossible_doesNothing() {
    for setup in TestButton.Setup.allCases {
      for phase in Phase.allCases where phase.applies(to: setup) {
        // given: two buttons in a phase
        let button = TestButton(setup)
        phase.enter(button)
        let other = TestButton(setup)
        phase.enter(other)

        // when: one is told of a press that is only possible
        let outcome = button.outcome { button.press(.possible) }

        // then: it does what the other does, which is told nothing
        expect(outcome, "\(phase), \(setup)") == other.outcome {}
      }
    }
  }

  func test_pressInAnUnknownState_endsThePress() throws {
    let unknownState = try GestureRecognizer.State(rawValue: 99).unwrap()
    for setup in TestButton.Setup.allCases {
      for phase in Phase.allCases where phase.applies(to: setup) {
        // given: two buttons in a phase
        let button = TestButton(setup)
        phase.enter(button)
        let other = TestButton(setup)
        phase.enter(other)

        // when: one is told of a press in a state that the button doesn't know
        let outcome = button.outcome { button.press(unknownState) }

        // then: it does what the other does, whose press is cancelled
        expect(outcome, "\(phase), \(setup)") == other.outcome { other.press(.cancelled) }
      }
    }
  }

  // MARK: - Outcome Text

  func test_outcome_stopsAtTheWaitLimit() {
    // given: a button whose clock has as many waits scheduled as an outcome runs, and one with a wait more
    let button = TestButton(.plain)
    var ranCount = 0
    for index in 1 ... TestButton.waitLimit {
      _ = button.clock.schedule(after: TimeInterval(index)) { ranCount += 1 }
    }
    let otherButton = TestButton(.plain)
    var otherRanCount = 0
    for index in 1 ... TestButton.waitLimit + 1 {
      _ = otherButton.clock.schedule(after: TimeInterval(index)) { otherRanCount += 1 }
    }

    // when: an input comes to each
    let outcome = button.outcome {}
    let otherOutcome = otherButton.outcome {}

    // then: the first runs every wait, and the other stops at the limit and tells that work is still scheduled
    expect(ranCount) == TestButton.waitLimit
    expect(outcome) == "normal"
    expect(otherRanCount) == TestButton.waitLimit
    expect(otherOutcome) == "normal | still waiting"
  }

  // MARK: - Helpers

  /// Checks what a button does with each input in each phase.
  ///
  /// - Parameters:
  ///   - setup: How the button is set up.
  ///   - outcomes: What the button does, by phase and input.
  private func check(_ setup: TestButton.Setup, _ outcomes: [Phase: [Input: String]]) {
    for phase in Phase.allCases where phase.applies(to: setup) {
      for input in Input.allCases where input.isOnThisPlatform {
        guard let expectedOutcome = outcomes[phase]?[input] else {
          fail("\(input) in \(phase) has no outcome")
          continue
        }

        // given: a button in the phase
        let button = TestButton(setup)
        phase.enter(button)

        // when: the input comes, and every wait ends
        let outcome = button.outcome { input.send(to: button) }

        // then: the button did what the table says
        expect(outcome, "\(input) in \(phase), \(setup)") == expectedOutcome
      }
    }
  }
}

/// Whether the platform has the inputs that only a Mac has: a pointer, key equivalents and an assistive technology's
/// press.
private var hasMacInputs: Bool {
  #if canImport(AppKit)
  return true
  #else
  return false
  #endif
}

// MARK: - Phase

/// What goes on with a button when an input comes.
private enum Phase: CaseIterable {

  /// Nothing goes on.
  case noPress

  /// A press went down on the button a second ago, and is still down.
  case pressDown

  /// A press went down on the button a second ago, moved off it, and is still down.
  case pressDownOffButton

  /// A press went down on the button 3 seconds ago and is still down, so the wait for a second press is over.
  case pressDownAfterTheDoubleTapWait

  /// A press went down and was released on the button a second ago, and its tap waits for a second press.
  case tapWaitsForASecondPress

  /// A press was released on the button a second ago, and a second press went down just now.
  case secondPressDown

  /// A tap was called a second ago, and the button keeps its pressed state.
  case keepsPressedStateAfterATap

  /// A key equivalent pressed the button just now, on a Mac.
  case keyEquivalentDown

  /// Whether a button of a setup can be in the phase.
  func applies(to setup: TestButton.Setup) -> Bool {
    switch self {
    case .noPress,
         .pressDown,
         .pressDownOffButton:
      return true
    case .pressDownAfterTheDoubleTapWait,
         .tapWaitsForASecondPress,
         .secondPressDown:
      return setup.hasDoubleTap
    case .keepsPressedStateAfterATap:
      return setup.keepsPressedState
    case .keyEquivalentDown:
      return hasMacInputs
    }
  }

  /// Puts a new button into the phase.
  func enter(_ button: TestButton) {
    switch self {
    case .noPress:
      break
    case .pressDown:
      button.press(.began)
      button.clock.advance(by: 1)
    case .pressDownOffButton:
      button.press(.began)
      button.clock.advance(by: 1)
      button.press(.changed, at: TestButton.pointOffButton)
    case .pressDownAfterTheDoubleTapWait:
      button.press(.began)
      button.clock.advance(by: 3)
    case .tapWaitsForASecondPress:
      button.press(.began)
      button.press(.ended)
      button.clock.advance(by: 1)
    case .secondPressDown:
      button.press(.began)
      button.press(.ended)
      button.clock.advance(by: 1)
      button.press(.began)
    case .keepsPressedStateAfterATap:
      button.press(.began)
      button.clock.advance(by: 3)
      button.press(.ended)
      button.clock.advance(by: 1)
    case .keyEquivalentDown:
      #if canImport(AppKit)
      button.pressKeyEquivalent()
      #endif
    }
  }
}

// MARK: - Input

/// What can happen to a button.
private enum Input: CaseIterable {

  /// A press goes down on the button.
  case pressBegins

  /// The press moves to a point off the button.
  case pressMovesOffButton

  /// The press moves to a point on the button.
  case pressMovesOntoButton

  /// The press is released on the button.
  case pressEndsOnButton

  /// The press is released off the button.
  case pressEndsOffButton

  /// The system cancels the press.
  case pressIsCancelled

  /// Nothing more happens.
  case nothing

  /// The view starts showing another button, and refreshes.
  case viewIsReused

  /// The button is selected, and refreshes.
  case selected

  /// The pointer moves onto the button, on a Mac.
  case pointerEnters

  /// A key equivalent presses the button, on a Mac.
  case keyEquivalent

  /// An assistive technology presses the button, on a Mac.
  case accessibilityPress

  /// Whether the platform has the input.
  var isOnThisPlatform: Bool {
    switch self {
    case .pressBegins,
         .pressMovesOffButton,
         .pressMovesOntoButton,
         .pressEndsOnButton,
         .pressEndsOffButton,
         .pressIsCancelled,
         .nothing,
         .viewIsReused,
         .selected:
      return true
    case .pointerEnters,
         .keyEquivalent,
         .accessibilityPress:
      return hasMacInputs
    }
  }

  /// Sends the input to a button.
  func send(to button: TestButton) {
    switch self {
    case .pressBegins:
      button.press(.began)
    case .pressMovesOffButton:
      button.press(.changed, at: TestButton.pointOffButton)
    case .pressMovesOntoButton:
      button.press(.changed)
    case .pressEndsOnButton:
      button.press(.ended)
    case .pressEndsOffButton:
      button.press(.ended, at: TestButton.pointOffButton)
    case .pressIsCancelled:
      button.press(.cancelled)
    case .nothing:
      break
    case .viewIsReused:
      button.reuseView()
    case .selected:
      button.view.isSelected = true
      button.view.refresh(animated: false)
    #if canImport(AppKit)
    case .pointerEnters:
      button.hover(true)
    case .keyEquivalent:
      button.pressKeyEquivalent()
    case .accessibilityPress:
      _ = button.view.accessibilityPerformPress()
    #else
    case .pointerEnters,
         .keyEquivalent,
         .accessibilityPress:
      break
    #endif
    }
  }
}
