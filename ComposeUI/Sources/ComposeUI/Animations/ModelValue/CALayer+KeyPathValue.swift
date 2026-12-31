//
//  CALayer+KeyPathValue.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/27/26.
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

extension CALayer {

  func setKeyPathValue(_ keyPath: String, _ value: Any) {
    #if canImport(AppKit)
    // an NSView's frame doesn't follow its layer's geometry: after `layer.position = CGPoint(200, 320)`, `layer.frame`
    // has moved but `backedView.frame` keeps the old origin, while UIKit keeps the two in sync. AppKit also rebuilds
    // the layer's bounds from the view's, which drops a bounds origin set only on the layer. so the view's frame and
    // bounds origin are set from the layer's after the change.
    // the frame comes from the position, bounds size and anchor point, since `frame` is undefined under a transform.
    // AppKit resets the transform and the anchor point whenever the view's geometry changes, so the transform is put
    // back. the anchor point isn't: AppKit would reset it on the view's next geometry change anyway, so transforms
    // pivot with a translation from the actual anchor point instead, see `RenderableTransition.scale`
    // most layers don't back a view, so that is checked before the key path
    if let backedView, Self.isViewGeometryKeyPath(keyPath), CALayer.viewSyncSkippingLayer !== self {
      CATransaction.disableAnimationsIfNeeded {
        let modelTransform = transform

        setModelValue(value, forKeyPath: keyPath)

        let size = bounds.size
        let boundsOrigin = bounds.origin
        backedView.frame = CGRect(
          x: position.x.addingProduct(-anchorPoint.x, size.width),
          y: position.y.addingProduct(-anchorPoint.y, size.height),
          width: size.width,
          height: size.height
        )
        if backedView.bounds.origin != boundsOrigin {
          backedView.setBoundsOrigin(boundsOrigin)
        }
        if !CATransform3DEqualToTransform(transform, modelTransform) {
          transform = modelTransform
        }
      }
      return
    }
    #endif

    if keyPath == "opacity", let backedView {
      guard let newValue = value as? Float else {
        ComposeUI.assertFailure("Expected Float value for \"opacity\" keyPath, got \(type(of: value))")
        return
      }
      CATransaction.disableAnimationsIfNeeded {
        backedView.alpha = CGFloat(newValue)
        opacity = newValue
      }
      ComposeUI.assert(CGFloat(opacity) == backedView.alpha)
      return
    }

    CATransaction.disableAnimationsIfNeeded {
      setModelValue(value, forKeyPath: keyPath)
    }
  }

  #if canImport(AppKit)
  /// The layer whose geometry writes don't sync its backing view, see `skippingViewSync(_:)`.
  private static var viewSyncSkippingLayer: CALayer?
  #endif

  /// Execute the block with `setKeyPathValue(_:_:)` not syncing the layer's AppKit backing view after geometry writes.
  ///
  /// UIKit keeps a view's geometry in sync with its layer's, so there the block just runs.
  ///
  /// - Important: The view stays out of sync with the layer until a later geometry write syncs it, so the caller must
  ///   make one after the block.
  ///
  /// - Parameter work: The block to execute.
  @inline(__always)
  func skippingViewSync(_ work: () -> Void) {
    #if canImport(AppKit)
    // only a layer that backs a view is recorded, so the shared state is only accessed on the main thread, where AppKit
    // confines views
    guard backedView != nil else {
      work()
      return
    }

    let outerLayer = CALayer.viewSyncSkippingLayer
    CALayer.viewSyncSkippingLayer = self
    work()
    CALayer.viewSyncSkippingLayer = outerLayer
    #else
    work()
    #endif
  }

  // A write through KVC resolves the key path and boxes a number or a structure in an `NSNumber` or `NSValue`, which
  // costs a sizable share of setting up an animation, so the properties the framework animates are set directly. The
  // switches below list these properties in the order `CALayer` declares them, followed by a shape layer's path.

