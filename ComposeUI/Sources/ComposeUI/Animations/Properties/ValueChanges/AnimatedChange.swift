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

  /// The number of changes alive, so that a value that's set looks for the ones it takes over only while there are any.
  ///
  /// Changes are made and released on the main thread, where the layers live. Every value that's set reads it, so it skips
  /// the runtime's exclusivity checks.
  @exclusivity(unchecked) private(set) static var count = 0

  /// The distance that the change moves the value that the property ends at, which gets shorter when the change stops early.
  public private(set) var distance: AdditiveValue

  /// Whether ComposeUI set or animated the property to a value since, where it ends from then on.
  fileprivate(set) var isTakenOver = false

  fileprivate let keyPath: String

  private weak var layer: CALayer?

  init(layer: CALayer, keyPath: String, distance: AdditiveValue) {
    self.layer = layer
    self.keyPath = keyPath
    self.distance = distance
    Self.count += 1
  }

  deinit {
    Self.count -= 1
  }

  /// Stops the change, so that the property stays where the change has taken it. Other changes go on.
  ///
  /// A property that ComposeUI set or animated to a value since still ends at that value, and glides to it. A value that is
  /// set directly on the layer moves with the change instead, so that the property stays where it is. A property with a
  /// range, such as the opacity, glides to the range's end when the others add up to a value past it without the change.
  ///
  /// A change that begins later never shows. It does nothing when the change has ended, when its animation was removed or
  /// repeats, or when a fade took it over, see `CALayer.animateOpacity`.
  public func stop() {
    if let move = layer?.stop(self, ofKeyPath: keyPath) {
      distance += move
    }
  }
}

extension CALayer {

  /// Lets the changes of a property know that it gets a value to end at, see `AnimatedChange.isTakenOver`.
  @inline(__always)
  func takeOverChanges(ofKeyPath keyPath: String) {
    if AnimatedChange.count > 0 {
      takeOverLiveChanges(ofKeyPath: keyPath)
    }
  }

  @inline(never)
  private func takeOverLiveChanges(ofKeyPath keyPath: String) {
    guard CALayer.movingLayer !== self else {
      CALayer.movingLayer = nil
      return
    }
    for change in animatedChanges?.allObjects ?? [] where KeyPathAnimation.isKeyPath(change.keyPath, relatedTo: keyPath) {
      change.isTakenOver = true
    }
  }

  /// Runs work that sets one value, which moves the property by a distance and takes no changes over.
  ///
  /// AppKit can call other code once the value is set, whose own values take changes over as usual.
  func moveChanges(_ work: () -> Void) {
    CALayer.movingLayer = self
    work()
    CALayer.movingLayer = nil
  }

  /// The layer whose next value takes no changes over, see `moveChanges(_:)`.
  private static var movingLayer: CALayer?

  /// Adds a change that a later value can take over.
  func addChange(_ change: AnimatedChange) {
    let changes = animatedChanges ?? .weakObjects()
    changes.add(change)
    animatedChanges = changes
  }

  private static let animatedChangesKey = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)

  /// The changes that can be stopped, which their animations keep.
  private var animatedChanges: NSHashTable<AnimatedChange>? {
    get {
      objc_getAssociatedObject(self, CALayer.animatedChangesKey) as? NSHashTable<AnimatedChange>
    }
    set {
      objc_setAssociatedObject(self, CALayer.animatedChangesKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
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
