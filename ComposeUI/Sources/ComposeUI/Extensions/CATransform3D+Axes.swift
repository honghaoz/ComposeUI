//
//  CATransform3D+Axes.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/31/26.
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
import simd

extension CATransform3D {

  /// Whether the transform moves the x, y and z axes to the same place as another one, within a tolerance.
  ///
  /// So the two have the same angles and scales. Their translations aren't compared.
  ///
  /// - Parameters:
  ///   - other: The other transform.
  ///   - relativeTolerance: The largest difference in proportion to the size of an axis. Each axis has its own.
  /// - Returns: Whether the axes are the same.
  func hasSameAxes(as other: CATransform3D, relativeTolerance: CGFloat) -> Bool {
    func isSame(_ axis: SIMD4<Double>, _ otherAxis: SIMD4<Double>) -> Bool {
      let size = simd_reduce_max(simd_max(simd_abs(axis), simd_abs(otherAxis)))
      return all(simd_abs(axis - otherAxis) .<= SIMD4(repeating: size * Double(relativeTolerance)))
    }
    return isSame(SIMD4(m11, m12, m13, m14), SIMD4(other.m11, other.m12, other.m13, other.m14))
      && isSame(SIMD4(m21, m22, m23, m24), SIMD4(other.m21, other.m22, other.m23, other.m24))
      && isSame(SIMD4(m31, m32, m33, m34), SIMD4(other.m31, other.m32, other.m33, other.m34))
  }
}
