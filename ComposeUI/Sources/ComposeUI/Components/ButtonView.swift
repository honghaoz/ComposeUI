//
//  ButtonView.swift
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

public enum ButtonState: Hashable {
  case normal
  case hovered
  case pressed // highlighted
  case selected
  case disabled
}

/// A button view.
open class ButtonView: ComposeView, GestureRecognizerDelegate {

  /// Where a press is, as a button was last told.
  private enum Press {

    /// No press is down.
    case notDown

    /// A press is down on the button.
    case downOnButton

    /// A press is down, and moved off the button.
    case downOffButton

    /// Whether a press is down, on the button or off it.
    var isDown: Bool {
      switch self {
      case .notDown:
        return false
      case .downOnButton,
           .downOffButton:
        return true
      }
    }
  }

  /// Where the press is, as the button was last told.
  private var press: Press = .notDown

  /// The state from the user's input, such as a press or a hover.
  ///
  /// The content shows `shownState`, which also takes in the selection, the wait before a press shows and the pressed
  /// state kept after a tap.
  private var buttonState: ButtonState {
    switch press {
    case .notDown:
      return pointerState
    case .downOnButton:
      return .pressed
    case .downOffButton:
      // the pointer is where the press is, off the button, whatever its last hover event told
      return .normal
    }
  }

  /// The state that the content shows.
  ///
  /// It's updated once after each change to the input, the selection, the wait before a press shows or the pressed state
  /// kept after a tap, so the content never shows a state between the changes.
  private var shownState: ButtonState = .normal

  /// The time when `shownState` last became `.pressed`.
  private var pressedStateShowTime: TimeInterval = 0

  /// Whether the button is selected, such as a button that turns a mode on.
  ///
  /// The default value is `false`.
  /// A selected button shows `.selected` unless it's pressed.
  public var isSelected: Bool = false {
    didSet {
      if isSelected != oldValue {
        updateAccessibilitySelected()
        // set by the app, often with other changes to the button, so the content shows in the next refresh with them
        updateShownState(refreshesNow: false)
      }
    }
  }

  /// Whether the button can be pressed.
  ///
  /// The default value is `true`.
  /// A disabled button shows `.disabled`, also when it's selected, and leaves touches, clicks and key equivalents to the
  /// views behind it. A press that is down when the button is disabled ends without a tap.
  public var isEnabled: Bool = true {
    didSet {
      if isEnabled != oldValue {
        updateAccessibilityEnabled()
        if isEnabled {
          updateShownState(refreshesNow: false)
        } else {
          resetInput()
        }
      }
    }
  }

  /// How long the button keeps showing `.pressed` after a tap, such as while what the tap opens animates in.
  ///
  /// The default value is `nil`, which ends the pressed state with the tap.
  /// A button that keeps its pressed state doesn't detect double taps: each tap calls the tap handler at once.
  public var pressedStateDurationAfterTap: TimeInterval?

  /// How long a press waits before it shows, so that a scroll that starts on the button doesn't flash it. Default is `nil`.
  ///
  /// A quick tap still shows the press for a moment, also when it's released before the delay ends.
  public var pressedStateDelay: TimeInterval?

  #if DEBUG
  /// Runs the button's delayed work. Tests replace it to step the time instead of waiting for it.
  private var scheduler: DelayScheduler = MainQueueScheduler()
  #else
  /// Runs the button's delayed work.
  private let scheduler = MainQueueScheduler()
  #endif

  /// The work that shows a press, while the press waits to show.
  private var pressedStateWait: ScheduledWork? {
    didSet {
      oldValue?.cancel()
    }
  }

  /// The work that ends the pressed state kept after a tap, while the button keeps it.
  private var keptPressedState: ScheduledWork? {
    didSet {
      oldValue?.cancel()
    }
  }

  #if canImport(AppKit)
  /// The work that ends the pressed state of a key equivalent, while the button shows it.
  private var keyPress: ScheduledWork? {
    didSet {
      oldValue?.cancel()
    }
  }
  #endif

  /// The content of the button.
  override public final var content: ComposeContent {
    makeButtonContent?(shownState, self) ?? Empty()
  }

