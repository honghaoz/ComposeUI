//
//  ButtonView+PressedStateDelayTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/23/26.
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

/// Tests a button whose press waits 2 seconds before it shows.
///
/// The outcomes are the texts that `TestButton.outcome(of:)` returns. The other waits are 3 seconds for a second press,
/// 5 seconds of pressed state kept after a tap, and 0.1 seconds of pressed state for a press too short to be seen.
final class ButtonView_PressedStateDelayTests: XCTestCase {

  // MARK: - Press

  func test_press_showsAfterTheDelay() {
    for setup in TestButton.Setup.allCases {
      // given: a button with a delay
      let button = TestButton(setup, pressedStateDelay: 2)

      // when: a press goes down and stays down
      let outcome = button.outcome { button.press(.began) }

      // then: the button shows it when the delay ends
      expect(outcome, "\(setup)") == "normal | +2s pressed"
      expect(button.madeStates, "\(setup)") == [.pressed]
    }
  }

  func test_press_withoutADelay_showsAtOnce() {
    for delay in [nil, 0, -1] as [TimeInterval?] {
      // given: a button without a delay
      let button = TestButton(.plain, pressedStateDelay: delay)

      // when: a press goes down
      button.press(.began)

      // then: the button shows it at once, and nothing waits
      expect(button.shownState, "\(String(describing: delay))") == .pressed
      expect(button.clock.hasScheduledWork, "\(String(describing: delay))") == false
    }
  }

  func test_pressThatEndsDuringTheDelay_neverShows() {
    let endings: [(name: String, send: (TestButton) -> Void)] = [
      ("cancelled", { $0.press(.cancelled) }),
      ("failed", { $0.press(.failed) }),
      ("released off the button", { $0.press(.ended, at: TestButton.pointOffButton) }),
      ("the view is reused", { $0.reuseView() }),
    ]
    for setup in TestButton.Setup.allCases {
      for ending in endings {
        // given: a button with a press that waits to show
        let button = TestButton(setup, pressedStateDelay: 2)
        button.press(.began)
        button.clock.advance(by: 1)

        // when: the press ends without a tap
        ending.send(button)

        // then: the wait ends with it
        expect(button.clock.hasScheduledWork, "\(ending.name), \(setup)") == false

        // then: the button never shows it, and nothing is called
        let outcome = button.outcome {}
        expect(outcome, "\(ending.name), \(setup)") == "normal"
        expect(button.madeStates.contains(.pressed), "\(ending.name), \(setup)") == false
      }
    }
  }

  func test_pressThatMovesDuringTheDelay() {
    #if canImport(AppKit)
    // the pointer comes back onto the button with the press, and its state shows while the press waits to show
    let stateAfterComingBack = "hovered"
    #endif
    #if canImport(UIKit)
    let stateAfterComingBack = "normal"
    #endif
    let moves: [(name: String, points: [CGPoint], outcome: String)] = [
      ("on the button", [CGPoint(x: 50, y: 50), CGPoint(x: 60, y: 60)], "normal | +1s pressed"),
      ("off the button", [TestButton.pointOffButton], "normal"),
      ("off the button and back", [TestButton.pointOffButton, TestButton.pointOnButton], "\(stateAfterComingBack) | +1s pressed"),
    ]
    for move in moves {
      // given: a button with a press that waits to show
      let button = TestButton(.plain, pressedStateDelay: 2)
      button.press(.began)
      button.clock.advance(by: 1)

      // when: the press moves
      let outcome = button.outcome {
        move.points.forEach { button.press(.changed, at: $0) }
      }

      // then: the button shows it when the delay ends, if it's on the button then
      expect(outcome, move.name) == move.outcome
    }

    // given: a button with a press that was off the button when the delay ended
    let button = TestButton(.plain, pressedStateDelay: 2)
    button.press(.began)
    button.press(.changed, at: TestButton.pointOffButton)
    button.clock.advance(by: 2)
    expect(button.shownState) == .normal

    // when: the press moves back
    let outcome = button.outcome { button.press(.changed) }

    // then: the button shows it at once
    expect(outcome) == "pressed"
  }

  // MARK: - Tap

