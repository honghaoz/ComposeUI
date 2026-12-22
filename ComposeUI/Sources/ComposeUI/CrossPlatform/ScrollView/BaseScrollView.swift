//
//  BaseScrollView.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 10/27/24.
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
import Combine

/// A base scroll view.
///
/// The scroll view will automatically update the content scale factor when the window backing properties change.
open class BaseScrollView: ScrollView {

  override public init(frame: CGRect) {
    super.init(frame: frame)

    contentScaleFactor = windowScaleFactor

    #if canImport(AppKit)
    // clips by default, as documented and as a `UIScrollView` does, instead of only through the clip view, since
    // `updateCommonSettings()` turns off the layer's clipping
    clipsToBounds = true
    startObservingAppearance()
    #endif
  }

  @available(*, unavailable)
  public required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  deinit {
    #if canImport(AppKit)
    cancelObservingAppearance()
    #endif
  }

  #if canImport(AppKit)
  override open func viewDidMoveToSuperview() {
    super.viewDidMoveToSuperview()

    let theme = appearanceTheme
    if theme != previousTheme {
      scheduleThemeUpdate(theme)
    }
  }
  #endif

  #if canImport(UIKit)
  override open func layoutSubviews() {
    super.layoutSubviews()

    updatePendingTheme()
  }

  override open func didMoveToSuperview() {
    super.didMoveToSuperview()

    let theme = appearanceTheme
    if theme != previousTheme {
      scheduleThemeUpdate(theme)
    }
  }
  #endif

  #if canImport(AppKit)

  // MARK: - Clipping

  /// A boolean value that determines whether the scroll view clips to its bounds.
  /// Default value is `true`.
  override public var clipsToBounds: Bool {
    get {
      // AppKit's setter reads the getter to set the layer's `masksToBounds`, so the getter returns the scroll view's
      // own value instead of the clip view's, which the setter changes only after super's
      super.clipsToBounds
    }
    set {
      super.clipsToBounds = newValue

      // On AppKit, `NSScrollView`'s own `clipsToBounds` does not clip the document view's content like `UIScrollView` does.
      // The clipping is performed by the inner `NSClipView` (`contentView`). This override forwards `clipsToBounds` to
      // both so the property behaves like UIKit.
      contentView.clipsToBounds = newValue
    }
  }
  #endif

  // MARK: - Theme

  /// A publisher that emits the theme of the view.
  ///
  /// The publisher emits the current theme when subscribed.
  public private(set) lazy var themePublisher: AnyPublisher<Theme, Never> = themeSubject.eraseToAnyPublisher()

  private lazy var themeSubject = CurrentValueSubject<Theme, Never>(appearanceTheme)

  /// The theme of the view.
  public var theme: Theme {
    appearanceTheme
  }

  private var pendingThemeToUpdate: Theme?

  /// Schedules the theme to update at the view's next layout on UIKit, or in the next run loop block, whichever comes
  /// first, so the changes made before it merge into one update.
  private func scheduleThemeUpdate(_ newTheme: Theme) {
    #if canImport(UIKit)
    // UIKit delivers a trait change in the commit that draws the views again for it, such as in a dynamic color, before
    // it lays out the view, so the theme updates in that layout, for the subscribers to update the views before they
    // draw, instead of in the run loop block after the commit
    if newTheme != previousTheme {
      setNeedsLayout()
    }
    #endif

    if pendingThemeToUpdate == nil {
      // no pending theme update, schedule an update
      RunLoop.main.perform(inModes: [.common]) { [weak self] in
        self?.updatePendingTheme()
      }
    }

    pendingThemeToUpdate = newTheme
  }

  /// Updates the theme that a theme change scheduled, if any.
  private func updatePendingTheme() {
    guard let newTheme = pendingThemeToUpdate else {
      return
    }

    pendingThemeToUpdate = nil
    updateTheme(newTheme)
  }

  private var previousTheme: Theme? {
    themeSubject.value
  }

  private func updateTheme(_ newTheme: Theme) {
    guard previousTheme != newTheme else {
      return
    }

    themeSubject.value = newTheme
  }

  #if canImport(AppKit)
  /// The theme of the view's appearance, read from the appearance on each call.
  ///
  /// The view's own theme bookkeeping reads it instead of `theme`, which a subclass can answer from what it kept.
  var appearanceTheme: Theme {
    // Logic copied and adapted from ChouTiUI:
    // https://github.com/honghaoz/ChouTiUI/blob/e67ac0e292ebfe71340a2ba4ae740b2c0edf1efb/ChouTiUI/Sources/ChouTiUI/Universal/Theming/Theming/NSView%2BTheming.swift

    onMainSync { effectiveAppearance.theme }
  }

