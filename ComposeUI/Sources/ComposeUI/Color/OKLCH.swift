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

  /// How vivid the color looks, from 0 for a gray to 0.32 for the most vivid color of sRGB, its magenta, and 0.37 for
  /// the most vivid of Display P3, its green.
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
  ///   - hue: The hue angle in degrees. Any finite angle works, such as -30 for 330.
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
  /// current appearance. The color must have color components, which a pattern color doesn't: a color without them
  /// asserts in debug builds and becomes a transparent black.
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

    let linearComponents = Vector(Self.linear(Double(red)), Self.linear(Double(green)), Self.linear(Double(blue)))
    let lab = Self.oklab(linearComponents: linearComponents, in: .sRGB)

    let chroma = hypot(lab.y, lab.z)
    lightness = CGFloat(lab.x)
    self.alpha = alpha
    // a color this close to a gray has the hue of its components' rounding, not one of its own
    if chroma <= Constants.grayChroma {
      self.chroma = 0
      hue = 0
    } else {
      self.chroma = CGFloat(chroma)
      let degrees = atan2(lab.z, lab.y) * 180 / .pi
      hue = CGFloat(degrees < 0 ? degrees + 360 : degrees)
    }
  }

  /// The color in sRGB.
  ///
  /// A color more vivid than sRGB shows loses chroma until sRGB shows it, by CSS Color 4's
  /// [ray trace gamut mapping](https://www.w3.org/TR/css-color-4/#GMA-Raytrace), which keeps its lightness, and its hue
  /// to within a few degrees, while clipping each component changes how light the color looks and its hue more. So a
  /// chroma past every color, such as `.infinity`, asks for about the most vivid color of the lightness and hue: among
  /// the blues, where the mapping changes the hue the most, a larger chroma can give a slightly less vivid color. A
  /// negative chroma counts as 0, a lightness of 1 or more gives white, and a lightness of 0 or less gives black. A
  /// lightness or a chroma that isn't a number, or a hue that isn't finite, asserts in debug builds and gives black.
  ///
  /// - Returns: The color in sRGB.
  public func sRGBColor() -> Color {
    let rgb = components(in: .sRGB)
    return Color(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: alpha)
  }

  /// The color in Display P3.
  ///
  /// Display P3 holds every sRGB color and more vivid ones, the most in greens, which a wide color display shows. A
  /// color more vivid than Display P3 shows loses chroma until Display P3 shows it, as with `sRGBColor()`.
  ///
  /// - Returns: The color in Display P3.
  public func displayP3Color() -> Color {
    let rgb = components(in: .displayP3)
    return Color(displayP3Red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: alpha)
  }

  // MARK: - Gamut Mapping

  /// Three values: a color's linear red, green and blue components, the responses of the eye's cones to it, or its
  /// Oklab lightness, a and b.
  typealias Vector = SIMD3<Double>

  /// The color's components in a color space, from 0 to 1: its own when it's in the space's gamut, the colors that the
  /// space holds, and otherwise the ones of the color that it maps to there.
  private func components(in space: RGBColorSpace) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
    // a NaN, which the cosine of an infinite hue is too, spreads through the transforms and the rays, and comes out as
    // whatever their comparisons make of it, so it's refused here. it gets no meaning of its own, such as CSS's missing
    // hue for a gray, since a color with a NaN isn't equal to itself
    guard !lightness.isNaN, !chroma.isNaN, hue.isFinite else {
      assertFailure("the lightness and the chroma must be numbers, and the hue finite, got \(self)")
      return (0, 0, 0)
    }
    guard lightness < 1 else {
      return (1, 1, 1)
    }
    guard lightness > 0 else {
      return (0, 0, 0)
    }

    let lightness = Double(lightness)
    // the largest angles overflow when they're multiplied by pi, so the angle is multiplied by one constant (instead of
    // by pi and then divided by 180)
    let radians = Double(hue) * (.pi / 180)
    let cosHue = cos(radians)
    let sinHue = sin(radians)

    func linearComponents(chroma: Double) -> Vector {
      Self.linearComponents(oklab: Vector(lightness, chroma * cosHue, chroma * sinHue), in: space)
    }

    // a negative chroma is no chroma, as in CSS. a chroma past every color of the color spaces maps as one just past
    // them, since a ray to a color too far away, such as at `.infinity`, has no direction
    var rgb = linearComponents(chroma: min(max(Double(chroma), 0), Constants.maxChroma))

    if !Self.isInGamut(rgb) {
      // the gamut is a cube in the space's linear components, which a straight ray from inside leaves only once, while
      // the color's line of lightness and hue is a curve there, which leaves the cube and comes back next to sRGB's
      // blue, so a search along the chroma for the cube's edge can stop at the wrong one. the first ray, from the gray
      // of the color's lightness to the color, leaves the cube near the line, and each next ray goes to the point of
      // the line that has the chroma of the last ray's exit, which is nearer to where the line leaves
      var anchor = linearComponents(chroma: 0).clamped(lowerBound: .zero, upperBound: .one)
      for pass in 0 ..< Constants.rayTracePasses {
        var target = rgb
        if pass > 0 {
          let lab = Self.oklab(linearComponents: rgb, in: space)
          target = linearComponents(chroma: hypot(lab.y, lab.z))
        }

        guard let exit = Self.gamutExit(from: anchor, through: target) else {
          // the rays are down to the rounding of the transforms, as next to white, where the gamut is that small
          break
        }

        // a target inside the gamut is nearer to the gamut's edge than the anchor, so the next ray starts from it
        if pass > 0, target.min() > Constants.rayTraceTolerance, target.max() < 1 - Constants.rayTraceTolerance {
          anchor = target
        }
        rgb = exit
      }

      // the rounding of a ray's exit can leave it a little outside the gamut
      rgb = rgb.clamped(lowerBound: .zero, upperBound: .one)
    }

    // Display P3 has sRGB's transfer curve
    return (CGFloat(Self.gamma(rgb.x)), CGFloat(Self.gamma(rgb.y)), CGFloat(Self.gamma(rgb.z)))
  }

  private static func isInGamut(_ linearComponents: Vector) -> Bool {
    linearComponents.min() >= 0 && linearComponents.max() <= 1
  }

  /// The point where a ray leaves a gamut, the cube of linear components from 0 to 1.
  ///
  /// - Parameters:
  ///   - start: The point that the ray starts from, in the gamut.
  ///   - end: A point that the ray goes through, in the gamut or outside.
  /// - Returns: The point, or `nil` when the two points are too close to give the ray a direction.
  static func gamutExit(from start: Vector, through end: Vector) -> Vector? {
    let direction = end - start
    let length = pointwiseMax(direction, -direction).max()
    let magnitude = max(pointwiseMax(start, -start).max(), pointwiseMax(end, -end).max())
    guard length > magnitude * Constants.rayTraceTolerance else {
      return nil
    }

    // the ray leaves through the first face that it reaches, and reaches none along an axis that it doesn't move on
    var distance = Double.infinity
    for axis in 0 ..< 3 where direction[axis] != 0 {
      let face: Double = direction[axis] > 0 ? 1 : 0
      distance = min(distance, (face - start[axis]) / direction[axis])
    }
    return start + direction * distance
  }

  // MARK: - Transforms

  /// A color space of red, green and blue components that a color converts to.
  private enum RGBColorSpace {
    case sRGB
    case displayP3
  }

  /// The Oklab lightness, a and b of a color's linear components in a color space.
  private static func oklab(linearComponents: Vector, in space: RGBColorSpace) -> Vector {
    let cones: Vector
    switch space {
    case .sRGB:
      cones = Matrices.linearSRGBToCones * linearComponents
    case .displayP3:
      cones = Matrices.linearDisplayP3ToCones * linearComponents
    }
    return Matrices.coneRootsToOklab * Vector(cbrt(cones.x), cbrt(cones.y), cbrt(cones.z))
  }

  /// The linear components in a color space of a color's Oklab lightness, a and b.
  private static func linearComponents(oklab: Vector, in space: RGBColorSpace) -> Vector {
    let coneRoots = Matrices.oklabToConeRoots * oklab
    let cones = coneRoots * coneRoots * coneRoots
    switch space {
    case .sRGB:
      return Matrices.conesToLinearSRGB * cones
    case .displayP3:
      return Matrices.conesToLinearDisplayP3 * cones
    }
  }

  /// The linear value of an sRGB component, extended to components outside 0 to 1 by mirroring the curve at 0, as CSS
  /// Color 4's `lin_sRGB` does.
  private static func linear(_ component: Double) -> Double {
    let magnitude = abs(component)
    let linear = magnitude <= 0.04045 ? magnitude / 12.92 : pow((magnitude + 0.055) / 1.055, 2.4)
    return component < 0 ? -linear : linear
  }

  /// The component, with sRGB's transfer curve, of a linear value from 0 to 1.
  private static func gamma(_ linear: Double) -> Double {
    linear <= 0.0031308 ? linear * 12.92 : 1.055 * pow(linear, 1 / 2.4) - 0.055
  }

  /// A matrix of 3 rows of 3 values.
  private struct Matrix: Sendable {

    let rows: (Vector, Vector, Vector)

    init(_ row0: Vector, _ row1: Vector, _ row2: Vector) {
      rows = (row0, row1, row2)
    }

    static func * (matrix: Matrix, vector: Vector) -> Vector {
      Vector((matrix.rows.0 * vector).sum(), (matrix.rows.1 * vector).sum(), (matrix.rows.2 * vector).sum())
    }
  }

  /// The matrices of the transforms, from CSS Color 4's [sample code](https://www.w3.org/TR/css-color-4/#color-conversion-code),
  /// which has Ottosson's matrices at double precision.
  ///
  /// At that precision, a color converts to Oklab and back to within 1e-14, which the gamut mapping needs: with
  /// matrices rounded to 10 places, a color comes back up to 4e-7 off, which a ray takes for a direction.
  private enum Matrices {

    /// From a color's linear sRGB components to its cone responses, the product of `XYZtoLMS` and the matrix of
    /// `lin_sRGB_to_XYZ`.
    static let linearSRGBToCones = Matrix(
      Vector(0.412221469470763, 0.5363325372617348, 0.0514459932675022),
      Vector(0.21190349581782522, 0.6806995506452344, 0.10739695353694055),
      Vector(0.08830245919005643, 0.2817188391361215, 0.6299787016738221)
    )

    /// From a color's cone responses to its linear sRGB components, the product of the matrix of `XYZ_to_lin_sRGB`
    /// and `LMStoXYZ`.
    static let conesToLinearSRGB = Matrix(
      Vector(4.076741636075958, -3.307711539258062, 0.2309699031821045),
      Vector(-1.268437973285032, 2.6097573492876887, -0.34131937600265727),
      Vector(-0.004196076138675557, -0.7034186179359363, 1.7076146940746117)
    )

    /// From a color's linear Display P3 components to its cone responses, the product of `XYZtoLMS` and the matrix of
    /// `lin_P3_to_XYZ`.
    static let linearDisplayP3ToCones = Matrix(
      Vector(0.48137985274995443, 0.46211837101131803, 0.056501776238727555),
      Vector(0.22883194181124475, 0.6532168193835676, 0.11795123880518778),
      Vector(0.08394575232299319, 0.22416527097756642, 0.6918889766994404)
    )

    /// From a color's cone responses to its linear Display P3 components, the product of the matrix of
    /// `XYZ_to_lin_P3` and `LMStoXYZ`.
    static let conesToLinearDisplayP3 = Matrix(
      Vector(3.1277689713618737, -2.257135762591638, 0.1293667912297652),
      Vector(-1.0910090184377979, 2.413331710306922, -0.3223226918691248),
      Vector(-0.02601080193857049, -0.5080413317041669, 1.5340521336427373)
    )

    /// From the cube roots of a color's cone responses to its Oklab lightness, a and b, `LMStoOKLab`.
    static let coneRootsToOklab = Matrix(
      Vector(0.2104542683093140, 0.7936177747023054, -0.0040720430116193),
      Vector(1.9779985324311684, -2.4285922420485799, 0.4505937096174110),
      Vector(0.0259040424655478, 0.7827717124575296, -0.8086757549230774)
    )

    /// From a color's Oklab lightness, a and b to the cube roots of its cone responses, `OKLabtoLMS`.
    static let oklabToConeRoots = Matrix(
      Vector(1, 0.3963377773761749, 0.2158037573099136),
      Vector(1, -0.1055613458156586, -0.0638541728258133),
      Vector(1, -0.0894841775298119, -1.2914855480194092)
    )
  }

  // MARK: - Constants

  private enum Constants {

    /// The chroma up to which a color is a gray, without a hue, CSS Color 4's limit for [an OKLCH color](https://www.w3.org/TR/css-color-4/#specifying-oklab-oklch).
    static let grayChroma: Double = 0.000004

    /// A chroma past every color of sRGB and Display P3, whose most vivid color, Display P3's green, has 0.37. The
    /// gamut mapping of a color with more chroma starts from this one.
    static let maxChroma: Double = 0.4

    /// The rays that the gamut mapping casts, CSS Color 4's number.
    static let rayTracePasses = 4

    /// How close two linear components count as the same in the gamut mapping, CSS Color 4's value for double
    /// precision: a point this close to the gamut's edge is on it, and two points this close for their size give a ray
    /// no direction.
    static let rayTraceTolerance: Double = 1e-12
  }
}