  func test_quickTap_showsThePressAtTheRelease() {
    let outcomes: [TestButton.Setup: String] = [
      .plain: "pressed, tap | +0.1s normal",
      .keepsPressedState: "pressed, tap | +5s normal",
      .doubleTapAndKeepsPressedState: "pressed, tap | +5s normal",
      // the tap waits for a second press, as it does without a delay
      .doubleTap: "pressed | +0.1s normal | +2s tap",
    ]
    for setup in TestButton.Setup.allCases {
      // given: a button with a press that waits to show
      let button = TestButton(setup, pressedStateDelay: 2)
      button.press(.began)
      button.clock.advance(by: 1)

      // when: the press is released
      let outcome = button.outcome { button.press(.ended) }

      // then: the button shows it from the release, once, and calls the tap handler as without a delay
      expect(outcome, "\(setup)") == outcomes[setup]
      expect(button.madeStates, "\(setup)") == [.pressed, .normal]
    }
  }

  func test_quickTap_showsThePressWhenTheHandlerIsCalled() {
    // given: a button with a delay
    let button = TestButton(.plain, pressedStateDelay: 2)

    // when: it's tapped
    button.press(.began)
    button.press(.ended)

    // then: it already showed the press when it called the tap handler
    expect(button.shownStatesAtHandlers) == [.pressed]
  }

  func test_tapJustAfterTheDelay_showsThePressForAMoment() {
    let outcomes: [TestButton.Setup: String] = [
      .plain: "pressed, tap | +0.05s normal",
      .keepsPressedState: "pressed, tap | +5s normal",
      .doubleTapAndKeepsPressedState: "pressed, tap | +5s normal",
      .doubleTap: "pressed | +0.05s normal | +0.95s tap",
    ]
    for setup in TestButton.Setup.allCases {
      // given: a button with a press that has just shown
      let button = TestButton(setup, pressedStateDelay: 2)
      button.press(.began)
      button.clock.advance(by: 2.05)
      expect(button.shownState, "\(setup)") == .pressed

      // when: the press is released
      let outcome = button.outcome { button.press(.ended) }

      // then: the button goes on showing it for the rest of the moment, and calls the tap handler as without a delay
      expect(outcome, "\(setup)") == outcomes[setup]
      expect(button.madeStates, "\(setup)") == [.pressed, .normal]
    }
  }

  func test_pressThatEndsWithoutATapJustAfterTheDelay_stopsShowingAtOnce() {
    let endings: [(name: String, send: (TestButton) -> Void)] = [
      ("cancelled", { $0.press(.cancelled) }),
      ("moved off the button", { $0.press(.changed, at: TestButton.pointOffButton) }),
      ("released off the button", { $0.press(.ended, at: TestButton.pointOffButton) }),
    ]
    for ending in endings {
      // given: a button with a press that has just shown
      let button = TestButton(.plain, pressedStateDelay: 2)
      button.press(.began)
      button.clock.advance(by: 2)
      expect(button.shownState, ending.name) == .pressed

      // when: the press ends without a tap
      let outcome = button.outcome { ending.send(button) }

      // then: the button stops showing it at once
      expect(outcome, ending.name) == "normal"
    }
  }

  func test_quickTapWithoutADelay_stopsShowingThePressAtTheRelease() {
    // given: a button without a delay, with a press down
    let button = TestButton(.plain)
    button.press(.began)

    // when: the press is released at once
    let outcome = button.outcome { button.press(.ended) }

    // then: the button doesn't keep showing it
    expect(outcome) == "normal, tap"
  }

  func test_longTap_isAsWithoutADelay() {
    for setup in TestButton.Setup.allCases {
      // given: a button with a press that has shown for a second after its delay, and one without a delay
      let button = TestButton(setup, pressedStateDelay: 2)
      let buttonWithoutDelay = TestButton(setup)
      for button in [button, buttonWithoutDelay] {
        button.press(.began)
        button.clock.advance(by: 3)
      }

      // when: the presses are released
      let outcome = button.outcome { button.press(.ended) }
      let outcomeWithoutDelay = buttonWithoutDelay.outcome { buttonWithoutDelay.press(.ended) }

      // then: both do the same
      expect(outcome, "\(setup)") == outcomeWithoutDelay
    }
  }

  func test_doubleTap() {
    // given: a button with a double tap handler and a delay, tapped once
    let button = TestButton(.doubleTap, pressedStateDelay: 2)
    button.press(.began)
    button.press(.ended)
    button.clock.advance(by: 1)
    expect(button.shownState) == .normal

    // when: a second press goes down
    button.press(.began)

    // then: it waits to show
    expect(button.shownState) == .normal

    // when: it's released
    let outcome = button.outcome { button.press(.ended) }

    // then: the button shows it from the release, and calls the double tap handler at once
    expect(outcome) == "pressed, double tap | +0.1s normal"
    expect(button.tapCount) == 0
  }

