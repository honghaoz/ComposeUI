//
//  ButtonNode.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/29/24.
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

/// A node that renders a button.
public struct ButtonNode: ComposeNode {

  private let makeButtonContent: (ButtonState, ComposeView?) -> ComposeContent
  private let onTap: () -> Void
  private var onDoubleTap: (() -> Void)?
  private var isSelected: Bool = false
  private var isDisabled: Bool = false
  private var pressedStateDurationAfterTap: TimeInterval?
  private var pressedStateDelay: TimeInterval?

  #if canImport(UIKit) && !os(tvOS) && !os(visionOS)
  private var hapticFeedbackStyle: UIImpactFeedbackGenerator.FeedbackStyle?
  #endif

  #if canImport(AppKit)
  private var shouldPerformKeyEquivalent: ((NSEvent) -> Bool)?
  #endif

  private var buttonNode: ComposeNode

  /// Creates a button node.
  ///
  /// - Parameters:
  ///   - content: The content of the button for different states.
  ///   - onTap: The action to perform when the button is tapped.
  public init(@ComposeContentBuilder content: @escaping (ButtonState) -> ComposeContent,
              onTap: @escaping () -> Void)
  {
    self.init(
      content: { state, _ in
        content(state)
      },
      onTap: onTap
    )
  }

  /// Creates a button node.
  ///
  /// - Parameters:
  ///   - content: The content of the button for different states and the button view.
  ///   - onTap: The action to perform when the button is tapped.
  public init(@ComposeContentBuilder content: @escaping (ButtonState, ComposeView?) -> ComposeContent,
              onTap: @escaping () -> Void)
  {
    makeButtonContent = content
    self.onTap = onTap

    buttonNode = content(.normal, nil).asVStack()
  }

  // MARK: - ComposeNode

  public var id: ComposeNodeId = .standard(.button)

  public var size: CGSize { buttonNode.size }

  public mutating func layout(containerSize: CGSize, context: ComposeNodeLayoutContext) -> ComposeNodeSizing {
    buttonNode.layout(containerSize: containerSize, context: context)
  }

  public func render(visibleBounds: CGRect, into items: inout [RenderableItem]) {
    let frame = CGRect(origin: .zero, size: size)
    guard visibleBounds.intersects(frame) else {
      return
    }

    let viewItem = ViewItem<ButtonView>(
      id: id,
      frame: frame,
      make: { ButtonView(frame: $0.initialFrame ?? .zero) },
      update: { view, context in
        switch context.updateType {
        case .insert:
          // a view that comes back during its removal transition may still have input from before
          view.resetInput()
        case .refresh:
          break
        case .boundsChange:
          return
        }

        view.configure(content: makeButtonContent, onTap: onTap)
        view.onDoubleTap = onDoubleTap
        view.isSelected = isSelected
        view.isEnabled = !isDisabled
        view.pressedStateDurationAfterTap = pressedStateDurationAfterTap
        view.pressedStateDelay = pressedStateDelay
        #if canImport(UIKit) && !os(tvOS) && !os(visionOS)
        view.hapticFeedbackStyle = hapticFeedbackStyle
        #endif
        #if canImport(AppKit)
        view.shouldPerformKeyEquivalent = shouldPerformKeyEquivalent
        #endif
      },
      resetForReuse: { $0.resetForReuse() }
    )

    items.append(viewItem.eraseToRenderableItem())
  }

  // MARK: - Public

  /// Set the action to perform when the button is double tapped.
  ///
  /// - Parameter block: The action to perform when the button is double tapped.
  public consuming func onDoubleTap(block: @escaping () -> Void) -> Self {
    onDoubleTap = block
    return consume self
  }

  /// Set whether the button is selected, such as a button that turns a mode on.
  ///
  /// A selected button shows `.selected` unless it's pressed.
  ///
  /// - Parameter isSelected: Whether the button is selected.
  public consuming func selected(_ isSelected: Bool) -> Self {
    guard isSelected != self.isSelected else {
      return consume self
    }

    self.isSelected = isSelected
    buttonNode = makeButtonContent(restingState, nil).asVStack()
    return consume self
  }

  /// Set whether the button is disabled, such as a button whose action isn't available.
  ///
  /// A disabled button shows `.disabled`, also when it's selected, and leaves touches, clicks and key equivalents to the
  /// views behind it.
  ///
  /// - Parameter isDisabled: Whether the button is disabled.
  public consuming func disabled(_ isDisabled: Bool) -> Self {
    guard isDisabled != self.isDisabled else {
      return consume self
    }

    self.isDisabled = isDisabled
    buttonNode = makeButtonContent(restingState, nil).asVStack()
    return consume self
  }

  /// The state that the button shows without any input, which it's measured in.
  private var restingState: ButtonState {
    if isDisabled {
      return .disabled
    } else if isSelected {
      return .selected
    } else {
      return .normal
    }
  }

  /// Set how long the button keeps showing `.pressed` after a tap, such as while what the tap opens animates in.
  ///
  /// A button that keeps its pressed state doesn't detect double taps: each tap performs the tap action at once.
  ///
  /// - Parameter duration: The duration. `nil` ends the pressed state with the tap.
  public consuming func pressedStateDurationAfterTap(_ duration: TimeInterval?) -> Self {
    pressedStateDurationAfterTap = duration
    return consume self
  }

  /// Set how long a press waits before it shows, so that a scroll that starts on the button doesn't flash it.
  ///
  /// A quick tap still shows the press for a moment, also when it's released before the delay ends.
  ///
  /// - Parameter delay: The delay. `nil` shows a press at once.
  public consuming func pressedStateDelay(_ delay: TimeInterval?) -> Self {
    pressedStateDelay = delay
    return consume self
  }

  #if canImport(UIKit) && !os(tvOS) && !os(visionOS)
  /// Set the style of haptic feedback to be used when the button is pressed.
  ///
  /// - Parameter style: The style of haptic feedback to be used when the button is pressed.
  public consuming func hapticFeedbackStyle(_ style: UIImpactFeedbackGenerator.FeedbackStyle?) -> Self {
    hapticFeedbackStyle = style
    return consume self
  }
  #endif

  #if canImport(AppKit)
  /// Set the closure that determines whether the button should perform a key equivalent.
  ///
  /// - Parameter block: The closure that determines whether the button should perform a key equivalent.
  public consuming func shouldPerformKeyEquivalent(_ block: @escaping (NSEvent) -> Bool) -> Self {
    shouldPerformKeyEquivalent = block
    return consume self
  }
  #endif
}
