//
//  CATransaction+ExtensionsTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 10/22/21.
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

import QuartzCore

import ChouTiTest

@_spi(Private) @testable import ComposeUI

class CATransaction_ExtensionsTests: XCTestCase {

  private var testWindow: TestWindow!

  override func setUp() {
    super.setUp()
    testWindow = TestWindow()
  }

  override func tearDown() {
    testWindow = nil
    super.tearDown()
  }

  func test_implicitAnimations() throws {
    // given: a layer hosted in the test window
    let layer = makeTestLayer()

    // when: changing the frame and opacity without disabling animations
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.opacity = 0.5

    // then: implicit animations are created and the values are set
    expect(layer.animationKeys()?.sorted()) == ["bounds", "opacity", "position"]
    expect(layer.frame) == CGRect(x: 0, y: 0, width: 100, height: 100)
    expect(layer.opacity) == 0.5
  }

  func test_implicitAnimations_disabled() throws {
    // given: a layer hosted in the test window
    let layer = makeTestLayer()

    // when: changing the frame and opacity with animations disabled
    CATransaction.disableAnimations {
      layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
      layer.opacity = 0.5
    }

    // then: no implicit animations are created and the values are set
    expect(layer.animationKeys()) == nil
    expect(layer.frame) == CGRect(x: 0, y: 0, width: 100, height: 100)
    expect(layer.opacity) == 0.5
  }

  func test_disableAnimations_commitsWithCurrentTransaction() {
    // given: a layer hosted in the test window that counts its layouts, and no transaction open
    let layer = LayoutCountingLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    testWindow.layer.addSublayer(layer)
    CATransaction.flush()
    let layoutCount = layer.layoutCount

    // when: resizing the layer with animations disabled
    CATransaction.disableAnimations {
      layer.bounds.size = CGSize(width: 100, height: 100)
    }

    // then: the layer isn't laid out, so the resize isn't committed yet
    expect(layer.layoutCount) == layoutCount

    // when: the transaction commits
    CATransaction.flush()

    // then: the resize is committed with it
    expect(layer.layoutCount) == layoutCount + 1
  }

  func test_disableAnimations_setsSettingsBack() {
    // given: a layer hosted in the test window, in a transaction with actions on and a duration
    let layer = makeTestLayer()
    CATransaction.begin()
    CATransaction.setAnimationDuration(2)

    // when: reading the settings in a block with animations disabled and after it, then changing the layer
    var disablesActions = false
    var animationDuration: CFTimeInterval = -1
    CATransaction.disableAnimations {
      disablesActions = CATransaction.disableActions()
      animationDuration = CATransaction.animationDuration()
    }
    let disablesActionsAfterWork = CATransaction.disableActions()
    let animationDurationAfterWork = CATransaction.animationDuration()
    layer.opacity = 0.5
    CATransaction.commit()

    // then: the block runs with actions off and a zero duration. the transaction has its settings back after the
    // block, so the layer's change animates
    expect(disablesActions) == true
    expect(animationDuration) == 0
    expect(disablesActionsAfterWork) == false
    expect(animationDurationAfterWork) == 2
    expect(layer.animationKeys()) == ["opacity"]
  }

  func test_disableAnimations_workChangesSettings_setsSettingsBack() {
    // given: a layer hosted in the test window, in a transaction with actions off and a duration
    let layer = makeTestLayer()
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    CATransaction.setAnimationDuration(2)

    // when: running work that turns actions on and changes the duration with animations disabled, then changing the
    // layer
    CATransaction.disableAnimations {
      CATransaction.setDisableActions(false)
      CATransaction.setAnimationDuration(5)
    }
    let disablesActionsAfterWork = CATransaction.disableActions()
    let animationDurationAfterWork = CATransaction.animationDuration()
    layer.opacity = 0.5
    CATransaction.commit()

    // then: the transaction has the settings it had before the work, so the layer's change doesn't animate
    expect(disablesActionsAfterWork) == true
    expect(animationDurationAfterWork) == 2
    expect(layer.animationKeys()) == nil
  }

  #if DEBUG && !COMPOSEUI_BENCHMARK
  func test_disableAnimations_workCommitsTheTransaction_asserts() {
    // given: a layer hosted in the test window, and no transaction open
    let layer = makeTestLayer()
    CATransaction.flush()

    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: the work flushes the transaction
    CATransaction.disableAnimations {
      layer.opacity = 0.3
      CATransaction.flush()
    }

    // then: it asserts
    expect(assertionMessages) == [Constants.committedTransactionMessage]
    assertionMessages = []

    // when: the work turns the run loop, which commits the transaction too
    CATransaction.disableAnimations {
      layer.opacity = 0.6
      RunLoop.main.run(until: Date())
    }

    // then: it asserts
    expect(assertionMessages) == [Constants.committedTransactionMessage]
    CATransaction.flush()
  }

  func test_disableAnimations_workFlushesInAnExplicitTransaction_keepsAnimationsOff() {
    // given: a layer hosted in the test window, in an explicit transaction
    let layer = makeTestLayer()
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }
    CATransaction.begin()

    // when: the work flushes, then changes the layer
    CATransaction.disableAnimations {
      CATransaction.flush()
      layer.opacity = 0.3
    }
    CATransaction.commit()

