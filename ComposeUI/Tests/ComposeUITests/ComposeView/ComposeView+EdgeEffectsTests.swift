//
//  ComposeView+EdgeEffectsTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/22/26.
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

#if canImport(UIKit) && compiler(>=6.2)

import UIKit

import ChouTiTest

@testable import ComposeUI

class ComposeView_EdgeEffectsTests: XCTestCase {

  // MARK: - Off

  func test_showsEdgeEffects_isOffByDefault() throws {
    guard #available(iOS 26.0, tvOS 26.0, visionOS 26.0, *) else {
      try skip("the scroll edge effects are available from iOS 26, tvOS 26 and visionOS 26")
    }

    // given: a view whose content fits
    let state = State()
    let view = makeView(state)

    // when: the view renders
    view.refresh(animated: false)

    // then: the effects are hidden, and the content is directly in the view
    expect(view.showsEdgeEffects) == false
    expect(view.isScrollEnabled) == false
    expect(hiddenEffects(of: view)) == [true, true, true, true]
    expect(state.rows[0]?.superview) === view

    // when: the content overflows
    state.rowCount = 10
    view.refresh(animated: false)

    // then: the effects are still hidden, and the content is still directly in the view
    expect(view.isScrollEnabled) == true
    expect(hiddenEffects(of: view)) == [true, true, true, true]
    expect(state.rows[0]?.superview) === view
  }

  // MARK: - On

  func test_showsEdgeEffects_on() throws {
    guard #available(iOS 26.0, tvOS 26.0, visionOS 26.0, *) else {
      try skip("the scroll edge effects are available from iOS 26, tvOS 26 and visionOS 26")
    }

    // given: a view that shows the effects
    let state = State(rowCount: 10)
    let view = makeView(state)
    view.showsEdgeEffects = true

    // when: the view renders
    view.refresh(animated: false)

    // then: the effects show
    expect(hiddenEffects(of: view)) == [false, false, false, false]

    // then: the content is in one view at the z-position of UIKit's effect views, whatever the content's z-index
    let containerView = try unwrap(state.rows[0]?.superview)
    expect(containerView.superview) === view
    expect(containerView.layer.zPosition) == 0
    expect(containerView.frame) == CGRect(x: 0, y: 0, width: 100, height: 200)
    expect(try unwrap(state.rows[0]).layer.zPosition) > 0
    expect(state.layer?.superlayer) === containerView.layer

    // when: the content size changes
    state.rowCount = 20
    view.refresh(animated: false)

    // then: the same container view fits it
    expect(state.rows[0]?.superview) === containerView
    expect(containerView.frame) == CGRect(x: 0, y: 0, width: 100, height: 400)
  }

  func test_showsEdgeEffects_on_keepsTheEdgeThatTheAppHides() throws {
    guard #available(iOS 26.0, tvOS 26.0, visionOS 26.0, *) else {
      try skip("the scroll edge effects are available from iOS 26, tvOS 26 and visionOS 26")
    }

    // given: a view that shows the effects, except at the bottom
    let state = State()
    let view = makeView(state)
    view.showsEdgeEffects = true
    view.bottomEdgeEffect.isHidden = true

    // when: the view renders
    view.refresh(animated: false)

    // then: only the bottom effect is hidden
    expect(hiddenEffects(of: view)) == [false, false, true, false]

    // when: the content overflows
    state.rowCount = 10
    view.refresh(animated: false)

    // then: only the bottom effect is hidden
    expect(hiddenEffects(of: view)) == [false, false, true, false]

    // when: the view is told to show the effects again
    view.showsEdgeEffects = true
    view.refresh(animated: false)

    // then: only the bottom effect is hidden
    expect(hiddenEffects(of: view)) == [false, false, true, false]
  }

  // MARK: - Switching

  func test_showsEdgeEffects_turnedOnAfterRendering() throws {
    guard #available(iOS 26.0, tvOS 26.0, visionOS 26.0, *) else {
      try skip("the scroll edge effects are available from iOS 26, tvOS 26 and visionOS 26")
    }

    // given: a rendered view with a subview of the app
    let state = State(rowCount: 3)
    let view = makeView(state)
    let appView = UIView(frame: CGRect(x: 80, y: 20, width: 20, height: 20))
    view.addSubview(appView)
    view.refresh(animated: false)
    let rows = state.rows
    let layer = try unwrap(state.layer)
    let zPositions = rows.mapValues(\.layer.zPosition)

    // when: turning the effects on
    view.showsEdgeEffects = true
    view.refresh(animated: false)

    // then: the same renderables are in the container view, in the items order
    let containerView = try unwrap(rows[0]?.superview)
    expect(containerView) !== view
    expect(state.madeRowCount) == 3
    expect(containerView.subviews) == [rows[0], rows[1], rows[2]].compactMap(\.self)
    expect(layer.superlayer) === containerView.layer
    expect(rows.mapValues(\.layer.zPosition)) == zPositions

    // then: the view keeps the app's subview, above the content
    expect(appView.superview) === view
    let containerIndex = try unwrap(view.subviews.firstIndex(of: containerView))
    let appViewIndex = try unwrap(view.subviews.firstIndex(of: appView))
    expect(containerIndex) < appViewIndex

    // then: a touch hits the row at its point
    expect(view.hitTest(CGPoint(x: 10, y: 30), with: nil)) === rows[0]
    expect(view.hitTest(CGPoint(x: 10, y: 70), with: nil)) === rows[2]
    expect(view.hitTest(CGPoint(x: 90, y: 30), with: nil)) === appView
  }

  func test_showsEdgeEffects_turnedOnDuringARemoval() throws {
    guard #available(iOS 26.0, tvOS 26.0, visionOS 26.0, *) else {
      try skip("the scroll edge effects are available from iOS 26, tvOS 26 and visionOS 26")
    }

    // given: a rendered view in a window, with a row that's being removed with a transition
    let window = TestWindow()
    let state = State(rowCount: 2)
    state.transition = .opacity(timing: .linear(duration: 0.1))
    let view = makeView(state)
    window.contentView().addSubview(view)
    view.refresh(animated: false)
    let removingRow = try unwrap(state.rows[1])
    state.rowCount = 1
    view.refresh(animated: true)
    expect(removingRow.superview) === view

    // when: turning the effects on
    view.showsEdgeEffects = true
    view.refresh(animated: false)

    // then: the removing row moves with the content, behind the item for touches
    let containerView = try unwrap(state.rows[0]?.superview)
    expect(containerView) !== view
    expect(containerView.subviews) == [removingRow, state.rows[0]].compactMap(\.self)

    // then: the row leaves when its transition ends
    expect(removingRow.superview).toEventually(beNil())
    expect(containerView.subviews) == [state.rows[0]].compactMap(\.self)
  }

  func test_showsEdgeEffects_turnedOff() throws {
    guard #available(iOS 26.0, tvOS 26.0, visionOS 26.0, *) else {
      try skip("the scroll edge effects are available from iOS 26, tvOS 26 and visionOS 26")
    }

    // given: a rendered view that shows the effects
    let state = State(rowCount: 3)
    let view = makeView(state)
    view.showsEdgeEffects = true
    view.refresh(animated: false)
    let containerView = try unwrap(state.rows[0]?.superview)

    // when: turning the effects off
    view.showsEdgeEffects = false
    state.rowCount = 4
    view.refresh(animated: false)

    // then: the effects are hidden, and the content updates in the container view
    expect(hiddenEffects(of: view)) == [true, true, true, true]
    expect(containerView.subviews.count) == 4
    expect(containerView.frame.height) == 100
    expect(view.hitTest(CGPoint(x: 10, y: 70), with: nil)) === state.rows[3]

    // when: turning the effects on again
    view.showsEdgeEffects = true
    view.refresh(animated: false)

    // then: the effects show, and the content is in the same container view
    expect(hiddenEffects(of: view)) == [false, false, false, false]
    expect(state.rows[0]?.superview) === containerView
    expect(containerView.subviews.count) == 4
  }

  // MARK: - Hit Testing

  func test_showsEdgeEffects_hitTesting() throws {
    guard #available(iOS 26.0, tvOS 26.0, visionOS 26.0, *) else {
      try skip("the scroll edge effects are available from iOS 26, tvOS 26 and visionOS 26")
    }

    // given: a view that doesn't clip, with a button that overflows it on the right, over an empty area
    let button = UIButton()
    let view = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    view.clippingBehavior = .never
    view.setContent {
      ViewNode<UIButton>(make: { _ in button })
        .frame(width: 60, height: 20)
        .offset(x: 70)
        .frame(width: 100, height: 200, alignment: .topLeft)
    }

    for showsEdgeEffects in [false, true] {
      // when: the view renders without and with the effects
      view.showsEdgeEffects = showsEdgeEffects
      view.refresh(animated: false)

      // then: the content shows outside the view, and a touch hits it only inside the view
      expect(view.clipsToBounds) == false
      expect(button.superview === view) == !showsEdgeEffects
      expect(button.superview?.clipsToBounds) == false
      expect(view.hitTest(CGPoint(x: 90, y: 10), with: nil)) === button
      expect(view.hitTest(CGPoint(x: 110, y: 10), with: nil)) == nil

      // then: a touch at the empty area hits the view, so that it scrolls
      expect(view.hitTest(CGPoint(x: 10, y: 50), with: nil)) === view
    }
  }

  func test_showsEdgeEffects_hitsContentOutsideTheContentSize() throws {
    guard #available(iOS 26.0, tvOS 26.0, visionOS 26.0, *) else {
      try skip("the scroll edge effects are available from iOS 26, tvOS 26 and visionOS 26")
    }

    // given: a view that shows the effects, with a button placed below its content size
    let button = UIButton()
    let view = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    view.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: 50, right: 0)
    view.showsEdgeEffects = true
    view.setContent {
      ViewNode<UIButton>(make: { _ in button })
        .frame(width: 100, height: 20)
        .offset(y: 60)
        .frame(width: 100, height: 50, alignment: .topLeft)
    }

    // when: the view renders
    view.refresh(animated: false)

    // then: a touch hits the button
    expect(view.contentSize.height) == 50
    expect(view.hitTest(CGPoint(x: 10, y: 70), with: nil)) === button
  }

  // MARK: - Theme

  func test_showsEdgeEffects_nestedViewTakesTheThemeOfTheViewWithoutItsOwn() throws {
    guard #available(iOS 26.0, tvOS 26.0, visionOS 26.0, *) else {
      try skip("the scroll edge effects are available from iOS 26, tvOS 26 and visionOS 26")
    }

    Assert.setTestAssertionFailureHandler { _, _, _, _ in }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // given: a dark view that shows the effects, with a scroll view without an interface style in its content
    let nestedView = UnspecifiedStyleScrollView()
    let view = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    view.overrideTheme = .dark
    view.showsEdgeEffects = true
    view.setContent {
      ViewNode<UnspecifiedStyleScrollView>(make: { _ in nestedView })
        .frame(width: 100, height: 100)
    }

    // then: the scroll view is light on its own
    expect(nestedView.theme) == .light

    // when: the view renders
    view.refresh(animated: false)

    // then: the scroll view is dark
    expect(nestedView.superview) !== view
    expect(nestedView.theme) == .dark
  }

  // MARK: - Helpers

  /// The content's state, with the renderables that the view made.
  private final class State {

    var rowCount: Int
    var transition: RenderableTransition = .none

    /// The views of the rows, by their indices.
    var rows: [Int: UIView] = [:]

    var madeRowCount = 0

    /// The layer behind the rows.
    var layer: CALayer?

    init(rowCount: Int = 1) {
      self.rowCount = rowCount
    }
  }

  private final class UnspecifiedStyleScrollView: BaseScrollView {

    override var traitCollection: UITraitCollection {
      UITraitCollection(userInterfaceStyle: .unspecified)
    }
  }

  /// Makes a view of rows of a height of 20 over a layer.
  private func makeView(_ state: State) -> ComposeView {
    let view = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    view.visibleBoundsInsets = EdgeInsets(top: -1000, left: 0, bottom: -1000, right: 0)
    view.setContent {
      VStack(spacing: 0) {
        for index in 0 ..< state.rowCount {
          ViewNode<UIView>(make: { _ in
            let row = UIView()
            state.rows[index] = row
            state.madeRowCount += 1
            return row
          })
          .transition(state.transition)
          .frame(width: 100, height: 20)
          .id("row \(index)")
        }
      }
      .background {
        LayerNode<CALayer>(make: { _ in
          let layer = CALayer()
          state.layer = layer
          return layer
        })
      }
    }
    return view
  }

  /// Returns whether each of the view's scroll edge effects is hidden, in the order of top, left, bottom and right.
  @available(iOS 26.0, tvOS 26.0, visionOS 26.0, *)
  private func hiddenEffects(of view: ComposeView) -> [Bool] {
    [view.topEdgeEffect, view.leftEdgeEffect, view.bottomEdgeEffect, view.rightEdgeEffect].map(\.isHidden)
  }
}

#endif
