//
//  ComposeView+DynamicColorTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/23/26.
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

class ComposeView_DynamicColorTests: XCTestCase {

  /// A color that is red in the light theme and blue in the dark one.
  private let color = Color.dynamic(light: .red, dark: .blue)

  func test_refresh() {
    for theme in [Theme.light, .dark] {
      for animated in [true, false] {
        // given: a view with its own theme, in a window with the other theme
        let content = ContentView(color: color, theme: theme)
        let window = TestWindow(content.view, theme: theme.opposite)
        defer { window.close() }

        // when: it refreshes where the other theme is the current one, as in a press
        theme.opposite.performAsCurrent {
          content.view.refresh(animated: animated)
        }

        // then: the content is made and updated with the colors of the view's theme
        expect(content.madeColor) == expectedColor(theme)
        expect(content.layer?.backgroundColor) == expectedColor(theme)
      }
    }
  }

  func test_refresh_withoutWindow() {
    for theme in [Theme.light, .dark] {
      // given: a view with its own theme that isn't in a window
      let content = ContentView(color: color, theme: theme)

      // when: it refreshes where the other theme is the current one
      theme.opposite.performAsCurrent {
        content.view.refresh(animated: false)
      }

      // then: the content has the colors of the view's theme
      expect(content.madeColor) == expectedColor(theme)
      expect(content.layer?.backgroundColor) == expectedColor(theme)
    }
  }

  func test_refresh_restoresCurrentTheme() {
    // given: a light view
    let content = ContentView(color: color, theme: .light)

    Theme.dark.performAsCurrent {
      // when: it refreshes where dark is the current theme
      content.view.refresh(animated: false)

      // then: dark is still the current theme
      expect(color.cgColor) == expectedColor(.dark)
    }
  }

  func test_refresh_afterThemeChange() {
    // given: a rendered light view
    let content = ContentView(color: color, theme: .light)
    let window = TestWindow(content.view, theme: .light)
    defer { window.close() }
    content.view.refresh(animated: false)
    expect(content.layer?.backgroundColor) == expectedColor(.light)

    // when: its theme changes, and it refreshes before the system delivers the change
    content.view.overrideTheme = .dark
    content.view.refresh(animated: false)

    // then: the content has the colors of the new theme, as themed colors do
    expect(content.madeColor) == expectedColor(.dark)
    expect(content.layer?.backgroundColor) == expectedColor(.dark)
  }

  func test_themeChangeInContent() {
    // given: a light view whose content turns it dark
    let color = color
    var laidOutColor: CGColor?
    var layer: CALayer?
    let view = ComposeView()
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    view.setContent { view in
      _ = view.overrideTheme = .dark
      ColorNode(color).onUpdate { renderable, _ in layer = renderable.layer }
      LayoutNode { laidOutColor = color.cgColor }
    }

    // when: it's measured
    view.overrideTheme = .light
    _ = view.sizeThatFits(CGSize(width: 100, height: 50))

    // then: the content lays out with the color of the new theme
    expect(laidOutColor) == expectedColor(.dark)

    // when: it refreshes
    view.overrideTheme = .light
    view.refresh(animated: false)

    // then: the content renders with the color of the new theme
    expect(layer?.backgroundColor) == expectedColor(.dark)
  }

  func test_sizeThatFits_duringUpdate() {
    // given: a light view that is measured in its update, where dark is the current theme
    let color = color
    var madeColor: CGColor?
    var measuredColor: CGColor?
    weak var weakView: ComposeView?
    let view = ComposeView {
      _ = madeColor = color.cgColor
      ColorNode(.white).onUpdate { _, _ in
        Theme.dark.performAsCurrent {
          _ = weakView?.sizeThatFits(CGSize(width: 100, height: 100))
        }
        measuredColor = madeColor
      }
    }
    weakView = view
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    view.overrideTheme = .light

    // when: it refreshes
    view.refresh(animated: false)

    // then: it's measured with its own theme
    expect(measuredColor) == expectedColor(.light)
  }

  func test_sizeThatFits_contentInsetSetInContent() {
    // given: a view whose content sets its insets
    let view = ComposeView()
    view.setContent { view in
      _ = view.contentInset = EdgeInsets(top: 10, left: 0, bottom: 10, right: 0)
      ColorNode(.red).frame(width: 50, height: 20)
    }

    // then: its size has the insets
    expect(view.sizeThatFits(CGSize(width: 100, height: 100))) == CGSize(width: 50, height: 40)
  }

