//
//  OKLCH.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 11/28/26.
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

/// A color in OKLCH, the polar form of the Oklab color space, which describes a color by how light it looks, how vivid
/// it looks and its hue, so that a change of one keeps how the others look.
///
/// Oklab is defined by Björn Ottosson in [A perceptual color space for image processing](https://bottosson.github.io/posts/oklab/),
/// whose transforms CSS Color Module Level 4 specifies for its `oklab()` and `oklch()` colors in
/// [Oklab and OKLCH](https://www.w3.org/TR/css-color-4/#ok-lab).
///
/// OKLCH describes every color that the eye sees, more than a display shows, so a color becomes one to show with
/// `sRGBColor()` or `displayP3Color()`, which fit it into the colors of sRGB or of the wider Display P3.
///
/// For example, a lighter blue that looks as vivid:
///
/// ```swift
/// var blue = OKLCH(Color.systemBlue)
/// blue.lightness += 0.1
/// let lighterBlue = blue.sRGBColor()
/// ```
public struct OKLCH: Hashable, Sendable {

  /// How light the color looks, from 0 for black to 1 for white.
  public var lightness: CGFloat

  /// How vivid the color looks, from 0 for a gray to about 0.32 for the most vivid sRGB color, a pure blue.
  public var chroma: CGFloat

  /// The hue angle in degrees, from 0 up to 360, or 0 for a gray.
  public var hue: CGFloat

  /// The opacity, from 0 to 1.
  public var alpha: CGFloat

  /// Creates a color from how light and how vivid it looks, its hue and its opacity.
  ///
  /// - Parameters:
  ///   - lightness: How light the color looks, from 0 for black to 1 for white.
  ///   - chroma: How vivid the color looks, 0 or more.
  ///   - hue: The hue angle in degrees. Any angle works, such as -30 for 330.
  ///   - alpha: The opacity, from 0 to 1.
  public init(lightness: CGFloat, chroma: CGFloat, hue: CGFloat, alpha: CGFloat = 1) {
    self.lightness = lightness
    self.chroma = chroma
    self.hue = hue
    self.alpha = alpha
  }

  /// Creates the OKLCH of a color in any color space.
  ///
  /// A color is the same OKLCH color whichever color space it's made in, such as sRGB, Display P3 or a gray space, so a
  /// color outside sRGB, such as a vivid Display P3 color, keeps its chroma. A dynamic color gives its color in the
  /// current appearance. The color must have color components, which a pattern color doesn't, and becomes a transparent
  /// black without them.
  ///
  /// - Parameter color: The color.
  public init(_ color: Color) {
    // the components are read in extended sRGB, whose components go below 0 and above 1 for a color outside sRGB, so
    // that one transform takes a color of any color space
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0

    #if canImport(AppKit)
    // AppKit gives the components of a color in an RGB color space only, and raises an exception in other spaces
    if let color = color.usingColorSpace(.extendedSRGB) {
      color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    } else {
      assertFailure("the color has no RGB components: \(color)")
    }
    #endif

    #if canImport(UIKit)
    if !color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
      assertFailure("the color has no RGB components: \(color)")
    }
    #endif

    let lab = Self.oklab(linearRed: Self.linear(red), linearGreen: Self.linear(green), linearBlue: Self.linear(blue))

