//
//  AdditiveValue.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/29/26.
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

import CoreGraphics
import Foundation

/// A value of a kind that animates additively, a number, `CGSize`, `CGPoint` or `CGRect`, as up to four components.
///
/// A kind with fewer components leaves the last ones at zero, so the component-wise math is the same for every kind.
@_spi(Private)
public struct AdditiveValue {

  enum Kind {
    case number
    case size
    case point
    case rect
  }

  let kind: Kind

  /// The components: the number, width and height, x and y, or all four of them from x to height.
  let components: SIMD4<Double>

  /// Creates the value from a number, `CGSize`, `CGPoint` or `CGRect`, or an object that Core Animation boxes one in.
  ///
  /// - Returns: `nil` for a value of another kind.
  public init?(_ value: Any) {
    if type(of: value) is AnyClass {
      self.init(object: value as AnyObject)
    } else if let size = value as? CGSize {
      self.init(size)
    } else if let point = value as? CGPoint {
      self.init(point)
    } else if let rect = value as? CGRect {
      self.init(rect)
    } else if let number = value as? NSNumber {
      self.init(kind: .number, components: SIMD4(number.doubleValue, 0, 0, 0))
    } else {
      return nil
    }
  }

  /// Creates the value from an object that Core Animation boxes a number, `CGSize`, `CGPoint` or `CGRect` in.
  ///
  /// The object's class is told first, since a cast of an object to a struct that it doesn't box takes many times as long.
  ///
  /// - Returns: `nil` for an object of another kind, such as a color.
  init?(object: AnyObject) {
    if let number = object as? NSNumber {
      self.init(kind: .number, components: SIMD4(number.doubleValue, 0, 0, 0))
    } else if let value = object as? NSValue {
      if let size = value as? CGSize {
        self.init(size)
      } else if let point = value as? CGPoint {
        self.init(point)
      } else if let rect = value as? CGRect {
        self.init(rect)
      } else {
        return nil
      }
    } else {
      return nil
    }
  }

  private init(_ size: CGSize) {
    self.init(kind: .size, components: SIMD4(size.width, size.height, 0, 0))
  }

  private init(_ point: CGPoint) {
    self.init(kind: .point, components: SIMD4(point.x, point.y, 0, 0))
  }

  private init(_ rect: CGRect) {
    // Core Animation standardizes a rect before it interpolates or adds it, so its size is positive, unlike a size
    let rect = rect.standardized
    self.init(kind: .rect, components: SIMD4(rect.minX, rect.minY, rect.width, rect.height))
  }

  init(kind: Kind, components: SIMD4<Double>) {
    self.kind = kind
    self.components = components
  }

  /// The value as Core Animation boxes it.
  public var value: Any {
    switch kind {
    case .number:
      return components.x
    case .size:
      return CGSize(width: components.x, height: components.y)
    case .point:
      return CGPoint(x: components.x, y: components.y)
    case .rect:
      return CGRect(origin: CGPoint(x: components.x, y: components.y), size: CGSize(width: components.z, height: components.w))
    }
  }

  /// The zero of the value's kind.
  public var zero: AdditiveValue {
    AdditiveValue(kind: kind, components: .zero)
  }

  /// Whether each component is as close to another value's as rounding errors take it.
  func isClose(to value: AdditiveValue) -> Bool {
    let difference = components - value.components
    return max(difference.max(), -difference.min()) <= 1e-6
  }

  /// Whether every component is zero.
  public var isZero: Bool {
    components == .zero
  }

  func isSameKind(as other: AdditiveValue) -> Bool {
    kind == other.kind
  }

  /// The value with every component multiplied by `factor`.
  public func scaled(by factor: Double) -> AdditiveValue {
    AdditiveValue(kind: kind, components: components * factor)
  }

  /// The component-wise sum of two values of the same kind.
  public static func + (lhs: AdditiveValue, rhs: AdditiveValue) -> AdditiveValue {
    AdditiveValue(kind: lhs.kind, components: lhs.components + rhs.components)
  }

  public static func += (lhs: inout AdditiveValue, rhs: AdditiveValue) {
    lhs = lhs + rhs
  }

  /// The component-wise difference of two values of the same kind.
  public static func - (lhs: AdditiveValue, rhs: AdditiveValue) -> AdditiveValue {
    AdditiveValue(kind: lhs.kind, components: lhs.components - rhs.components)
  }
}
