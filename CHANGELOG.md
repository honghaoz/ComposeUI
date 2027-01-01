# CHANGELOG

## Unreleased

### Changes

- On iOS, tvOS and visionOS 26 and later, a `ComposeView` hides the system's scroll edge effects, such as the blur under a navigation bar. To show them, set `showsEdgeEffects = true`. ([#366](https://github.com/honghaoz/ComposeUI/pull/366))
- Buttons can show a selected state, and can keep their pressed state for a moment after a tap. ([#350](https://github.com/honghaoz/ComposeUI/pull/350))
- Buttons can be disabled. ([#410](https://github.com/honghaoz/ComposeUI/pull/410))
- Buttons can wait a moment before they show a press, so that a scroll that starts on a button doesn't flash it. ([#367](https://github.com/honghaoz/ComposeUI/pull/367))
- Added `OKLCH`, a color described by how light and how vivid it looks and its hue. ([#345](https://github.com/honghaoz/ComposeUI/pull/345))
- In an animated refresh, `Label` and `Text` crossfade a change of their text or text color, such as on an appearance change, instead of switching at once. ([#338](https://github.com/honghaoz/ComposeUI/pull/338), [#339](https://github.com/honghaoz/ComposeUI/pull/339))
- On macOS, `ComposeView` layer-backs a view without a layer as soon as it's made, so a `ViewNode` of an AppKit control, such as `ViewNode<NSSwitch>()`, no longer needs `wantsLayer = true`. ([#334](https://github.com/honghaoz/ComposeUI/pull/334))
- Fixed a button on macOS staying pressed when another button or view is over it. ([#416](https://github.com/honghaoz/ComposeUI/pull/416))
- Fixed `.interactive(false)` on macOS not keeping clicks from content such as a button. The click goes to the content behind it now, as on iOS. ([#417](https://github.com/honghaoz/ComposeUI/pull/417))
- Fixed dynamic colors, such as system colors, taking the app's light or dark mode instead of the view's own when a `ComposeView` refreshes, such as on a button press. ([#368](https://github.com/honghaoz/ComposeUI/pull/368))
- Fixed dynamic colors in `onInsert` and `onRemove` taking the app's light or dark mode instead of the view's own after an animated transition. ([#389](https://github.com/honghaoz/ComposeUI/pull/389))
- Core Animation's timing functions and spring animations can tell their progress at any fraction of the time, with `solveForInput(_:)`. ([#375](https://github.com/honghaoz/ComposeUI/pull/375))
- Fixed a color jump when an animation that changes both a color and its opacity is interrupted. ([#376](https://github.com/honghaoz/ComposeUI/pull/376))
- Fixed a jump when a ComposeUI animation starts while an animation that the app added itself, without a begin time, covers an earlier one. ([#378](https://github.com/honghaoz/ComposeUI/pull/378))
- Fixed animations taking the timing function of the surrounding `CATransaction` or `NSAnimationContext` group instead of their own. ([#386](https://github.com/honghaoz/ComposeUI/pull/386))
- An animated refresh continues smoothly from more kinds of running animations, such as repeating, grouped and delayed ones. ([#379](https://github.com/honghaoz/ComposeUI/pull/379), [#380](https://github.com/honghaoz/ComposeUI/pull/380))
- Fixed a jump of the corner radius when a change, animated or not, interrupts an earlier one. ([#388](https://github.com/honghaoz/ComposeUI/pull/388), [#392](https://github.com/honghaoz/ComposeUI/pull/392))
- Debug builds print a warning when an animation that the app added itself, and that isn't additive, runs on a property that ComposeUI changes, since the layer can jump. ([#395](https://github.com/honghaoz/ComposeUI/pull/395))
- Fixed a repeating additive animation that an app adds itself stopping when ComposeUI changes the same property. ([#396](https://github.com/honghaoz/ComposeUI/pull/396))
- Interrupted fades, such as of a view that's shown and hidden quickly, turn around smoothly instead of changing their speed at once. ([#397](https://github.com/honghaoz/ComposeUI/pull/397))
- An animation timing can be made faster or slower with `scaled(by:)`. ([#418](https://github.com/honghaoz/ComposeUI/pull/418))
- Fixed a nested `ComposeView` or a button with a `reuseId` showing its next item at the scroll position, or with the running animations, of the last one. Its content starts new for each item, so give the views in it that are expensive to make a `reuseId` too. ([#419](https://github.com/honghaoz/ComposeUI/pull/419))
- Fixed a moving transform, or a path such as a shadow's, stepping back when a rotation on iOS changes it again. ([#431](https://github.com/honghaoz/ComposeUI/pull/431))
- Fixed content that fades out disappearing at once when something else changes its opacity. ([#432](https://github.com/honghaoz/ComposeUI/pull/432))

### Performance

- On macOS, labels with a themed text color or shadow draw in a layer of their own and ahead of time, as other labels do, instead of through AppKit. ([#336](https://github.com/honghaoz/ComposeUI/pull/336))
- A node that measures SwiftUI content without keeping it, such as a list that measures all of its rows, releases it right away instead of at the next refresh. ([#394](https://github.com/honghaoz/ComposeUI/pull/394))

## [0.0.6](https://github.com/honghaoz/ComposeUI/releases/tag/0.0.6) (2026-11-18)

### Breaking Changes

- With the default animation behavior, bounds changes no longer animate the updates of reused renderables, except with the view's own resize animation when the resize animates, such as a rotation or a `layoutIfNeeded()` in a UIKit animation block, so the content keeps up with the view. Insert and remove transitions also run on resizes and the first layout. ([#24](https://github.com/honghaoz/ComposeUI/pull/24), [#323](https://github.com/honghaoz/ComposeUI/pull/323))
- Replaced `ComposeView.RenderType.scroll` with `.boundsChange(previousBounds:bounds:)`, and merged `RenderableUpdateType.scroll` into `.boundsChange`. A scroll is a bounds change that keeps the size. ([#24](https://github.com/honghaoz/ComposeUI/pull/24))
- Removed `RenderableUpdateType.requiresFullUpdate`. Handle each update type as the renderable needs. ([#14](https://github.com/honghaoz/ComposeUI/pull/14))
- Drop and inner shadow paths follow the renderable's size instead of the viewport's, and `DropShadowLayer.update(...)` and `InnerShadowLayer.update(...)` take `paths` or `path`, like the nodes. Request a refresh when a path's other inputs change. ([#24](https://github.com/honghaoz/ComposeUI/pull/24), [#49](https://github.com/honghaoz/ComposeUI/pull/49))
- Resizing a `ComposeView` lays out its content without evaluating the content builder again. Call `refresh()` or `setNeedsRefresh()` to apply changed configuration. ([#14](https://github.com/honghaoz/ComposeUI/pull/14))
- `SwiftUIViewNode` evaluates its dynamic content when it's first needed, and keeps it until the next refresh. ([#14](https://github.com/honghaoz/ComposeUI/pull/14))
- Removed `LayoutCacheNode`. ([#14](https://github.com/honghaoz/ComposeUI/pull/14))
- Delayed animations are scheduled with Core Animation's `beginTime` instead of a timer. ([#5](https://github.com/honghaoz/ComposeUI/pull/5), [#10](https://github.com/honghaoz/ComposeUI/pull/10))
- A zero-duration transition calls its completion, as does a transition whose animation ends early. ([#10](https://github.com/honghaoz/ComposeUI/pull/10))
- `RenderableTransition.opacity`'s `to` is optional. Without it, the fade ends at the opacity that the content sets. ([#74](https://github.com/honghaoz/ComposeUI/pull/74))
- Removed `ScrollViewType`, and `ScrollView` has UIKit's scroll view API on macOS too: `contentOffset` replaces `contentOffset()` and `setContentOffset(_:)`, `contentSize` replaces `contentSize()` and `setContentSize(_:)`, `adjustedContentInset` replaces `contentInsets()`, `contentInset` replaces `setContentInsets(_:)`, `contentOffset` with `visibleSize` replace `bounds()`, and `isScrollEnabled` replaces `BaseScrollView.isScrollable`, also in the `renderDidUpdateScrollableBehavior` debug event. On macOS, setting `contentOffset` doesn't clamp the offset into the scrollable range. Replace `setBounds(_:)` with setting `frame.size`, then `contentOffset`. `contentView()` and `documentView()` are no longer public: use `documentView` on macOS, and the scroll view itself elsewhere. ([#105](https://github.com/honghaoz/ComposeUI/pull/105), [#106](https://github.com/honghaoz/ComposeUI/pull/106), [#114](https://github.com/honghaoz/ComposeUI/pull/114))
- On macOS, `ComposeView` lays out its content beside legacy scroll bars instead of under them, `onWillLayout` can run more than once in a render pass, and `tile()` is final. ([#113](https://github.com/honghaoz/ComposeUI/pull/113))
- On macOS, `ComposeView` no longer supports automatic content insets, magnification, borders, rulers, the find bar or auto-hiding scroll bars. Changing them asserts and keeps the default, and they're final. ([#109](https://github.com/honghaoz/ComposeUI/pull/109), [#113](https://github.com/honghaoz/ComposeUI/pull/113), [#118](https://github.com/honghaoz/ComposeUI/pull/118))
- `ComposeView` lays out, centers and scrolls its content within its content insets, and `sizeThatFits(_:)` includes them. ([#116](https://github.com/honghaoz/ComposeUI/pull/116))
- A `VStack` or `HStack` laid out again at the same size with the same `ComposeNodeLayoutContext` returns its earlier layout, so lay out changed content with a new context, made on the main thread. ([#128](https://github.com/honghaoz/ComposeUI/pull/128))
- `ComposeView` keeps its content's layout through a resize that changes only lengths the layout doesn't read, which each node reports in its sizing's `dependence`. A custom node that returns its child's sizing and also reads the container size itself adds those lengths to the child's `dependence`. ([#244](https://github.com/honghaoz/ComposeUI/pull/244), [#246](https://github.com/honghaoz/ComposeUI/pull/246))
- On macOS, setting `BaseTextView`'s text to an equal text leaves it in place, as on iOS. To change an attribute object, such as an attachment's image, set a text with a new object. ([#129](https://github.com/honghaoz/ComposeUI/pull/129))
- Replaced `ComposeContent.asNodes()` with the `nodes` property, and removed `ComposeContentBuilder.Item`: the builder's methods take and return `_Node`, `_Content` and `_Component`. A type that implemented `asNodes()` becomes a node, or a property or function marked `@ComposeContentBuilder`. An app's own builder method returns the `_Content` of one of the builder's methods, such as `buildExpression(_:)`, or its type becomes a node. ([#136](https://github.com/honghaoz/ComposeUI/pull/136), [#225](https://github.com/honghaoz/ComposeUI/pull/225))
- `ComposeNode` requires `render(visibleBounds:into:)` instead of `renderableItems(in:)`. Rename a node's implementation, append its items to the given array instead of returning them, and remove the old method. ([#188](https://github.com/honghaoz/ComposeUI/pull/188))
- `ComposeView.theme` stays the same during a render pass, and `overrideTheme` is final and asserts when set during the view's own render pass. ([#144](https://github.com/honghaoz/ComposeUI/pull/144))
- A text node that's neither editable nor selectable, as a label is by default, shows its text in a new `TextLabelView` instead of a `BaseTextView`. To keep a text view, make the text selectable. ([#183](https://github.com/honghaoz/ComposeUI/pull/183), [#185](https://github.com/honghaoz/ComposeUI/pull/185), [#236](https://github.com/honghaoz/ComposeUI/pull/236))
- A render pass reuses the label and text views of `TextNode` and `LabelNode` in place for new nodes of the same kind, so their superview and window callbacks don't run, and an app's view can opt in with `reuseId(_:inPlace: true)`. A custom `RenderablePoolType` doesn't see the views reused in place. ([#203](https://github.com/honghaoz/ComposeUI/pull/203), [#212](https://github.com/honghaoz/ComposeUI/pull/212), [#233](https://github.com/honghaoz/ComposeUI/pull/233))
- Methods that return a changed node, such as `LabelNode.font(_:)`, consume the node, so a call on a `borrowing` parameter needs a copy: `(copy node).font(font)`. ([#219](https://github.com/honghaoz/ComposeUI/pull/219))
- `TextNode` defaults to a label's font and text color on macOS and tvOS. To keep the old look, pass `font: .systemFont(ofSize: 17)` and `foregroundColor: ThemedColor(light: .black, dark: .white)`. ([#223](https://github.com/honghaoz/ComposeUI/pull/223))
- Building ComposeUI requires Swift 6.0, which Xcode 16 has, and the package still builds in the Swift 5 language mode. ([#225](https://github.com/honghaoz/ComposeUI/pull/225))
- Renamed `ComposeNode.renderableItemsBoundingRect` to `renderableItemsBounds`. Rename a node's implementation, since one under the old name still builds but isn't read. ([#251](https://github.com/honghaoz/ComposeUI/pull/251))
- The render pass no longer resets a renderable's transform to identity on each pass, so a node that sets a transform only while a condition holds sets the identity transform when it doesn't. ([#270](https://github.com/honghaoz/ComposeUI/pull/270))
- An update block, such as `onUpdate`, must keep the renderable's frame, and debug builds assert when one changes it. Change a renderable's frame through the node's layout. ([#283](https://github.com/honghaoz/ComposeUI/pull/283))
- A renderable must take the frame that the render pass gives it, and debug builds assert when one doesn't. A view that keeps its own size needs a fixed-size node, such as `ViewNode<UISwitch>().fixedSize()`. ([#286](https://github.com/honghaoz/ComposeUI/pull/286))
- A fixed-size `ViewNode` needs `intrinsicSize` when `make` is custom or `update` changes the view's size, and debug builds assert without it. ([#286](https://github.com/honghaoz/ComposeUI/pull/286))

### Changes

- Made `TextLabelView` public, so it can be used as a performant label in place of `UILabel` or `NSTextField`. ([#326](https://github.com/honghaoz/ComposeUI/pull/326))
- A label or text node sized to its text wraps narrowly when its inset leaves no width, instead of measuring as one line. ([#326](https://github.com/honghaoz/ComposeUI/pull/326))
- Added `previousRenderBounds` and `renderBounds` to `RenderableUpdateContext`, which tell a scroll from a resize. ([#24](https://github.com/honghaoz/ComposeUI/pull/24))
- Added a scale transition, `.scale(from:anchor:timing:options:)`, and `UnitPoint`, which moved from ChouTiUI. ([#10](https://github.com/honghaoz/ComposeUI/pull/10), [#255](https://github.com/honghaoz/ComposeUI/pull/255))
- Added `InsertTransition.prepareForTakeover(renderable:)`, and `revivalPosition` and `revivalTransform` in the insert transition context, for transitions that take over a removal. ([#6](https://github.com/honghaoz/ComposeUI/pull/6), [#10](https://github.com/honghaoz/ComposeUI/pull/10), [#74](https://github.com/honghaoz/ComposeUI/pull/74))
- Added `CALayer.retarget(keyPath:to:)`, which sets a property and continues its in-flight animations toward the new value. ([#48](https://github.com/honghaoz/ComposeUI/pull/48))
- Added a `transform(_:anchor:)` modifier, which transforms a node's renderables, each around its anchor, without changing their layout. ([#271](https://github.com/honghaoz/ComposeUI/pull/271), [#273](https://github.com/honghaoz/ComposeUI/pull/273), [#277](https://github.com/honghaoz/ComposeUI/pull/277))
- Added `dependence` to `ComposeNodeSizing`, the lengths of the container size that a node's layout reads, which lets `ComposeView` keep a layout when only another length changes. ([#244](https://github.com/honghaoz/ComposeUI/pull/244))
- `DropShadowLayer` and `InnerShadowLayer` can be created and subclassed outside the framework. ([#44](https://github.com/honghaoz/ComposeUI/pull/44))
- A nested compose view updates and lays out within its parent's render pass. Set its properties in `willInsert` or `willUpdate`, since `onInsert` and `onUpdate` run after its first render. ([#14](https://github.com/honghaoz/ComposeUI/pull/14), [#29](https://github.com/honghaoz/ComposeUI/pull/29), [#30](https://github.com/honghaoz/ComposeUI/pull/30))
- A render pass requested during another view's render pass, and a bounds change made during the view's own render pass, render after that pass. ([#30](https://github.com/honghaoz/ComposeUI/pull/30))
- `AnimationBehavior.dynamic` is called once per render pass instead of once per renderable. ([#24](https://github.com/honghaoz/ComposeUI/pull/24))
- `ComposeView` renders again when the display scale changes on iOS and tvOS, as on macOS. ([#10](https://github.com/honghaoz/ComposeUI/pull/10))
- `ComposeView` renders again when the text size or Bold Text changes, `SwiftUIViewNode` measures its content with them, and `ComposeNodeLayoutContext` gives them to custom nodes. ([#312](https://github.com/honghaoz/ComposeUI/pull/312), [#314](https://github.com/honghaoz/ComposeUI/pull/314))
- Coalesced `setNeedsRefresh(animated:)` requests refresh without animation when any of them asked for none. ([#8](https://github.com/honghaoz/ComposeUI/pull/8), [#10](https://github.com/honghaoz/ComposeUI/pull/10))
- Animations are smoother: a non-animated update continues in-flight animations instead of jumping, updates animate only the properties that changed, and stacked modifiers of one property apply only the outermost. ([#39](https://github.com/honghaoz/ComposeUI/pull/39), [#42](https://github.com/honghaoz/ComposeUI/pull/42), [#49](https://github.com/honghaoz/ComposeUI/pull/49), [#68](https://github.com/honghaoz/ComposeUI/pull/68), [#72](https://github.com/honghaoz/ComposeUI/pull/72), [#74](https://github.com/honghaoz/ComposeUI/pull/74), [#76](https://github.com/honghaoz/ComposeUI/pull/76), [#121](https://github.com/honghaoz/ComposeUI/pull/121))
- Animations run at up to 120 Hz on ProMotion displays, and `Animations.preferredFrameRateRange` changes the frame rate range they ask for. An iPhone app needs `CADisableMinimumFrameDurationOnPhone: YES` in its Info.plist to go above 60 Hz. ([#310](https://github.com/honghaoz/ComposeUI/pull/310))
- Animations begin at a time read once per turn of the main run loop. A test that compares animations with the media time should turn the run loop first. ([#87](https://github.com/honghaoz/ComposeUI/pull/87))
- Debug builds assert on invalid `AnimationTiming` values, which fall back to defaults. ([#62](https://github.com/honghaoz/ComposeUI/pull/62))
- `oldFrame` in the update and remove contexts is the `newFrame` of the renderable's previous update, so the two are equal when the frame didn't change. ([#269](https://github.com/honghaoz/ComposeUI/pull/269))
- On macOS, a scroll view, such as a `ComposeView` or `ButtonView`, clips its content as `clipsToBounds` says. ([#306](https://github.com/honghaoz/ComposeUI/pull/306))
- On macOS, a trackpad scroll stays with its scroll view until its glide ends, and a mouse wheel scrolls the innermost scroll view that can scroll in its direction. ([#114](https://github.com/honghaoz/ComposeUI/pull/114), [#119](https://github.com/honghaoz/ComposeUI/pull/119))
- On macOS, the arrow and page keys scroll a `ScrollView`, such as a `ComposeView`, while the keyboard focus is in it, an arrow key by a page with Option and to the edge with Command. ([#297](https://github.com/honghaoz/ComposeUI/pull/297), [#299](https://github.com/honghaoz/ComposeUI/pull/299), [#302](https://github.com/honghaoz/ComposeUI/pull/302))
- On macOS, view frame changes no longer slow down as text views come and go. A `BaseTextView` subclass that observes `NSView.frameDidChangeNotification` does so with another object. ([#160](https://github.com/honghaoz/ComposeUI/pull/160))
- On macOS, labels draw ahead of time on background threads, so a color made with `NSColor(name:dynamicProvider:)` must be safe to call off the main thread. ([#196](https://github.com/honghaoz/ComposeUI/pull/196))
- Text views lay out their text with TextKit 1, so measured sizes match what they draw. Right-to-left text without a writing direction aligns to the right on all systems, a paragraph in an editable text node aligns by the user's language, and Writing Tools shows its results for an editable text node in a panel. ([#160](https://github.com/honghaoz/ComposeUI/pull/160))
- On iOS, tvOS and visionOS, the text view of a text node that isn't editable doesn't scroll, as on macOS. ([#172](https://github.com/honghaoz/ComposeUI/pull/172))
- Fixed a text node sized to its text, such as with `fixedSize()`, wrapping its text when it has a horizontal inset. On macOS, `BaseTextView`'s intrinsic content size includes its inset. ([#184](https://github.com/honghaoz/ComposeUI/pull/184))
- `.byCharWrapping` in a `TextNode`, a `LabelNode` or a `BaseTextView` on TextKit 1 breaks every line between characters and keeps the line limit, as in `UILabel` and `NSTextField`. While its line break mode is `.byCharWrapping`, a `BaseTextView` uses its layout manager's delegate. ([#296](https://github.com/honghaoz/ComposeUI/pull/296))
- Fixed a render pass without an `onWillRender` handler dropping items after a change of the content size. ([#24](https://github.com/honghaoz/ComposeUI/pull/24))
- Fixed a stack that never finished its layout in release builds when a child has an infinite fixed size. Use `.flexible` to fill the space. ([#150](https://github.com/honghaoz/ComposeUI/pull/150))
- Changing the view or layer type of an item under the same id replaces its renderable instead of crashing. ([#179](https://github.com/honghaoz/ComposeUI/pull/179))
- A `ComposeView` released while its items animate out deallocates right away, without calling their `onRemove` blocks. ([#182](https://github.com/honghaoz/ComposeUI/pull/182))
- Fixed `CALayer.animate` crashing, losing the change or dropping the layer's transform for a geometry key path, such as `position.x`, on a view-backed layer on macOS. ([#63](https://github.com/honghaoz/ComposeUI/pull/63))
- On visionOS, views whose layers UIKit moves into a wrapper layer, such as labels and buttons, take frame changes without animating them, instead of drawing away from their frames after an animated refresh. ([#290](https://github.com/honghaoz/ComposeUI/pull/290))

### Performance

- Scrolling and refreshing labels and text are much faster and allocate far less. ([#132](https://github.com/honghaoz/ComposeUI/pull/132), [#160](https://github.com/honghaoz/ComposeUI/pull/160), [#162](https://github.com/honghaoz/ComposeUI/pull/162), [#163](https://github.com/honghaoz/ComposeUI/pull/163), [#164](https://github.com/honghaoz/ComposeUI/pull/164), [#165](https://github.com/honghaoz/ComposeUI/pull/165), [#166](https://github.com/honghaoz/ComposeUI/pull/166), [#172](https://github.com/honghaoz/ComposeUI/pull/172), [#173](https://github.com/honghaoz/ComposeUI/pull/173), [#183](https://github.com/honghaoz/ComposeUI/pull/183), [#208](https://github.com/honghaoz/ComposeUI/pull/208))
- On macOS, labels draw in a layer of their own and skip AppKit's display and layout passes. ([#191](https://github.com/honghaoz/ComposeUI/pull/191), [#195](https://github.com/honghaoz/ComposeUI/pull/195), [#196](https://github.com/honghaoz/ComposeUI/pull/196), [#206](https://github.com/honghaoz/ComposeUI/pull/206), [#233](https://github.com/honghaoz/ComposeUI/pull/233), [#235](https://github.com/honghaoz/ComposeUI/pull/235), [#236](https://github.com/honghaoz/ComposeUI/pull/236), [#238](https://github.com/honghaoz/ComposeUI/pull/238), [#263](https://github.com/honghaoz/ComposeUI/pull/263), [#265](https://github.com/honghaoz/ComposeUI/pull/265), [#266](https://github.com/honghaoz/ComposeUI/pull/266))
- Render passes are faster. A built-in node made in a layout keeps its render item until the content refreshes, so make a custom node's child nodes once and keep them across layouts. ([#148](https://github.com/honghaoz/ComposeUI/pull/148), [#151](https://github.com/honghaoz/ComposeUI/pull/151), [#152](https://github.com/honghaoz/ComposeUI/pull/152), [#155](https://github.com/honghaoz/ComposeUI/pull/155), [#189](https://github.com/honghaoz/ComposeUI/pull/189), [#190](https://github.com/honghaoz/ComposeUI/pull/190), [#203](https://github.com/honghaoz/ComposeUI/pull/203), [#205](https://github.com/honghaoz/ComposeUI/pull/205), [#245](https://github.com/honghaoz/ComposeUI/pull/245), [#247](https://github.com/honghaoz/ComposeUI/pull/247), [#257](https://github.com/honghaoz/ComposeUI/pull/257), [#269](https://github.com/honghaoz/ComposeUI/pull/269))
- Building content is faster. Return rows as `some ComposeNode` where possible, since an `any ComposeNode` row is copied out of its box. ([#134](https://github.com/honghaoz/ComposeUI/pull/134), [#153](https://github.com/honghaoz/ComposeUI/pull/153), [#154](https://github.com/honghaoz/ComposeUI/pull/154), [#157](https://github.com/honghaoz/ComposeUI/pull/157), [#214](https://github.com/honghaoz/ComposeUI/pull/214), [#216](https://github.com/honghaoz/ComposeUI/pull/216), [#219](https://github.com/honghaoz/ComposeUI/pull/219), [#221](https://github.com/honghaoz/ComposeUI/pull/221), [#226](https://github.com/honghaoz/ComposeUI/pull/226), [#231](https://github.com/honghaoz/ComposeUI/pull/231))
- Laying out content is faster. ([#128](https://github.com/honghaoz/ComposeUI/pull/128), [#131](https://github.com/honghaoz/ComposeUI/pull/131), [#138](https://github.com/honghaoz/ComposeUI/pull/138), [#141](https://github.com/honghaoz/ComposeUI/pull/141), [#142](https://github.com/honghaoz/ComposeUI/pull/142), [#161](https://github.com/honghaoz/ComposeUI/pull/161), [#210](https://github.com/honghaoz/ComposeUI/pull/210), [#218](https://github.com/honghaoz/ComposeUI/pull/218), [#222](https://github.com/honghaoz/ComposeUI/pull/222), [#243](https://github.com/honghaoz/ComposeUI/pull/243), [#244](https://github.com/honghaoz/ComposeUI/pull/244), [#245](https://github.com/honghaoz/ComposeUI/pull/245), [#252](https://github.com/honghaoz/ComposeUI/pull/252), [#253](https://github.com/honghaoz/ComposeUI/pull/253), [#261](https://github.com/honghaoz/ComposeUI/pull/261), [#262](https://github.com/honghaoz/ComposeUI/pull/262))
- Refreshing colors and themed content is faster on macOS, and layer animations start with fewer copies. ([#144](https://github.com/honghaoz/ComposeUI/pull/144), [#146](https://github.com/honghaoz/ComposeUI/pull/146), [#147](https://github.com/honghaoz/ComposeUI/pull/147), [#232](https://github.com/honghaoz/ComposeUI/pull/232))

## [0.0.5](https://github.com/honghaoz/ComposeUI/releases/tag/0.0.5) (2026-08-08)

### Breaking Changes

- `ViewNode` and `LayerNode` intrinsic size closures now receive only the proposed `CGSize`. Capture an external view or layer when its instance is needed for measurement.
- `ScrollViewType` now requires custom conformers to implement `clipsToBounds`.
- `ComposeView` behavior enums gained new cases, and render debug events now use `ComposeNodeId` and updated event names. Update exhaustive switches and debug handlers as needed.
- `RenderableTransition` contexts now expose `ComposeView`, and `CALayer.animate` value closures now receive the concrete layer type through `Self`.

### Changes

- Added `map(_:)` transforms to `ComposeNode`.
- Added layout and render lifecycle callbacks to `ComposeView`.
- Added renderable reuse APIs and a shared renderable pool.
- Added `zIndex(_:)` support and fixed view/layer ordering on AppKit.
- Added manual scroll, scroll indicator, and clipping behaviors.
- Improved rendering performance with stack culling, render item caching, pooled renderables, and text sizing caches.
- Improved SwiftUI sizing and safe area handling.
- Fixed transition cancellation and state restoration when renderables are removed or revived.
- Fixed text interaction, shadow clipping, and inner shadow fallback rendering.
- Other various improvements and bug fixes.

## [0.0.4](https://github.com/honghaoz/ComposeUI/releases/tag/0.0.4) (2026-01-04)

- Optimized text support.
- Optimized SwiftUI support.
- Added `clippingBehavior` to `ComposeView`.
- Added `ifLet` support for `ComposeNode`.
- Added `ComposeViewNode` to render nested compose content.
- Updated inner shadow layer/node to support "spread" effect.
- Added key equivalent support for button view/node.
- Exposed various CA layer animation APIs.
- Other various improvements and bug fixes.

## [0.0.3](https://github.com/honghaoz/ComposeUI/releases/tag/0.0.3) (2025-04-12)

- Added animation support
- Added drop shadow, inner shadow support
- Added `TextAreaNode`
- Added more theming support
- `ComposeView` now automatically refreshes on key window change
- Improved scroll behavior
- Improved layout performance
- Fixed various text view bugs

## [0.0.2](https://github.com/honghaoz/ComposeUI/releases/tag/0.0.2) (2025-03-23)

- Added theming support
- Added SwiftUI view support (`SwiftUIViewNode`)
- Added gesture recognizers support
- Added `Text` (`LabelNode`) support for AppKit
- Added `mapChildren` support for container nodes
- Added `width(_:, alignment:)`, `height(_:, alignment:)` and `alignment(_:)`
- Improved nested scroll views scrolling behavior for AppKit
- Improved performance by avoiding excessive renderable updates

## [0.0.1](https://github.com/honghaoz/ComposeUI/releases/tag/0.0.1) (2025-03-18)

- Initial release 🎉
