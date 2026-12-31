//
//  ComposeView+ResetForReuseTests.swift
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTiTest

@testable import ComposeUI

/// Tests that a nested `ComposeView` or `ButtonView` with a reuse id starts its next item without the content of the last.
class ComposeView_ResetForReuseTests: XCTestCase {

  func test_composeViewNode_nextItemStartsWithoutTheLastContent() throws {
    // given: a reusable nested view, whose content has an animation in progress
    let host = Host { id in
      ComposeViewNode {
        ViewNode<BaseView>(update: { view, _ in view.layer().opacity = 0.5 }).frame(width: 100, height: 50)
      }
      .id(id)
      .reuseId("nested")
    }
    let nested = try host.nestedView.unwrap()
    let oldContent = try XCTUnwrap(host.contentViews(of: nested).first)
    oldContent.layer().add(Self.makeAnimation(), forKey: "fade")

    // when: another item replaces it in an animated refresh
    host.id = "second"
    host.view.refresh(animated: true)

    // then: the nested view is reused, and shows new content without any animation
    expect(host.nestedView) === nested
    let newContent = try XCTUnwrap(host.contentViews(of: nested).first)
    expect(host.contentViews(of: nested).count) == 1
    expect(newContent) !== oldContent
    expect(newContent.layer().animationKeys() ?? []) == []
    expect(oldContent.superview) == nil
  }

  func test_composeViewNode_nextItemStartsAtTheTop() throws {
    // given: a reusable nested view that scrolled
    let host = Host { id in
      ComposeViewNode {
        ColorNode(.red).frame(width: 100, height: 500)
      }
      .fixedSize(width: true, height: false)
      .id(id)
      .reuseId("nested")
    }
    let nested = try host.nestedView.unwrap()
    nested.contentOffset = CGPoint(x: 0, y: 120)
    nested.layoutIfNeeded()
    expect(nested.contentOffset.y) == 120

    // when: another item replaces it
    host.id = "second"
    host.view.refresh(animated: false)

    // then: the nested view is reused, and shows the top of its content
    expect(host.nestedView) === nested
    expect(nested.contentOffset) == .zero
    expect(nested.contentSize.height) == 500
  }

  func test_composeViewNode_waitingViewReleasesItsContent() throws {
    // given: a reusable nested view, whose content captures an object
    weak var captured: NSObject?
    let host = Host { id in
      let object = NSObject()
      captured = object
      return ComposeViewNode {
        ViewNode<BaseView>(update: { _, _ in _ = object }).frame(width: 100, height: 50)
      }
      .id(id)
      .reuseId("nested")
    }
    expect(captured) != nil

    // when: the item leaves
    host.id = nil
    autoreleasepool { host.view.refresh(animated: false) }

    // then: the view waits in the pool, without the object
    expect(host.pool.count) == 1
    expect(captured) == nil
  }

  func test_buttonNode_nextItemStartsWithoutTheLastContent() throws {
    // given: a reusable button, whose content has an animation in progress
    let host = Host { id in
      ButtonNode(content: { _ in ViewNode<BaseView>().frame(width: 100, height: 50) }, onTap: {})
        .id(id)
        .reuseId("button")
    }
    let button = try host.nestedView.unwrap()
    let oldContent = try XCTUnwrap(host.contentViews(of: button).first)
    oldContent.layer().add(Self.makeAnimation(), forKey: "fade")

    // when: another item replaces it in an animated refresh
    host.id = "second"
    host.view.refresh(animated: true)

    // then: the button is reused, and shows new content without any animation
    expect(host.nestedView) === button
    let newContent = try XCTUnwrap(host.contentViews(of: button).first)
    expect(host.contentViews(of: button).count) == 1
    expect(newContent) !== oldContent
    expect(newContent.layer().animationKeys() ?? []) == []
  }

  func test_buttonNode_waitingButtonReleasesItsBlocks() throws {
    // given: a reusable button, whose content and tap blocks capture an object
    weak var captured: NSObject?
    let host = Host { id in
      let object = NSObject()
      captured = object
      return ButtonNode(content: { _ in
        _ = object
        return ColorNode(.red).frame(width: 100, height: 50)
      }, onTap: { _ = object })
        .onDoubleTap { _ = object }
        .id(id)
        .reuseId("button")
    }
    expect(captured) != nil

    // when: the button's item leaves
    host.id = nil
    autoreleasepool { host.view.refresh(animated: false) }

    // then: the button waits in the pool, without the object
    expect(host.pool.count) == 1
    expect(captured) == nil
  }