  private var makeButtonContent: ((ButtonState, ComposeView) -> ComposeContent)?
  private var onTap: (() -> Void)?

  /// The handler to be called when the button is double tapped.
  ///
  /// The default value is `nil`.
  /// If this value is set, the button's single tap action will be slightly delayed to detect double taps.
  public var onDoubleTap: (() -> Void)?

  /// The override double tap interval.
  ///
  /// The default value is `nil`.
  /// When the value is `nil`, for UIKit, the duration is `0.15` seconds, for AppKit, the duration is `NSEvent.doubleClickInterval`.
  public var doubleTapInterval: TimeInterval?

  #if canImport(AppKit)
  private lazy var mouseEventView = ButtonMouseEventView()
  #endif
  #if canImport(UIKit)
  private lazy var pressGestureRecognizer = ButtonPressGestureRecognizer()
  #endif

  override public init(frame: CGRect) {
    super.init(frame: frame)

    #if canImport(AppKit)
    mouseEventView.pressHandler = { [weak self] view in
      self?._handlePress(with: view)
    }
    mouseEventView.hoverHandler = { [weak self] _, _ in
      self?.updateShownState()
    }
    self.addSubview(mouseEventView)
    #endif
    #if canImport(UIKit)
    pressGestureRecognizer.minimumPressDuration = 0
    pressGestureRecognizer.delegate = self
    pressGestureRecognizer.addTarget(self, action: #selector(handlePress))
    addGestureRecognizer(pressGestureRecognizer)
    #endif

    clipsToBounds = false

    #if canImport(UIKit)
    isUserInteractionEnabled = true
    #endif

    #if canImport(UIKit) && !os(tvOS) && !os(visionOS)
    hapticFeedbackGenerator = makeHapticFeedbackGenerator(style: hapticFeedbackStyle)
    #endif

    #if canImport(UIKit)
    isAccessibilityElement = true
    accessibilityTraits = .button
    #endif
    #if canImport(AppKit)
    setAccessibilityElement(true)
    setAccessibilityRole(.button)
    #endif
  }

  /// Configure the button with a content provider with handlers.
  ///
  /// - Parameters:
  ///   - content: The content provider for different button states.
  ///   - onTap: The handler to be called when the button is tapped.
  ///   - onDoubleTap: The handler to be called when the button is double tapped. Default is `nil`.
  public func configure(content: @escaping (ButtonState, ComposeView) -> ComposeContent,
                        onTap: @escaping () -> Void,
                        onDoubleTap: (() -> Void)? = nil)
  {
    makeButtonContent = content
    self.onTap = onTap
    self.onDoubleTap = onDoubleTap

    setNeedsRefresh()
  }

  override public func layoutSubviews() {
    super.layoutSubviews()

    #if canImport(UIKit)
    subviews.forEach { $0.isAccessibilityElement = false }
    #endif
    #if canImport(AppKit)
    subviews.forEach { $0.setAccessibilityElement(false) }
    #endif

    #if canImport(AppKit)
    mouseEventView.frame = bounds
    #endif
  }

  // MARK: - Hit Testing

  #if canImport(UIKit)
  override open func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    isEnabled ? super.hitTest(point, with: event) : nil
  }
  #endif

  #if canImport(AppKit)
  override open func hitTest(_ point: NSPoint) -> NSView? {
    isEnabled ? super.hitTest(point) : nil
  }
  #endif

  // MARK: - Gesture Handling

  ///  ===== Double Tap Mechanism =====
  ///
  ///  |---- delay ----|
  ///  |-------------------|
  /// down                 up
  ///                      single tap
  ///
  ///  First up is after the double-tap delay, then it's a single tap
  ///
  ///
  ///
  ///  |---- delay ----|
  ///  |------|
  /// down    up
  ///                  single tap
  ///
  ///  First up is before the double-tap delay, but no second down comes in time, then it's a single tap
  ///
  ///
  ///
  ///  |---- delay ----|
  ///  |------|    |-------|
  /// down    up  down     up
  ///                      double tap
  ///
  ///  First up is before the double-tap delay, and second down comes in time, then it's a double tap

  /// Where a button is in telling a tap from a double tap.
  private enum DoubleTapPhase {

    /// No press is being told apart.
    case idle

