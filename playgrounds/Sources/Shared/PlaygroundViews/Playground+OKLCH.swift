//
//  Playground+OKLCH.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 11/29/26.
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

import ComposeUI

extension Playground {

  /// Strips of colors that show what `OKLCH` does, each demo with a description: hues at one lightness against HSB's
  /// hues, colors more vivid than sRGB shows, fitted into sRGB against clipped, and the most vivid colors of sRGB against
  /// Display P3's.
  final class OKLCHColors: ComposeView {

    /// The height that the view needs at a width, which the descriptions wrap in.
    static func preferredHeight(width: CGFloat) -> CGFloat {
      measuringView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }

    /// A view that measures the content, which is the same in every view.
    private static let measuringView = OKLCHColors(frame: .zero)

    @ComposeContentBuilder
    override var content: ComposeContent {
      VStack(spacing: Constants.sectionSpacing) {
        Self.section(
          "Even lightness",
          description: "HSB's hues at full saturation and brightness don't look equally light: yellow looks far lighter than blue. OKLCH's hues at one lightness do. The gray under each color is as light as the color looks."
        ) {
          Self.strip("HSB, saturation 1, brightness 1", colors: Self.hsbHues, shows: .lightness)
          Self.strip("OKLCH, lightness \(Constants.hueLightness), the most chroma in sRGB", colors: Self.sRGBHues, shows: .lightness)
        }

        Self.section(
          "Gamut mapping",
          description: "A color can be more vivid than a color space holds. This cyan goes from a gray to a chroma of \(Constants.rampMaxChroma), and sRGB holds it up to 0.1, a third of the way. Past that, clipping each component into sRGB gives lighter and bluer colors, while sRGBColor() keeps the lightness and the hue, at the most chroma that sRGB holds."
        ) {
          Self.strip("Clipped, component by component", colors: Self.clippedRamp, shows: .lightness)
          Self.strip("sRGBColor()", colors: Self.mappedRamp, shows: .lightness)
        }

        Self.section(
          "sRGB and Display P3",
          description: "Display P3 holds more vivid colors than sRGB. Both strips ask for the most vivid color of each hue at one lightness, and the bar under each color is as tall as the chroma that the color keeps: Display P3 keeps more, the most in greens. A display without wide color shows both strips about the same."
        ) {
          Self.strip("sRGBColor()", colors: Self.sRGBHues, shows: .chroma)
          Self.strip("displayP3Color()", colors: Self.displayP3Hues, shows: .chroma)
        }
      }
      .padding(Constants.padding)
    }

    // MARK: - Colors

    /// The hue angles of the strips of hues, in degrees.
    private static let hues: [CGFloat] = (0 ..< Constants.swatchCount).map { CGFloat($0) * 360 / CGFloat(Constants.swatchCount) }

    private static let hsbHues = hues.map { Color(hue: $0 / 360, saturation: 1, brightness: 1, alpha: 1) }

    /// The most vivid color of each hue at the hues' lightness, which fitting a color into sRGB or Display P3 gives.
    private static let mostVividHues = hues.map { OKLCH(lightness: Constants.hueLightness, chroma: Constants.mostChroma, hue: $0) }

    private static let sRGBHues = mostVividHues.map { $0.sRGBColor() }

    private static let displayP3Hues = mostVividHues.map { $0.displayP3Color() }

    /// The colors of the chroma ramp, which goes past the chroma that sRGB holds at the ramp's lightness and hue.
    private static let ramp: [OKLCH] = (0 ..< Constants.swatchCount).map { index in
      let chroma = Constants.rampMaxChroma * CGFloat(index) / CGFloat(Constants.swatchCount - 1)
      return OKLCH(lightness: Constants.rampLightness, chroma: chroma, hue: Constants.rampHue)
    }

    private static let clippedRamp = ramp.map(clippedSRGBColor)

    private static let mappedRamp = ramp.map { $0.sRGBColor() }

