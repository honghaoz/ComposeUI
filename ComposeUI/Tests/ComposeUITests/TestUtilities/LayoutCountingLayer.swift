//
//  LayoutCountingLayer.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/20/26.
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

import ComposeUI

/// A layer that counts its layouts, to verify when Core Animation commits a resize.
///
/// A commit lays out a resized layer in a window, so a resized layer without a new layout hasn't been committed.
final class LayoutCountingLayer: CALayer {

  private(set) var layoutCount = 0

  override func layoutSublayers() {
    super.layoutSublayers()
    layoutCount += 1
  }
}

/// A view whose backing layer counts its layouts.
final class LayoutCountingView: View {

  #if canImport(AppKit)
  override func makeBackingLayer() -> CALayer {
    LayoutCountingLayer()
  }
  #endif

  #if canImport(UIKit)
  override static var layerClass: AnyClass {
    LayoutCountingLayer.self
  }
  #endif
}
