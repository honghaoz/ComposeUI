//
//  RenderItem.swift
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

/// A render item that is a view.
public typealias ViewItem<T: View> = RenderItem<T>

/// A render item that is a layer.
public typealias LayerItem<T: CALayer> = RenderItem<T>

/// A render item that is either a view or a layer.
public typealias RenderableItem = RenderItem<Renderable>

// MARK: - RenderableUpdateKey

/// The renderable property that a built-in modifier's update sets, see `RenderablePropertyUpdate`.
///
/// Of a render item's update blocks with one key, only the last one runs, at its own position. Stacked modifiers of
/// one property, for example `.opacity(0.3).opacity(1)`, then apply only the outermost value, since applying each value
/// in turn would animate the layer through the overridden values.
///
/// Before the renderable is reused, the property of each of the item's keys is reset, after the item's `resetForReuse`
/// blocks, see `resetForReuse(_:)`.
///
/// - Note: A raw value is the key's bit index in a `UInt64`, so there can be at most 64 keys.
@usableFromInline
enum RenderableUpdateKey: UInt64 {
  case backgroundColor
  case opacity
  case border
  case cornerRadius
  case masksToBounds
  case shadow
  case interactive
  case rasterize
  case transform
}

// MARK: - RenderablePropertyUpdate

/// A built-in modifier's update of a renderable property, with the value it sets.
///
/// A built-in modifier's update is a value instead of a block, so that making the modifier doesn't allocate a context
/// for a block that captures the value. A value of up to 16 bytes, the size of a block, is stored inline, so that an
/// update with a value is no larger than one with a block, and a bigger value is boxed, as a block's context would be.
@usableFromInline
enum RenderablePropertyUpdate {

  case backgroundColor(ThemedColor)
  case opacity(Themed<CGFloat>)
  indirect case border(color: ThemedColor, width: Themed<CGFloat>)
  case cornerRadius(CGFloat, cornerCurve: CALayerCornerCurve)
  case masksToBounds(Bool)
  indirect case shadow(color: ThemedColor, opacity: Themed<CGFloat>, radius: Themed<CGFloat>, offset: Themed<CGSize>, path: ((Renderable) -> CGPath)?)
  case interactive(Bool)
  case rasterize(scale: CGFloat?)
  indirect case transform(CATransform3D, anchor: UnitPoint)

  /// The renderable property the update sets.
  var key: RenderableUpdateKey {
    switch self {
    case .backgroundColor:
      return .backgroundColor
    case .opacity:
      return .opacity
    case .border:
      return .border
    case .cornerRadius:
      return .cornerRadius
    case .masksToBounds:
      return .masksToBounds
    case .shadow:
      return .shadow
    case .interactive:
      return .interactive
    case .rasterize:
      return .rasterize
    case .transform:
      return .transform
    }
  }
}

// MARK: - RenderItem

/// An item that can provide a renderable with its frame and lifecycle callbacks.
public struct RenderItem<T> {

  /// The unique id of the item.
  public var id: ComposeNodeId

  /// The frame of the renderable.
  public var frame: CGRect

  /// The renderable's behavior: the lifecycle callbacks plus the reuse / transition / animation configuration.
  ///
  /// This is boxed in a reference type so that copying a `RenderItem`, which the render walk does at every container
  /// level, is a single retain instead of copying ~10 escaping closures, and so the value type stays small (cheaper to
  /// store in, and tear down, the per-pass render dictionaries). `id` and `frame` stay inline because they are mutated
  /// per render pass.
  private let storage: Storage

  /// The block to create a renderable.
  public var make: (RenderableMakeContext) -> T {
    let storage = storage
    switch storage.source {
    case .make(let make):
      return make
    case .defaultView,
         .typedItem:
      return { storage.makeRenderable($0) }
    }
  }

  /// The block to be called when the renderable is just made and is about to be inserted into the renderable hierarchy.
  ///
  /// At this point, the renderable's frame is not set yet, and the renderable is not in the renderable hierarchy yet,
  /// unless it's still where it was: a renderable that the item takes back from its removal transition, or a view that
  /// a removal in the same render pass left in place for the item, see `didRemove`.
  ///
  /// The passed in context contains the old frame before the insertion and the new frame that the renderable should be
  /// set to after the insertion.
  ///
  /// This is guaranteed to be the first call for the renderable's lifecycle in the renderable hierarchy.
  public var willInsert: ((T, RenderableInsertContext) -> Void)? {
    let storage = storage
    guard storage.typedItem(with: .willInsert) != nil else {
      return storage.willInsert
    }
    return { storage.performWillInsert($0, $1) }
  }

  /// The block to be called when the renderable is just inserted into the renderable hierarchy.
  ///
  /// At the point, the renderable is already inserted into the renderable hierarchy with its transition animation
  /// completed.
  ///
  /// The passed in context contains the old frame that is set just after the willInsert block is called, and the new
  /// frame that the renderable should be set to after the insertion. However, at this point, the renderable's frame may
  /// not be the same as the new frame, because during the transition animation, the renderable maybe updated for
  /// additional changes.
  ///
  /// This is not guaranteed to be called before the `update` block is called.
  public var didInsert: ((T, RenderableInsertContext) -> Void)? {
    let storage = storage
    guard storage.typedItem(with: .didInsert) != nil else {
      return storage.didInsert
    }
    return { storage.performDidInsert($0, $1) }
  }

  /// The block to be called when the renderable is about to be updated.
  ///
  /// At this point, the renderable might be not inserted into the renderable hierarchy yet. The renderable's properties,
  /// including its frame, are not updated yet. You can use this block to get the properties of the renderable before
  /// the update and use the information to help renderable content update. For example, to get the old properties for
  /// animating the renderable's changes.
  public var willUpdate: ((T, RenderableUpdateContext) -> Void)? {
    let storage = storage
    guard storage.typedItem(with: .willUpdate) != nil else {
      return storage.willUpdate
    }
    return { storage.performWillUpdate($0, $1) }
  }

  /// The block to be called when the renderable's frame is just updated and is ready to be updated for additional changes.
  ///
  /// This block is called when a renderable just finishes its insertion (after the transition animation) or when the
  /// renderable is reused because of refresh, scroll, etc.
  ///
  /// In the block, the renderable should be updated to reflect its intended content. For example, if the renderable is
  /// for a `ColorNode`, the renderable should render the specified color.
  ///
  /// The block must keep the renderable's frame, which the render pass sets before the update, since the item's other
  /// update blocks rely on it. Debug builds assert when an update changes it.
  ///
  /// Note that it is possible that when a renderable is being inserted into the renderable hierarchy with a transition
  /// animation, a new update, which is triggered by a `refresh()`, is called on the renderable. In this case, an update
  /// call with `RenderableUpdateType.refresh` type will be called before the update call with
  /// `RenderableUpdateType.insert` type.
  public var update: (T, RenderableUpdateContext) -> Void {
    let storage = storage
    guard !storage.additionalUpdates.isEmpty else {
      return storage.update
    }
    return { renderable, context in
      storage.performUpdate(renderable, context)
    }
  }