  /// Set the layer's model value at a key path.
  ///
  /// - Parameters:
  ///   - value: The value to set.
  ///   - keyPath: The key path to set.
  private func setModelValue(_ value: Any, forKeyPath keyPath: String) {
    // a number or a structure is only set directly when it has the property's own type, as other types rely on KVC's
    // conversion of the boxed value, for example setting a `CGFloat` as the `Float` opacity
    switch keyPath {
    case "bounds.size":
      if let value = value as? CGSize {
        bounds.size = value
        return
      }
    case "position":
      if let value = value as? CGPoint {
        position = value
        return
      }
    case "backgroundColor":
      if let color = Self.color(from: value, forKeyPath: keyPath) {
        backgroundColor = color
      }
      return
    case "cornerRadius":
      if let value = value as? CGFloat {
        cornerRadius = value
        return
      }
    case "borderWidth":
      if let value = value as? CGFloat {
        borderWidth = value
        return
      }
    case "borderColor":
      if let color = Self.color(from: value, forKeyPath: keyPath) {
        borderColor = color
      }
      return
    case "opacity":
      if let value = value as? Float {
        opacity = value
        return
      }
    case "shadowColor":
      if let color = Self.color(from: value, forKeyPath: keyPath) {
        shadowColor = color
      }
      return
    case "shadowOpacity":
      if let value = value as? Float {
        shadowOpacity = value
        return
      }
    case "shadowOffset":
      if let value = value as? CGSize {
        shadowOffset = value
        return
      }
    case "shadowRadius":
      if let value = value as? CGFloat {
        shadowRadius = value
        return
      }
    case "shadowPath":
      if let path = Self.path(from: value, forKeyPath: keyPath) {
        shadowPath = path
      }
      return
    case "path":
      if let shapeLayer = self as? CAShapeLayer {
        if let path = Self.path(from: value, forKeyPath: keyPath) {
          shapeLayer.path = path
        }
        return
      }
    default:
      break
    }
    setValue(value, forKeyPath: keyPath)
  }

  // A read through KVC boxes the value too, so the properties the framework animates are compared directly, for a
  // value of the property's own type, like `setModelValue(_:forKeyPath:)` sets them.

  /// Whether the layer's model value at a key path is the given value.
  ///
  /// A `nil` model value equals `nil`, which bridges to `NSNull`.
  ///
  /// - Parameters:
  ///   - value: The value.
  ///   - keyPath: The key path.
  /// - Returns: Whether the model value is the value.
  func hasModelValue(_ value: Any, forKeyPath keyPath: String) -> Bool {
    switch keyPath {
    case "bounds.size":
      if let value = value as? CGSize {
        return bounds.size == value
      }
    case "position":
      if let value = value as? CGPoint {
        return position == value
      }
    case "backgroundColor":
      return Self.isObject(backgroundColor, equalTo: value)
    case "cornerRadius":
      if let value = value as? CGFloat {
        return cornerRadius == value
      }
    case "borderWidth":
      if let value = value as? CGFloat {
        return borderWidth == value
      }
    case "borderColor":
      return Self.isObject(borderColor, equalTo: value)
    case "opacity":
      if let value = value as? Float {
        return opacity == value
      }
    case "shadowColor":
      return Self.isObject(shadowColor, equalTo: value)
    case "shadowOpacity":
      if let value = value as? Float {
        return shadowOpacity == value
      }
    case "shadowOffset":
      if let value = value as? CGSize {
        return shadowOffset == value
      }
    case "shadowRadius":
      if let value = value as? CGFloat {
        return shadowRadius == value
      }
    case "shadowPath":
      return Self.isObject(shadowPath, equalTo: value)
    case "path":
      if let shapeLayer = self as? CAShapeLayer {
        return Self.isObject(shapeLayer.path, equalTo: value)
      }
    case _ where keyPath.hasPrefix("transform."):
      return keepsTransform(transform, afterSetting: value, forKeyPath: keyPath, of: \.transform)
    case _ where keyPath.hasPrefix("sublayerTransform."):
      return keepsTransform(sublayerTransform, afterSetting: value, forKeyPath: keyPath, of: \.sublayerTransform)
    default:
      break
    }
    return Self.isObject(self.value(forKeyPath: keyPath) as AnyObject?, equalTo: value)
  }

  /// Whether a transform stays the same when a value in it is set, such as its rotation or its scale.
  ///
  /// Core Animation computes these values from the transform. So one reads back with a rounding error, or as another
  /// number that means the same, such as an angle past a half turn. The scale reads as the average of the axes.
  ///
  /// - Parameters:
  ///   - transform: The transform.
  ///   - value: The value to set.
  ///   - keyPath: The key path of the value, such as `transform.rotation`.
  ///   - property: The transform's property, which the key path starts with.
  /// - Returns: Whether the transform stays the same.
  private func keepsTransform(_ transform: CATransform3D, afterSetting value: Any, forKeyPath keyPath: String, of property: ReferenceWritableKeyPath<CALayer, CATransform3D>) -> Bool {
    let layer = CALayer()
    CATransaction.disableAnimationsIfNeeded {
      layer[keyPath: property] = transform
      layer.setValue(value, forKeyPath: keyPath)
    }
    return layer[keyPath: property].isApproximatelyEqual(to: transform, relativeTolerance: Constants.relativeTransformTolerance)
  }

