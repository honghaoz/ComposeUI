//
//  CALayer+ExpectFade.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/27/26.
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

@_spi(Private) @testable import ComposeUI

extension CALayer {

  /// Expects that one animation fades the opacity from the one the layer shows now to its model opacity.
  ///
  /// - Parameters:
  ///   - from: The opacity to show now.
  ///   - to: The opacity to land on.
  ///   - duration: The time from now until the fade lands, with its delay.
  func expectOneFade(from: Double, to: Double, duration: TimeInterval) throws {
    let now = currentTime
    let fades = (animationKeys() ?? []).compactMap { animation(forKey: $0) as? CAPropertyAnimation }.filter { $0.keyPath == "opacity" }
    expect(fades.count) == 1
    let fade = try fades.first.unwrap()
    let endTime = fade.beginTime(committedAt: now) + fade.duration
    expect(Double(opacity)).to(beApproximatelyEqual(to: to, within: 1e-6))
    expect(endTime - now).to(beApproximatelyEqual(to: duration, within: 0.1))
    expect(try shownOpacity(at: now)).to(beApproximatelyEqual(to: from, within: 0.01))
    expect(try shownOpacity(at: endTime - 1e-6)).to(beApproximatelyEqual(to: to, within: 0.01))
  }

  /// The opacity that the layer shows at a time, in its time space.
  func shownOpacity(at time: TimeInterval) throws -> Double {
    try Double((shownValue(forKeyPath: "opacity", at: time) as? Float).unwrap())
  }
}