  /// The block to be called when the renderable is about to be removed from the renderable hierarchy.
  ///
  /// At this point, the renderable is still in the renderable hierarchy, but it is about to be removed, before the
  /// transition animation if has one.
  public var willRemove: ((T, RenderableRemoveContext) -> Void)? {
    let storage = storage
    guard storage.typedItem(with: .willRemove) != nil else {
      return storage.willRemove
    }
    return { storage.performWillRemove($0, $1) }
  }

  /// The block to be called when the renderable is just removed from the renderable hierarchy.
  ///
  /// At this point, the renderable's transition animation is completed, and the renderable is removed from the
  /// renderable hierarchy. The exception is a view reused in place, see `ComposeNode.reuseId(_:inPlace:)`, which
  /// ComposeUI's label and text views are by default: when its removal finishes while a render pass updates the
  /// renderables, the view can stay in place for a new item of its kind that the pass inserts, and is removed before
  /// the pass ends if none takes it.
  ///
  /// Note that it is possible that a removing renderable, during its removal transition animation, is re-inserted into
  /// the renderable hierarchy. In this case, the `didRemove` block won't be called.
  public var didRemove: ((T, RenderableRemoveContext) -> Void)? {
    let storage = storage
    guard storage.typedItem(with: .didRemove) != nil else {
      return storage.didRemove
    }
    return { storage.performDidRemove($0, $1) }
  }

  /// An optional reuse identifier that opts the renderable into the recycle pool.
  ///
  /// When set, a renderable that is removed from the renderable hierarchy is added to a pool (keyed by this identifier
  /// and the renderable's concrete type) instead of being deallocated, and is handed back when a new item with the same
  /// reuse identifier and type is inserted, avoiding a `make` call. A view whose reuse identifier allows it can serve a
  /// new item of its kind that the same render pass inserts in place instead, without leaving the renderable hierarchy,
  /// see `ComposeView.InPlaceReuse`.
  ///
  /// To ensure a reused renderable is in the same state a freshly made one would have, use the `resetForReuse` block to
  /// reset the renderable's modified properties.
  var reuseId: ReuseId? { storage.reuseId }

  /// The concrete renderable type generated by `ObjectIdentifier(T.self)`.
  var renderableType: ObjectIdentifier? { storage.renderableType }

  /// Returns whether the item has the same renderable type as another item.
  ///
  /// - Parameter other: The other item.
  /// - Returns: Whether the items have the same renderable type.
  func hasSameRenderableType(as other: RenderItem) -> Bool {
    // an item that a node keeps across render passes, as the leaf nodes do with `RenderableItemCache`, has the same
    // storage in each pass, so comparing the storages first settles the comparison without reading the types
    storage === other.storage || storage.renderableType == other.storage.renderableType
  }

  /// The block to be called when the renderable is about to be reused, after its removal, to reset any modified state
  /// so the reused renderable is clean (freshly-made-equivalent) for its next use. A view that stays in place for a new
  /// item is still in the renderable hierarchy at this point, see `didRemove`.
  public var resetForReuse: ((T) -> Void)? {
    let storage = storage
    guard storage.typedItem(with: .resetForReuse) != nil || storage.additionalUpdates.hasKeyedBlocks else {
      return storage.resetForReuse
    }
    return { storage.performResetForReuse($0) }
  }

  /// The transition of the renderable. The transition is used to animate the renderable's insertion and removal.
  public var transition: RenderableTransition? { storage.transition }

  /// The animation timing of the renderable. The animation timing is used to animate the renderable's changes.
  public var animationTiming: AnimationTiming? { storage.animationTiming }

  /// The z-index of the renderable, controlling its stacking band. See `ComposeNode.zIndex(_:)`.
  ///
  /// The render pass computes the renderable layer's actual `zPosition` from this value (defaulting to 0) plus a
  /// small items-order fraction, so that items stack in the items order within the same z-index band.
  public var zIndex: CGFloat? { storage.zIndex }

  /// The block that prepares the renderable's content before the renderable scrolls in.
  ///
  /// A `ComposeView` calls it for the items that enter the region past its visible bounds that it prefetches.
  var prefetch: ((RenderablePrefetchContext) -> Void)? { storage.prefetch }

  /// Whether the item has a block that prepares the renderable's content before the renderable scrolls in.
  var prefetchesContent: Bool {
    // a switch reads the block in place, instead of copying it to compare it with nil
    switch storage.prefetch {
    case .none:
      return false
    case .some:
      return true
    }
  }

  /// Makes a renderable with the `make` block.
  ///
  /// The render pass calls this and the `perform` methods instead of reading the blocks, since reading a block of an
  /// erased item builds a new block, see `eraseToRenderableItem()`.
  func makeRenderable(_ context: RenderableMakeContext) -> T {
    storage.makeRenderable(context)
  }

  /// Runs the `willInsert` block, if any.
  func performWillInsert(_ renderable: T, _ context: RenderableInsertContext) where T == Renderable {
    // a block that the item doesn't have changes no transform, so skipping it skips the keeping too
    guard storage.hasWillInsert else {
      return
    }
    renderable.performWithTransformKeeping { storage.performWillInsert(renderable, context) }
  }

  /// Runs the `didInsert` block, if any.
  func performDidInsert(_ renderable: T, _ context: RenderableInsertContext) where T == Renderable {
    guard storage.hasDidInsert else {
      return
    }
    renderable.performWithTransformKeeping { storage.performDidInsert(renderable, context) }
  }

  /// Runs the `willUpdate` block, if any.
  func performWillUpdate(_ renderable: T, _ context: RenderableUpdateContext) where T == Renderable {
    guard storage.hasWillUpdate else {
      return
    }
    renderable.performWithTransformKeeping { storage.performWillUpdate(renderable, context) }
  }

  /// Runs `update`, then the additional update blocks in the order they were added.
  ///
  /// The render pass calls this instead of reading `update`, which builds a new block for an item with additional
  /// update blocks.
  func performUpdate(_ renderable: T, _ context: RenderableUpdateContext) where T == Renderable {
    renderable.performWithTransformKeeping { storage.performUpdate(renderable, context) }
  }

  /// Runs the `willRemove` block, if any.
  func performWillRemove(_ renderable: T, _ context: RenderableRemoveContext) where T == Renderable {
    guard storage.hasWillRemove else {
      return
    }
    renderable.performWithTransformKeeping { storage.performWillRemove(renderable, context) }
  }

  /// Runs the `didRemove` block, if any.
  func performDidRemove(_ renderable: T, _ context: RenderableRemoveContext) where T == Renderable {
    guard storage.hasDidRemove else {
      return
    }
    renderable.performWithTransformKeeping { storage.performDidRemove(renderable, context) }
  }

  /// Runs the `resetForReuse` block, if any.
  func performResetForReuse(_ renderable: T) {
    storage.performResetForReuse(renderable)
  }

