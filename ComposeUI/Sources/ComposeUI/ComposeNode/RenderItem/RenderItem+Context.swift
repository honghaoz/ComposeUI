//
//  RenderItem+Context.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 11/13/24.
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

import Foundation

// MARK: - Make

/// The context for making a renderable.
public struct RenderableMakeContext {

  /// The initial frame of the new renderable if has one.
  public let initialFrame: CGRect?

  /// The `ComposeView` that the renderable is made for.
  public private(set) weak var contentView: ComposeView?
}

// MARK: - Insert

/// The context for inserting a renderable into a renderable hierarchy.
public struct RenderableInsertContext {

  /// The old frame of the renderable before it is inserted.
  ///
  /// The frame is read from the renderable, so it can differ from the frame set on it by floating-point noise, for
  /// example on a 3x display.
  public let oldFrame: CGRect

  /// The new frame that the renderable should be set to after the insertion.
  public let newFrame: CGRect

  /// The `ComposeView` that the renderable is inserted into.
  public private(set) weak var contentView: ComposeView!
}

// MARK: - Update

/// The reason for a renderable update.
public enum RenderableUpdateType: Equatable {

  /// The renderable is inserted into a renderable hierarchy.
  case insert

  /// The renderable is reused after an explicit refresh request or environment-triggered content refresh.
  case refresh

  /// The renderable is reused after scrolling, resizing, or both, without refreshing its content.
  case boundsChange
}

public struct RenderableUpdateContext: Equatable {

  /// The reason for the update.
  public let updateType: RenderableUpdateType

  /// The old frame of the renderable before the update.
  ///
  /// For a refresh or a bounds change, the `newFrame` of the renderable's previous update, so the two are equal when
  /// the frame didn't change. For an insertion, the frame read from the renderable after `willInsert`, which can differ
  /// from the frame set on it by floating-point noise, for example on a 3x display.
  public let oldFrame: CGRect

  /// The new frame that the renderable should be set to after the update.
  public let newFrame: CGRect

  /// The `ComposeView`'s bounds from its last completed render, or nil before its first render.
  public let previousRenderBounds: CGRect?

  /// The `ComposeView`'s bounds used to select and position the renderables of this render pass, before applying `visibleBoundsInsets`.
  public let renderBounds: CGRect

  /// The timing to use for this renderable update, or nil to apply the changes without starting an animation.
  ///
  /// A non-animated update doesn't stop in-flight animations, such as the ones an earlier animated update started. To
  /// continue an in-flight animation toward a new value, set the value with `CALayer.retarget(keyPath:to:)`.
  ///
  /// - Important: An additive animation that you add yourself is supported: ComposeUI's adds up with it, or takes over
  ///   from the value it shows. While ComposeUI changes a property of a layer, an animation of that property that isn't
  ///   additive, or that has `isRemovedOnCompletion` off, isn't supported, and the layer can jump or keep an old value.
  ///   Animate another layer or property instead. Debug builds print a warning when ComposeUI's animation meets one that
  ///   isn't additive.
  public let animationTiming: AnimationTiming?

  /// The `ComposeView` that contains the renderable.
  public private(set) weak var contentView: ComposeView!

  /// The content evaluation of this render pass.
  let contentEvaluation: ContentEvaluation?

  /// Whether transitions and update animations are enabled for this render pass.
  let animationDecision: ComposeView.AnimationDecision

  /// Creates a renderable update context.
  ///
  /// - Parameters:
  ///   - updateType: The reason for the update.
  ///   - oldFrame: The old frame of the renderable before the update.
  ///   - newFrame: The new frame that the renderable should be set to after the update.
  ///   - previousRenderBounds: The `ComposeView`'s last completed render bounds, or nil if it has not rendered.
  ///   - renderBounds: The `ComposeView`'s bounds used for this render pass.
  ///   - animationTiming: The timing to use for this renderable update, or nil to apply the changes without starting
  ///     an animation.
  ///   - contentView: The `ComposeView` that contains the renderable.
  ///   - contentEvaluation: The content evaluation of this render pass.
  ///   - animationDecision: Whether transitions and update animations are enabled.
  init(updateType: RenderableUpdateType,
       oldFrame: CGRect,
       newFrame: CGRect,
       previousRenderBounds: CGRect?,
       renderBounds: CGRect,
       animationTiming: AnimationTiming?,
       contentView: ComposeView?,
       contentEvaluation: ContentEvaluation?,
       animationDecision: ComposeView.AnimationDecision)
  {
    self.updateType = updateType
    self.oldFrame = oldFrame
    self.newFrame = newFrame
    self.previousRenderBounds = previousRenderBounds
    self.renderBounds = renderBounds
    self.animationTiming = animationTiming
    self.contentView = contentView
    self.contentEvaluation = contentEvaluation
    self.animationDecision = animationDecision
  }

  // MARK: - Equatable

  public static func == (lhs: Self, rhs: Self) -> Bool {
    // ignore internal properties that are not part of the public contract:
    // - contentEvaluation
    // - animationDecision
    lhs.updateType == rhs.updateType &&
      lhs.oldFrame == rhs.oldFrame &&
      lhs.newFrame == rhs.newFrame &&
      lhs.previousRenderBounds == rhs.previousRenderBounds &&
      lhs.renderBounds == rhs.renderBounds &&
      lhs.animationTiming == rhs.animationTiming &&
      lhs.contentView == rhs.contentView
  }
}

// MARK: - Prefetch

/// The context for preparing a renderable's content before the renderable scrolls in, see `RenderItem.prefetch`.
struct RenderablePrefetchContext {

  /// The frame that the renderable will have, rounded to pixels as the `ComposeView` sets it.
  let frame: CGRect

  /// The region past the visible bounds that the `ComposeView` prefetches, in the coordinates of the frame.
  let region: CGRect

  /// The `ComposeView` that prefetches the item.
  let contentView: ComposeView
}

// MARK: - Remove

/// The context for removing a renderable from a renderable hierarchy.
public struct RenderableRemoveContext {

  /// The frame of the renderable before it is removed, the `newFrame` of its last update.
  public let oldFrame: CGRect

  /// The `ComposeView` that the renderable is removed from.
  public private(set) weak var contentView: ComposeView!
}