    /// A first press went down, and the wait for a second press runs.
    case firstPress(wait: ScheduledWork)

    /// The first press was released during the wait, and its tap waits for the rest of it.
    case tapWaiting(wait: ScheduledWork)

    /// A press went down during the wait, so its release is a double tap.
    case secondPress

    /// The wait for a second press, while it runs.
    var wait: ScheduledWork? {
      switch self {
      case .firstPress(let wait),
           .tapWaiting(let wait):
        return wait
      case .idle,
           .secondPress:
        return nil
      }
    }
  }

  /// Whether the button tells a double tap from a tap.
  ///
  /// A button that keeps its pressed state after a tap doesn't: it stays pressed after the first tap, as a button that
  /// is still held down, so a second tap can't follow it.
  private var detectsDoubleTap: Bool {
    onDoubleTap != nil && !keepsPressedStateAfterTap
  }

  /// Where the button is in telling a tap from a double tap.
  private var doubleTapPhase: DoubleTapPhase = .idle {
    didSet {
      // a wait ends with its phase, unless the next phase goes on with it
      if let wait = oldValue.wait, wait !== doubleTapPhase.wait {
        wait.cancel()
      }
    }
  }

  #if canImport(UIKit)
  @objc private func handlePress() {
    _handlePress(with: pressGestureRecognizer)
  }
  #endif

  private func _handlePress(with pressGestureRecognizer: ButtonPressGestureRecognizerType) {
    switch pressGestureRecognizer.state {
    case .possible:
      break

    case .began:
      guard isEnabled else {
        // `hitTest` keeps touches and clicks away, but a press of the Apple TV's remote goes to the focused view
        return
      }
      #if canImport(UIKit)
      guard !isOnScrollingScrollView else {
        // ignore the button press if the button is on a scroll view that is decelerating
        pressGestureRecognizer.cancel()
        return
      }
      #endif

      if detectsDoubleTap {
        switch doubleTapPhase {
        case .idle,
             .firstPress:
          // no tap waits, so this is the first down, also when a first press goes down again without having ended
          doubleTapPhase = .firstPress(wait: makeDoubleTapWait())
        case .tapWaiting:
          // a tap waits, so this down is before the end of its wait: the press is the second one of a double tap
          doubleTapPhase = .secondPress
        case .secondPress:
          // a second press that goes down again stays one
          break
        }
      } else {
        // the settings can change in the middle of a double tap, which is rare, so the double tap just ends and a tap
        // that waits is dropped, at the next press instead of when the settings change, since a `ButtonNode` clears
        // the handler for a moment in each refresh
        doubleTapPhase = .idle
      }

      // a button that already shows a pressed state keeps showing it, since a wait would make it blink
      pressedStateWait = shownState == .pressed ? nil : makePressedStateWait()
      // a new press shows itself, so the pressed state kept after an earlier tap ends
      keptPressedState = nil
      press = .downOnButton
      updateShownState()

      #if canImport(UIKit) && !os(tvOS) && !os(visionOS)
      hapticFeedbackGenerator?.prepare()
      #endif

    case .changed:
      #if canImport(UIKit)
      guard !isOnScrollingScrollView, !isTouchTakenByViewAround else {
        // cancel the button press if the button is on a scroll view that is scrolling, or on a view that another gesture
        // moves, such as a card
        pressGestureRecognizer.cancel()
        return
      }
      #endif

      let point = pressGestureRecognizer.location(in: self)
      let isOnButton = bounds.inset(by: EdgeInsets(inset: -Constants.touchExpandedDistance)).contains(point)
      #if canImport(AppKit)
      movePointer(withPressOnButton: isOnButton)
      #endif
      guard press.isDown else {
        // the button refused this press or forgot it, as when its view was reused during it, so it isn't the button's
        return
      }

      press = isOnButton ? .downOnButton : .downOffButton
      updateShownState()

    case .ended:
      #if canImport(UIKit)
      guard !isTouchTakenByViewAround else {
        endFailedPress()
        return
      }
      #endif

      let point = pressGestureRecognizer.location(in: self)
      let isOnButton = bounds.inset(by: EdgeInsets(inset: -Constants.touchExpandedDistance)).contains(point)
      #if canImport(AppKit)
      movePointer(withPressOnButton: isOnButton)
      #endif
      guard press.isDown else {
        // as with a move, the press isn't the button's, so its release isn't a tap
        return
      }
      guard isOnButton else {
        // press ended outside the button bounds
        endFailedPress()
        return
      }

      if detectsDoubleTap {
        // double tap mode
        switch doubleTapPhase {
        case .secondPress:
          // this is the second up, trigger double tap action
          keepPressedStateAfterTap()
          reset()
          triggerHapticFeedback()
          onDoubleTap?()
        case .firstPress(let wait),
             .tapWaiting(let wait):
          // a wait runs, so the first up is before its end: the tap waits for the rest of it
          doubleTapPhase = .tapWaiting(wait: wait)
          keepPressedStateAfterTap()
          pressedStateWait = nil
          press = .notDown
          updateShownState()
        case .idle:
          // no wait runs, so the first up is after its end
          // we can trigger the single tap action directly
          tap()
        }
      } else {
        // single tap mode
        tap()
      }

    case .cancelled,
         .failed:
      endFailedPress()

    @unknown default:
      endFailedPress()
    }
  }