  // MARK: - AdditionalUpdate

  /// A built-in modifier's property update or an update block added to a render item, optionally keyed by the
  /// renderable property it sets.
  @usableFromInline
  struct AdditionalUpdate {

    /// What an update runs: a built-in modifier's property update, or a block stored with the renderable type it takes.
    ///
    /// A closure that takes a `Renderable` is stored as it is instead of as a `(T, RenderableUpdateContext) -> Void`: a
    /// closure typed with the generic `T` takes the renderable indirectly, so converting an existing closure to it
    /// allocates a reabstraction thunk, for example for each `onUpdate` modifier.
    fileprivate enum Kind {

      /// A built-in modifier's property update, which only a `RenderableItem` has, see `init(_:)`.
      case property(RenderablePropertyUpdate)

      /// A block that takes the item's renderable type, see `addUpdate(_:)`.
      case generic((T, RenderableUpdateContext) -> Void)

      /// A block that takes a `Renderable`, which only a `RenderableItem` has, see `init(key:block:)`.
      case renderable((Renderable, RenderableUpdateContext) -> Void)
    }

    /// What the update runs.
    ///
    /// Stored before `key`, so that the key's byte packs after `Kind`'s tag byte. The other way around, padding
    /// makes each node of `AdditionalUpdates` 16 bytes larger.
    private let kind: Kind

    /// The renderable property the update sets, see `RenderableUpdateKey`. `nil` for an update that is never replaced.
    let key: RenderableUpdateKey?

    fileprivate init(kind: Kind, key: RenderableUpdateKey?) {
      self.kind = kind
      self.key = key
    }

    /// Runs the update.
    func perform(_ renderable: T, _ context: RenderableUpdateContext) {
      switch kind {
      case .property(let update):
        // only `init(_:)` makes a `property` update, and it requires `T` to be `Renderable`, so the cast does nothing
        update.perform(renderable as! Renderable, context) // swiftlint:disable:this force_cast
      case .generic(let block):
        block(renderable, context)
      case .renderable(let block):
        // only `init(key:block:)` makes a `renderable` block, and it requires `T` to be `Renderable`, so the cast does
        // nothing
        block(renderable as! Renderable, context) // swiftlint:disable:this force_cast
      }
    }
  }

  // MARK: - AdditionalUpdates

  /// The update blocks added to a render item, in the order they run.
  ///
  /// A keyed block overrides the earlier blocks of its key: they are skipped when the blocks run, see `RenderableUpdateKey`.
  ///
  /// Nodes are rebuilt on every refresh and items on every render pass, so the blocks form a linked list that adding a
  /// block extends without copying the others, with a single block stored inline. An array would copy its blocks each
  /// time a coalescing modifier adds one, since the inner modifier still holds them.
  @usableFromInline
  enum AdditionalUpdates {

    case none
    case one(AdditionalUpdate)
    indirect case more(AdditionalUpdate, previous: AdditionalUpdates)

    /// Whether the list has no blocks.
    var isEmpty: Bool {
      switch self {
      case .none:
        return true
      case .one,
           .more:
        return false
      }
    }

    /// Returns the list with a block added to run last.
    @inlinable
    func adding(_ update: AdditionalUpdate) -> AdditionalUpdates {
      switch self {
      case .none:
        return .one(update)
      case .one,
           .more:
        return .more(update, previous: self)
      }
    }

    /// Returns the list with another list's blocks added to run after its own, in order.
    func adding(contentsOf other: AdditionalUpdates) -> AdditionalUpdates {
      guard !isEmpty else {
        return other
      }
      switch other {
      case .none:
        return self
      case .one(let update):
        return adding(update)
      case .more(let update, let previous):
        return adding(contentsOf: previous).adding(update)
      }
    }

    /// Calls the body with each block that isn't overridden, in order.
    func forEach(_ body: (AdditionalUpdate) -> Void) {
      forEach(skipping: KeySet(), body)
    }

    /// Whether the list has a keyed block.
    var hasKeyedBlocks: Bool {
      !keys.isEmpty
    }

    /// Calls the body with the key of each keyed block, once for each key, in the order of the keys' raw values.
    func forEachKey(_ body: (RenderableUpdateKey) -> Void) {
      keys.forEach(body)
    }

    /// The keys of the keyed blocks.
    private var keys: KeySet {
      switch self {
      case .none:
        return KeySet()
      case .one(let update):
        return KeySet().inserting(update.key)
      case .more(let update, let previous):
        return previous.keys.inserting(update.key)
      }
    }

    private func forEach(skipping laterKeys: KeySet, _ body: (AdditionalUpdate) -> Void) {
      switch self {
      case .none:
        break
      case .one(let update):
        if !laterKeys.contains(update.key) {
          body(update)
        }
      case .more(let update, let previous):
        previous.forEach(skipping: laterKeys.inserting(update.key), body)
        if !laterKeys.contains(update.key) {
          body(update)
        }
      }
    }

    /// The keys of the blocks that run later, as bits, so that running the blocks allocates nothing.
    private struct KeySet {

      private var bits: UInt64 = 0

      func contains(_ key: RenderableUpdateKey?) -> Bool {
        guard let key else {
          return false
        }
        return bits & (1 << key.rawValue) != 0
      }

      func inserting(_ key: RenderableUpdateKey?) -> KeySet {
        guard let key else {
          return self
        }
        var keySet = self
        keySet.bits |= 1 << key.rawValue
        return keySet
      }

      var isEmpty: Bool {
        bits == 0
      }

      /// Calls the body with each key, in the order of the keys' raw values.
      func forEach(_ body: (RenderableUpdateKey) -> Void) {
        var remainingBits = bits
        while remainingBits != 0 {
          let rawValue = UInt64(remainingBits.trailingZeroBitCount)
          remainingBits &= remainingBits - 1
          if let key = RenderableUpdateKey(rawValue: rawValue) {
            body(key)
          }
        }
      }
    }
  }

  // MARK: - Storage

