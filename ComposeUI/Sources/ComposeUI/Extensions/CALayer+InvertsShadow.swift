//
//  CALayer+InvertsShadow.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 7/21/25.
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

  /// https://github.com/onmyway133/Runtime-Headers/blob/master/macOS/10.12/QuartzCore.framework/CALayer.h
  /// https://github.com/MP0w/iOS-Headers/blob/master/iOS7/Frameworks/QuartzCore/CALayer-CALayerPrivate.h
  /// https://x.com/Barbapapapps/status/1947350892791140593
  private static let invertsShadowKey = String("strevni".reversed() + "Shadow")

  var supportsInvertsShadow: Bool {
    value(forKey: Self.invertsShadowKey) != nil
  }

  var invertsShadow: Bool {
    get {
      value(forKey: Self.invertsShadowKey).assertNotNil("missing value for key \(Self.invertsShadowKey)") as? Bool ?? false
    }
    set {
      setValue(newValue, forKey: Self.invertsShadowKey)
    }
  }
}