  func test_buttonNode_nextItemStartsWithoutTheLastViewsThatLeave() throws {
    // given: a reusable button, whose highlight leaves with a transition that the test completes
    var isHighlighted = true
    var complete: (() -> Void)?
    let transition = RenderableTransition(
      insert: nil,
      remove: RenderableTransition.RemoveTransition(animate: { _, _, completion in complete = completion })
    )
    let host = Host { id in
      ButtonNode(content: { _ in
        if isHighlighted {
          ViewNode<BaseView>()
            .frame(width: 100, height: 50)
            .transition(transition)
        } else {
          Spacer(width: 100, height: 50)
        }
      }, onTap: {})
        .id(id)
        .reuseId("button")
    }
    let button = try host.nestedView.unwrap()
    isHighlighted = false
    button.refresh(animated: true)
    expect(host.contentViews(of: button).count) == 1

    // when: another item replaces it during the transition
    host.id = "second"
    host.view.refresh(animated: false)

    // then: the button is reused, without the highlight
    expect(host.nestedView) === button
    expect(host.contentViews(of: button).count) == 0

    // when: the next item is highlighted, and the transition completes
    isHighlighted = true
    button.refresh(animated: false)
    try complete.unwrap()()

    // then: the highlight of the next item stays
    expect(host.contentViews(of: button).count) == 1
  }

  func test_viewsInTheContentWithAReuseId_areReused() throws {
    // given: a reusable button, whose content has a reusable view
    var madeCount = 0
    let pool = RenderablePool()
    let host = Host { id in
      ButtonNode(content: { _, view in
        view?.renderablePool = pool
        return ViewNode<BaseView>(make: { _ in
          madeCount += 1
          return BaseView()
        })
        .frame(width: 100, height: 20)
        .reuseId("icon")
      }, onTap: {})
        .id(id)
        .reuseId("button")
    }
    let button = try host.nestedView.unwrap()
    let content = try XCTUnwrap(host.contentViews(of: button).first)
    expect(madeCount) == 1

    // when: another item replaces it
    host.id = "second"
    host.view.refresh(animated: false)

    // then: the button and the view in it are reused
    expect(host.nestedView) === button
    expect(host.contentViews(of: button).first) === content
    expect(madeCount) == 1
  }

  #if canImport(AppKit)
  func test_buttonNode_waitingButtonReleasesItsKeyEquivalentBlock() throws {
    // given: a reusable button, whose key equivalent block captures an object
    weak var captured: NSObject?
    let host = Host { id in
      let object = NSObject()
      captured = object
      return ButtonNode(content: { _ in ColorNode(.red).frame(width: 100, height: 50) }, onTap: {})
        .shouldPerformKeyEquivalent { _ in
          _ = object
          return false
        }
        .id(id)
        .reuseId("button")
    }
    expect(captured) != nil

    // when: the button's item leaves
    host.id = nil
    autoreleasepool { host.view.refresh(animated: false) }

    // then: the button waits in the pool, without the object
    expect(host.pool.count) == 1
    expect(captured) == nil
  }
  #endif

  func test_insertTransition_endsWithTheItem() throws {
    // given: a reusable nested view, whose content has an insert transition that the test completes
    var complete: (() -> Void)?
    var insertedCount = 0
    let transition = RenderableTransition(
      insert: RenderableTransition.InsertTransition(animate: { _, _, completion in complete = completion }),
      remove: nil
    )
    let host = Host { id in
      ComposeViewNode {
        ViewNode<BaseView>()
          .frame(width: 100, height: 50)
          .transition(transition)
          .onInsert { _, _ in insertedCount += 1 }
      }
      .id(id)
      .reuseId("nested")
    }
    host.id = "second"
    host.view.refresh(animated: true)
    let completeInsert = try complete.unwrap()
    insertedCount = 0

    // when: the item leaves, and the transition completes
    host.id = nil
    host.view.refresh(animated: false)
    completeInsert()

    // then: the view that left isn't told that it was inserted
    expect(host.pool.count) == 1
    expect(insertedCount) == 0
  }

  func test_dynamicAnimationBehavior_doesNotKeepTheLastViews() throws {
    // given: a reusable nested view that always animates, whose content has a removal transition that doesn't complete
    let transition = RenderableTransition(insert: nil, remove: RenderableTransition.RemoveTransition(animate: { _, _, _ in }))
    let host = Host { id in
      ComposeViewNode {
        if id == "first" {
          ViewNode<BaseView>().frame(width: 100, height: 50).transition(transition)
        } else {
          Spacer(width: 100, height: 50)
        }
      }
      .id(id)
      .reuseId("nested")
    }
    let nested = try host.nestedView.unwrap()
    nested.animationBehavior = .dynamic { _, _ in true }
    expect(host.contentViews(of: nested).count) == 1

    // when: another item replaces it in an animated refresh
    host.id = "second"
    host.view.refresh(animated: true)

    // then: the nested view is reused, without the view of the last item
    expect(host.nestedView) === nested
    expect(host.contentViews(of: nested).count) == 0
  }