  #if canImport(UIKit)
  /// Whether a gesture of a view around the button has taken the press's touch, such as a pan that moves that view.
  private var isTouchTakenByViewAround: Bool {
    #if os(tvOS)
    // a press of the remote isn't a touch
    return false
    #else
    let gestureRecognizers = pressGestureRecognizer.touch?.gestureRecognizers ?? []
    return gestureRecognizers.contains { gestureRecognizer in
      // a button around this one follows the same touch without taking it
      guard !(gestureRecognizer is ButtonPressGestureRecognizer), isInside(viewOf: gestureRecognizer) else {
        return false
      }
      switch gestureRecognizer.state {
      case .began,
           .changed:
        // as UIKit, which cancels the touches of the views in the view unless the gesture recognizer turns that off
        return gestureRecognizer.cancelsTouchesInView
      default:
        return false
      }
    }
    #endif
  }

  /// Returns whether a gesture recognizer is of a view around the button.
  private func isInside(viewOf gestureRecognizer: GestureRecognizer) -> Bool {
    guard let view = gestureRecognizer.view else {
      return false
    }
    return view !== self && isDescendant(of: view)
  }
  #endif

  /// Ends a press that isn't a tap: one released off the button, or cancelled.
  private func endFailedPress() {
    guard press.isDown else {
      // a touch that the button refused, as on a scrolling scroll view, is cancelled too, but it was no press, so a tap
      // that waits goes on waiting
      return
    }

    switch doubleTapPhase {
    case .secondPress:
      // this press failed, so it ends without the pressed state that `tap()` keeps for a press that ends as a tap
      reset()
      // the double tap didn't happen, so the first press is a tap after all, called now as the system's tap
      // recognizers do, instead of dropped
      triggerHapticFeedback()
      onTap?()
    case .idle,
         .firstPress,
         .tapWaiting:
      reset()
    }
  }

  #if canImport(AppKit)
  /// Moves the pointer with a press: off the button with a press that is off it, and back onto the button with a press
  /// that comes back.
  ///
  /// - Parameter isOnButton: Whether the press is on the button now.
  private func movePointer(withPressOnButton isOnButton: Bool) {
    // while a mouse button is held, AppKit tells that the pointer left or entered the button late, or not until the
    // release, so the press tells it (instead of the button showing a pointer state that is out of date)
    guard isOnButton else {
      mouseEventView.isHovering = false
      return
    }

    switch press {
    case .notDown,
         .downOffButton:
      // the pointer is back with the press, also with one that the button forgot while it was off the button
      mouseEventView.isHovering = true
    case .downOnButton:
      // the press didn't take the pointer off the button, so what AppKit told of the pointer stands
      break
    }
  }
  #endif

  /// Calls the tap handler, after a press that ends as a tap.
  private func tap() {
    // the pressed state is kept before the press ends, so the content keeps showing it without a refresh
    keepPressedStateAfterTap()
    reset()
    triggerHapticFeedback()
    onTap?()
  }