  /// The layer's model value at a key path.
  ///
  /// The properties the framework animates are read directly, in their own types, like `setModelValue(_:forKeyPath:)`
  /// sets them. Other key paths are read through KVC.
  ///
  /// - Parameter keyPath: The key path.
  /// - Returns: The model value, `nil` for a key path without a value, such as a layer without a background color.
  func modelValue(forKeyPath keyPath: String) -> Any? {
    switch keyPath {
    case "bounds.size":
      return bounds.size
    case "position":
      return position
    case "backgroundColor":
      return backgroundColor
    case "cornerRadius":
      return cornerRadius
    case "borderWidth":
      return borderWidth
    case "borderColor":
      return borderColor
    case "opacity":
      return opacity
    case "shadowColor":
      return shadowColor
    case "shadowOpacity":
      return shadowOpacity
    case "shadowOffset":
      return shadowOffset
    case "shadowRadius":
      return shadowRadius
    case "shadowPath":
      return shadowPath
    case "path":
      if let shapeLayer = self as? CAShapeLayer {
        return shapeLayer.path
      }
    default:
      break
    }
    return kvcValue(forKeyPath: keyPath)
  }

  // A read through KVC boxes the value in an `NSValue` or `NSNumber` and casts it back, which costs a sizable share of
  // setting up an animation, so the typed `animate(keyPath:to:timing:updateAnimation:)` overloads read the current value
  // with the functions below, which read the properties the framework animates directly.

  /// Get the layer's model value at a key path whose value is a `CGPoint`.
  ///
  /// `position` is read directly, other key paths through KVC.
  ///
  /// - Important: The key path's value must be a `CGPoint`. Otherwise, a crash will occur.
  ///
  /// - Parameter keyPath: The key path to read.
  /// - Returns: The value at the key path.
  func pointValue(forKeyPath keyPath: String) -> CGPoint {
    switch keyPath {
    case "position":
      return position
    default:
      return value(forKeyPath: keyPath) as! CGPoint // swiftlint:disable:this force_cast
    }
  }

  /// Get the layer's model value at a key path whose value is a `CGSize`.
  ///
  /// `bounds.size` and `shadowOffset` are read directly, other key paths through KVC.
  ///
  /// - Important: The key path's value must be a `CGSize`. Otherwise, a crash will occur.
  ///
  /// - Parameter keyPath: The key path to read.
  /// - Returns: The value at the key path.
  func sizeValue(forKeyPath keyPath: String) -> CGSize {
    switch keyPath {
    case "bounds.size":
      return bounds.size
    case "shadowOffset":
      return shadowOffset
    default:
      return value(forKeyPath: keyPath) as! CGSize // swiftlint:disable:this force_cast
    }
  }

  /// Get the layer's model value at a key path whose value is a floating-point number.
  ///
  /// `cornerRadius`, `borderWidth`, `opacity`, `shadowOpacity`, and `shadowRadius` are read directly when `T` is the
  /// property's type. Other key paths and types are read through KVC. A number that isn't exact in a `Float` is rounded.
  ///
  /// - Important: The key path's value must be a number. Otherwise, a crash will occur.
  ///
  /// - Parameter keyPath: The key path to read.
  /// - Returns: The value at the key path.
  func floatingPointValue<T: FloatingPoint>(forKeyPath keyPath: String) -> T {
    // a direct read is only taken for the property's own type, as other types rely on the conversion of KVC's boxed
    // number, for example reading the `Float` opacity as a `CGFloat`
    switch keyPath {
    case "cornerRadius":
      if let value = cornerRadius as? T {
        return value
      }
    case "borderWidth":
      if let value = borderWidth as? T {
        return value
      }
    case "opacity":
      if let value = opacity as? T {
        return value
      }
    case "shadowOpacity":
      if let value = shadowOpacity as? T {
        return value
      }
    case "shadowRadius":
      if let value = shadowRadius as? T {
        return value
      }
    default:
      break
    }
    let value = kvcValue(forKeyPath: keyPath)
    // a number only casts to `Float` when it has the exact value, which a scale read from a rotated transform may not have
    return value as? T ?? (value as! NSNumber).floatValue as! T // swiftlint:disable:this force_cast
  }