    /// A color in sRGB with each component clipped into 0 to 1, which changes how light the color looks and its hue.
    private static func clippedSRGBColor(_ color: OKLCH) -> Color {
      // the page converts without gamut mapping itself, since `OKLCH` maps every color it converts, with Ottosson's
      // matrices from Oklab to linear sRGB, https://bottosson.github.io/posts/oklab/
      let radians = color.hue * .pi / 180
      let a = color.chroma * cos(radians)
      let b = color.chroma * sin(radians)
      let l = pow(color.lightness + 0.3963377774 * a + 0.2158037573 * b, 3)
      let m = pow(color.lightness - 0.1055613458 * a - 0.0638541728 * b, 3)
      let s = pow(color.lightness - 0.0894841775 * a - 1.2914855480 * b, 3)
      func gamma(_ linear: CGFloat) -> CGFloat {
        let linear = min(max(linear, 0), 1)
        return linear <= 0.0031308 ? linear * 12.92 : 1.055 * pow(linear, 1 / 2.4) - 0.055
      }
      return Color(
        red: gamma(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
        green: gamma(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
        blue: gamma(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
        alpha: 1
      )
    }

    // MARK: - Layout

    /// A section with a title and a description above its strips.
    private static func section(_ title: String, description: String, @ComposeContentBuilder strips: () -> ComposeContent) -> some ComposeNode {
      VStack(spacing: Constants.stripSpacing) {
        VStack(spacing: Constants.titleSpacing) {
          LabelNode(title)
            .font(.systemFont(ofSize: Constants.titleFontSize, weight: .semibold))
            .frame(width: .flexible, height: .intrinsic, alignment: .left)

          LabelNode(description)
            .font(.systemFont(ofSize: Constants.textFontSize))
            .textAlignment(.left)
            .numberOfLines(0)
        }

        strips()
      }
    }

    /// What the bars under a strip of colors show of each color.
    private enum Measure {

      /// How light the color looks, as a gray of the color's lightness.
      case lightness

      /// How vivid the color looks, as a bar as tall as the color's chroma.
      case chroma
    }

    /// A strip of colors with a caption above it, and under it, a measure of each color.
    private static func strip(_ caption: String, colors: [Color], shows measure: Measure) -> some ComposeNode {
      VStack(spacing: Constants.captionSpacing) {
        LabelNode(caption)
          .font(.systemFont(ofSize: Constants.textFontSize, weight: .medium))
          .frame(width: .flexible, height: .intrinsic, alignment: .left)

        VStack(spacing: 0) {
          HStack(spacing: 0) {
            for color in colors {
              ColorNode(color)
            }
          }
          .frame(width: .flexible, height: Constants.colorsHeight)

          switch measure {
          case .lightness:
            HStack(spacing: 0) {
              for color in colors {
                ColorNode(OKLCH(lightness: OKLCH(color).lightness, chroma: 0, hue: 0).sRGBColor())
              }
            }
            .frame(width: .flexible, height: Constants.graysHeight)
          case .chroma:
            HStack(alignment: .bottom, spacing: 0) {
              for color in colors {
                ColorNode(Constants.barColor)
                  .frame(width: .flexible, height: Constants.barsHeight * OKLCH(color).chroma / Constants.mostChroma)
              }
            }
            .frame(width: .flexible, height: Constants.barsHeight, alignment: .bottom)
          }
        }
      }
    }

    // MARK: - Constants

    private enum Constants {

      /// The number of swatches in a strip.
      static let swatchCount = 24

      /// The lightness of the strips of OKLCH hues.
      static let hueLightness: CGFloat = 0.7

      /// A chroma that neither sRGB nor Display P3 holds in any hue at the hues' lightness, where they hold up to 0.32
      /// and 0.35, so that fitting a color of this chroma into either gives the most vivid color of its hue there. It's
      /// also the chroma of a bar as tall as the bars' height.
      static let mostChroma: CGFloat = 0.4

      static let rampLightness: CGFloat = 0.6

      /// The hue of the chroma ramp, a cyan, which sRGB holds up to a chroma of 0.104 at the ramp's lightness, and
      /// where clipping changes the color the most: up to 0.07 lighter and 25 degrees bluer.
      static let rampHue: CGFloat = 210

      static let rampMaxChroma: CGFloat = 0.3

      /// The color of the chroma bars, a gray that shows in the light and dark themes.
      static let barColor = Color(white: 0.5, alpha: 1)

      static let padding: CGFloat = 16
      static let sectionSpacing: CGFloat = 24
      static let titleSpacing: CGFloat = 4
      static let titleFontSize: CGFloat = 13
      static let textFontSize: CGFloat = 11
      static let stripSpacing: CGFloat = 10
      static let captionSpacing: CGFloat = 4
      static let colorsHeight: CGFloat = 24
      static let graysHeight: CGFloat = 10
      static let barsHeight: CGFloat = 32
    }
  }
}