    // then: the flush waits for the explicit transaction, so nothing asserts and the change doesn't animate
    expect(assertionMessages) == []
    expect(layer.animationKeys()) == nil
  }

  func test_disableAnimations_nested_assertsForTheBlockThatCommits() {
    // given: a layer hosted in the test window, and no transaction open
    let layer = makeTestLayer()
    CATransaction.flush()

    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: a block runs inside another one, and neither commits the transaction
    CATransaction.disableAnimations {
      CATransaction.disableAnimations {
        layer.opacity = 0.3
      }
      layer.opacity = 0.6
    }

    // then: nothing asserts
    expect(assertionMessages) == []

    // when: a block flushes, then runs another block, as a render pass that sets a layer's value after a flush does
    CATransaction.disableAnimations {
      CATransaction.flush()
      CATransaction.disableAnimations {
        layer.opacity = 0.9
      }
    }

    // then: the outer block asserts, and the inner one, which committed nothing, doesn't
    expect(assertionMessages) == [Constants.committedTransactionMessage]
    CATransaction.flush()
  }
  #endif

  func test_disableAnimations_animationWithoutDuration_isDropped() {
    // given: a layer hosted in the test window, in a transaction with a duration
    let layer = makeTestLayer()
    CATransaction.begin()
    CATransaction.setAnimationDuration(2)

    // when: adding an animation without a duration with animations disabled, and another one after the block
    CATransaction.disableAnimations {
      layer.add(CABasicAnimation(keyPath: "opacity"), forKey: "inBlock")
    }
    layer.add(CABasicAnimation(keyPath: "opacity"), forKey: "afterBlock")
    CATransaction.commit()
    CATransaction.flush()

    // then: the block's zero duration drops its animation, and the one after the block runs
    expect(layer.animation(forKey: "inBlock")) == nil
    expect(layer.animation(forKey: "afterBlock")) != nil
  }

  func test_disableAnimationsIfNeeded() {
    // given: a layer hosted in the test window
    let layer = makeTestLayer()

    // when: changing the frame and opacity with animations disabled if needed, outside a transaction that disables actions
    var disablesActions = false
    var animationDuration: CFTimeInterval = -1
    CATransaction.disableAnimationsIfNeeded {
      disablesActions = CATransaction.disableActions()
      animationDuration = CATransaction.animationDuration()
      layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
      layer.opacity = 0.5
    }

    // then: the block runs with actions off and a zero duration, so no implicit animations are created
    expect(disablesActions) == true
    expect(animationDuration) == 0
    expect(layer.animationKeys()) == nil
    expect(layer.frame) == CGRect(x: 0, y: 0, width: 100, height: 100)
    expect(layer.opacity) == 0.5
  }

  func test_disableAnimationsIfNeeded_actionsAlreadyDisabled() {
    // given: a layer hosted in the test window
    let layer = makeTestLayer()

    // when: changing the opacity with animations disabled if needed, inside a transaction that already disables actions
    // and has a duration
    var animationDuration: CFTimeInterval = -1
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    CATransaction.setAnimationDuration(2)
    CATransaction.disableAnimationsIfNeeded {
      animationDuration = CATransaction.animationDuration()
      layer.opacity = 0.5
    }
    CATransaction.commit()

    // then: actions are already off, so the block runs with the transaction's duration, and no implicit animation is
    // created
    expect(animationDuration) == 2
    expect(layer.animationKeys()) == nil
    expect(layer.opacity) == 0.5
  }

  func test_disableAnimationsIfNeeded_actionsAlreadyDisabled_workTurnsActionsOn() {
    // given: a layer hosted in the test window
    let layer = makeTestLayer()

    // when: inside a transaction that already disables actions and has a duration, running work that turns actions on,
    // then changing the layer
    var disablesActionsAfterWork = false
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    CATransaction.setAnimationDuration(2)
    CATransaction.disableAnimationsIfNeeded {
      CATransaction.setDisableActions(false)
    }
    disablesActionsAfterWork = CATransaction.disableActions()
    layer.opacity = 0.5
    CATransaction.commit()

    // then: actions are turned off again after the work, so the layer's change doesn't animate
    expect(disablesActionsAfterWork) == true
    expect(layer.animationKeys()) == nil
    expect(layer.opacity) == 0.5
  }

  private func makeTestLayer() -> CALayer {
    let frame = CGRect(x: 0, y: 0, width: 50, height: 50)
    let layer = CALayer()
    layer.frame = frame

    testWindow.layer.addSublayer(layer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    return layer
  }

  func test_disableAnimations_returnsValue() {
    // when: running a block that returns a value with animations disabled
    let result = CATransaction.disableAnimations {
      return 42
    }

    // then: the block's value is returned
    expect(result) == 42
  }

  func test_disableAnimations_throwsError() {
    // given: an error type and a thrown flag, in a transaction with actions on and a duration
    struct TestError: Error {}

    var didThrow = false
    CATransaction.begin()
    CATransaction.setAnimationDuration(2)

    // when: the block throws with animations disabled
    do {
      try CATransaction.disableAnimations {
        throw TestError()
      }
      fail("Should have thrown")
    } catch {
      didThrow = true
      expect(error is TestError) == true
    }
    let disablesActionsAfterWork = CATransaction.disableActions()
    let animationDurationAfterWork = CATransaction.animationDuration()
    CATransaction.commit()

    // then: the error propagates to the caller, and the transaction has its settings back
    expect(didThrow) == true
    expect(disablesActionsAfterWork) == false
    expect(animationDurationAfterWork) == 2
  }

  // MARK: - Constants

  private enum Constants {

    /// The message of the assertion for a block that committed the current transaction.
    static let committedTransactionMessage = "the block committed the current transaction, such as with CATransaction.flush(), which turns implicit animations back on for the rest of the block"
  }
}
