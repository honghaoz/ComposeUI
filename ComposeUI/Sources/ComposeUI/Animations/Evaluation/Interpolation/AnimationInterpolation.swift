//
//  AnimationInterpolation.swift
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

import QuartzCore

/// Interpolates animation values the way Core Animation draws them: numbers, sizes and points component by component,
/// colors in extended sRGB with premultiplied alpha, see `ExtendedSRGB`, paths with the same segments point by point, see
/// `PathPoints`, and transforms by their decompositions, see `TransformInterpolator`.
///
/// It gives the value for a progress, which `AnimationCurve` gives for a time.
@_spi(Private)
public enum AnimationInterpolation {

  /// The value a progress of the way from one animation value to another.
  ///
  /// - Parameters:
  ///   - from: The from value, as Core Animation keeps it: an `NSNumber`, an `NSValue` of a size, a point or a
  ///     transform, a color or a path.
  ///   - to: The to value.
  ///   - progress: The progress: 0 at the from value, 1 at the to value, and past them for a spring's overshoot.
  /// - Returns: The value, the from or to value itself at a progress of 0 or 1. `nil` for values that aren't numbers,
  ///   sizes, points, transforms, colors or paths of the same kind, paths with other segments, transforms that don't
  ///   decompose, or colors that don't convert to extended sRGB.
  static func value(from: AnyObject, to: AnyObject, progress: Double) -> Any? {
    switch progress {
    case 0:
      return from
    case 1:
      return to
    default:
      break
    }

    switch (CFGetTypeID(from), CFGetTypeID(to)) {
    case (CGColor.typeID, CGColor.typeID):
      return color(from: unsafeDowncast(from, to: CGColor.self), to: unsafeDowncast(to, to: CGColor.self), progress: progress)
    case (CGPath.typeID, CGPath.typeID):
      return path(from: unsafeDowncast(from, to: CGPath.self), to: unsafeDowncast(to, to: CGPath.self), progress: progress)
    default:
      if let from = AdditiveValue(object: from), let to = AdditiveValue(object: to), from.isSameKind(as: to) {
        return (from + (to - from).scaled(by: progress)).value
      } else if let from = from as? CATransform3D, let to = to as? CATransform3D {
        return transform(from: from, to: to, progress: progress).map { NSValue(caTransform3D: $0) }
      } else {
        return nil
      }
    }
  }

  /// The color a progress of the way from one color to another, interpolated in extended sRGB with premultiplied alpha, so
  /// a color with less opacity counts less. That's how Core Animation draws an animated color, such as a layer's
  /// `backgroundColor`, for colors of any color space. The colors of a gradient layer are different: it interpolates them
  /// with straight alpha.
  ///
  /// - Parameters:
  ///   - from: The from color.
  ///   - to: The to color.
  ///   - progress: The progress: 0 at the from color, 1 at the to color, and past them for a spring's overshoot.
  /// - Returns: The color, in extended sRGB, or `nil` when a color doesn't convert to extended sRGB, such as a pattern.
  public static func color(from: CGColor, to: CGColor, progress: Double) -> CGColor? {
    guard let from = ExtendedSRGB.components(of: from), let to = ExtendedSRGB.components(of: to) else {
      return nil
    }
    // `presentation()` reports the mix with straight alpha, which isn't what's on screen
    let alpha = from.w + (to.w - from.w) * progress
    // the to color's share of the premultiplied mix, which divides by the mixed alpha. a clear mix has no share to divide
    let toShare = alpha > 0 ? to.w * progress / alpha : progress
    // a spring can take the alpha over 1. it's drawn as 1 then, while the premultiplied components keep growing
    var components = (from + (to - from) * toShare) * max(alpha, 1)
    components.w = alpha
    return ExtendedSRGB.color(components: components)
  }

  /// The path a progress of the way from one path to another, interpolated point by point.
  ///
  /// - Parameters:
  ///   - from: The from path.
  ///   - to: The to path.
  ///   - progress: The progress.
  /// - Returns: The path, or `nil` when the paths have other segments or points that aren't finite.
  static func path(from: CGPath, to: CGPath, progress: Double) -> CGPath? {
    PathPoints(from).path(to: PathPoints(to), progress: progress)
  }

  /// The transform a progress of the way from one transform to another, see `TransformInterpolator`.
  ///
  /// - Parameters:
  ///   - from: The from transform.
  ///   - to: The to transform.
  ///   - progress: The progress: 0 at the from transform, 1 at the to transform, and past them for a spring's overshoot.
  /// - Returns: The transform, or `nil` when the transforms don't interpolate, see `TransformInterpolator.init(from:to:)`.
  static func transform(from: CATransform3D, to: CATransform3D, progress: Double) -> CATransform3D? {
    TransformInterpolator(from: from, to: to)?.transform(atProgress: progress)
  }
}