  /// The boxed behavior backing a `RenderItem`. See `storage`.
  ///
  /// Holds everything except `id` and `frame`. Because all fields are immutable, the box can be shared freely across
  /// the copies a render pass makes (containers copy child items to re-position them), so each copy is one retain.
  fileprivate final class Storage {

    /// Where an item's renderable and its lifecycle blocks come from.
    enum Source {

      /// The item's own `make` block, with the item's own lifecycle blocks.
      case make((RenderableMakeContext) -> T)

      /// A plain view of the type, for a view item without a `make` block, with the item's own lifecycle blocks.
      case defaultView(View.Type)

      /// The storage of the view or layer item that the item was erased from, which makes the renderable and runs its
      /// lifecycle blocks, of the kinds in `blocks`, see `eraseToRenderableItem()`. Only a `RenderableItem` has one.
      case typedItem(any TypedItemStorage, blocks: TypedItemBlocks)
    }

    /// Where the renderable and the lifecycle blocks come from.
    ///
    /// For an erased item, the typed item's lifecycle block of each kind runs before the item's own, which are then the
    /// blocks added after erasing, see `Source.typedItem`.
    let source: Source

    let prefetch: ((RenderablePrefetchContext) -> Void)?
    let willInsert: ((T, RenderableInsertContext) -> Void)?
    let didInsert: ((T, RenderableInsertContext) -> Void)?
    let willUpdate: ((T, RenderableUpdateContext) -> Void)?
    let update: (T, RenderableUpdateContext) -> Void

    /// The update blocks added after `update`, see `addUpdate(_:)` and `addUpdates(_:)`.
    let additionalUpdates: AdditionalUpdates

    let willRemove: ((T, RenderableRemoveContext) -> Void)?
    let didRemove: ((T, RenderableRemoveContext) -> Void)?
    let reuseId: ReuseId?
    let renderableType: ObjectIdentifier?
    let resetForReuse: ((T) -> Void)?
    let transition: RenderableTransition?
    let animationTiming: AnimationTiming?
    let zIndex: CGFloat?

    init(source: Storage.Source,
         prefetch: ((RenderablePrefetchContext) -> Void)?,
         willInsert: ((T, RenderableInsertContext) -> Void)?,
         didInsert: ((T, RenderableInsertContext) -> Void)?,
         willUpdate: ((T, RenderableUpdateContext) -> Void)?,
         update: @escaping (T, RenderableUpdateContext) -> Void,
         additionalUpdates: AdditionalUpdates,
         willRemove: ((T, RenderableRemoveContext) -> Void)?,
         didRemove: ((T, RenderableRemoveContext) -> Void)?,
         reuseId: ReuseId?,
         renderableType: ObjectIdentifier?,
         resetForReuse: ((T) -> Void)?,
         transition: RenderableTransition?,
         animationTiming: AnimationTiming?,
         zIndex: CGFloat?)
    {
      self.source = source
      self.prefetch = prefetch
      self.willInsert = willInsert
      self.didInsert = didInsert
      self.willUpdate = willUpdate
      self.update = update
      self.additionalUpdates = additionalUpdates
      self.willRemove = willRemove
      self.didRemove = didRemove
      self.reuseId = reuseId
      self.renderableType = renderableType
      self.resetForReuse = resetForReuse
      self.transition = transition
      self.animationTiming = animationTiming
      self.zIndex = zIndex
    }

    /// The storage of the typed item that the item was erased from, if it has a lifecycle block of the kind.
    func typedItem(with block: TypedItemBlocks) -> (any TypedItemStorage)? {
      switch source {
      case .make,
           .defaultView:
        return nil
      case .typedItem(let typedItem, let blocks):
        return blocks.contains(block) ? typedItem : nil
      }
    }

    /// Whether the typed item that the item was erased from has a lifecycle block of the kind.
    func typedItemHas(_ block: TypedItemBlocks) -> Bool {
      switch source {
      case .make,
           .defaultView:
        return false
      case .typedItem(_, let blocks):
        return blocks.contains(block)
      }
    }

    /// Whether the item has a `willInsert` block, its own or its typed item's.
    var hasWillInsert: Bool {
      // a switch reads the block in place, instead of copying it to compare it with nil
      switch willInsert {
      case .none:
        return typedItemHas(.willInsert)
      case .some:
        return true
      }
    }

    /// Whether the item has a `didInsert` block, its own or its typed item's.
    var hasDidInsert: Bool {
      switch didInsert {
      case .none:
        return typedItemHas(.didInsert)
      case .some:
        return true
      }
    }

    /// Whether the item has a `willUpdate` block, its own or its typed item's.
    var hasWillUpdate: Bool {
      switch willUpdate {
      case .none:
        return typedItemHas(.willUpdate)
      case .some:
        return true
      }
    }

    /// Whether the item has a `willRemove` block, its own or its typed item's.
    var hasWillRemove: Bool {
      switch willRemove {
      case .none:
        return typedItemHas(.willRemove)
      case .some:
        return true
      }
    }

    /// Whether the item has a `didRemove` block, its own or its typed item's.
    var hasDidRemove: Bool {
      switch didRemove {
      case .none:
        return typedItemHas(.didRemove)
      case .some:
        return true
      }
    }

    func makeRenderable(_ context: RenderableMakeContext) -> T {
      switch source {
      case .make(let make):
        return make(context)
      case .defaultView(let viewType):
        return DefaultView.make(viewType, context) as! T // swiftlint:disable:this force_cast
      case .typedItem(let typedItem, _):
        return Self.fromRenderable(typedItem.makeErased(context))
      }
    }

    func performWillInsert(_ renderable: T, _ context: RenderableInsertContext) {
      typedItem(with: .willInsert)?.performWillInsert(erased: Self.toRenderable(renderable), context)
      willInsert?(renderable, context)
    }

    func performDidInsert(_ renderable: T, _ context: RenderableInsertContext) {
      typedItem(with: .didInsert)?.performDidInsert(erased: Self.toRenderable(renderable), context)
      didInsert?(renderable, context)
    }

    func performWillUpdate(_ renderable: T, _ context: RenderableUpdateContext) {
      typedItem(with: .willUpdate)?.performWillUpdate(erased: Self.toRenderable(renderable), context)
      willUpdate?(renderable, context)
    }

    func performUpdate(_ renderable: T, _ context: RenderableUpdateContext) {
      update(renderable, context)
      additionalUpdates.forEach { $0.perform(renderable, context) }
    }

    func performWillRemove(_ renderable: T, _ context: RenderableRemoveContext) {
      typedItem(with: .willRemove)?.performWillRemove(erased: Self.toRenderable(renderable), context)
      willRemove?(renderable, context)
    }

    func performDidRemove(_ renderable: T, _ context: RenderableRemoveContext) {
      typedItem(with: .didRemove)?.performDidRemove(erased: Self.toRenderable(renderable), context)
      didRemove?(renderable, context)
    }

    func performResetForReuse(_ renderable: T) {
      typedItem(with: .resetForReuse)?.performResetForReuse(erased: Self.toRenderable(renderable))
      resetForReuse?(renderable)
      // only a built-in modifier adds a keyed block, to a `RenderableItem`, so where the item has one, `T` is `Renderable`
      additionalUpdates.forEachKey {
        $0.resetForReuse(Self.toRenderable(renderable))
      }
    }

    // Only a `RenderableItem` has a typed item, see `Source.typedItem`, so where the methods above convert between `T`
    // and `Renderable`, they're the same type and the casts do nothing.

    private static func toRenderable(_ renderable: T) -> Renderable {
      renderable as! Renderable // swiftlint:disable:this force_cast
    }

    private static func fromRenderable(_ renderable: Renderable) -> T {
      renderable as! T // swiftlint:disable:this force_cast
    }
  }

  // MARK: - Init