  func test_boundsChange() {
    // given: a rendered dark view
    let color = color
    var updateColor: CGColor?
    let view = ComposeView {
      ColorNode(.white).onUpdate { _, _ in updateColor = color.cgColor }
    }
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    view.overrideTheme = .dark
    view.refresh(animated: false)

    // when: its size changes where light is the current theme
    updateColor = nil
    view.frame.size.height = 50
    Theme.light.performAsCurrent {
      view.layoutSubviews()
    }

    // then: the content updates with the color of the view's theme
    expect(updateColor) == expectedColor(.dark)
  }

  func test_setNeedsRefresh() {
    for theme in [Theme.light, .dark] {
      // given: a rendered view with its own theme, one of which isn't the app's
      let content = ContentView(color: color, theme: theme)
      let window = TestWindow(content.view, theme: theme.opposite)
      defer { window.close() }
      content.view.refresh(animated: false)

      // when: it refreshes on the next run loop iteration
      content.madeColor = nil
      content.view.setNeedsRefresh()

      // then: the content has the colors of the view's theme
      expect(content.madeColor).toEventually(beEqual(to: expectedColor(theme)))
      expect(content.layer?.backgroundColor) == expectedColor(theme)
    }
  }

  func test_sizeThatFits() {
    // given: a light view
    let content = ContentView(color: color, theme: .light)

    // when: it's measured where dark is the current theme
    Theme.dark.performAsCurrent {
      _ = content.view.sizeThatFits(CGSize(width: 100, height: 100))
    }

    // then: the content is made and laid out with the colors of the view's theme
    expect(content.madeColor) == expectedColor(.light)
    expect(content.laidOutColor) == expectedColor(.light)
  }

  func test_button_press() throws {
    // given: a button in a light container, in a dark window
    let color = color
    var layer: CALayer?
    let button = ButtonView(frame: CGRect(x: 0, y: 0, width: 100, height: 50))
    button.configure(
      content: { state, _ in
        ColorNode(state == .pressed ? color : .white)
          .onUpdate { renderable, _ in layer = renderable.layer }
      },
      onTap: {}
    )
    let container = View(frame: button.frame)
    container.addSubview(button)
    container.setTheme(.light)
    let window = TestWindow(container, theme: .dark)
    defer { window.close() }
    // the container's theme reaches the button in the first commit on UIKit
    expect(button.theme).toEventually(beEqual(to: .light))
    button.refresh(animated: false)

    // when: it's pressed
    Theme.dark.performAsCurrent {
      #if canImport(AppKit)
      button.buttonTest.handlePress(with: .began)
      #endif
      #if canImport(UIKit)
      button.buttonTest.pressGestureRecognizer.override(locationInView: { _ in CGPoint(x: 10, y: 10) }, state: { .began })
      button.buttonTest.press()
      #endif
    }

    // then: the pressed content has the light color
    expect(layer?.backgroundColor) == expectedColor(.light)
  }

  func test_nestedView() {
    // given: a light view with a nested view that follows it, one that is always dark, and a node after them
    let color = color
    var layers: [String: CALayer] = [:]
    let followingView = ComposeView {
      ColorNode(color).onUpdate { renderable, _ in layers["following"] = renderable.layer }
    }
    let darkView = ComposeView {
      ColorNode(color).onUpdate { renderable, _ in layers["dark"] = renderable.layer }
    }
    darkView.overrideTheme = .dark
    let view = ComposeView {
      ViewNode(followingView).frame(width: 100, height: 20)
      ViewNode(darkView).frame(width: 100, height: 20)
      ColorNode(color).frame(width: 100, height: 20)
        .onUpdate { renderable, _ in layers["parent"] = renderable.layer }
    }
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    view.overrideTheme = .light
    let window = TestWindow(view, theme: .dark)
    defer { window.close() }

    // when: the view renders for the first time, with its nested views
    Theme.dark.performAsCurrent {
      view.refresh(animated: false)
    }

    // then: each view's content has the colors of its own theme
    expect(layers.mapValues(\.backgroundColor)) == [
      "following": expectedColor(.light),
      "dark": expectedColor(.dark),
      "parent": expectedColor(.light),
    ]

    // when: only the nested views refresh
    layers = [:]
    Theme.dark.performAsCurrent {
      followingView.refresh()
    }
    Theme.light.performAsCurrent {
      darkView.refresh()
    }

    // then: their content keeps its colors
    expect(layers.mapValues(\.backgroundColor)) == ["following": expectedColor(.light), "dark": expectedColor(.dark)]
  }