  /// Reads a value through KVC, with the x scale for the scale of a transform, such as `transform.scale`.
  ///
  /// Core Animation gives the average of the three axes, which isn't the scale of a layer that is only scaled in 2D.
  ///
  /// - Parameter keyPath: The key path to read.
  /// - Returns: The value at the key path.
  func kvcValue(forKeyPath keyPath: String) -> Any? {
    switch keyPath {
    case "transform.scale":
      return value(forKeyPath: "transform.scale.x")
    case "sublayerTransform.scale":
      return value(forKeyPath: "sublayerTransform.scale.x")
    default:
      return value(forKeyPath: keyPath)
    }
  }

  /// Whether a model value, as an object, is the given value, compared like KVC compares its boxed values.
  ///
  /// A value of another type, such as a platform color at a `CGColor` key path, isn't equal instead of asserting, since
  /// setting it asserts.
  ///
  /// - Parameters:
  ///   - modelValue: The model value, a Core Foundation object such as a color or a path, or a KVC boxed value.
  ///   - value: The value.
  /// - Returns: Whether the model value is the value.
  private static func isObject(_ modelValue: AnyObject?, equalTo value: Any) -> Bool {
    let object = value as AnyObject
    guard let modelValue else {
      return CFGetTypeID(object) == CFNullGetTypeID()
    }
    return CFEqual(modelValue, object)
  }

  // A conditional cast to a Core Foundation type succeeds for any object, so it can't tell a color or a path from
  // another value, and the functions below check the type ID instead. a `nil` optional bridges to `NSNull`, which KVC
  // sets as is for a color and ignores for a shape layer's path, so the functions return it as a `nil` value to set.
  // Any other value is a mistake, such as a platform color passed for a `CGColor`, which KVC would store as it is, drop,
  // or crash on, so the functions assert on it, and it isn't set.

  /// The value as a color to set at a key path.
  ///
  /// - Parameters:
  ///   - value: The value.
  ///   - keyPath: The key path of the color.
  /// - Returns: The color, `.some(nil)` for `nil`, or `nil` for a value of another type, which asserts.
  private static func color(from value: Any, forKeyPath keyPath: String) -> CGColor?? {
    let object = value as AnyObject
    switch CFGetTypeID(object) {
    case CGColor.typeID:
      return unsafeDowncast(object, to: CGColor.self)
    case CFNullGetTypeID():
      return .some(nil)
    default:
      ComposeUI.assertFailure("expected a CGColor or nil at \"\(keyPath)\", got \(value)")
      return nil
    }
  }

  /// The value as a path to set at a key path.
  ///
  /// - Parameters:
  ///   - value: The value.
  ///   - keyPath: The key path of the path.
  /// - Returns: The path, `.some(nil)` for `nil`, or `nil` for a value of another type, which asserts.
  private static func path(from value: Any, forKeyPath keyPath: String) -> CGPath?? {
    let object = value as AnyObject
    switch CFGetTypeID(object) {
    case CGPath.typeID:
      return unsafeDowncast(object, to: CGPath.self)
    case CFNullGetTypeID():
      return .some(nil)
    default:
      ComposeUI.assertFailure("expected a CGPath or nil at \"\(keyPath)\", got \(value)")
      return nil
    }
  }

  #if canImport(AppKit)
  /// Whether a key path is a layer property a view's frame or bounds is derived from, whole or by component, such as
  /// `position` or `bounds.size.width`.
  private static func isViewGeometryKeyPath(_ keyPath: String) -> Bool {
    isKeyPath(keyPath, ofProperty: "position") || isKeyPath(keyPath, ofProperty: "bounds") || isKeyPath(keyPath, ofProperty: "anchorPoint")
  }

  /// Whether a key path is a property or one of its components, such as `bounds.size` of `bounds`, and not a longer
  /// name, such as `anchorPointZ` of `anchorPoint`.
  ///
  /// The key path's prefix and the byte after it are checked instead of its first component split off by character,
  /// since splitting by character segments grapheme clusters, which costs more than the write the check is for.
  private static func isKeyPath(_ keyPath: String, ofProperty property: String) -> Bool {
    keyPath.hasPrefix(property) && (keyPath.utf8.count == property.utf8.count || keyPath.utf8.dropFirst(property.utf8.count).first == UInt8(ascii: "."))
  }
  #endif
}
