//
//  UnsupportedAnimationWarning.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/26/26.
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

  /// In debug builds, warns when an animation that ComposeUI didn't add sets a property that ComposeUI changes, see
  /// `RenderableUpdateContext.animationTiming`.
  ///
  /// `addWithOwnTiming(_:forKey:)` calls it, so only a change that first removes animations calls it itself.
  ///
  /// - Parameter keyPath: The key path that ComposeUI changes.
  @inline(__always)
  func warnOfUnsupportedAnimation(ofKeyPath keyPath: String) {
    #if DEBUG && !COMPOSEUI_BENCHMARK
    UnsupportedAnimationWarning.check(keyPath: keyPath, of: self)
    #endif
  }
}

#if DEBUG && !COMPOSEUI_BENCHMARK
enum UnsupportedAnimationWarning {

  /// The key of the value that marks an animation as ComposeUI's. The copy that a layer makes of the animation keeps it.
  static let markKey = "io.chouti.composeui.isComposeUIAnimation"

  /// Prints a warning. Tests replace it.
  static var printWarning: (String) -> Void = { print($0) }

  private static var warnedKeyPathsKey: UInt8 = 0

  /// Warns, once per layer and key path, about an animation without the mark that runs on the key path and isn't
  /// additive.
  static func check(keyPath: String, of layer: CALayer) {
    guard let (key, _) = layer.animationSequence(forKeyPath: keyPath)?.first(where: { isUnsupported($0.animation.animation, keyPath: keyPath, of: layer) }) else {
      return
    }

    var warnedKeyPaths = objc_getAssociatedObject(layer, &warnedKeyPathsKey) as? Set<String> ?? []
    guard warnedKeyPaths.insert(keyPath).inserted else {
      return
    }
    objc_setAssociatedObject(layer, &warnedKeyPathsKey, warnedKeyPaths, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    printWarning("[ComposeUI] The animation \"\(key)\" of \(layer) isn't additive and runs while ComposeUI changes \"\(keyPath)\", which isn't supported and can make the layer jump. Make the animation additive, or animate another layer or property.")
  }

  private static func isUnsupported(_ animation: CAAnimation, keyPath: String, of layer: CALayer) -> Bool {
    guard animation.value(forKey: markKey) == nil, sets(keyPath, animation) else {
      return false
    }
    let now = layer.currentTime
    return !AnimationPlayback(animation, commitTime: now).isOver(at: now)
  }

  /// Whether an animation, or one in a group, sets the key path's value instead of adding to it.
  private static func sets(_ keyPath: String, _ animation: CAAnimation) -> Bool {
    guard KeyPathAnimation(animation, keyPath: keyPath) != nil else {
      return false
    }
    return (animation as? CAAnimationGroup)?.animations?.contains { sets(keyPath, $0) } ?? ((animation as? CAPropertyAnimation)?.isAdditive == false)
  }
}
#endif