  public init(id: ComposeNodeId,
              frame: CGRect,
              make: @escaping (RenderableMakeContext) -> T,
              willInsert: ((T, RenderableInsertContext) -> Void)? = nil,
              didInsert: ((T, RenderableInsertContext) -> Void)? = nil,
              willUpdate: ((T, RenderableUpdateContext) -> Void)? = nil,
              update: @escaping (T, RenderableUpdateContext) -> Void,
              willRemove: ((T, RenderableRemoveContext) -> Void)? = nil,
              didRemove: ((T, RenderableRemoveContext) -> Void)? = nil,
              reuseId: String? = nil,
              resetForReuse: ((T) -> Void)? = nil,
              transition: RenderableTransition? = nil,
              animationTiming: AnimationTiming? = nil,
              zIndex: CGFloat? = nil)
  {
    self.id = id
    self.frame = frame
    self.storage = Storage(
      source: .make(make),
      prefetch: nil,
      willInsert: willInsert,
      didInsert: didInsert,
      willUpdate: willUpdate,
      update: update,
      additionalUpdates: .none,
      willRemove: willRemove,
      didRemove: didRemove,
      reuseId: reuseId.map { ReuseId(namespace: .user, id: $0) }, // external callers can only set a user-provided identifier
      renderableType: ObjectIdentifier(T.self),
      resetForReuse: resetForReuse,
      transition: transition,
      animationTiming: animationTiming,
      zIndex: zIndex
    )
  }

  /// Internal initializer for creating a renderable item with a specified renderable type and reuse identifier.
  /// External callers should never set the renderable type manually.
  init(id: ComposeNodeId,
       frame: CGRect,
       make: @escaping (RenderableMakeContext) -> T,
       prefetch: ((RenderablePrefetchContext) -> Void)? = nil,
       willInsert: ((T, RenderableInsertContext) -> Void)? = nil,
       didInsert: ((T, RenderableInsertContext) -> Void)? = nil,
       willUpdate: ((T, RenderableUpdateContext) -> Void)? = nil,
       update: @escaping (T, RenderableUpdateContext) -> Void,
       additionalUpdates: AdditionalUpdates = .none,
       willRemove: ((T, RenderableRemoveContext) -> Void)? = nil,
       didRemove: ((T, RenderableRemoveContext) -> Void)? = nil,
       reuseId: ReuseId? = nil,
       renderableType: ObjectIdentifier? = nil,
       resetForReuse: ((T) -> Void)? = nil,
       transition: RenderableTransition? = nil,
       animationTiming: AnimationTiming? = nil,
       zIndex: CGFloat? = nil)
  {
    self.id = id
    self.frame = frame
    self.storage = Storage(
      source: .make(make),
      prefetch: prefetch,
      willInsert: willInsert,
      didInsert: didInsert,
      willUpdate: willUpdate,
      update: update,
      additionalUpdates: additionalUpdates,
      willRemove: willRemove,
      didRemove: didRemove,
      reuseId: reuseId,
      renderableType: renderableType,
      resetForReuse: resetForReuse,
      transition: transition,
      animationTiming: animationTiming,
      zIndex: zIndex
    )
  }

  /// Add an additional will insert block to the renderable item.
  ///
  /// - Parameter additionalWillInsert: The additional will insert block.
  /// - Returns: The renderable item with the additional will insert block.
  public func addWillInsert(_ additionalWillInsert: @escaping (T, RenderableInsertContext) -> Void) -> Self {
    let willInsert = storage.willInsert
    return with(willInsert: { renderable, context in
      willInsert?(renderable, context)
      additionalWillInsert(renderable, context)
    })
  }

  /// Add an additional did insert block to the renderable item.
  ///
  /// - Parameter additionalDidInsert: The additional did insert block.
  /// - Returns: The renderable item with the additional did insert block.
  public func addDidInsert(_ additionalDidInsert: @escaping (T, RenderableInsertContext) -> Void) -> Self {
    let didInsert = storage.didInsert
    return with(didInsert: { renderable, context in
      didInsert?(renderable, context)
      additionalDidInsert(renderable, context)
    })
  }

  /// Add an additional will update block to the renderable item.
  ///
  /// - Parameter additionalWillUpdate: The additional will update block.
  /// - Returns: The renderable item with the additional will update block.
  public func addWillUpdate(_ additionalWillUpdate: @escaping (T, RenderableUpdateContext) -> Void) -> Self {
    let willUpdate = storage.willUpdate
    return with(willUpdate: { renderable, context in
      willUpdate?(renderable, context)
      additionalWillUpdate(renderable, context)
    })
  }

  /// Add an additional update block to the renderable item.
  ///
  /// - Parameter additionalUpdate: The additional update block.
  /// - Returns: The renderable item with the additional update block.
  public func addUpdate(_ additionalUpdate: @escaping (T, RenderableUpdateContext) -> Void) -> Self {
    with(additionalUpdates: storage.additionalUpdates.adding(AdditionalUpdate(kind: .generic(additionalUpdate), key: nil)))
  }

  /// Add additional update blocks to the renderable item, in order.
  ///
  /// A keyed block overrides the item's earlier blocks of its key, see `RenderableUpdateKey`.
  ///
  /// - Parameter newUpdates: The additional update blocks.
  /// - Returns: The renderable item with the additional update blocks.
  func addUpdates(_ newUpdates: AdditionalUpdates) -> Self {
    with(additionalUpdates: storage.additionalUpdates.adding(contentsOf: newUpdates))
  }

  /// Add an additional will remove block to the renderable item.
  ///
  /// - Parameter additionalWillRemove: The additional will remove block.
  /// - Returns: The renderable item with the additional will remove block.
  public func addWillRemove(_ additionalWillRemove: @escaping (T, RenderableRemoveContext) -> Void) -> Self {
    let willRemove = storage.willRemove
    return with(willRemove: { renderable, context in
      willRemove?(renderable, context)
      additionalWillRemove(renderable, context)
    })
  }

  /// Add an additional did remove block to the renderable item.
  ///
  /// - Parameter additionalDidRemove: The additional did remove block.
  /// - Returns: The renderable item with the additional did remove block.
  public func addDidRemove(_ additionalDidRemove: @escaping (T, RenderableRemoveContext) -> Void) -> Self {
    let didRemove = storage.didRemove
    return with(didRemove: { renderable, context in
      didRemove?(renderable, context)
      additionalDidRemove(renderable, context)
    })
  }

  /// Set a new reuse identifier for the renderable item if it is not set.
  ///
  /// If the renderable item already has a reuse identifier, this call has no effect.
  ///
  /// - Parameters:
  ///   - reuseId: The new reuse identifier.
  ///   - inPlace: Whether to reuse a view in place, see `ComposeNode.reuseId(_:inPlace:)`. Default is `false`.
  /// - Returns: The renderable item with the new reuse identifier.
  public func reuseId(_ reuseId: String, inPlace: Bool = false) -> Self {
    if self.reuseId?.namespace == .user {
      // an inner reuseId(_:inPlace:) (closer to the leaf) already set a user identifier, so it wins.
      return self
    } else {
      // fills an empty identifier or overrides a framework-internal one, so a user-provided id always takes precedence.
      return with(reuseId: ReuseId(namespace: .user, id: reuseId, reusesInPlace: inPlace))
    }
  }

