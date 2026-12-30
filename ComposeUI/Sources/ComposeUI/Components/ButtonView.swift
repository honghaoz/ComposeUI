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

  /// What the button does with the user's presses.
  private enum Phase {

    /// No press is down, and no tap waits.
    case idle

    /// A press is down, on the button or off it.
    case pressing(Press)

    /// A press was released, and its tap waits for a second press, which would make them a double tap.
    case tapWaiting(ScheduledWork)

    /// The wait for a second press, while it runs.
    var secondPressWait: ScheduledWork? {
      switch self {
      case .idle:
        return nil
      case .pressing(let press):
        return press.secondPressWait
      case .tapWaiting(let wait):
        return wait
      }
    }

    /// The wait before the press shows, while it runs.
    var showWait: ScheduledWork? {
      switch self {
      case .pressing(let press):
        return press.showWait
      case .idle,
           .tapWaiting:
        return nil
      }
    }
  }

  /// A press that is down.
  private struct Press {

    /// What the release of a press is.
    enum Kind {

      /// A tap.
      case single

      /// A tap that waits for a second press, while the wait that began with the press runs.
      case first(ScheduledWork)

      /// A double tap.
      case second
    }

    /// What the release is.
    var kind: Kind

    /// Whether the press is on the button, or moved off it.
    var isOnButton: Bool

    /// The work that shows the press, while it waits to show.
    var showWait: ScheduledWork?

    /// The wait for a second press, while it runs.
    var secondPressWait: ScheduledWork? {
      switch kind {
      case .first(let wait):
        return wait
      case .single,
           .second:
        return nil
      }
    }
  }

  /// What the button does with the user's presses.
  private var phase: Phase = .idle {
    didSet {
      // a wait ends with its phase, unless the next phase goes on with it
      if let wait = oldValue.secondPressWait, wait !== phase.secondPressWait {
        wait.cancel()
      }
      if let wait = oldValue.showWait, wait !== phase.showWait {
        wait.cancel()
      }
    }
  }

  /// The press that is down, if one is.
  private var press: Press? {
    switch phase {
    case .pressing(let press):
      return press
    case .idle,
         .tapWaiting:
      return nil
    }
  }

  /// The state that the content shows.
  ///
  /// It's `stateToShow` as of the last update. It's updated once after each change to what that depends on, so the content
  /// never shows a state between the changes.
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

  /// The work that ends the pressed state kept after a tap, while the button keeps it.
  private var keptPressedState: ScheduledWork? {
    didSet {
      oldValue?.cancel()
    }
  }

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

  /// Whether the button tells a double tap from a tap.
  ///
  /// A button that keeps its pressed state after a tap doesn't: it stays pressed after the first tap, as a button that
  /// is still held down, so a second tap can't follow it.
  private var detectsDoubleTap: Bool {
    onDoubleTap != nil && !keepsPressedStateAfterTap
  }

  #if canImport(UIKit)
  @objc private func handlePress() {
    _handlePress(with: pressGestureRecognizer)
  }
  #endif

  /// Tells the button what its press does, unless the press isn't for the button.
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
      pressBegan()

    case .changed:
      #if canImport(UIKit)
      guard !isOnScrollingScrollView, !isTouchTakenByViewAround else {
        // cancel the button press if the button is on a scroll view that is scrolling, or on a view that another gesture
        // moves, such as a card
        pressGestureRecognizer.cancel()
        return
      }
      #endif
      pressMoved(isOnButton: isOnButton(pressGestureRecognizer))

    case .ended:
      #if canImport(UIKit)
      guard !isTouchTakenByViewAround else {
        pressFailed()
        return
      }
      #endif
      pressReleased(isOnButton: isOnButton(pressGestureRecognizer))

    case .cancelled,
         .failed:
      pressFailed()

    @unknown default:
      pressFailed()
    }
  }

  /// Returns whether a press is on the button, or near enough to it for a touch.
  private func isOnButton(_ pressGestureRecognizer: ButtonPressGestureRecognizerType) -> Bool {
    let point = pressGestureRecognizer.location(in: self)
    return bounds.inset(by: EdgeInsets(inset: -Constants.touchExpandedDistance)).contains(point)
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

  // MARK: - Press

  /// A press goes down on the button.
  private func pressBegan() {
    let kind: Press.Kind
    if detectsDoubleTap {
      switch phase {
      case .idle:
        kind = .first(makeSecondPressWait())
      case .tapWaiting:
        kind = .second
      case .pressing(let press):
        // a press that goes down again without having ended stays a first or a second one
        switch press.kind {
        case .single,
             .first:
          kind = .first(makeSecondPressWait())
        case .second:
          kind = .second
        }
      }
    } else {
      // the settings can change in the middle of a double tap, which is rare, so the double tap just ends and a tap
      // that waits is dropped, at the next press instead of when the settings change, since a `ButtonNode` clears
      // the handler for a moment in each refresh
      kind = .single
    }

    // a button that already shows a pressed state keeps showing it, since a wait would make it blink
    phase = .pressing(Press(kind: kind, isOnButton: true, showWait: shownState == .pressed ? nil : makeShowWait()))
    // a new press shows itself, so the pressed state kept after an earlier tap ends
    keptPressedState = nil
    updateShownState()

    #if canImport(UIKit) && !os(tvOS) && !os(visionOS)
    hapticFeedbackGenerator?.prepare()
    #endif
  }

  /// The press moves.
  ///
  /// - Parameter isOnButton: Whether the press is on the button now.
  private func pressMoved(isOnButton: Bool) {
    #if canImport(AppKit)
    movePointer(withPressOnButton: isOnButton)
    #endif
    guard var press else {
      // the button refused this press or forgot it, as when its view was reused during it, so it isn't the button's
      return
    }
    guard press.isOnButton != isOnButton else {
      return
    }

    press.isOnButton = isOnButton
    phase = .pressing(press)
    updateShownState()
  }

  /// The press is released.
  ///
  /// - Parameter isOnButton: Whether the press is on the button now.
  private func pressReleased(isOnButton: Bool) {
    #if canImport(AppKit)
    movePointer(withPressOnButton: isOnButton)
    #endif
    guard let press else {
      // as with a move, the press isn't the button's, so its release isn't a tap
      return
    }
    guard isOnButton else {
      pressFailed()
      return
    }

    switch press.kind {
    case .second where detectsDoubleTap:
      finishPress()
      onDoubleTap?()
    case .first(let wait) where detectsDoubleTap:
      // the tap waits for the rest of the wait
      keepPressedStateAfterTap()
      phase = .tapWaiting(wait)
      updateShownState()
    case .single,
         .first,
         .second:
      finishPress()
      onTap?()
    }
  }

  /// The press ends without a tap: it's released off the button, or cancelled.
  private func pressFailed() {
    guard let press else {
      // a touch that the button refused, as on a scrolling scroll view, is cancelled too, but it was no press, so a tap
      // that waits goes on waiting
      return
    }

    // the press ends without the pressed state that `finishPress()` keeps for a tap
    phase = .idle
    updateShownState()

    switch press.kind {
    case .single,
         .first:
      break
    case .second:
      // the double tap didn't happen, so the first press is a tap after all, called now as the system's tap
      // recognizers do, instead of dropped
      triggerHapticFeedback()
      onTap?()
    }
  }

  /// The wait for a second press ends without one.
  private func secondPressWaitEnded() {
    switch phase {
    case .tapWaiting:
      // the pressed state is kept for its own duration from here
      finishPress()
      onTap?()
    case .pressing(var press):
      switch press.kind {
      case .first:
        // the press is still down, so its release is a tap at once
        press.kind = .single
        phase = .pressing(press)
      case .single,
           .second:
        ComposeUI.assertFailure("the wait for a second press ended during a press that isn't a first one")
      }
    case .idle:
      ComposeUI.assertFailure("the wait for a second press ended without a press")
    }
  }

  /// Ends the press, or the tap that waits, before its handler is called.
  private func finishPress() {
    // the pressed state is kept before the press ends, so the content keeps showing it without a refresh
    keepPressedStateAfterTap()
    phase = .idle
    updateShownState()
    triggerHapticFeedback()
  }

  /// Ends the press, the tap that waits for a second press and the pressed state kept after a tap.
  ///
  /// Used when the view starts showing another button, which is configured next, and when the button is disabled.
  func resetInput() {
    keptPressedState = nil
    phase = .idle
    updateShownState(refreshesNow: false)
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

    // a press that stays on the button didn't take the pointer off it, so what AppKit told of the pointer stands
    if press?.isOnButton != true {
      // the pointer is back with the press, also with one that the button forgot while it was off the button
      mouseEventView.isHovering = true
    }
  }
  #endif

  // MARK: - Shown State

  /// The state that the button should show now.
  private var stateToShow: ButtonState {
    if !isEnabled {
      return .disabled
    } else if isPressShown || keptPressedState != nil {
      return .pressed
    } else if isSelected {
      return .selected
    } else if isHovered {
      return .hovered
    } else {
      return .normal
    }
  }

  /// Whether a press is on the button, and doesn't wait to show.
  private var isPressShown: Bool {
    guard let press else {
      return false
    }
    return press.isOnButton && press.showWait == nil
  }

  /// Whether the pointer is on the button.
  private var isHovered: Bool {
    #if canImport(AppKit)
    // during a press, the pointer is off the button with the press, whatever its last hover event told
    return mouseEventView.isHovering && press?.isOnButton != false
    #endif
    #if canImport(UIKit)
    return false
    #endif
  }

  /// Updates the state that the content shows.
  ///
  /// - Parameter refreshesNow: Whether the content shows the new state at once, instead of in the next refresh.
  private func updateShownState(refreshesNow: Bool = true) {
    let state = stateToShow
    guard state != shownState else {
      return
    }

    shownState = state
    if state == .pressed {
      pressedStateShowTime = scheduler.now
      // a press that waits to show stops waiting, since the button would blink if the pressed state of a key ended before
      // the press showed its own
      endShowWait()
    }
    if refreshesNow {
      refresh()
    } else {
      setNeedsRefresh()
    }
  }

  /// Ends the wait before the press shows, if it runs.
  private func endShowWait() {
    guard var press, press.showWait != nil else {
      return
    }
    press.showWait = nil
    phase = .pressing(press)
  }

  /// Whether the button keeps showing `.pressed` after a tap.
  private var keepsPressedStateAfterTap: Bool {
    (pressedStateDurationAfterTap ?? 0) > 0
  }

  /// Starts the wait before a press shows, if the button has one.
  private func makeShowWait() -> ScheduledWork? {
    guard let delay = pressedStateDelay, delay > 0 else {
      return nil
    }

    return scheduler.schedule(after: delay) { [weak self] in
      self?.showWaitEnded()
    }
  }

  /// Shows the press that waits to show, if it's still on the button.
  private func showWaitEnded() {
    #if canImport(UIKit)
    guard !isOnScrollingScrollView, !isTouchTakenByViewAround else {
      // the scroll or drag can begin before the press moves again, so the press is cancelled here instead of shown until
      // then
      pressGestureRecognizer.cancel()
      return
    }
    #endif

    endShowWait()
    updateShownState()
  }

  /// Keeps the pressed state for `pressedStateDurationAfterTap` from now, or ends it if the button doesn't keep it.
  ///
  /// With `pressedStateDelay`, the pressed state is kept also without the duration, until it showed long enough to be seen.
  ///
  /// - Parameter minimumDuration: The least time to keep it, also when the button doesn't keep it otherwise.
  private func keepPressedStateAfterTap(atLeast minimumDuration: TimeInterval = 0) {
    var duration = minimumDuration
    if let pressedStateDurationAfterTap, pressedStateDurationAfterTap > 0 {
      duration = max(duration, pressedStateDurationAfterTap)
    } else if (pressedStateDelay ?? 0) > 0, press?.isOnButton == true || shownState == .pressed {
      let shownDuration = shownState == .pressed ? scheduler.now - pressedStateShowTime : 0
      duration = max(duration, Constants.briefPressedStateDuration - shownDuration)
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

  /// Starts the wait for a second press.
  private func makeSecondPressWait() -> ScheduledWork {
    scheduler.schedule(after: doubleTapInterval ?? ComposeUI.Constants.defaultDoubleTapDuration) { [weak self] in
      self?.secondPressWaitEnded()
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

    // there's no press to show, so the tap keeps the pressed state long enough to be seen
    tapWithoutPress(keepingPressedStateAtLeast: Constants.briefPressedStateDuration)

    return true
  }

  /// Calls the tap handler for an input that isn't the mouse's, such as a key equivalent.
  ///
  /// A press of the mouse and a tap that waits for a second press go on, since the input isn't a part of them.
  ///
  /// - Parameter minimumDuration: The least time that the button shows its pressed state from now on.
  private func tapWithoutPress(keepingPressedStateAtLeast minimumDuration: TimeInterval = 0) {
    keepPressedStateAfterTap(atLeast: minimumDuration)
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
      // before the press begins, since what it calls can end it again
      pressMonitor = isCovered(at: event.locationInWindow) ? makePressMonitor() : nil
      state = .began
    }
  }

  override func mouseDragged(with event: NSEvent) {
    guard isPressDown else {
      return
    }
    super.mouseDragged(with: event)
    pressLocationInWindow = event.locationInWindow
    state = .changed
  }

  override func mouseUp(with event: NSEvent) {
    guard isPressDown else {
      return
    }
    super.mouseUp(with: event)
    pressLocationInWindow = event.locationInWindow
    state = .ended
  }

  // MARK: - Covered Press

  /// The event monitor of a press that came through another view, while the press is down.
  private var pressMonitor: Any? {
    didSet {
      if let oldValue {
        NSEvent.removeMonitor(oldValue)
      }
    }
  }

  /// Returns whether a click at a point is on another view, such as an image over the button.
  ///
  /// - Parameter point: The point in the window's coordinates.
  private func isCovered(at point: CGPoint) -> Bool {
    guard let frameView = window?.contentView?.superview else {
      return false
    }
    return frameView.hitTest(point) !== self
  }

  /// Makes an event monitor that gives the view the drags and the release of its press.
  private func makePressMonitor() -> Any? {
    // AppKit sends the drags and the release to the view that was clicked, and that view passes on each one to what is
    // under the mouse by then, so the button wouldn't get a release that is off it
    NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
      switch event.type {
      case .leftMouseDown:
        // the release went to a view that tracks the mouse itself, which event monitors don't see, so the press is over
        // and what follows is of another click
        self?.cancel()
      case .leftMouseDragged:
        self?.mouseDragged(with: event)
      default:
        self?.mouseUp(with: event)
      }
      return event
    }
  }

  // MARK: - ButtonPressGestureRecognizerType

  /// The state of the press gesture recognizer.
  var state: GestureRecognizer.State = .possible {
    didSet {
      if !isPressDown {
        pressMonitor = nil
      }
      pressHandler?(self)
    }
  }

  /// Whether a press is down.
  private var isPressDown: Bool {
    switch state {
    case .began,
         .changed:
      return true
    default:
      return false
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