  func test_secondPressThatFails_callsTheFirstTapWithoutShowingThePress() {
    let failures: [(name: String, fail: (TestButton) -> Void)] = [
      ("cancelled", { $0.press(.cancelled) }),
      ("failed", { $0.press(.failed) }),
      ("released off the button", { $0.press(.ended, at: TestButton.pointOffButton) }),
    ]
    // the second press fails while it waits to show, and just after it showed
    let moments: [(name: String, timeDown: TimeInterval, shownState: ButtonState)] = [
      ("during the delay", 1, .normal),
      ("just after the delay", 2.05, .pressed),
    ]
    for moment in moments {
      for failure in failures {
        // given: a button with a double tap handler and a delay, tapped once, with a second press down
        let button = TestButton(.doubleTap, pressedStateDelay: 2)
        button.press(.began)
        button.press(.ended)
        button.clock.advance(by: 1)
        button.press(.began)
        button.clock.advance(by: moment.timeDown)
        expect(button.shownState, "\(failure.name) \(moment.name)") == moment.shownState

        // when: the second press fails
        let outcome = button.outcome { failure.fail(button) }

        // then: the tap handler is called at once for the first press, and the button shows its normal state, not the
        // pressed state that a tap shows for a moment
        expect(outcome, "\(failure.name) \(moment.name)") == "normal, tap"
        expect(button.tapCount, "\(failure.name) \(moment.name)") == 1
        expect(button.doubleTapCount, "\(failure.name) \(moment.name)") == 0
      }
    }
  }

  func test_tapThatWaitsForASecondPress_keepsThePressedState() {
    // given: a button with a double tap handler and a delay longer than its wait for a second press
    let button = TestButton(.doubleTap, pressedStateDelay: 4)
    button.press(.began)
    button.clock.advance(by: 2.95)

    // when: the press is released just before the wait ends
    let outcome = button.outcome { button.press(.ended) }

    // then: the button shows the press as long as for any quick tap, also past the call of the tap handler
    expect(outcome) == "pressed | +0.05s tap | +0.1s normal"
  }

  // MARK: - Other Inputs

  func test_selected() {
    // given: a selected button with a delay
    let button = TestButton(.plain, pressedStateDelay: 2)
    button.view.isSelected = true
    button.view.refresh(animated: false)

    // when: a press goes down and stays down
    let pressOutcome = button.outcome { button.press(.began) }

    // then: the button shows its selected state until the delay ends
    expect(pressOutcome) == "selected | +2s pressed"

    // when: the press is cancelled, and the button is tapped quickly
    button.press(.cancelled)
    button.press(.began)
    let tapOutcome = button.outcome { button.press(.ended) }

    // then: the button shows the press from the release, then its selected state
    expect(tapOutcome) == "pressed, tap | +0.1s selected"
  }

  func test_selectedDuringTheDelay() {
    // given: a button with a press that waits to show
    let button = TestButton(.plain, pressedStateDelay: 2)
    button.press(.began)
    button.clock.advance(by: 1)

    // when: the button is selected
    let outcome = button.outcome {
      button.view.isSelected = true
      button.view.refresh(animated: false)
    }

    // then: it shows its selected state until the delay ends
    expect(outcome) == "selected | +1s pressed"
  }

  func test_pressDuringTheKeptPressedState_keepsShowingIt() {
    // given: a button with a delay that keeps its pressed state after a tap, tapped a second ago
    let button = TestButton(.keepsPressedState, pressedStateDelay: 2)
    button.press(.began)
    button.press(.ended)
    button.clock.advance(by: 1)

    // when: another press goes down and stays down
    let pressOutcome = button.outcome { button.press(.began) }

    // then: the button goes on showing its pressed state, without another state in between
    expect(pressOutcome) == "pressed"
    expect(button.madeStates) == [.pressed]

    // when: the press is cancelled
    let cancelOutcome = button.outcome { button.press(.cancelled) }

    // then: the button shows its normal state
    expect(cancelOutcome) == "normal"
  }

  func test_pressBeginsAgainDuringTheDelay_startsTheDelayAgain() {
    // given: a button with a press that waits to show
    let button = TestButton(.plain, pressedStateDelay: 2)
    button.press(.began)
    button.clock.advance(by: 1)

    // when: the press begins again without having ended
    let outcome = button.outcome { button.press(.began) }

    // then: the button shows it when its own delay ends
    expect(outcome) == "normal | +2s pressed"
  }