  func test_nestedView_withoutWindow() throws {
    for theme in [Theme.light, .dark] {
      // given: a view with its own theme that isn't in a window, with a nested view
      let color = color
      var nestedTheme: Theme?
      var layer: CALayer?
      let view = ComposeView {
        ComposeViewNode {
          ColorNode(color).onUpdate { renderable, context in
            nestedTheme = context.contentView?.theme
            layer = renderable.layer
          }
        }
        .frame(width: 100, height: 20)
      }
      view.frame = CGRect(x: 0, y: 0, width: 100, height: 20)
      view.overrideTheme = theme

      // when: it refreshes where the other theme is the current one
      theme.opposite.performAsCurrent {
        view.refresh(animated: false)
      }

      // then: the nested content has the color of the nested view's theme, which is the system's on iOS without a window
      expect(layer?.backgroundColor) == expectedColor(try nestedTheme.unwrap())
    }
  }

  func test_nestedView_measuresParent() {
    // given: a light view with a nested dark view that measures it during an update
    let color = color
    var madeColor: CGColor?
    var nestedColor: CGColor?
    weak var parent: ComposeView?
    let nestedView = ComposeView {
      ColorNode(.white).onUpdate { _, _ in
        madeColor = nil
        _ = parent?.sizeThatFits(CGSize(width: 100, height: 100))
        nestedColor = color.cgColor
      }
    }
    nestedView.overrideTheme = .dark
    let view = ComposeView {
      _ = madeColor = color.cgColor
      ViewNode(nestedView).frame(width: 100, height: 20)
    }
    parent = view
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 20)
    view.overrideTheme = .light
    let window = TestWindow(view, theme: .light)
    defer { window.close() }

    // when: the view refreshes
    view.refresh(animated: false)

    // then: it's measured with its own theme, and the nested view's update goes on with the nested view's theme
    expect(madeColor) == expectedColor(.light)
    expect(nestedColor) == expectedColor(.dark)
  }

  func test_themeChange_withoutOverride() {
    // given: a rendered view that follows its light window
    let content = ContentView(color: color, theme: nil)
    let window = TestWindow(content.view, theme: .light)
    defer { window.close() }
    expect(content.layer?.backgroundColor).toEventually(beEqual(to: expectedColor(.light)))

    // when: the window turns dark
    window.setTheme(.dark)

    // then: the content follows it
    expect(content.layer?.backgroundColor).toEventually(beEqual(to: expectedColor(.dark)))

    // when: the window turns light again
    window.setTheme(.light)

    // then: the content follows it
    expect(content.layer?.backgroundColor).toEventually(beEqual(to: expectedColor(.light)))
  }

  func test_insertTransition() {
    for theme in [Theme.light, .dark] {
      // given: a view with its own theme, in a window with the other theme, whose node is being inserted
      let color = color
      var insertionCompletion: (() -> Void)?
      defer { insertionCompletion = nil } // breaks the cycle with the transition
      var insertedColor: CGColor?
      let transition = RenderableTransition(
        insert: RenderableTransition.InsertTransition { renderable, context, completion in
          renderable.setFrame(context.targetFrame)
          insertionCompletion = completion
        },
        remove: nil
      )
      let view = ComposeView {
        ColorNode(.white)
          .transition(transition)
          .onInsert { _, _ in insertedColor = color.cgColor }
      }
      view.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      view.overrideTheme = theme
      let window = TestWindow(view, theme: theme.opposite)
      defer { window.close() }
      view.refresh(animated: true)
      expect(insertedColor) == nil

      theme.opposite.performAsCurrent {
        // when: the transition completes where the other theme is the current one
        insertionCompletion?()

        // then: the other theme is still the current one
        expect(color.cgColor) == expectedColor(theme.opposite)
      }

      // then: the insert callback has the color of the view's theme
      expect(insertedColor) == expectedColor(theme)
    }
  }

  func test_removeTransition() {
    for theme in [Theme.light, .dark] {
      // given: a view with its own theme, in a window with the other theme, whose reusable node is being removed
      let color = color
      var removalCompletion: (() -> Void)?
      defer { removalCompletion = nil } // breaks the cycle with the transition
      var removedColor: CGColor?
      var resetColor: CGColor?
      let transition = RenderableTransition(
        insert: nil,
        remove: RenderableTransition.RemoveTransition { _, _, completion in
          removalCompletion = completion
        }
      )
      let view = ComposeView {
        ColorNode(.white)
          .transition(transition)
          .onRemove { _, _ in removedColor = color.cgColor }
          .onResetForReuse { _ in resetColor = color.cgColor }
      }
      view.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      view.overrideTheme = theme
      let window = TestWindow(view, theme: theme.opposite)
      defer { window.close() }
      view.refresh(animated: false)
      view.setContent { Empty() }
      view.refresh(animated: true)
      expect(removedColor) == nil
      expect(resetColor) == nil

      theme.opposite.performAsCurrent {
        // when: the transition completes where the other theme is the current one
        removalCompletion?()

        // then: the other theme is still the current one
        expect(color.cgColor) == expectedColor(theme.opposite)
      }

      // then: the remove and reset callbacks have the color of the view's theme
      expect(removedColor) == expectedColor(theme)
      expect(resetColor) == expectedColor(theme)
    }
  }

  // MARK: - Helpers

  /// Returns what the dynamic color is in a theme.
  private func expectedColor(_ theme: Theme) -> CGColor {
    (theme.isLight ? Color.red : Color.blue).cgColor
  }
}

