//
//  Constants.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 3/20/25.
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

public enum Constants {

  #if canImport(UIKit)
  /// The default duration of a press gesture.
  public static let defaultPressDuration: TimeInterval = 0.5
  #elseif canImport(AppKit)
  /// The default duration of a press gesture.
  public static let defaultPressDuration: TimeInterval = NSEvent.doubleClickInterval
  #endif

  #if canImport(UIKit)
  /// The default duration of a double-tap event.
  public static let defaultDoubleTapDuration: TimeInterval = 0.15
  #elseif canImport(AppKit)
  /// The default duration of a double-click event.
  public static let defaultDoubleTapDuration: TimeInterval = NSEvent.doubleClickInterval
  #endif

  /// The default scale factor for the UI.
  static let defaultScaleFactor: CGFloat = 2.0

  /// The tolerance for comparing geometry values that went through different floating-point arithmetic.
  ///
  /// Values describing the same geometry can differ by floating-point noise when different arithmetic computes them:
  /// Core Animation and AppKit each compute the layer geometry of a layer-backed view, and the layout sums a content size
  /// that can differ from a viewport size converted through backing coordinates. The tolerance is far above that noise
  /// and far below a pixel, so it never hides a real difference.
  static let geometryTolerance: CGFloat = 1e-6

  /// The difference in proportion to a layer's scale below which two scales are the same.
  ///
  /// Core Animation computes a scale from the transform, with an error of about 1e-15 for a rotated one, and up to 1e-12
  /// for a strongly skewed one. The tolerance moves the edge of a layer that is 10,000 points wide by 0.00001 points.
  static let relativeScaleTolerance: Double = 1e-9
}