    let chroma = hypot(lab.a, lab.b)
    lightness = lab.lightness
    self.alpha = alpha
    // the rounding of the matrices leaves a gray a little chroma, whose hue is the rounding's
    if chroma < Constants.grayChroma {
      self.chroma = 0
      hue = 0
    } else {
      self.chroma = chroma
      let degrees = atan2(lab.b, lab.a) * 180 / .pi
      hue = degrees < 0 ? degrees + 360 : degrees
    }
  }

  /// The color in sRGB, with the most chroma up to its own that sRGB can show at its lightness and hue.
  ///
  /// A color outside sRGB loses only the chroma that sRGB can't show, keeping its lightness and hue, instead of clipping
  /// each component, which changes how light the color looks and its hue. A lightness outside 0 to 1 gives black or white.
  ///
  /// - Returns: The color in sRGB.
  public func sRGBColor() -> Color {
    let rgb = components(in: .sRGB)
    return Color(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: alpha)
  }

  /// The color in Display P3, with the most chroma up to its own that Display P3 can show at its lightness and hue.
  ///
  /// Display P3 holds every sRGB color and more vivid ones, the most in greens, which a wide color display shows. A
  /// color outside Display P3 loses only the chroma that Display P3 can't show, as with `sRGBColor()`.
  ///
  /// - Returns: The color in Display P3.
  public func displayP3Color() -> Color {
    let rgb = components(in: .displayP3)
    return Color(displayP3Red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: alpha)
  }

  // MARK: - Gamut Mapping

  /// An RGB color space whose colors, the ones with components from 0 to 1, a color is fitted into.
  private enum Gamut {
    case sRGB
    case displayP3
  }

  /// The color's components in an RGB color space, from 0 to 1, with the most chroma up to its own that the space holds
  /// at its lightness and hue.
  private func components(in gamut: Gamut) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
    let radians = hue * .pi / 180
    let cosHue = cos(radians)
    let sinHue = sin(radians)

    var rgb = Self.linearComponents(lightness: lightness, a: chroma * cosHue, b: chroma * sinHue, in: gamut)
    if !Self.isInGamut(rgb) {
      // the most chroma that the space holds at a lightness and hue, found by halving the range, the way that CSS Color 4
      // maps a color into a gamut, https://www.w3.org/TR/css-color-4/#binary-search-gamut-map-with-local-minde, without
      // the clipping that it does within a just noticeable difference, which would change the hue a little
      var lower: CGFloat = 0
      var upper = chroma
      for _ in 0 ..< Constants.gamutSearchSteps {
        let middle = (lower + upper) / 2
        if Self.isInGamut(Self.linearComponents(lightness: lightness, a: middle * cosHue, b: middle * sinHue, in: gamut)) {
          lower = middle
        } else {
          upper = middle
        }
      }
      rgb = Self.linearComponents(lightness: lightness, a: lower * cosHue, b: lower * sinHue, in: gamut)
    }
    // Display P3 has sRGB's transfer curve
    return (Self.gamma(rgb.red), Self.gamma(rgb.green), Self.gamma(rgb.blue))
  }

  /// The linear components of an Oklab color in an RGB color space.
  private static func linearComponents(lightness: CGFloat, a: CGFloat, b: CGFloat, in gamut: Gamut) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
    let rgb = linearSRGB(lightness: lightness, a: a, b: b)
    switch gamut {
    case .sRGB:
      return rgb
    case .displayP3:
      // the matrix from linear sRGB to linear Display P3, which have the same white, the product of the matrices of CSS
      // Color 4's `lin_sRGB_to_XYZ` and `XYZ_to_lin_P3`, https://www.w3.org/TR/css-color-4/#color-conversion-code
      return (
        0.8224619687 * rgb.red + 0.1775380313 * rgb.green,
        0.0331941989 * rgb.red + 0.9668058011 * rgb.green,
        0.0170826307 * rgb.red + 0.0723974407 * rgb.green + 0.9105199286 * rgb.blue
      )
    }
  }

  // MARK: - Transforms

  /// The Oklab of linear sRGB components, with Ottosson's matrices from linear sRGB to cone responses and from their
  /// cube roots to Oklab.
  private static func oklab(linearRed red: CGFloat, linearGreen green: CGFloat, linearBlue blue: CGFloat) -> (lightness: CGFloat, a: CGFloat, b: CGFloat) {
    let l = cbrt(0.4122214708 * red + 0.5363325363 * green + 0.0514459929 * blue)
    let m = cbrt(0.2119034982 * red + 0.6806995451 * green + 0.1073969566 * blue)
    let s = cbrt(0.0883024619 * red + 0.2817188376 * green + 0.6299787005 * blue)
    return (
      0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
      1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
      0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    )
  }

  /// The linear sRGB components of an Oklab color, with the inverses of Ottosson's matrices.
  private static func linearSRGB(lightness: CGFloat, a: CGFloat, b: CGFloat) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
    let lRoot = lightness + 0.3963377774 * a + 0.2158037573 * b
    let mRoot = lightness - 0.1055613458 * a - 0.0638541728 * b
    let sRoot = lightness - 0.0894841775 * a - 1.2914855480 * b
    let l = lRoot * lRoot * lRoot
    let m = mRoot * mRoot * mRoot
    let s = sRoot * sRoot * sRoot
    return (
      4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
      -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
      -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    )
  }

  private static func isInGamut(_ rgb: (red: CGFloat, green: CGFloat, blue: CGFloat)) -> Bool {
    let range = -Constants.gamutTolerance ... 1 + Constants.gamutTolerance
    return range.contains(rgb.red) && range.contains(rgb.green) && range.contains(rgb.blue)
  }

  /// The linear value of an sRGB component, extended to components outside 0 to 1 by mirroring the curve at 0, as CSS
  /// Color 4's `lin_sRGB` does.
  private static func linear(_ component: CGFloat) -> CGFloat {
    let magnitude = abs(component)
    let linear = magnitude <= 0.04045 ? magnitude / 12.92 : pow((magnitude + 0.055) / 1.055, 2.4)
    return component < 0 ? -linear : linear
  }

  /// The component, with sRGB's transfer curve, of a linear value from 0 to 1, which it's clamped to for the rounding
  /// of the transforms.
  private static func gamma(_ linear: CGFloat) -> CGFloat {
    let linear = min(max(linear, 0), 1)
    return linear <= 0.0031308 ? linear * 12.92 : 1.055 * pow(linear, 1 / 2.4) - 0.055
  }

  // MARK: - Constants

  private enum Constants {

    /// The chroma below which a color is a gray: the matrices, rounded to 10 places, leave a gray up to 3.7e-8 of
    /// chroma, and a step of a 16-bit component from a gray gives at least 4.1e-6.
    static let grayChroma: CGFloat = 4e-7

    /// The steps of the search for the most chroma in the gamut, which halve the range each, down to well under a level
    /// of a 16-bit component.
    static let gamutSearchSteps = 24

    /// How far a linear component can be outside 0 to 1 and still be in the gamut, for the rounding of the transforms.
    static let gamutTolerance: CGFloat = 1e-7
  }
}
