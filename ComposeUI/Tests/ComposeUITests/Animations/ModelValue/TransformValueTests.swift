//
//  TransformValueTests.swift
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

class TransformValueTests: XCTestCase {

  func test_init_onlyForAnglesAndScales() {
    for keyPath in ["transform.rotation", "transform.rotation.x", "transform.scale", "transform.scale.y", "sublayerTransform.rotation.z", "sublayerTransform.scale"] {
      expect(TransformValue(keyPath: keyPath)?.keyPath) == keyPath
    }
    for keyPath in ["transform", "transform.translation", "transform.translation.x", "sublayerTransform", "sublayerTransform.translation.y", "opacity"] {
      expect(TransformValue(keyPath: keyPath) == nil, keyPath) == true
    }
  }

  func test_setValue_isRemembered() {
    for keyPath in ["transform.rotation", "transform.rotation.y", "sublayerTransform.rotation.z", "transform.scale", "transform.scale.x", "sublayerTransform.scale"] {
      // given:
      let layer = CALayer()

      // when: setting a value that Core Animation reads as another number as an angle
      layer.setKeyPathValue(keyPath, CGFloat(4))

      // then: the layer has that value, as every type of number, and not an angle that looks the same
      expect(layer.modelValue(forKeyPath: keyPath) as? CGFloat, keyPath) == 4
      expect(layer.floatingPointValue(forKeyPath: keyPath) as CGFloat, keyPath) == 4
      expect(layer.floatingPointValue(forKeyPath: keyPath) as Float, keyPath) == 4
      expect(layer.hasModelValue(CGFloat(4), forKeyPath: keyPath), keyPath) == true
      expect(layer.hasModelValue(4 + 2 * CGFloat.pi, forKeyPath: keyPath), keyPath) == false
    }
  }

  func test_setValue_theOtherTransformKeepsItsOwn() {
    // given:
    let layer = CALayer()

    // when:
    layer.setKeyPathValue("transform.rotation", CGFloat(4))
    layer.setKeyPathValue("sublayerTransform.rotation", CGFloat(5))

    // then:
    expect(layer.modelValue(forKeyPath: "transform.rotation") as? CGFloat) == 4
    expect(layer.modelValue(forKeyPath: "sublayerTransform.rotation") as? CGFloat) == 5
  }

  func test_transformSetInAnotherWay_isRead() {
    // given: a layer with an angle and a scale that were set
    let layer = CALayer()
    layer.setKeyPathValue("transform.rotation", CGFloat(4))
    layer.setKeyPathValue("transform.scale", CGFloat(3))

    // when: its transform is set
    layer.transform = CATransform3DScale(CATransform3DMakeRotation(1, 0, 0, 1), 2, 2, 1)

    // then: the angle and the scale are the transform's
    expect(layer.modelValue(forKeyPath: "transform.rotation") as? CGFloat).to(beApproximatelyEqual(to: 1, within: 1e-9))
    expect(layer.modelValue(forKeyPath: "transform.scale") as? CGFloat).to(beApproximatelyEqual(to: 2, within: 1e-9))
    expect(layer.hasModelValue(CGFloat(4), forKeyPath: "transform.rotation")) == false

    // when: setting an angle in it
    layer.setKeyPathValue("transform.rotation", CGFloat(5))

    // then: the scale from before the transform doesn't come back
    expect(layer.modelValue(forKeyPath: "transform.rotation") as? CGFloat) == 5
    expect(layer.modelValue(forKeyPath: "transform.scale") as? CGFloat).to(beApproximatelyEqual(to: 2, within: 1e-9))
  }

  func test_move_keepsTheAngleAndTheScale() {
    // given: a layer with an angle that was set
    let layer = CALayer()
    layer.setKeyPathValue("transform.rotation", CGFloat(4))
    let transform = layer.transform

    // when: moving it many times
    for i in 1 ... 1000 {
      layer.setKeyPathValue("transform.translation.x", CGFloat(i) * 0.137)
    }

    // then: the layer still has the angle, although each move computes the transform again, with a rounding error
    expect(layer.transform.hasSameAxes(as: transform, relativeTolerance: 0)) == false
    expect(layer.modelValue(forKeyPath: "transform.rotation") as? CGFloat) == 4

    // when: scaling it, and moving it far away
    layer.setKeyPathValue("transform.scale", CGFloat(0.3))
    layer.setKeyPathValue("transform.translation", CGSize(width: 1e6, height: 7))

    // then: the layer still has both
    expect(layer.modelValue(forKeyPath: "transform.rotation") as? CGFloat) == 4
    expect(layer.modelValue(forKeyPath: "transform.scale") as? CGFloat) == 0.3
  }

  func test_anotherValueIsSet_keepsTheOnesThatTheTransformStillHas() {
    // given: a layer with an angle and a scale that were set
    let layer = CALayer()
    layer.setKeyPathValue("transform.rotation", CGFloat(4))
    layer.setKeyPathValue("transform.scale", CGFloat(3))
    expect(layer.modelValue(forKeyPath: "transform.rotation") as? CGFloat) == 4

    // when: scaling one axis
    layer.setKeyPathValue("transform.scale.x", CGFloat(2))

    // then: the layer still has the angle, but not the scale
    expect(layer.modelValue(forKeyPath: "transform.rotation") as? CGFloat) == 4
    expect(layer.hasModelValue(CGFloat(3), forKeyPath: "transform.scale")) == false

    // when: scaling down to 0
    layer.setKeyPathValue("transform.scale", CGFloat(0))

    // then: the layer still has the angle, although its transform has none
    expect(layer.hasModelValue(CGFloat(4), forKeyPath: "transform.rotation")) == true
    expect(layer.hasModelValue(CGFloat(5), forKeyPath: "transform.rotation")) == false

    // when: scaling up again
    layer.setKeyPathValue("transform.scale", CGFloat(1))

    // then: the angle is gone, as Core Animation loses it at a scale of 0
    expect(layer.hasModelValue(CGFloat(4), forKeyPath: "transform.rotation")) == false
  }
}
