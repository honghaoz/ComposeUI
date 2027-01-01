//
//  AnimatedChange.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/30/26.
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

/// A change of a layer's property that an animation shows, which can be stopped while other changes of the property go on.
///
/// It doesn't keep the layer alive.
@_spi(Private)
public final class AnimatedChange {

  /// The distance that the change takes the property, which gets shorter when the change stops early.
  public private(set) var distance: AdditiveValue

  /// The value that the property ends at, as the layer gives it, kept up to date with later changes by a distance and with
  /// stops. `nil` when the property was set or animated to a value since.
  ///
  /// When the property's model value is another one, it was set since, too.
  var end: AdditiveValue?

  private weak var layer: CALayer?

  private let keyPath: String

  init(layer: CALayer, keyPath: String, distance: AdditiveValue, end: AdditiveValue? = nil) {
    self.layer = layer
    self.keyPath = keyPath
    self.distance = distance
    self.end = end
  }

  /// Stops the change, so that the property stays where the change has taken it. Other changes go on.
  ///
  /// A property that was set or animated to a value since still ends at that value, and glides to it. A property with a
  /// range, such as the opacity, glides to the range's end when the others add up to a value past it without the change.
  ///
  /// A change that begins later never shows. It does nothing when the change has ended, when its animation was removed or
  /// repeats, or when the change lands with a later one, see `CALayer.animateOpacity`.
  public func stop() {
    if let offset = layer?.stop(self, ofKeyPath: keyPath) {
      distance += offset
    }
  }
}

extension CAAnimation {

  /// The change that the animation shows, which can be stopped, see `AnimatedChange`.
  var animatedChange: AnimatedChange? {
    get {
      value(forKey: Constants.animatedChangeKey) as? AnimatedChange
    }
    set {
      setValue(newValue, forKey: Constants.animatedChangeKey)
    }
  }

  // MARK: - Constants

  private enum Constants {

    static let animatedChangeKey = "io.chouti.composeui.animatedChange"
  }
}