  /// Ends the press.
  ///
  /// - Parameter refreshesNow: Whether the content shows the new state at once, instead of in the next refresh.
  private func reset(refreshesNow: Bool = true) {
    press = .notDown
    pressedStateWait = nil
    doubleTapPhase = .idle

    updateShownState(refreshesNow: refreshesNow)
  }

  /// Ends the press, the tap that waits for a double tap, the pressed state kept after a tap and the presses of a key
  /// equivalent.
  ///
  /// Used when the view starts showing another button, which is configured next, and when the button is disabled.
  func resetInput() {
    keptPressedState = nil
    #if canImport(AppKit)
    keyPress = nil
    #endif
    reset(refreshesNow: false)
  }

  /// The state from the pointer alone: `.hovered` with the pointer on the button, or `.normal`.
  private var pointerState: ButtonState {
    #if canImport(AppKit)
    return mouseEventView.isHovering ? .hovered : .normal
    #endif
    #if canImport(UIKit)
    return .normal
    #endif
  }

  // MARK: - Shown State

  /// Updates the state that the content shows.
  ///
  /// - Parameter refreshesNow: Whether the content shows the new state at once, instead of in the next refresh.
  private func updateShownState(refreshesNow: Bool = true) {
    let state: ButtonState
    if !isEnabled {
      state = .disabled
    } else if keptPressedState != nil || isKeyDown || (buttonState == .pressed && pressedStateWait == nil) {
      state = .pressed
    } else if isSelected {
      state = .selected
    } else if buttonState == .pressed {
      // the press waits to show
      state = pointerState
    } else {
      state = buttonState
    }
    guard state != shownState else {
      return
    }

    shownState = state
    if state == .pressed {
      pressedStateShowTime = scheduler.now
      // a press that waits to show stops waiting, since the button would blink if a key's pressed state ended before the
      // press showed its own
      pressedStateWait = nil
    }
    if refreshesNow {
      refresh()
    } else {
      setNeedsRefresh()
    }
  }

  /// Whether the button shows the pressed state of a key equivalent.
  private var isKeyDown: Bool {
    #if canImport(AppKit)
    return keyPress != nil
    #endif
    #if canImport(UIKit)
    return false
    #endif
  }

  /// Whether the button keeps showing `.pressed` after a tap.
  private var keepsPressedStateAfterTap: Bool {
    (pressedStateDurationAfterTap ?? 0) > 0
  }

  /// Starts the wait before a press shows, if the button has one.
  private func makePressedStateWait() -> ScheduledWork? {
    guard let delay = pressedStateDelay, delay > 0 else {
      return nil
    }

    return scheduler.schedule(after: delay) { [weak self] in
      self?.endPressedStateWait()
    }
  }

  /// Shows the press that waits to show, if it's still on the button.
  private func endPressedStateWait() {
    #if canImport(UIKit)
    guard !isOnScrollingScrollView, !isTouchTakenByViewAround else {
      // the scroll or drag can begin before the press moves again, so the press is cancelled here instead of shown until
      // then
      pressGestureRecognizer.cancel()
      return
    }
    #endif

    pressedStateWait = nil
    updateShownState()
  }

  /// Keeps the pressed state for `pressedStateDurationAfterTap` from now, or ends it if the button doesn't keep it.
  ///
  /// With `pressedStateDelay`, the pressed state is kept also without the duration, until it showed long enough to be seen.
  private func keepPressedStateAfterTap() {
    let duration: TimeInterval
    if let pressedStateDurationAfterTap, pressedStateDurationAfterTap > 0 {
      duration = pressedStateDurationAfterTap
    } else if (pressedStateDelay ?? 0) > 0, buttonState == .pressed || shownState == .pressed {
      let shownDuration = shownState == .pressed ? scheduler.now - pressedStateShowTime : 0
      duration = Constants.briefPressedStateDuration - shownDuration
    } else {
      duration = 0
    }
    guard duration > 0 else {
      keptPressedState = nil
      return
    }

    keptPressedState = scheduler.schedule(after: duration) { [weak self] in
      guard let self else {
        return
      }
      self.keptPressedState = nil
      self.updateShownState()
    }
  }

  // MARK: - Double-tap Delay