  /// The override theme of the view.
  public var overrideTheme: Theme? {
    // Logic copied and adapted from ChouTiUI:
    // https://github.com/honghaoz/ChouTiUI/blob/e67ac0e292ebfe71340a2ba4ae740b2c0edf1efb/ChouTiUI/Sources/ChouTiUI/Universal/Theming/Theming/NSView%2BTheming.swift

    get {
      onMainSync { appearance?.theme ?? nil }
    }
    set {
      onMainSync {
        if let newValue {
          appearance = NSAppearance(named: newValue.isLight ? .aqua : .darkAqua)
        } else {
          appearance = nil
        }
      }
    }
  }

  private var appearanceObserver: NSKeyValueObservation?

  private func startObservingAppearance() {
    guard appearanceObserver == nil else {
      return
    }

    // Observe effective appearance changes
    appearanceObserver = self.observe(\.effectiveAppearance, options: [.new, .old]) { [weak self] _, _ in
      guard let self else {
        return
      }
      self.scheduleThemeUpdate(self.appearanceTheme)
    }
  }

  private func cancelObservingAppearance() {
    appearanceObserver?.invalidate()
    appearanceObserver = nil
  }
  #endif

  #if canImport(UIKit)
  /// The theme of the view's appearance, read from the trait collection on each call.
  ///
  /// The view's own theme bookkeeping reads it instead of `theme`, which a subclass can answer from what it kept.
  var appearanceTheme: Theme {
    // Logic copied and adapted from ChouTiUI:
    // https://github.com/honghaoz/ChouTiUI/blob/e67ac0e292ebfe71340a2ba4ae740b2c0edf1efb/ChouTiUI/Sources/ChouTiUI/Universal/Theming/Theming/UIView%2BTheming.swift

    let getThemeFromTraitCollection: () -> Theme = {
      switch self.traitCollection.userInterfaceStyle {
      case .unspecified:
        #if !os(tvOS)
        ComposeUI.assertFailure("unspecified traitCollection.userInterfaceStyle")
        #endif
        return self.enclosingScrollViewTheme ?? .light
      case .light:
        return .light
      case .dark:
        return .dark
      @unknown default:
        ComposeUI.assertFailure("unknown UIUserInterfaceStyle: \(self.traitCollection.userInterfaceStyle)")
        return self.enclosingScrollViewTheme ?? .light
      }
    }

    let overrideUserInterfaceStyle = onMainSync { self.overrideUserInterfaceStyle }
    switch overrideUserInterfaceStyle {
    case .unspecified:
      return onMainSync { getThemeFromTraitCollection() }
    case .light:
      return .light
    case .dark:
      return .dark
    @unknown default:
      ComposeUI.assertFailure("unknown overrideUserInterfaceStyle: \(overrideUserInterfaceStyle)")
      return onMainSync { getThemeFromTraitCollection() }
    }
  }

  /// The theme of the nearest scroll view that contains the view, whose content can be in a container view.
  private var enclosingScrollViewTheme: Theme? {
    var ancestor = superview
    while let view = ancestor {
      if let scrollView = view as? BaseScrollView {
        return scrollView.theme
      }
      ancestor = view.superview
    }
    return nil
  }

  /// The override theme of the view.
  public var overrideTheme: Theme? {
    // Logic copied and adapted from ChouTiUI:
    // https://github.com/honghaoz/ChouTiUI/blob/e67ac0e292ebfe71340a2ba4ae740b2c0edf1efb/ChouTiUI/Sources/ChouTiUI/Universal/Theming/Theming/UIView%2BTheming.swift

    get {
      let overrideUserInterfaceStyle = onMainSync { self.overrideUserInterfaceStyle }
      switch overrideUserInterfaceStyle {
      case .unspecified:
        return nil
      case .light:
        return .light
      case .dark:
        return .dark
      @unknown default:
        assertionFailure("unknown UIUserInterfaceStyle: \(self)")
        return nil
      }
    }
    set {
      onMainSync {
        if let newValue {
          overrideUserInterfaceStyle = newValue.isLight ? .light : .dark
        } else {
          overrideUserInterfaceStyle = .unspecified
        }
      }
    }
  }

  override open func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
    super.traitCollectionDidChange(previousTraitCollection)

    scheduleThemeUpdate(appearanceTheme)
  }
  #endif
}