  func test_delayChangesDuringAPress_countsForTheNextPress() {
    // given: a button with a press that waits to show
    let button = TestButton(.plain, pressedStateDelay: 2)
    button.press(.began)
    button.clock.advance(by: 1)

    // when: the delay is removed
    let outcome = button.outcome { button.view.pressedStateDelay = nil }

    // then: the press still shows at the end of its delay
    expect(outcome) == "normal | +1s pressed"

    // when: the delay is set again during the press
    let setOutcome = button.outcome { button.view.pressedStateDelay = 2 }

    // then: the button goes on showing the press
    expect(setOutcome) == "pressed"

    // when: another press goes down
    button.press(.cancelled)
    let nextOutcome = button.outcome { button.press(.began) }

    // then: it waits for the new delay
    expect(nextOutcome) == "normal | +2s pressed"
  }

  func test_buttonReleasedDuringTheDelay() {
    // given: a button with a press that waits to show, which is released
    var clock: ManualClock?
    weak var view: ButtonView?
    autoreleasepool {
      let button = TestButton(.plain, pressedStateDelay: 2)
      button.press(.began)
      clock = button.clock
      view = button.view
    }

    // then: the wait didn't keep it, and ends without it
    expect(view) == nil
    clock?.advance(by: 2)
    expect(clock?.hasScheduledWork) == false
  }

  #if canImport(AppKit)
  func test_hover() {
    // given: a button with a delay and the pointer on it
    let button = TestButton(.plain, pressedStateDelay: 2)
    button.hover(true)

    // when: a press goes down and stays down
    let pressOutcome = button.outcome { button.press(.began) }

    // then: the button shows its hovered state until the delay ends
    expect(pressOutcome) == "hovered | +2s pressed"

    // when: the press is cancelled, and the button is tapped quickly
    button.press(.cancelled)
    button.press(.began)
    let tapOutcome = button.outcome { button.press(.ended) }

    // then: the button shows the press from the release, then its hovered state
    expect(tapOutcome) == "pressed, tap | +0.1s hovered"
  }

  func test_pressThatWaitsToShow_showsWithAnotherInput() {
    let inputs: [(name: String, send: (TestButton) -> Void, outcome: String)] = [
      ("key equivalent", { $0.pressKeyEquivalent() }, "pressed, tap"),
      ("accessibility press", { _ = $0.view.accessibilityPerformPress() }, "pressed, tap"),
    ]
    for input in inputs {
      // given: a button with a press that waits to show
      let button = TestButton(.plain, pressedStateDelay: 2)
      button.press(.began)
      button.clock.advance(by: 1)

      // when: another input taps the button
      let outcome = button.outcome { input.send(button) }

      // then: the button shows its pressed state from then on, for the input and then for the press, without a state in
      // between
      expect(outcome, input.name) == input.outcome
      expect(button.madeStates, input.name) == [.pressed]

      // when: the press is cancelled
      let cancelOutcome = button.outcome { button.press(.cancelled) }

      // then: the button shows its normal state
      expect(cancelOutcome, input.name) == "normal"
    }
  }

  func test_heldKeyEquivalent_isAsWithoutADelay() {
    for delay in [nil, 2] as [TimeInterval?] {
      // given: a button with a delay or without one, which shows its pressed state for a key equivalent
      let button = TestButton(.plain, pressedStateDelay: delay)
      button.pressKeyEquivalent()
      button.clock.advance(by: 0.06)

      // when: the key's next event comes
      let outcome = button.outcome { button.pressKeyEquivalent(isARepeat: true) }

      // then: the button shows its pressed state for 0.1 seconds from that event, whatever it showed before
      expect(outcome, "\(String(describing: delay))") == "pressed, tap | +0.1s normal"
    }
  }

  func test_keyEquivalentAndAccessibilityPress_areAsWithoutADelay() {
    let inputs: [(name: String, send: (TestButton) -> Void)] = [
      ("key equivalent", { $0.pressKeyEquivalent() }),
      ("accessibility press", { _ = $0.view.accessibilityPerformPress() }),
    ]
    for setup in TestButton.Setup.allCases {
      for input in inputs {
        // given: a button with a delay, and one without
        let button = TestButton(setup, pressedStateDelay: 2)
        let buttonWithoutDelay = TestButton(setup)

        // when: the input comes to both
        let outcome = button.outcome { input.send(button) }
        let outcomeWithoutDelay = buttonWithoutDelay.outcome { input.send(buttonWithoutDelay) }

        // then: both do the same
        expect(outcome, "\(input.name), \(setup)") == outcomeWithoutDelay
      }
    }
  }
  #endif
}