  /// Starts the wait for a second press.
  private func makeDoubleTapWait() -> ScheduledWork {
    scheduler.schedule(after: doubleTapInterval ?? ComposeUI.Constants.defaultDoubleTapDuration) { [weak self] in
      self?.doubleTapWaitEnded()
    }
  }

  /// Called when the wait for a second press ends without one.
  private func doubleTapWaitEnded() {
    switch doubleTapPhase {
    case .firstPress:
      // the press is still down, so its release is a tap at once
      doubleTapPhase = .idle
    case .tapWaiting:
      // the tap ends the phase, and keeps the pressed state for its own duration from here
      tap()
    case .idle,
         .secondPress:
      ComposeUI.assertFailure("the wait for a second press ended in a phase that has none: \(doubleTapPhase)")
    }
  }

  // MARK: - GestureRecognizerDelegate

  public func gestureRecognizer(_ gestureRecognizer: GestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: GestureRecognizer) -> Bool {
    #if canImport(UIKit) && !os(tvOS)
    // the button's press blocks the tap, instead of `gestureRecognizerShouldBegin(_:)` refusing it as a `UIControl`
    // does, since UIKit doesn't ask a view there once the view's own recognizer has taken the touch
    return gestureRecognizer !== pressGestureRecognizer || !isTapOfViewAround(otherGestureRecognizer)
    #else
    return true
    #endif
  }

  #if canImport(UIKit) && !os(tvOS)
  /// Returns whether a gesture recognizer is for a single tap with one finger on a view around the button, which a
  /// `UIButton` keeps from recognizing its taps.
  private func isTapOfViewAround(_ gestureRecognizer: GestureRecognizer) -> Bool {
    guard let tap = gestureRecognizer as? UITapGestureRecognizer else {
      return false
    }
    return tap.numberOfTapsRequired == 1 && tap.numberOfTouchesRequired == 1 && isInside(viewOf: tap)
  }
  #endif

  // MARK: - Haptic Feedback

  #if canImport(UIKit) && !os(tvOS) && !os(visionOS)
  /// The style of haptic feedback to be used when the button is pressed.
  ///
  /// The default value is `.light`.
  public var hapticFeedbackStyle: UIImpactFeedbackGenerator.FeedbackStyle? = .light {
    didSet {
      if hapticFeedbackStyle != oldValue {
        hapticFeedbackGenerator = makeHapticFeedbackGenerator(style: hapticFeedbackStyle)
      }
    }
  }

  private var hapticFeedbackGenerator: UIImpactFeedbackGenerator?