  /// Set a new reuse identifier for the renderable item if it is not set.
  ///
  /// If the renderable item already has a reuse identifier, this call has no effect.
  ///
  /// - Parameter reuseId: The new reuse identifier.
  /// - Returns: The renderable item with the new reuse identifier.
  func reuseId(_ reuseId: ReuseId) -> Self {
    guard self.reuseId == nil else {
      return self
    }

    return with(reuseId: reuseId)
  }

  /// Add an additional reset-for-reuse block to the renderable item.
  ///
  /// - Parameter additionalResetForReuse: The additional reset-for-reuse block.
  /// - Returns: The renderable item with the additional reset-for-reuse block.
  public func addResetForReuse(_ additionalResetForReuse: @escaping (T) -> Void) -> Self {
    let resetForReuse = storage.resetForReuse
    return with(resetForReuse: { renderable in
      resetForReuse?(renderable)
      additionalResetForReuse(renderable)
    })
  }

  /// Set a new transition for the renderable item if it is not set.
  ///
  /// If the renderable item already has a transition, this call has no effect.
  ///
  /// - Parameter transition: The new transition.
  /// - Returns: The renderable item with the new transition.
  public func transition(_ transition: RenderableTransition) -> Self {
    guard self.transition == nil else {
      return self
    }

    return with(transition: transition)
  }

  /// Set a new animation for the renderable item if it is not set.
  ///
  /// If the renderable item already has an animation, this call has no effect.
  ///
  /// - Parameter animationTiming: The new animation timing.
  /// - Returns: The renderable item with the new animation.
  public func animation(_ animationTiming: AnimationTiming) -> Self {
    guard self.animationTiming == nil else {
      return self
    }

    return with(animationTiming: animationTiming)
  }

  /// Set a new z-index for the renderable item.
  ///
  /// Unlike `transition(_:)` and `animation(_:)`, this overrides any existing z-index, so that the outermost
  /// `ComposeNode.zIndex(_:)` modifier wins.
  ///
  /// - Parameter zIndex: The new z-index.
  /// - Returns: The renderable item with the new z-index.
  public func zIndex(_ zIndex: CGFloat) -> Self {
    with(zIndex: zIndex)
  }

  /// Makes an item with a storage.
  private init(id: ComposeNodeId, frame: CGRect, storage: Storage) {
    self.id = id
    self.frame = frame
    self.storage = storage
  }

  /// Returns the item with the given blocks and values in place of its own, keeping its other blocks and values, and
  /// its source.
  ///
  /// A `nil` keeps the item's own, since no builder removes a block or a value.
  private func with(willInsert newWillInsert: ((T, RenderableInsertContext) -> Void)? = nil,
                    didInsert newDidInsert: ((T, RenderableInsertContext) -> Void)? = nil,
                    willUpdate newWillUpdate: ((T, RenderableUpdateContext) -> Void)? = nil,
                    additionalUpdates: AdditionalUpdates? = nil,
                    willRemove newWillRemove: ((T, RenderableRemoveContext) -> Void)? = nil,
                    didRemove newDidRemove: ((T, RenderableRemoveContext) -> Void)? = nil,
                    reuseId: ReuseId? = nil,
                    resetForReuse newResetForReuse: ((T) -> Void)? = nil,
                    transition: RenderableTransition? = nil,
                    animationTiming: AnimationTiming? = nil,
                    zIndex: CGFloat? = nil) -> Self
  {
    // the blocks are picked with `if let` instead of `??`, since passing a block through the generic `??` converts it to
    // the generic representation and back, which allocates a reabstraction thunk each way
    var willInsert = storage.willInsert
    if let newWillInsert {
      willInsert = newWillInsert
    }
    var didInsert = storage.didInsert
    if let newDidInsert {
      didInsert = newDidInsert
    }
    var willUpdate = storage.willUpdate
    if let newWillUpdate {
      willUpdate = newWillUpdate
    }
    var willRemove = storage.willRemove
    if let newWillRemove {
      willRemove = newWillRemove
    }
    var didRemove = storage.didRemove
    if let newDidRemove {
      didRemove = newDidRemove
    }
    var resetForReuse = storage.resetForReuse
    if let newResetForReuse {
      resetForReuse = newResetForReuse
    }

    return Self(
      id: id,
      frame: frame,
      storage: Storage(
        source: storage.source,
        prefetch: storage.prefetch,
        willInsert: willInsert,
        didInsert: didInsert,
        willUpdate: willUpdate,
        update: storage.update,
        additionalUpdates: additionalUpdates ?? storage.additionalUpdates,
        willRemove: willRemove,
        didRemove: didRemove,
        reuseId: reuseId ?? storage.reuseId,
        renderableType: storage.renderableType,
        resetForReuse: resetForReuse,
        transition: transition ?? storage.transition,
        animationTiming: animationTiming ?? storage.animationTiming,
        zIndex: zIndex ?? storage.zIndex
      )
    )
  }
}

extension RenderItem.AdditionalUpdate where T == Renderable {

  /// Makes a `RenderableItem`'s update of a built-in modifier's property, keyed by the property.
  ///
  /// - Parameter update: The property update.
  @usableFromInline
  init(_ update: RenderablePropertyUpdate) {
    self.init(kind: .property(update), key: update.key)
  }

  /// Makes a `RenderableItem`'s update block that takes a `Renderable`, which is stored as it is, see `Kind`.
  ///
  /// - Parameters:
  ///   - key: The renderable property the block sets, see `RenderableUpdateKey`. `nil` for a block that is never replaced.
  ///   - block: The update block.
  @usableFromInline
  init(key: RenderableUpdateKey?, block: @escaping (Renderable, RenderableUpdateContext) -> Void) {
    self.init(kind: .renderable(block), key: key)
  }
}

extension RenderItem where T == Renderable {