  func test_scrollIndicators_doNotFlashForTheNextItem() throws {
    // given: a view that counts its flashes, with content that overflows
    let view = FlashCountingComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    view.scrollIndicatorBehavior = .auto
    view.showsVerticalScrollIndicator = true
    view.setContent { ColorNode(.red).frame(width: 100, height: 500) }
    view.refresh(animated: false)
    let flashCount = view.flashCount

    // when: it's reset, and shows other content that overflows
    view.resetForReuse()
    view.setContent { ColorNode(.blue).frame(width: 100, height: 500) }
    view.refresh(animated: false)

    // then: the scroll indicators show without a flash
    expect(view.showsVerticalScrollIndicator) == true
    expect(view.flashCount) == flashCount
  }

  func test_renderHandlers_areReleasedWithoutACall() throws {
    // given: a reusable nested view with render handlers that capture an object
    var callCount = 0
    weak var captured: NSObject?
    let host = Host { id in
      ComposeViewNode {
        ColorNode(.red).frame(width: 100, height: 50)
      }
      .id(id)
      .onInsert { renderable, _ in
        let object = NSObject()
        captured = object
        (renderable.view as? ComposeView)?
          .onWillLayout { _, _ in
            _ = object
            callCount += 1
          }
          .onWillRender { _, _ in
            _ = object
            callCount += 1
          }
          .onDidRender { _, _ in
            _ = object
            callCount += 1
          }
      }
      .reuseId("nested")
    }
    expect(captured) != nil
    callCount = 0

    // when: the item leaves
    host.id = nil
    autoreleasepool { host.view.refresh(animated: false) }

    // then: the view waits in the pool without the handlers, which weren't called
    expect(host.pool.count) == 1
    expect(callCount) == 0
    expect(captured) == nil
  }

  func test_inPlace_doesNotRenderTheLastContentAgain() throws {
    // given: a nested view reused in place, which scrolled past its first view
    var insertedNames: [String] = []
    let host = Host { id in
      ComposeViewNode {
        VStack {
          ViewNode<BaseView>()
            .frame(width: 100, height: 50)
            .onInsert { _, _ in insertedNames.append(id) }
          Spacer(width: 100, height: 450)
        }
      }
      .fixedSize(width: true, height: false)
      .id(id)
      .reuseId("nested", inPlace: true)
    }
    let nested = try host.nestedView.unwrap()
    nested.contentOffset = CGPoint(x: 0, y: 300)
    nested.layoutIfNeeded()
    expect(host.contentViews(of: nested).count) == 0
    expect(insertedNames) == ["first"]

    // when: another item replaces it
    host.id = "second"
    host.view.refresh(animated: false)

    // then: the nested view is reused, and only renders the content of the next item, from its top
    expect(host.nestedView) === nested
    expect(nested.contentOffset) == .zero
    expect(insertedNames) == ["first", "second"]
  }

  func test_waitingView_doesNotRender() throws {
    // given: a reusable nested view that scrolled
    var renderCount = 0
    let host = Host { id in
      ComposeViewNode {
        ColorNode(.red).frame(width: 100, height: 500)
      }
      .fixedSize(width: true, height: false)
      .id(id)
      .reuseId("nested")
    }
    let nested = try host.nestedView.unwrap()
    nested.contentOffset = CGPoint(x: 0, y: 120)
    nested.layoutIfNeeded()

    // when: the item leaves, and the run loop runs
    host.id = nil
    host.view.refresh(animated: false)
    nested.onDidRender { _, _ in renderCount += 1 }
    wait(timeout: 0.05)

    // then: the waiting view renders nothing
    expect(host.pool.count) == 1
    expect(renderCount) == 0
  }

  func test_waitingView_doesNotRenderForABoundsChangeBeforeTheReset() throws {
    // given: a reusable nested view that a render handler scrolls, so that it renders again on the next run loop iteration
    let host = Host { id in
      ComposeViewNode {
        ColorNode(.red).frame(width: 100, height: 500)
      }
      .fixedSize(width: true, height: false)
      .id(id)
      .willInsert { renderable, _ in
        (renderable.view as? ComposeView)?.onDidRender { view, _ in view.contentOffset = CGPoint(x: 0, y: 50) }
      }
      .reuseId("nested")
    }
    let nested = try host.nestedView.unwrap()
    expect(nested.contentOffset.y) == 50

    // when: the item leaves before the next run loop iteration, and the run loop runs
    host.id = nil
    host.view.refresh(animated: false)
    var renderCount = 0
    nested.onDidRender { _, _ in renderCount += 1 }
    wait(timeout: 0.05)

    // then: the waiting view renders nothing, so its content size stays
    expect(host.pool.count) == 1
    expect(renderCount) == 0
    expect(nested.contentSize.height) == 500
  }