  private func makeHapticFeedbackGenerator(style: UIImpactFeedbackGenerator.FeedbackStyle?) -> UIImpactFeedbackGenerator? {
    guard let style else {
      return nil
    }

    if #available(iOS 17.5, *) {
      return UIImpactFeedbackGenerator(style: style, view: self)
    } else {
      return UIImpactFeedbackGenerator(style: style)
    }
  }
  #endif

  private func triggerHapticFeedback() {
    #if canImport(UIKit) && !os(tvOS) && !os(visionOS)
    hapticFeedbackGenerator?.impactOccurred(intensity: 0.75)
    #endif
  }

  #if canImport(AppKit)

  // MARK: - Key Equivalent

  /// A closure that determines whether the button should perform a key equivalent.
  ///
  /// The default value is `nil`.
  ///
  /// When the closure returns `true` for a key event, the button calls the tap handler at once, and shows `.pressed` for a
  /// moment. A key equivalent is never a part of a double tap.
  ///
  /// - Note: A key that is held sends its event repeatedly, and the button is tapped for each event that the closure
  ///   accepts.
  public var shouldPerformKeyEquivalent: ((NSEvent) -> Bool)?

  override open func performKeyEquivalent(with event: NSEvent) -> Bool {
    guard isEnabled else {
      // super would offer the key to the views in the button, which get no clicks either while it's disabled
      return false
    }
    guard let shouldPerformKeyEquivalent = shouldPerformKeyEquivalent, shouldPerformKeyEquivalent(event) else {
      return super.performKeyEquivalent(with: event)
    }

    // the next event of a held key replaces the work, so the button shows one pressed state until after the last event
    keyPress = scheduler.schedule(after: Constants.briefPressedStateDuration) { [weak self] in
      guard let self else {
        return
      }
      self.keyPress = nil
      self.updateShownState()
    }
    tapWithoutPress()

    return true
  }

  /// Calls the tap handler for an input that isn't the mouse's, such as a key equivalent.
  ///
  /// A press of the mouse and a tap that waits for a second press go on, since the input isn't a part of them.
  private func tapWithoutPress() {
    keepPressedStateAfterTap()
    updateShownState()
    onTap?()
  }
  #endif

  // MARK: - Accessibility

  /// Tells assistive technologies whether the button is selected.
  private func updateAccessibilitySelected() {
    #if canImport(UIKit)
    if isSelected {
      accessibilityTraits.insert(.selected)
    } else {
      accessibilityTraits.remove(.selected)
    }
    #endif
    #if canImport(AppKit)
    setAccessibilitySelected(isSelected)
    #endif
  }

  /// Tells assistive technologies whether the button is enabled.
  private func updateAccessibilityEnabled() {
    #if canImport(UIKit)
    if isEnabled {
      accessibilityTraits.remove(.notEnabled)
    } else {
      accessibilityTraits.insert(.notEnabled)
    }
    #endif
    #if canImport(AppKit)
    setAccessibilityEnabled(isEnabled)
    #endif
  }

  #if canImport(AppKit)
  override open func accessibilityPerformPress() -> Bool {
    guard isEnabled else {
      return false
    }

    tapWithoutPress()
    return true
  }
  #endif

  // MARK: - Constants

  private enum Constants {

    #if canImport(UIKit)
    /// The distance outside the button's bounds that the button will stay pressed.
    ///
    /// It's the distance of a `UIButton`, which Apple doesn't document, measured on iOS 18.6 and 27.
    static let touchExpandedDistance: CGFloat = 70
    #elseif canImport(AppKit)
    static let touchExpandedDistance: CGFloat = 0
    #endif

    /// How long the pressed state shows for a press that is too short to be seen by itself.
    static let briefPressedStateDuration: TimeInterval = 0.1
  }

  // MARK: - Testing

  #if DEBUG
  var buttonTest: ButtonViewTest { ButtonViewTest(host: self) }

  class ButtonViewTest {

    private let host: ButtonView

    fileprivate init(host: ButtonView) {
      ComposeUI.assert(Thread.isRunningXCTest, "Test namespace should only be used in test target.")
      self.host = host
    }

    var buttonState: ButtonState {
      host.buttonState
    }

    var shownState: ButtonState {
      host.shownState
    }

    var scheduler: DelayScheduler {
      get {
        host.scheduler
      }
      set {
        host.scheduler = newValue
      }
    }

    #if canImport(AppKit)
    var mouseEventView: ButtonMouseEventView {
      host.mouseEventView
    }

    /// Moves a press on the button to a state.
    ///
    /// - Parameters:
    ///   - state: The press's state.
    ///   - point: Where the press is, in the button's coordinates. The default value is `nil`, the button's center.
    func handlePress(with state: GestureRecognizer.State, at point: CGPoint? = nil) {
      let recognizer = PressGestureRecognizerMock(point: point)
      recognizer.state = state
      host._handlePress(with: recognizer)
    }
    #endif

    #if canImport(UIKit)
    var pressGestureRecognizer: ButtonPressGestureRecognizer {
      host.pressGestureRecognizer
    }

    func press() {
      host.handlePress()
    }
    #endif
  }
  #endif
}

#if canImport(UIKit)
private extension UIView {

  /// Whether the view is on a scroll view that is scrolling (dragging or decelerating)
  var isOnScrollingScrollView: Bool {
    var parent = superview
    while let view = parent {
      if let scrollView = view as? ScrollView,
         scrollView.isDragging || scrollView.isDecelerating
      {
        return true
      }
      parent = view.superview
    }
    return false
  }
}
#endif

// MARK: - ButtonPressGestureRecognizerType

/// A protocol that represents a press gesture recognizer.
protocol ButtonPressGestureRecognizerType {

  var state: GestureRecognizer.State { get }

  func location(in view: View?) -> CGPoint
  func cancel()
}

extension PressGestureRecognizer: ButtonPressGestureRecognizerType {}