  /// Returns the item with a modifier's blocks and values added, as the builders add them one at a time, see
  /// `addWillInsert(_:)` and the others, in one copy of the item's storage instead of one for each.
  ///
  /// The blocks take a `Renderable`, so a modifier passes its blocks as they are, instead of converting each to a block
  /// that takes the item's generic renderable type, which allocates a reabstraction thunk.
  ///
  /// - Parameters:
  ///   - willInsert: The block to run after the item's `willInsert` block.
  ///   - didInsert: The block to run after the item's `didInsert` block.
  ///   - willUpdate: The block to run after the item's `willUpdate` block.
  ///   - updates: The update blocks to add, see `addUpdates(_:)`.
  ///   - willRemove: The block to run after the item's `willRemove` block.
  ///   - didRemove: The block to run after the item's `didRemove` block.
  ///   - reuseId: The reuse identifier to set, unless the item has a reuse identifier that isn't the framework's, see
  ///     `reuseId(_:inPlace:)`.
  ///   - reusesInPlace: Whether the views of `reuseId` are reused in place.
  ///   - resetForReuse: The block to run after the item's `resetForReuse` block.
  ///   - transition: The transition to set, unless the item has one.
  ///   - animationTiming: The animation to set, unless the item has one.
  ///   - zIndex: The z-index to set in place of the item's.
  /// - Returns: The item with the blocks and values added.
  func addingModifier(willInsert: ((Renderable, RenderableInsertContext) -> Void)?,
                      didInsert: ((Renderable, RenderableInsertContext) -> Void)?,
                      willUpdate: ((Renderable, RenderableUpdateContext) -> Void)?,
                      updates: AdditionalUpdates,
                      willRemove: ((Renderable, RenderableRemoveContext) -> Void)?,
                      didRemove: ((Renderable, RenderableRemoveContext) -> Void)?,
                      reuseId: String?,
                      reusesInPlace: Bool,
                      resetForReuse: ((Renderable) -> Void)?,
                      transition: RenderableTransition?,
                      animationTiming: AnimationTiming?,
                      zIndex: CGFloat?) -> Self
  {
    addingModifierBlocks(
      willInsert: willInsert,
      didInsert: didInsert,
      willUpdate: willUpdate,
      updates: updates,
      willRemove: willRemove,
      didRemove: didRemove,
      reuseId: reuseId,
      reusesInPlace: reusesInPlace,
      resetForReuse: resetForReuse,
      transition: transition,
      animationTiming: animationTiming,
      zIndex: zIndex
    )
  }
}

private extension RenderItem {

  /// Adds a modifier's blocks and values, see `addingModifier(willInsert:didInsert:willUpdate:updates:willRemove:didRemove:reuseId:reusesInPlace:resetForReuse:transition:animationTiming:zIndex:)`.
  ///
  /// This is generic code, where a block that takes `T` has the representation the storage keeps its blocks in, so the
  /// blocks made here are stored as they are, while a block made where `T` is `Renderable` is converted through a
  /// reabstraction thunk when stored. Only `addingModifier` calls it, so `T` is `Renderable` and the casts do nothing.
  func addingModifierBlocks(willInsert: ((Renderable, RenderableInsertContext) -> Void)?,
                            didInsert: ((Renderable, RenderableInsertContext) -> Void)?,
                            willUpdate: ((Renderable, RenderableUpdateContext) -> Void)?,
                            updates: AdditionalUpdates,
                            willRemove: ((Renderable, RenderableRemoveContext) -> Void)?,
                            didRemove: ((Renderable, RenderableRemoveContext) -> Void)?,
                            reuseId: String?,
                            reusesInPlace: Bool,
                            resetForReuse: ((Renderable) -> Void)?,
                            transition: RenderableTransition?,
                            animationTiming: AnimationTiming?,
                            zIndex: CGFloat?) -> Self
  {
    // the storage is made here instead of through `with(...)`, which would copy each of the item's blocks and values
    // again, since a modifier's values aren't known when the code is compiled, as a builder's are
    let storage = storage

    var newWillInsert = storage.willInsert
    if let willInsert {
      let itemWillInsert = newWillInsert
      newWillInsert = { renderable, context in
        itemWillInsert?(renderable, context)
        willInsert(renderable as! Renderable, context) // swiftlint:disable:this force_cast
      }
    }
    var newDidInsert = storage.didInsert
    if let didInsert {
      let itemDidInsert = newDidInsert
      newDidInsert = { renderable, context in
        itemDidInsert?(renderable, context)
        didInsert(renderable as! Renderable, context) // swiftlint:disable:this force_cast
      }
    }
    var newWillUpdate = storage.willUpdate
    if let willUpdate {
      let itemWillUpdate = newWillUpdate
      newWillUpdate = { renderable, context in
        itemWillUpdate?(renderable, context)
        willUpdate(renderable as! Renderable, context) // swiftlint:disable:this force_cast
      }
    }
    var newWillRemove = storage.willRemove
    if let willRemove {
      let itemWillRemove = newWillRemove
      newWillRemove = { renderable, context in
        itemWillRemove?(renderable, context)
        willRemove(renderable as! Renderable, context) // swiftlint:disable:this force_cast
      }
    }
    var newDidRemove = storage.didRemove
    if let didRemove {
      let itemDidRemove = newDidRemove
      newDidRemove = { renderable, context in
        itemDidRemove?(renderable, context)
        didRemove(renderable as! Renderable, context) // swiftlint:disable:this force_cast
      }
    }
    var newResetForReuse = storage.resetForReuse
    if let resetForReuse {
      let itemResetForReuse = newResetForReuse
      newResetForReuse = { renderable in
        itemResetForReuse?(renderable)
        resetForReuse(renderable as! Renderable) // swiftlint:disable:this force_cast
      }
    }

    var newReuseId = storage.reuseId
    if let reuseId, newReuseId?.namespace != .user {
      newReuseId = ReuseId(namespace: .user, id: reuseId, reusesInPlace: reusesInPlace)
    }

    return Self(
      id: id,
      frame: frame,
      storage: Storage(
        source: storage.source,
        prefetch: storage.prefetch,
        willInsert: newWillInsert,
        didInsert: newDidInsert,
        willUpdate: newWillUpdate,
        update: storage.update,
        additionalUpdates: storage.additionalUpdates.adding(contentsOf: updates),
        willRemove: newWillRemove,
        didRemove: newDidRemove,
        reuseId: newReuseId,
        renderableType: storage.renderableType,
        resetForReuse: newResetForReuse,
        transition: storage.transition ?? transition,
        animationTiming: storage.animationTiming ?? animationTiming,
        zIndex: zIndex ?? storage.zIndex
      )
    )
  }
}

extension ViewItem {

  /// Makes a view item, which makes plain views of its type when `make` is `nil`.
  ///
  /// - Parameters:
  ///   - id: The item's id.
  ///   - frame: The frame of the view.
  ///   - make: The block that makes a view, or `nil` for a plain view of the item's type.
  ///   - willInsert: The block to call when the view is about to be inserted.
  ///   - didInsert: The block to call when the view is inserted.
  ///   - willUpdate: The block to call when the view is about to be updated.
  ///   - update: The block to update the view.
  ///   - willRemove: The block to call when the view is about to be removed.
  ///   - didRemove: The block to call when the view is removed.
  ///   - resetForReuse: The block to reset the view before it waits for its next item. Default is `nil`.
  init(id: ComposeNodeId,
       frame: CGRect,
       make: ((RenderableMakeContext) -> T)?,
       willInsert: ((T, RenderableInsertContext) -> Void)?,
       didInsert: ((T, RenderableInsertContext) -> Void)?,
       willUpdate: ((T, RenderableUpdateContext) -> Void)?,
       update: @escaping (T, RenderableUpdateContext) -> Void,
       willRemove: ((T, RenderableRemoveContext) -> Void)?,
       didRemove: ((T, RenderableRemoveContext) -> Void)?,
       resetForReuse: ((T) -> Void)? = nil)
  {
    let source: Storage.Source
    if let make {
      source = .make(make)
    } else {
      source = .defaultView(T.self)
    }

    self.id = id
    self.frame = frame
    self.storage = Storage(
      source: source,
      prefetch: nil,
      willInsert: willInsert,
      didInsert: didInsert,
      willUpdate: willUpdate,
      update: update,
      additionalUpdates: .none,
      willRemove: willRemove,
      didRemove: didRemove,
      reuseId: nil,
      renderableType: ObjectIdentifier(T.self),
      resetForReuse: resetForReuse,
      transition: nil,
      animationTiming: nil,
      zIndex: nil
    )
  }
}