/// A view that shows a color and records it at each stage of a refresh.
private final class ContentView {

  let view: ComposeView

  /// The color when the content was made.
  var madeColor: CGColor?

  /// The color when the content was laid out.
  private(set) var laidOutColor: CGColor?

  /// The layer that shows the color.
  private(set) var layer: CALayer?

  init(color: Color, theme: Theme?) {
    view = ComposeView()
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    view.overrideTheme = theme
    view.setContent { [weak self] in
      _ = self?.madeColor = color.cgColor
      ColorNode(color)
        .onUpdate { renderable, _ in self?.layer = renderable.layer }
      LayoutNode { self?.laidOutColor = color.cgColor }
    }
  }
}

/// A node that calls a block when it lays out.
private struct LayoutNode: ComposeNode {

  let onLayout: () -> Void

  var id: ComposeNodeId = .custom("layout")

  private(set) var size: CGSize = .zero

  init(onLayout: @escaping () -> Void) {
    self.onLayout = onLayout
  }

  mutating func layout(containerSize: CGSize, context: ComposeNodeLayoutContext) -> ComposeNodeSizing {
    onLayout()
    return ComposeNodeSizing(width: .fixed(0), height: .fixed(0))
  }

  func render(visibleBounds: CGRect, into items: inout [RenderableItem]) {}
}

/// A window with a theme.
private final class TestWindow {

  private let window: Window

  init(_ view: View, theme: Theme) {
    let frame = CGRect(x: 0, y: 0, width: 200, height: 200)
    #if canImport(AppKit)
    window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView?.addSubview(view)
    #endif
    #if canImport(UIKit)
    window = UIWindow(frame: frame)
    window.isHidden = false
    window.addSubview(view)
    #endif
    setTheme(theme)
  }

  func setTheme(_ theme: Theme) {
    #if canImport(AppKit)
    window.appearance = theme.appearance
    #endif
    #if canImport(UIKit)
    window.setTheme(theme)
    #endif
  }

  func close() {
    #if canImport(AppKit)
    window.close()
    #endif
    #if canImport(UIKit)
    window.isHidden = true
    #endif
  }
}

private extension View {

  /// Sets the theme of a view that isn't a `ComposeView`.
  func setTheme(_ theme: Theme) {
    #if canImport(AppKit)
    appearance = theme.appearance
    #endif
    #if canImport(UIKit)
    overrideUserInterfaceStyle = theme.isLight ? .light : .dark
    #endif
  }
}

private extension Theme {

  var opposite: Theme {
    isLight ? .dark : .light
  }

  #if canImport(AppKit)
  var appearance: NSAppearance? {
    NSAppearance(named: isLight ? .aqua : .darkAqua)
  }
  #endif

  /// Runs a block with the theme as the one that dynamic colors take.
  func performAsCurrent(_ work: () -> Void) {
    #if canImport(AppKit)
    appearance?.performAsCurrentDrawingAppearance(work)
    #endif
    #if canImport(UIKit)
    UITraitCollection(userInterfaceStyle: isLight ? .light : .dark).performAsCurrent(work)
    #endif
  }
}

private extension Color {

  /// Makes a color that follows the current theme.
  static func dynamic(light: Color, dark: Color) -> Color {
    #if canImport(AppKit)
    return NSColor(name: nil) { $0.theme.isLight ? light : dark }
    #endif
    #if canImport(UIKit)
    return UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    #endif
  }
}
