//
//  OKLCHTests.swift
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

import ChouTiTest

@testable import ComposeUI

class OKLCHTests: XCTestCase {

  // MARK: - Components

  func test_init_components() {
    // when: making a color from its components, without an opacity
    let color = OKLCH(lightness: 0.7, chroma: 0.1, hue: 250)

    // then: the color keeps its components, and is opaque
    expect(color.lightness) == 0.7
    expect(color.chroma) == 0.1
    expect(color.hue) == 250
    expect(color.alpha) == 1

    // when: making a color with an opacity
    let translucentColor = OKLCH(lightness: 0.7, chroma: 0.1, hue: 250, alpha: 0.4)

    // then: the color keeps the opacity
    expect(translucentColor.alpha) == 0.4
  }

  // MARK: - From a Color

  func test_init_color_sRGB() {
    // when: converting sRGB's blue and yellow
    let blue = OKLCH(Color(red: 0, green: 0, blue: 1, alpha: 1))
    let yellow = OKLCH(Color(red: 1, green: 1, blue: 0, alpha: 1))

    // then: they're the OKLCH colors that CSS Color 4 gives, to its 3 decimals,
    // https://www.w3.org/TR/css-color-4/#the-hsl-notation
    expectColor(blue, lightness: 0.452, chroma: 0.313, hue: 264.1, within: 5e-4)
    expectColor(yellow, lightness: 0.968, chroma: 0.211, hue: 109.8, within: 5e-4)
  }

  func test_init_color_whiteAndBlack() {
    // when: converting white and black
    let white = OKLCH(Color(red: 1, green: 1, blue: 1, alpha: 1))
    let black = OKLCH(Color(red: 0, green: 0, blue: 0, alpha: 1))

    // then: white is the lightest gray, and black the darkest
    expectColor(white, lightness: 1, chroma: 0, hue: 0, within: 1e-6)
    expect(white.chroma) == 0
    expect(white.hue) == 0
    expect(black) == OKLCH(lightness: 0, chroma: 0, hue: 0)
  }

  func test_init_color_gray() {
    for level in stride(from: CGFloat(0.1), through: 0.9, by: 0.1) {
      // when: converting a gray
      let gray = OKLCH(Color(red: level, green: level, blue: level, alpha: 1))

      // then: the gray has no chroma and no hue, though the transforms' rounding leaves it a little
      expect(gray.chroma, "\(level)") == 0
      expect(gray.hue, "\(level)") == 0
      expect(gray.lightness, "\(level)").to(beBetween(0, and: 1))
    }
  }

  func test_init_color_grayColorSpace() {
    // when: converting a gray made in a gray color space, and the same gray made in sRGB
    let gray = OKLCH(Color(white: 0.5, alpha: 0.75))
    let sRGBGray = OKLCH(Color(red: 0.5, green: 0.5, blue: 0.5, alpha: 0.75))

    // then: they're the same color
    expect(gray.lightness).to(beApproximatelyEqual(to: sRGBGray.lightness, within: 1e-6))
    expect(gray.chroma) == 0
    expect(gray.hue) == 0
    expect(gray.alpha) == 0.75
  }

  func test_init_color_nearGray() {
    // when: converting a color a 16-bit step of blue away from a gray
    let color = OKLCH(Color(red: 0.5, green: 0.5, blue: 0.5 + 1.0 / 65535, alpha: 1))

    // then: the color keeps its chroma, which tells it apart from the gray
    expect(color.chroma).to(beGreaterThan(1e-6))
  }

  func test_init_color_alpha() {
    // when: converting a translucent color
    let color = OKLCH(Color(red: 0.2, green: 0.4, blue: 0.6, alpha: 0.25))

    // then: the color keeps its opacity
    expect(color.alpha) == 0.25
  }

  func test_init_color_displayP3() {
    // when: converting a Display P3 color outside sRGB
    let color = OKLCH(Color(displayP3Red: 0.445, green: 0.529, blue: 0.891, alpha: 1))

    // then: it's the OKLCH color that CSS Color 4 gives for it, to the 3 decimals of its components,
    // https://www.w3.org/TR/css-color-4/#color-convert-intro
    expectColor(color, lightness: 0.65, chroma: 0.15, hue: 270, within: 2e-3)
  }