public extension ViewItem {

  /// Erase the view item to a generic `RenderableItem`.
  ///
  /// - Returns: The erased renderable item.
  func eraseToRenderableItem() -> RenderableItem {
    RenderableItem(erasing: self)
  }
}

public extension LayerItem {

  /// Erase the layer item to a generic `RenderableItem`.
  ///
  /// - Returns: The erased renderable item.
  func eraseToRenderableItem() -> RenderableItem {
    RenderableItem(erasing: self)
  }
}

private extension RenderItem where T == Renderable {

  /// Makes an item that makes the view or layer item's renderables and runs its blocks.
  ///
  /// The erased item keeps the item's storage and calls it for the item's blocks, see `Storage.Source.typedItem`,
  /// instead of wrapping each block in a closure that casts the renderable to the item's type, which allocates a
  /// closure for each block. Only the update is wrapped, since the render pass runs it on every update of the
  /// renderable, and a call through the item's storage runs unspecialized, with a slower cast.
  ///
  /// - Parameter item: The view or layer item to erase.
  init<Item: NSObject>(erasing item: RenderItem<Item>) {
    let typedStorage = item.storage
    self.init(
      id: item.id,
      frame: item.frame,
      storage: Storage(
        source: .typedItem(typedStorage, blocks: typedStorage.blocks),
        prefetch: item.prefetch,
        willInsert: nil,
        didInsert: nil,
        willUpdate: nil,
        update: { renderable, context in
          typedStorage.performUpdate(RenderItem<Item>.Storage.itemRenderable(renderable), context)
        },
        additionalUpdates: .none,
        willRemove: nil,
        didRemove: nil,
        reuseId: item.reuseId,
        renderableType: ObjectIdentifier(Item.self),
        resetForReuse: nil,
        transition: item.transition,
        animationTiming: item.animationTiming,
        zIndex: item.zIndex
      )
    )
  }
}

// MARK: - TypedItemStorage

/// The storage of a view or layer item, which a `RenderableItem` erased from the item makes its renderables and runs
/// its lifecycle blocks through, see `RenderItem.Storage.Source.typedItem`.
private protocol TypedItemStorage: AnyObject {

  /// Makes a renderable with the item's `make` block.
  func makeErased(_ context: RenderableMakeContext) -> Renderable

  /// Runs the item's `willInsert` block, if any.
  func performWillInsert(erased renderable: Renderable, _ context: RenderableInsertContext)

  /// Runs the item's `didInsert` block, if any.
  func performDidInsert(erased renderable: Renderable, _ context: RenderableInsertContext)

  /// Runs the item's `willUpdate` block, if any.
  func performWillUpdate(erased renderable: Renderable, _ context: RenderableUpdateContext)

  /// Runs the item's `willRemove` block, if any.
  func performWillRemove(erased renderable: Renderable, _ context: RenderableRemoveContext)

  /// Runs the item's `didRemove` block, if any.
  func performDidRemove(erased renderable: Renderable, _ context: RenderableRemoveContext)

  /// Runs the item's `resetForReuse` block, if any.
  func performResetForReuse(erased renderable: Renderable)
}

/// The kinds of lifecycle blocks a view or layer item has, which the item erased from it keeps, so that it calls the
/// item's storage only for a block the item has, see `RenderItem.Storage.Source.typedItem`.
private struct TypedItemBlocks: OptionSet {

  let rawValue: UInt8

  static let willInsert = TypedItemBlocks(rawValue: 1 << 0)
  static let didInsert = TypedItemBlocks(rawValue: 1 << 1)
  static let willUpdate = TypedItemBlocks(rawValue: 1 << 2)
  static let willRemove = TypedItemBlocks(rawValue: 1 << 3)
  static let didRemove = TypedItemBlocks(rawValue: 1 << 4)
  static let resetForReuse = TypedItemBlocks(rawValue: 1 << 5)
}

// a view or layer item's source is its own `make` block, never a typed item, so it runs its own blocks
extension RenderItem.Storage: TypedItemStorage where T: NSObject {

  /// The kinds of lifecycle blocks the item has.
  var blocks: TypedItemBlocks {
    var blocks: TypedItemBlocks = []
    if willInsert != nil {
      blocks.insert(.willInsert)
    }
    if didInsert != nil {
      blocks.insert(.didInsert)
    }
    if willUpdate != nil {
      blocks.insert(.willUpdate)
    }
    if willRemove != nil {
      blocks.insert(.willRemove)
    }
    if didRemove != nil {
      blocks.insert(.didRemove)
    }
    if resetForReuse != nil {
      blocks.insert(.resetForReuse)
    }
    return blocks
  }

  func makeErased(_ context: RenderableMakeContext) -> Renderable {
    let renderable = makeRenderable(context)
    if let view = renderable as? View {
      return .view(view)
    } else {
      // only a view item and a layer item can be erased, so a renderable that isn't a view is a layer
      return .layer(renderable as! CALayer) // swiftlint:disable:this force_cast
    }
  }

  func performWillInsert(erased renderable: Renderable, _ context: RenderableInsertContext) {
    willInsert?(Self.itemRenderable(renderable), context)
  }

  func performDidInsert(erased renderable: Renderable, _ context: RenderableInsertContext) {
    didInsert?(Self.itemRenderable(renderable), context)
  }

  func performWillUpdate(erased renderable: Renderable, _ context: RenderableUpdateContext) {
    willUpdate?(Self.itemRenderable(renderable), context)
  }

  func performWillRemove(erased renderable: Renderable, _ context: RenderableRemoveContext) {
    willRemove?(Self.itemRenderable(renderable), context)
  }

  func performDidRemove(erased renderable: Renderable, _ context: RenderableRemoveContext) {
    didRemove?(Self.itemRenderable(renderable), context)
  }

  func performResetForReuse(erased renderable: Renderable) {
    resetForReuse?(Self.itemRenderable(renderable))
  }

  /// The renderable as the item's type.
  static func itemRenderable(_ renderable: Renderable) -> T {
    switch renderable {
    case .view(let view):
      // a layer item takes a view's layer, as `Renderable.layer` gives a layer for a view too
      return (view as? T) ?? (view.layer() as! T) // swiftlint:disable:this force_cast
    case .layer(let layer):
      return layer as! T // swiftlint:disable:this force_cast
    }
  }
}
