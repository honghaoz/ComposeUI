//
//  ComposeView+ScrollEdgeEffectsTests.swift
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

import ChouTiTest

import ComposeUI

class ComposeView_ScrollEdgeEffectsTests: XCTestCase {

  func test_scrollEdgeEffects_areHiddenByDefault() throws {
    guard #available(iOS 26.0, tvOS 26.0, visionOS 26.0, *) else {
      try skip("scroll edge effects need iOS 26, tvOS 26 or visionOS 26")
      return
    }

    // given: a view whose content fits
    var contentHeight: CGFloat = 100
    let view = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    view.setContent {
      ColorNode(.red)
        .frame(width: 100, height: contentHeight)
    }

    // when: the view renders
    view.refresh(animated: false)

    // then: the effects are hidden
    expect(view.isScrollEnabled) == false
    expect(hiddenScrollEdgeEffects(of: view)) == [true, true, true, true]

    // when: the content overflows
    contentHeight = 200
    view.refresh(animated: false)

    // then: the effects are still hidden
    expect(view.isScrollEnabled) == true
    expect(hiddenScrollEdgeEffects(of: view)) == [true, true, true, true]
  }

  func test_scrollEdgeEffects_keepTheOnesThatTheAppShows() throws {
    guard #available(iOS 26.0, tvOS 26.0, visionOS 26.0, *) else {
      try skip("scroll edge effects need iOS 26, tvOS 26 or visionOS 26")
      return
    }

    // given: a view whose content fits, with the top effect shown by the app
    var contentHeight: CGFloat = 100
    let view = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    view.topEdgeEffect.isHidden = false
    view.setContent {
      ColorNode(.red)
        .frame(width: 100, height: contentHeight)
    }

    // when: the view renders
    view.refresh(animated: false)

    // then: only the top effect shows
    expect(hiddenScrollEdgeEffects(of: view)) == [false, true, true, true]

    // when: the content overflows
    contentHeight = 200
    view.refresh(animated: false)

    // then: only the top effect shows
    expect(hiddenScrollEdgeEffects(of: view)) == [false, true, true, true]

    // when: the content fits again
    contentHeight = 100
    view.refresh(animated: false)

    // then: only the top effect shows
    expect(hiddenScrollEdgeEffects(of: view)) == [false, true, true, true]
  }

  /// Returns whether each of the view's scroll edge effects is hidden, in the order of top, left, bottom and right.
  @available(iOS 26.0, tvOS 26.0, visionOS 26.0, *)
  private func hiddenScrollEdgeEffects(of view: ComposeView) -> [Bool] {
    [view.topEdgeEffect, view.leftEdgeEffect, view.bottomEdgeEffect, view.rightEdgeEffect].map(\.isHidden)
  }
}

#endif
