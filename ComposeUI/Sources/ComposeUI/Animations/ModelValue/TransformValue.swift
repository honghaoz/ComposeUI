//
//  TransformValue.swift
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

/// A value that Core Animation computes from a transform instead of storing it: an angle or a scale, such as
/// `transform.rotation`.
///
/// The transform doesn't tell which value was set. An angle of 4 reads as -2.28, a full turn as 0, any angle of a layer
/// scaled to 0 as 0, and a scale as the average of its axes. So the layer remembers the values that are set.
///
/// A translation isn't one, as a transform stores it.
struct TransformValue {

  /// The key path, such as `transform.rotation`.
  let keyPath: String

  /// The transform's property.
  private let property: ReferenceWritableKeyPath<CALayer, CATransform3D>

  /// The key that the layer remembers the property's values with.
  private let rememberedValuesKey: UnsafeMutableRawPointer

  /// Makes the value at a key path, or returns `nil` for the key path of anything else.
  init?(keyPath: String) {
    if keyPath.hasPrefix("transform.rotation") || keyPath.hasPrefix("transform.scale") {
      property = \.transform
      rememberedValuesKey = Constants.transformKey
    } else if keyPath.hasPrefix("sublayerTransform.rotation") || keyPath.hasPrefix("sublayerTransform.scale") {
      property = \.sublayerTransform
      rememberedValuesKey = Constants.sublayerTransformKey
    } else {
      return nil
    }
    self.keyPath = keyPath
  }

  /// Sets the value on a layer, which remembers it.
  ///
  /// - Parameters:
  ///   - value: The value to set.
  ///   - layer: The layer.
  func set(_ value: Any, on layer: CALayer) {
    var values = rememberedValues(of: layer)
    layer.setValue(value, forKeyPath: keyPath)

    let transform = layer[keyPath: property]
    values[keyPath] = nil
    // the layer still has another value when setting it again would change nothing, so an angle stays while the layer
    // scales down to 0, but it's gone when the layer scales up again
    values = values.filter { isUnchanged(transform, bySetting: $0.value, forKeyPath: $0.key) }
    values[keyPath] = value
    objc_setAssociatedObject(layer, rememberedValuesKey, RememberedValues(transform: transform, values: values), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
  }

  /// The value that was set on a layer, or `nil` when the layer's transform has changed in another way since.
  func rememberedValue(of layer: CALayer) -> Any? {
    rememberedValues(of: layer)[keyPath]
  }

  /// Whether a layer has a value, so that setting it changes nothing.
  func isValue(_ value: Any, of layer: CALayer) -> Bool {
    if let rememberedValue = rememberedValue(of: layer) {
      return CFEqual(rememberedValue as AnyObject, value as AnyObject)
    }
    return isUnchanged(layer[keyPath: property], bySetting: value, forKeyPath: keyPath)
  }

  /// The values that were set on a layer, by key path, without any when its transform has changed in another way since.
  private func rememberedValues(of layer: CALayer) -> [String: Any] {
    guard let remembered = objc_getAssociatedObject(layer, rememberedValuesKey) as? RememberedValues,
          isSame(remembered.transform, layer[keyPath: property])
    else {
      return [:]
    }
    return remembered.values
  }

  /// Whether setting a value in a transform leaves it the same.
  private func isUnchanged(_ transform: CATransform3D, bySetting value: Any, forKeyPath keyPath: String) -> Bool {
    let layer = CALayer()
    CATransaction.disableAnimationsIfNeeded {
      layer[keyPath: property] = transform
      layer.setValue(value, forKeyPath: keyPath)
    }
    return isSame(layer[keyPath: property], transform)
  }

  /// Whether two transforms have the same angles and scales, which are in their axes.
  ///
  /// Setting any value, a translation too, makes Core Animation compute the axes again, with a rounding error.
  private func isSame(_ transform: CATransform3D, _ otherTransform: CATransform3D) -> Bool {
    transform.hasSameAxes(as: otherTransform, relativeTolerance: ComposeUI.Constants.relativeTransformTolerance)
  }

  /// The values that were set in a transform.
  private final class RememberedValues {

    /// The transform after the last one was set.
    let transform: CATransform3D

    /// The values by key path.
    let values: [String: Any]

    init(transform: CATransform3D, values: [String: Any]) {
      self.transform = transform
      self.values = values
    }
  }

  // MARK: - Constants

  private enum Constants {

    static let transformKey = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
    static let sublayerTransformKey = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  }
}