  func test_init_color_outsideDisplayP3() throws {
    // given: a color outside even Display P3, with a component above 1 in extended Display P3
    guard #available(macOS 11.0, iOS 14.0, tvOS 14.0, *) else {
      try skip("extended Display P3 needs macOS 11, iOS 14 or tvOS 14")
    }
    let space = try unwrap(CGColorSpace(name: CGColorSpace.extendedDisplayP3))
    let cgColor = try unwrap(CGColor(colorSpace: space, components: [0.3731, 0.4673, 1.105, 1]))
    #if canImport(AppKit)
    let color = try unwrap(NSColor(cgColor: cgColor))
    #endif
    #if canImport(UIKit)
    let color = UIColor(cgColor: cgColor)
    #endif

    // when: converting the color
    let oklch = OKLCH(color)

    // then: it's the OKLCH color that CSS Color 4 gives for it, with its whole chroma,
    // https://www.w3.org/TR/css-color-4/#color-convert-intro
    expectColor(oklch, lightness: 0.65, chroma: 0.25, hue: 270, within: 1e-3)
  }

  func test_init_color_negativeComponents() throws {
    // given: a gray with components below 0 in extended sRGB, and the gray with the opposite components
    let space = try unwrap(CGColorSpace(name: CGColorSpace.extendedSRGB))
    let negativeCGColor = try unwrap(CGColor(colorSpace: space, components: [-0.5, -0.5, -0.5, 1]))
    #if canImport(AppKit)
    let negativeColor = try unwrap(NSColor(cgColor: negativeCGColor))
    #endif
    #if canImport(UIKit)
    let negativeColor = UIColor(cgColor: negativeCGColor)
    #endif
    let positiveColor = Color(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)

    // when: converting the grays
    let negativeGray = OKLCH(negativeColor)
    let positiveGray = OKLCH(positiveColor)

    // then: the sRGB curve is mirrored below 0, which gives the opposite lightness
    expect(negativeGray.lightness).to(beApproximatelyEqual(to: -positiveGray.lightness, within: 1e-6))
    expect(negativeGray.chroma) == 0
  }

  func test_init_color_dynamic() throws {
    // given: a color that's white in a light appearance and black in a dark one
    var lightColor: OKLCH?
    var darkColor: OKLCH?
    #if canImport(AppKit)
    let color = NSColor(name: nil) { appearance in
      appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .black : .white
    }
    guard #available(macOS 11.0, *) else {
      try skip("an appearance becomes the current one for a block from macOS 11")
    }

    // when: converting the color in each appearance
    try unwrap(NSAppearance(named: .aqua)).performAsCurrentDrawingAppearance {
      lightColor = OKLCH(color)
    }
    try unwrap(NSAppearance(named: .darkAqua)).performAsCurrentDrawingAppearance {
      darkColor = OKLCH(color)
    }
    #endif
    #if canImport(UIKit)
    let color = UIColor { traits in
      traits.userInterfaceStyle == .dark ? .black : .white
    }

    // when: converting the color in each appearance
    UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
      lightColor = OKLCH(color)
    }
    UITraitCollection(userInterfaceStyle: .dark).performAsCurrent {
      darkColor = OKLCH(color)
    }
    #endif

    // then: the color takes the components of the current appearance
    expect(try unwrap(lightColor).lightness).to(beApproximatelyEqual(to: 1, within: 1e-6))
    expect(try unwrap(darkColor).lightness) == 0
  }

  func test_init_color_withoutRGBComponents() throws {
    // given: an assertion failure handler that records the messages, and a pattern color, which has no RGB components
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }
    #if canImport(AppKit)
    let patternColor = NSColor(patternImage: NSImage(size: CGSize(width: 1, height: 1)))
    #endif
    #if canImport(UIKit)
    let patternColor = UIColor(patternImage: UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { _ in })
    #endif

    // when: converting the pattern color
    let color = OKLCH(patternColor)

    // then: the conversion asserts, and the color is a transparent black
    expect(assertionMessages.count) == 1
    expect(assertionMessages.first?.hasPrefix("the color has no RGB components")) == true
    expect(color) == OKLCH(lightness: 0, chroma: 0, hue: 0, alpha: 0)
  }

  // MARK: - To an sRGB Color

  func test_sRGBColor_insideSRGB() throws {
    for red in stride(from: CGFloat(0), through: 1, by: 0.125) {
      for green in stride(from: CGFloat(0), through: 1, by: 0.125) {
        for blue in stride(from: CGFloat(0), through: 1, by: 0.125) {
          // given: a translucent color inside sRGB
          let color = Color(red: red, green: green, blue: blue, alpha: 0.5)

          // when: converting the color to OKLCH and back
          let convertedColor = OKLCH(color).sRGBColor()

          // then: the color comes back, up to the 32 bits that AppKit keeps an sRGB component in
          try expectExtendedSRGBComponents(of: convertedColor.cgColor, toBe: [red, green, blue, 0.5], within: 1e-5)
        }
      }
    }
  }

  func test_sRGBColor_outsideSRGB() throws {
    for (lightness, hue) in [(CGFloat(0.3), CGFloat(30)), (0.5, 140), (0.7, 264), (0.9, 110), (0.6, 330)] {
      // given: a color more vivid than sRGB shows at its lightness and hue
      let color = OKLCH(lightness: lightness, chroma: 0.4, hue: hue)

      // when: converting the color to sRGB
      let sRGBColor = color.sRGBColor()

      // then: the color keeps its lightness, and its hue to within a tenth of a degree
      let convertedColor = OKLCH(sRGBColor)
      let description = "\(lightness), \(hue)"
      expect(convertedColor.lightness, description).to(beApproximatelyEqual(to: lightness, within: 1e-5))
      expect(convertedColor.hue, description).to(beApproximatelyEqual(to: hue, within: 0.1))

      // then: the color loses chroma down to what sRGB shows, which puts a component on the edge of sRGB
      expect(convertedColor.chroma, description).to(beLessThan(0.4))
      let components = try sRGBColor.cgColor.extendedSRGBComponents().prefix(3)
      for component in components {
        expect(component, description).to(beBetween(0, and: 1, within: 1e-6))
      }
      expect(components.contains { abs($0) < 1e-5 || abs($0 - 1) < 1e-5 }, "\(description): \(components)") == true
    }
  }

  func test_sRGBColor_outsideSRGB_referenceColors() throws {
    // given: colors more vivid than sRGB shows, and the sRGB colors that the reference implementations of CSS Color 4's
    // ray trace gamut mapping give them, color.js 0.7.1 and Coloraide 8.6, to their 6 decimals. the fourth is near
    // blue, where the line of a color's lightness and hue leaves sRGB and comes back. the last two are one blue with
    // less and more chroma, where the mapping changes the hue the most, and gives the more vivid one the less vivid
    // color, of a chroma of 0.172 against 0.180
    let colors: [(color: OKLCH, sRGBComponents: [CGFloat])] = [
      (OKLCH(lightness: 0.7, chroma: 0.4, hue: 45), [0.996519, 0.416910, 0, 1]),
      (OKLCH(lightness: 0.6, chroma: 0.3, hue: 210), [0, 0.566503, 0.636407, 1]),
      (OKLCH(lightness: 0.9, chroma: 0.4, hue: 100), [0.986386, 0.875461, 0, 1]),
      (OKLCH(lightness: 0.45, chroma: 0.4, hue: 264.1), [0, 0.151124, 0.929076, 1]),
      (OKLCH(lightness: 0.3, chroma: 0.4, hue: 30), [0.360612, 0.010042, 0, 1]),
      (OKLCH(lightness: 0.4, chroma: 0.32, hue: 258.5), [0, 0.232833, 0.651671, 1]),
      (OKLCH(lightness: 0.4, chroma: 0.4, hue: 258.5), [0, 0.241184, 0.634009, 1]),
    ]

    for (color, sRGBComponents) in colors {
      // when: converting the color to sRGB
      let sRGBColor = color.sRGBColor()

      // then: it's the reference color
      try expectExtendedSRGBComponents(of: sRGBColor.cgColor, toBe: sRGBComponents, within: 2e-6)
    }
  }

  func test_sRGBColor_displayP3Blue() throws {
    // given: Display P3's blue, which is lighter and more vivid than sRGB's. the line of its lightness and hue leaves
    // sRGB at a chroma of 0.274, where a hue 0.2 degrees away still has 0.299
    let displayP3Blue = OKLCH(Color(displayP3Red: 0, green: 0, blue: 1, alpha: 1))

    // when: converting it to sRGB
    let convertedColor = OKLCH(displayP3Blue.sRGBColor())

    // then: the color keeps its lightness, and its hue to within half a degree, with more chroma than where its line
    // first leaves sRGB
    expect(convertedColor.lightness).to(beApproximatelyEqual(to: displayP3Blue.lightness, within: 1e-4))
    expect(convertedColor.hue).to(beApproximatelyEqual(to: displayP3Blue.hue, within: 0.5))
    expect(convertedColor.chroma).to(beGreaterThan(0.29))
  }

  func test_sRGBColor_nextToSRGBBlue() throws {
    // given: sRGB's blue with a little more chroma than sRGB shows, and sRGB's blue as the system converts it to
    // Display P3, whose color profile puts it just outside sRGB. sRGB's blue is on a corner of sRGB, past where the line
    // of its lightness and hue first leaves sRGB, at a chroma of 0.266
    var vividBlue = OKLCH(Color(red: 0, green: 0, blue: 1, alpha: 1))
    vividBlue.chroma += 0.001
    let displayP3Space = try unwrap(CGColorSpace(name: CGColorSpace.displayP3))
    let displayP3CGColor = try unwrap(Color(red: 0, green: 0, blue: 1, alpha: 1).cgColor.converted(to: displayP3Space, intent: .defaultIntent, options: nil))
    #if canImport(AppKit)
    let displayP3Blue = try unwrap(NSColor(cgColor: displayP3CGColor))
    #endif
    #if canImport(UIKit)
    let displayP3Blue = UIColor(cgColor: displayP3CGColor)
    #endif

    // when: converting them to sRGB
    let vividBlueInSRGB = vividBlue.sRGBColor()
    let displayP3BlueInSRGB = OKLCH(displayP3Blue).sRGBColor()

    // then: they're next to sRGB's blue, not a less vivid blue
    try expectExtendedSRGBComponents(of: vividBlueInSRGB.cgColor, toBe: [0, 0, 1, 1], within: 0.01)
    try expectExtendedSRGBComponents(of: displayP3BlueInSRGB.cgColor, toBe: [0, 0, 1, 1], within: 3e-3)
  }

  func test_sRGBColor_chromaPastEveryColor() throws {
    // given: the color for a chroma past every color of sRGB and Display P3, which is a vivid one
    let color = OKLCH(lightness: 0.6, chroma: 0.4, hue: 40).sRGBColor()
    let components = try color.cgColor.extendedSRGBComponents()
    expect(OKLCH(color).chroma).to(beGreaterThan(0.18))

    for chroma: CGFloat in [0.5, 1e6, .greatestFiniteMagnitude, .infinity] {
      // when: converting a color with more chroma, up to an infinite one
      let moreVividColor = OKLCH(lightness: 0.6, chroma: chroma, hue: 40).sRGBColor()

      // then: it's the same color
      try expectExtendedSRGBComponents(of: moreVividColor.cgColor, toBe: components, within: 0)
    }
  }

  func test_sRGBColor_negativeChroma() throws {
    for chroma: CGFloat in [-0.1, -.infinity] {
      // when: converting a color with a negative chroma, down to an infinite one
      let color = OKLCH(lightness: 0.6, chroma: chroma, hue: 40).sRGBColor()

      // then: it's the gray of its lightness
      let gray = OKLCH(lightness: 0.6, chroma: 0, hue: 40).sRGBColor()
      try expectExtendedSRGBComponents(of: color.cgColor, toBe: gray.cgColor.extendedSRGBComponents(), within: 0)
    }
  }

  func test_sRGBColor_displayP3() throws {
    // given: Display P3's red, which is more vivid than sRGB's
    let displayP3Red = OKLCH(Color(displayP3Red: 1, green: 0, blue: 0, alpha: 1))
    let sRGBRed = OKLCH(Color(red: 1, green: 0, blue: 0, alpha: 1))
    expect(displayP3Red.chroma).to(beGreaterThan(sRGBRed.chroma + 0.03))

    // when: converting Display P3's red to sRGB
    let sRGBColor = displayP3Red.sRGBColor()

    // then: the color keeps its lightness and hue, with the chroma that sRGB shows
    let convertedColor = OKLCH(sRGBColor)
    expect(convertedColor.lightness).to(beApproximatelyEqual(to: displayP3Red.lightness, within: 1e-5))
    expect(convertedColor.hue).to(beApproximatelyEqual(to: displayP3Red.hue, within: 1e-3))
    expect(convertedColor.chroma).to(beLessThan(displayP3Red.chroma))
    for component in try sRGBColor.cgColor.extendedSRGBComponents().prefix(3) {
      expect(component).to(beBetween(0, and: 1, within: 1e-6))
    }
  }

  func test_sRGBColor_lightnessOutsideRange() throws {
    for excess: CGFloat in [0.2, .infinity] {
      // when: converting colors lighter than white and darker than black, up to an infinite lightness
      let lighterThanWhite = OKLCH(lightness: 1 + excess, chroma: 0.1, hue: 40).sRGBColor()
      let darkerThanBlack = OKLCH(lightness: -excess, chroma: 0.1, hue: 40).sRGBColor()

      // then: they're white and black
      try expectExtendedSRGBComponents(of: lighterThanWhite.cgColor, toBe: [1, 1, 1, 1])
      try expectExtendedSRGBComponents(of: darkerThanBlack.cgColor, toBe: [0, 0, 0, 1])
    }
  }

  func test_sRGBColor_lightnessNextToWhiteAndBlack() throws {
    // when: converting vivid colors a rounding step darker than white and lighter than black, where the gamut is smaller
    // than the rounding of the transforms, so that a ray to map the color along has no direction
    let nextToWhite = OKLCH(lightness: CGFloat(1).nextDown, chroma: 0.1, hue: 40).sRGBColor()
    let nextToBlack = OKLCH(lightness: .leastNonzeroMagnitude, chroma: 0.1, hue: 40).sRGBColor()

    // then: they're white and black
    try expectExtendedSRGBComponents(of: nextToWhite.cgColor, toBe: [1, 1, 1, 1])
    try expectExtendedSRGBComponents(of: nextToBlack.cgColor, toBe: [0, 0, 0, 1])
  }

  func test_sRGBColor_hueAngles() throws {
    // given: a hue as an angle within 0 to 360, and as angles below and above
    let color = OKLCH(lightness: 0.6, chroma: 0.1, hue: 330)
    let negativeAngleColor = OKLCH(lightness: 0.6, chroma: 0.1, hue: -30)
    let largeAngleColor = OKLCH(lightness: 0.6, chroma: 0.1, hue: 690)

    // when: converting the colors to sRGB
    let components = try color.sRGBColor().cgColor.extendedSRGBComponents()

    // then: the angles are the same hue
    try expectExtendedSRGBComponents(of: negativeAngleColor.sRGBColor().cgColor, toBe: components)
    try expectExtendedSRGBComponents(of: largeAngleColor.sRGBColor().cgColor, toBe: components)
  }

  func test_sRGBColor_hueAngles_large() throws {
    // given: an angle a billion turns past 330 degrees, and the largest angles, which overflow when they're multiplied
    // by pi on the way to radians
    let manyTurnsAngle: CGFloat = 330 + 360e9
    let largestAngle = CGFloat.greatestFiniteMagnitude
    expect((largestAngle * .pi).isInfinite) == true

    // when: converting colors of the angles to sRGB
    let manyTurnsColor = OKLCH(lightness: 0.6, chroma: 0.05, hue: manyTurnsAngle).sRGBColor()
    let largestAngleColors = [largestAngle, -largestAngle].map { OKLCH(lightness: 0.6, chroma: 0.05, hue: $0).sRGBColor() }

    // then: the angle a billion turns past is the same hue
    let components = try OKLCH(lightness: 0.6, chroma: 0.05, hue: 330).sRGBColor().cgColor.extendedSRGBComponents()
    try expectExtendedSRGBComponents(of: manyTurnsColor.cgColor, toBe: components)

    // then: the largest angles, whose neighbors are more than a turn apart, so that they tell no hue, give a color of
    // the lightness and chroma
    for color in largestAngleColors {
      let convertedColor = OKLCH(color)
      expect(convertedColor.lightness).to(beApproximatelyEqual(to: 0.6, within: 1e-5))
      expect(convertedColor.chroma).to(beApproximatelyEqual(to: 0.05, within: 1e-5))
    }
  }

  func test_sRGBColor_gray() throws {
    // when: converting a color without chroma, whatever its hue
    let components = try OKLCH(lightness: 0.6, chroma: 0, hue: 123).sRGBColor().cgColor.extendedSRGBComponents()

    // then: the color is a gray
    expect(components[1]).to(beApproximatelyEqual(to: components[0], within: 1e-6))
    expect(components[2]).to(beApproximatelyEqual(to: components[0], within: 1e-6))
  }

  // MARK: - To a Display P3 Color

  func test_displayP3Color_insideDisplayP3() throws {
    let levels = Array(stride(from: CGFloat(0.125), through: 0.875, by: 0.125))
    for red in levels {
      for green in levels {
        for blue in levels {
          // given: a translucent color inside Display P3
          let color = Color(displayP3Red: red, green: green, blue: blue, alpha: 0.5)

          // when: converting the color to OKLCH and back
          let convertedColor = OKLCH(color).displayP3Color()

          // then: the color comes back, up to how far the system's color profiles, which the color is read with, are
          // from the color spaces' definitions, which is 1.7e-4 of a component for these colors
          try expectComponents(convertedColor.cgColor.extendedDisplayP3Components(), toBe: [red, green, blue, 0.5], within: 5e-4)
        }
      }
    }
  }

  func test_displayP3Color_edgeOfDisplayP3() throws {
    for components: [CGFloat] in [[1, 0, 0], [0, 1, 0], [0, 0, 1], [1, 1, 0], [0, 1, 1], [1, 0, 1]] {
      // given: one of the most vivid colors of Display P3, at a corner of it
      let color = Color(displayP3Red: components[0], green: components[1], blue: components[2], alpha: 1)

      // when: converting the color to OKLCH and back
      let convertedColor = OKLCH(color).displayP3Color()

      // then: the color comes back less closely than a color inside, up to 1.6e-3 of a component, since the system's
      // color profiles read it as a color just outside the Display P3 of the definition, which loses a little chroma
      try expectComponents(convertedColor.cgColor.extendedDisplayP3Components(), toBe: components + [1], within: 3e-3)
    }
  }

  func test_displayP3Color_outsideDisplayP3() throws {
    for (lightness, hue) in [(CGFloat(0.3), CGFloat(30)), (0.5, 140), (0.7, 264), (0.9, 110), (0.6, 330)] {
      // given: a color more vivid than Display P3 shows at its lightness and hue
      let color = OKLCH(lightness: lightness, chroma: 0.5, hue: hue)

      // when: converting the color to Display P3
      let displayP3Color = color.displayP3Color()

      // then: the color keeps its lightness, and its hue to within a tenth of a degree
      let convertedColor = OKLCH(displayP3Color)
      let description = "\(lightness), \(hue)"
      expect(convertedColor.lightness, description).to(beApproximatelyEqual(to: lightness, within: 1e-5))
      expect(convertedColor.hue, description).to(beApproximatelyEqual(to: hue, within: 0.1))

      // then: the color loses chroma down to what Display P3 shows, which puts a component on the edge of Display P3,
      // and which is more than sRGB shows
      expect(convertedColor.chroma, description).to(beLessThan(0.5))
      expect(convertedColor.chroma, description).to(beGreaterThan(OKLCH(color.sRGBColor()).chroma + 0.01))
      let components = try displayP3Color.cgColor.extendedDisplayP3Components().prefix(3)
      for component in components {
        expect(component, description).to(beBetween(0, and: 1, within: 1e-6))
      }
      expect(components.contains { abs($0) < 1e-5 || abs($0 - 1) < 1e-5 }, "\(description): \(components)") == true
    }
  }

  func test_displayP3Color_outsideDisplayP3_referenceColors() throws {
    // given: colors more vivid than Display P3 shows, and the Display P3 colors that the reference implementations of
    // CSS Color 4's ray trace gamut mapping give them, color.js 0.7.1 and Coloraide 8.6, to their 6 decimals. the last
    // two are one blue with less and more chroma, where the mapping changes the hue the most, and gives the more vivid
    // one the less vivid color, of a chroma of 0.204 against 0.210
    let colors: [(color: OKLCH, displayP3Components: [CGFloat])] = [
      (OKLCH(lightness: 0.76, chroma: 0.27, hue: 60), [0.979879, 0.566468, 0, 1]),
      (OKLCH(lightness: 0.7, chroma: 0.4, hue: 150), [0, 0.768272, 0.267351, 1]),
      (OKLCH(lightness: 0.5, chroma: 0.4, hue: 264), [0.069840, 0.207644, 1, 1]),
      (OKLCH(lightness: 0.6, chroma: 0.4, hue: 330), [0.771490, 0, 0.793558, 1]),
      (OKLCH(lightness: 0.4, chroma: 0.32, hue: 258.5), [0, 0.204598, 0.682824, 1]),
      (OKLCH(lightness: 0.4, chroma: 0.4, hue: 258.5), [0, 0.212172, 0.671694, 1]),
    ]

    for (color, displayP3Components) in colors {
      // when: converting the color to Display P3
      let displayP3Color = color.displayP3Color()

      // then: it's the reference color
      try expectComponents(displayP3Color.cgColor.extendedDisplayP3Components(), toBe: displayP3Components, within: 2e-6)
    }
  }

  func test_displayP3Color_insideSRGB() throws {
    // given: a color inside sRGB
    let color = OKLCH(Color(red: 0.2, green: 0.6, blue: 0.4, alpha: 0.5))

    // when: converting the color to Display P3 and to sRGB
    let displayP3Color = color.displayP3Color()
    let sRGBColor = color.sRGBColor()

    // then: the two are the same color
    try expectExtendedSRGBComponents(of: displayP3Color.cgColor, toBe: sRGBColor.cgColor.extendedSRGBComponents(), within: 5e-4)
  }

  func test_displayP3Color_lightnessOutsideRange() throws {
    // when: converting colors lighter than white and darker than black
    let lighterThanWhite = OKLCH(lightness: 1.2, chroma: 0.1, hue: 40).displayP3Color()
    let darkerThanBlack = OKLCH(lightness: -0.1, chroma: 0.1, hue: 40).displayP3Color()

    // then: they're white and black
    try expectComponents(lighterThanWhite.cgColor.extendedDisplayP3Components(), toBe: [1, 1, 1, 1], within: 1e-6)
    try expectComponents(darkerThanBlack.cgColor.extendedDisplayP3Components(), toBe: [0, 0, 0, 1], within: 1e-6)
  }

  // MARK: - Components That Aren't Numbers

  func test_colors_componentsNotNumbers() throws {
    // given: an assertion failure handler that records the messages, and colors with a lightness or a chroma that
    // isn't a number, or a hue that isn't finite, the last one a gray, whose hue changes nothing
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessages.append(message)
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }
    let colors = [
      OKLCH(lightness: .nan, chroma: 0.1, hue: 40),
      OKLCH(lightness: 0.6, chroma: .nan, hue: 40),
      OKLCH(lightness: 0.6, chroma: 0.1, hue: .nan),
      OKLCH(lightness: 0.6, chroma: 0.1, hue: .infinity),
      OKLCH(lightness: 0.6, chroma: 0.1, hue: -.infinity),
      OKLCH(lightness: 0.6, chroma: 0, hue: .nan),
    ]

    for color in colors {
      // when: converting the color to sRGB and to Display P3
      assertionMessages = []
      let sRGBColor = color.sRGBColor()
      let displayP3Color = color.displayP3Color()

      // then: each conversion asserts and gives black
      let message = "the lightness and the chroma must be numbers, and the hue finite, got \(color)"
      expect(assertionMessages) == [message, message]
      try expectExtendedSRGBComponents(of: sRGBColor.cgColor, toBe: [0, 0, 0, 1])
      try expectExtendedSRGBComponents(of: displayP3Color.cgColor, toBe: [0, 0, 0, 1])
    }
  }

  // MARK: - Gamut Exit

  func test_gamutExit() {
    // given: the center of the gamut, the cube of linear components from 0 to 1
    let center = OKLCH.Vector(0.5, 0.5, 0.5)

    // then: a ray along an axis leaves the gamut through the face that it heads to
    expect(OKLCH.gamutExit(from: center, through: OKLCH.Vector(0.75, 0.5, 0.5))) == OKLCH.Vector(1, 0.5, 0.5)
    expect(OKLCH.gamutExit(from: center, through: OKLCH.Vector(0.5, 0.25, 0.5))) == OKLCH.Vector(0.5, 0, 0.5)

    // then: a ray that heads to three faces leaves through the first that it reaches
    expect(OKLCH.gamutExit(from: center, through: OKLCH.Vector(0.75, 0.375, 0.5625))) == OKLCH.Vector(1, 0.25, 0.625)

    // then: a ray through a point outside the gamut leaves before the point
    expect(OKLCH.gamutExit(from: center, through: OKLCH.Vector(1.5, 1, 0.5))) == OKLCH.Vector(1, 0.75, 0.5)

    // then: a ray through a point inside the gamut goes on past the point
    expect(OKLCH.gamutExit(from: center, through: OKLCH.Vector(0.625, 0.5625, 0.5))) == OKLCH.Vector(1, 0.75, 0.5)

    // then: a ray from a face that heads out of the gamut leaves where it starts
    expect(OKLCH.gamutExit(from: OKLCH.Vector(1, 0.5, 0.5), through: OKLCH.Vector(2, 0.25, 0.5))) == OKLCH.Vector(1, 0.5, 0.5)
  }

  func test_gamutExit_pointsTooClose() {
    // given: a point of the gamut
    let point = OKLCH.Vector(0.5, 0.25, 0.75)

    // then: a ray through the point itself, or through a point within the rounding of the transforms, has no direction
    expect(OKLCH.gamutExit(from: point, through: point)) == nil
    expect(OKLCH.gamutExit(from: point, through: point + OKLCH.Vector(1e-13, 0, 0))) == nil

    // then: a ray through a point past the rounding has one
    expect(OKLCH.gamutExit(from: point, through: point + OKLCH.Vector(1e-11, 0, 0))) == OKLCH.Vector(1, 0.25, 0.75)
  }

  // MARK: - Helpers

  private func expectComponents(_ components: [CGFloat],
                                toBe expected: [CGFloat],
                                within tolerance: CGFloat,
                                file: StaticString = #filePath,
                                line: UInt = #line)
  {
    expect(components.count, "\(components)", file: file, line: line) == expected.count
    for (component, expectedComponent) in zip(components, expected) {
      expect(component, "\(components), expected \(expected)", file: file, line: line).to(beApproximatelyEqual(to: expectedComponent, within: tolerance))
    }
  }

  private func expectColor(_ color: OKLCH,
                           lightness: CGFloat,
                           chroma: CGFloat,
                           hue: CGFloat,
                           within tolerance: CGFloat,
                           file: StaticString = #filePath,
                           line: UInt = #line)
  {
    expect(color.lightness, "\(color)", file: file, line: line).to(beApproximatelyEqual(to: lightness, within: tolerance))
    expect(color.chroma, "\(color)", file: file, line: line).to(beApproximatelyEqual(to: chroma, within: tolerance))
    // the hue's tolerance is in degrees, at a scale that the 3 decimals of the other components round to
    expect(color.hue, "\(color)", file: file, line: line).to(beApproximatelyEqual(to: hue, within: tolerance * 100))
  }
}