  func test_viewWithoutASize_doesNotRenderForItsInsets() {
    // given: a view that rendered, then was reset
    let view = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    view.setContent { ColorNode(.red).frame(width: 100, height: 500) }
    view.refresh(animated: false)
    view.resetForReuse()

    // when: it has no size, and its insets change
    var renderCount = 0
    view.onDidRender { _, _ in renderCount += 1 }
    view.frame = .zero
    view.contentInset.left = 10
    view.contentOffset = .zero
    view.setNeedsLayout()
    view.layoutIfNeeded()

    // then: it renders nothing, as a new view
    expect(renderCount) == 0
  }

  func test_refreshInARemovalBlock_doesNotBringTheLastContentBack() throws {
    // given: a reusable button, whose content refreshes the button when it leaves
    var nestedView: ComposeView?
    let host = Host { id in
      ButtonNode(content: { _ in
        ViewNode<BaseView>()
          .frame(width: 100, height: 50)
          .onRemove { _, _ in nestedView?.refresh(animated: false) }
      }, onTap: {})
        .id(id)
        .reuseId("button")
    }
    let button = try host.nestedView.unwrap()
    nestedView = button

    // when: the item leaves, and the run loop runs
    host.id = nil
    host.view.refresh(animated: false)
    wait(timeout: 0.05)

    // then: the button waits in the pool without its content
    expect(host.pool.count) == 1
    expect(host.contentViews(of: button).count) == 0
  }

  func test_removalTransition_clearsTheContentAsItCompletes() throws {
    // given: a reusable nested view with a removal transition that the test completes
    var complete: (() -> Void)?
    let transition = RenderableTransition(
      insert: nil,
      remove: RenderableTransition.RemoveTransition(animate: { _, _, completion in complete = completion })
    )
    let host = Host { id in
      ComposeViewNode {
        ViewNode<BaseView>().frame(width: 100, height: 50)
      }
      .id(id)
      .transition(transition)
      .reuseId("nested")
    }
    let nested = try host.nestedView.unwrap()

    // when: the item leaves
    host.id = nil
    host.view.refresh(animated: true)

    // then: the leaving view keeps its content
    expect(host.contentViews(of: nested).count) == 1
    expect(host.pool.count) == 0

    // when: the transition completes
    try complete.unwrap()()

    // then: the view waits without its content
    expect(host.contentViews(of: nested).count) == 0
    expect(host.pool.count) == 1
  }

  func test_withoutAReuseId_keepsTheContent() throws {
    // given: a nested view without a reuse id
    let host = Host { id in
      ComposeViewNode {
        ViewNode<BaseView>().frame(width: 100, height: 50)
      }
      .id(id)
    }
    let nested = try host.nestedView.unwrap()

    // when: the item leaves
    host.id = nil
    host.view.refresh(animated: false)

    // then: nothing is rendered for a view that isn't used again
    expect(host.contentViews(of: nested).count) == 1
    expect(host.pool.count) == 0
  }

  // MARK: - Helpers

  /// A compose view with one item, which `id` identifies, or no item without it.
  private final class Host {

    var id: String? = "first"
    let pool = RenderablePool()
    let view = ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    private(set) weak var nestedView: ComposeView?

    init(makeNode: @escaping (String) -> some ComposeNode) {
      view.renderablePool = pool
      view.setContent { [weak self] in
        if let id = self?.id {
          makeNode(id).onUpdate { renderable, _ in self?.nestedView = renderable.view as? ComposeView }
        }
      }
      view.refresh(animated: false)
      (nestedView as? ButtonView)?.layoutIfNeeded()
    }

    /// The views that the nested view's content shows.
    func contentViews(of nestedView: ComposeView) -> [View] {
      nestedView.contentContainerView.subviews.filter { $0 is BaseView && !$0.isHidden }
    }
  }

  private static func makeAnimation() -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0
    animation.toValue = 1
    animation.duration = 60
    return animation
  }
}

/// A compose view that counts how often its scroll indicators flash.
private final class FlashCountingComposeView: ComposeView {

  private(set) var flashCount = 0

  #if canImport(AppKit)
  override func flashScrollers() {
    flashCount += 1
    super.flashScrollers()
  }
  #endif
  #if canImport(UIKit)
  override func flashScrollIndicators() {
    flashCount += 1
    super.flashScrollIndicators()
  }
  #endif
}
