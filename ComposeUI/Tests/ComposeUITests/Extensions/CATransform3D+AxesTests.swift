//
//  CATransform3D+AxesTests.swift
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

import ChouTiTest

@testable import ComposeUI

class CATransform3D_AxesTests: XCTestCase {

  func test_hasSameAxes() {
    // given: a transform with a large x axis, a small y axis and no z axis
    let transform = CATransform3DMakeScale(1000, 1, 0)

    // then: it's the same as itself, also without a tolerance
    expect(transform.hasSameAxes(as: transform, relativeTolerance: 0)) == true

    // then: each axis is compared within a tolerance of its own size
    let entries: [(entry: WritableKeyPath<CATransform3D, CGFloat>, size: CGFloat)] = [(\.m11, 1000), (\.m12, 1000), (\.m22, 1), (\.m24, 1)]
    for (entry, size) in entries {
      for sign in [1, -1] as [CGFloat] {
        var other = transform
        other[keyPath: entry] += sign * size * 0.009
        expect(transform.hasSameAxes(as: other, relativeTolerance: 0.01), "\(entry)") == true
        expect(other.hasSameAxes(as: transform, relativeTolerance: 0.01), "\(entry)") == true

        other[keyPath: entry] += sign * size * 0.003
        expect(transform.hasSameAxes(as: other, relativeTolerance: 0.01), "\(entry)") == false
        expect(other.hasSameAxes(as: transform, relativeTolerance: 0.01), "\(entry)") == false
      }
    }

    // then: an axis without a size is only the same as another one without a size
    var other = transform
    other.m33 = 1e-9
    expect(transform.hasSameAxes(as: other, relativeTolerance: 0.01)) == false
  }

  func test_hasSameAxes_anotherTranslation() {
    // given:
    let transform = CATransform3DMakeRotation(1, 0, 0, 1)
    let moved = CATransform3DConcat(transform, CATransform3DMakeTranslation(10, 20, 30))

    // then:
    expect(transform.hasSameAxes(as: moved, relativeTolerance: 0)) == true
  }

  func test_hasSameAxes_notANumber() {
    // given:
    var transform = CATransform3DIdentity
    transform.m11 = .nan

    // then:
    expect(transform.hasSameAxes(as: transform, relativeTolerance: 1)) == false
  }
}