#if canImport(UIKit)
/// The gesture recognizer of a button's press, which tells the touch that it follows.
final class ButtonPressGestureRecognizer: PressGestureRecognizer {

  /// The touch of the press, or `nil` when no press is down.
  weak var touch: UITouch?

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
    // a second finger on the button isn't the press's
    if touch == nil {
      touch = touches.first
    }
    super.touchesBegan(touches, with: event)
  }

  override func reset() {
    super.reset()
    touch = nil
  }
}
#endif

#if canImport(AppKit) && DEBUG
/// A mock press gesture recognizer, whose press is at a point that a test sets.
private final class PressGestureRecognizerMock: ButtonPressGestureRecognizerType {

  var state: GestureRecognizer.State = .possible

  /// Where the press is, in the coordinates of the view that asks, or `nil` for the view's center.
  private let point: CGPoint?

  init(point: CGPoint?) {
    self.point = point
  }

  func location(in view: View?) -> CGPoint {
    point ?? view.map { CGPoint(x: $0.bounds.midX, y: $0.bounds.midY) } ?? .zero
  }

  func cancel() {}
}
#endif

// MARK: - ButtonMouseEventView

#if canImport(AppKit)
class ButtonMouseEventView: MouseEventView, ButtonPressGestureRecognizerType {

  /// Callback when the mouse is pressed.
  var pressHandler: ((ButtonMouseEventView) -> Void)?

  /// Whether the pointer is on the view.
  ///
  /// The view sets it from AppKit's mouse events, and the button from a press that moves off it or back onto it.
  var isHovering: Bool = false {
    didSet {
      if isHovering != oldValue {
        hoverHandler?(self, isHovering)
      }
    }
  }

  /// Callback when hovering state changes.
  var hoverHandler: ((ButtonMouseEventView, _ isHovering: Bool) -> Void)?

  // MARK: - Mouse Tracking

  override func mouseEntered(with event: NSEvent) {
    super.mouseEntered(with: event)

    if !isHovering {
      isHovering = true
    }
  }

  override func mouseMoved(with event: NSEvent) {
    super.mouseMoved(with: event)

    if !isHovering {
      isHovering = true
    }
  }

  override func mouseExited(with event: NSEvent) {
    super.mouseExited(with: event)

    if isHovering {
      isHovering = false
    }
  }

  // MARK: - Mouse Click/Drag

  /// Where the press's latest event happened, in the window's coordinates.
  private var pressLocationInWindow: CGPoint = .zero

  override func mouseDown(with event: NSEvent) {
    if event.modifierFlags.contains(.control), let button = superview, let menu = button.menu(for: event) {
      // a Control-click is a right click, so it opens the button's menu instead of pressing the button, as with an
      // `NSButton`
      NSMenu.popUpContextMenu(menu, with: event, for: button)
    } else {
      super.mouseDown(with: event)
      pressLocationInWindow = event.locationInWindow
      state = .began
    }
  }

  override func mouseDragged(with event: NSEvent) {
    super.mouseDragged(with: event)
    pressLocationInWindow = event.locationInWindow
    state = .changed
  }

  override func mouseUp(with event: NSEvent) {
    super.mouseUp(with: event)
    pressLocationInWindow = event.locationInWindow
    state = .ended
  }

  // MARK: - ButtonPressGestureRecognizerType

  /// The state of the press gesture recognizer.
  var state: GestureRecognizer.State = .possible {
    didSet {
      pressHandler?(self)
    }
  }

  func location(in view: View?) -> CGPoint {
    guard let view, window != nil else {
      return .zero
    }

    // where the event happened, not where the mouse is now, since the mouse can move on before a busy app handles it
    return view.convert(pressLocationInWindow, from: nil)
  }

  func cancel() {
    state = .cancelled
  }

  // MARK: - Window

  override func viewWillMove(toWindow newWindow: NSWindow?) {
    super.viewWillMove(toWindow: newWindow)

    // a move to another parent in the same window comes here too, and the press goes on there
    if newWindow !== window {
      // AppKit doesn't tell a view that left its window of the release or that the pointer left, so both end here, as
      // UIKit cancels the touches of such a view
      isHovering = false
      cancel()
    }
  }
}
#endif
