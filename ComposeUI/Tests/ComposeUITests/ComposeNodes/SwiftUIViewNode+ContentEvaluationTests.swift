//
//  SwiftUIViewNode+ContentEvaluationTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/11/26.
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

import SwiftUI

import ChouTiTest

@testable import ComposeUI

class SwiftUIViewNode_ContentEvaluationTests: XCTestCase {

  func test_dynamic_preconstructedNode_reusesContentUntilRefresh() throws {
    // given: a preconstructed node whose content has a captured intrinsic width
    var width: CGFloat = 80
    var providerCalls = 0
    let node = SwiftUIViewNode {
      providerCalls += 1
      return SwiftUI.Color.red.frame(width: width, height: 50)
    }
    .fixedSize(width: true, height: false)
    var renderedView: MutableSwiftUIHostingView?
    let contentView = ComposeView {
      node.onUpdate { renderable, _ in
        renderedView = renderable.view as? MutableSwiftUIHostingView
      }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)

    // when: mounting the node
    contentView.refresh(animated: false)
    let view = try renderedView.unwrap()

    // then: measurement and rendering share the first resolved content
    expect(view.bounds.size) == CGSize(width: 80, height: 100)
    expect(view.content.sizeThatFits(contentView.bounds.size)) == CGSize(width: 80, height: 50)
    expect(providerCalls) == 1

    // when: external content changes and the container resizes
    width = 140
    contentView.frame.size = CGSize(width: 200, height: 150)
    contentView.setNeedsLayout()
    contentView.layoutIfNeeded()

    // then: the frame changes without replacing the supplied content
    expect(renderedView) === view
    expect(view.bounds.size) == CGSize(width: 80, height: 150)
    expect(view.content.sizeThatFits(contentView.bounds.size)) == CGSize(width: 80, height: 50)
    expect(providerCalls) == 1

    // when: refreshing with the same preconstructed node
    contentView.refresh(animated: false)

    // then: refresh reevaluates the provider before measuring and updating the same host
    expect(renderedView) === view
    expect(view.bounds.size) == CGSize(width: 140, height: 150)
    expect(view.content.sizeThatFits(contentView.bounds.size)) == CGSize(width: 140, height: 50)
    expect(providerCalls) == 2
  }

  func test_dynamic_flexibleContent_isLazyUntilInsertionAndRefresh() throws {
    // given: a preconstructed flexible node whose provider reads changing data
    var suppliedWidth: CGFloat = 80
    var providerCalls = 0
    let node = SwiftUIViewNode {
      providerCalls += 1
      return SwiftUI.Color.red.frame(width: suppliedWidth, height: 50)
    }
    var renderedView: MutableSwiftUIHostingView?
    let contentView = ComposeView {
      VStack {
        Spacer(height: 150)
        node.frame(width: .flexible, height: 100)
          .onInsert { renderable, _ in
            renderedView = renderable.view as? MutableSwiftUIHostingView
          }
        Spacer(height: 150)
      }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)

    // then: constructing the node does not evaluate the provider
    expect(providerCalls) == 0

    // when: offscreen layout and fresh measurement need no intrinsic content size
    contentView.refresh(animated: false)
    let measuredSize = contentView.sizeThatFits(CGSize(width: 120, height: 100))

    // then: no SwiftUI content is constructed for the offscreen node
    expect(providerCalls) == 0
    expect(renderedView) == nil
    expect(measuredSize) == CGSize(width: 120, height: 400)

    // when: the node first becomes visible after external data changes
    suppliedWidth = 90
    contentView.contentOffset = CGPoint(x: 0, y: 150)
    contentView.layoutIfNeeded()

    // then: insertion evaluates the current provider exactly once
    let view = try renderedView.unwrap()
    expect(view.content.sizeThatFits(view.bounds.size)) == CGSize(width: 90, height: 50)
    expect(providerCalls) == 1

    // when: data changes and bounds changes reuse the node
    suppliedWidth = 110
    contentView.frame.size.width = 160
    contentView.setNeedsLayout()
    contentView.layoutIfNeeded()
    contentView.contentOffset = CGPoint(x: 0, y: 160)
    contentView.layoutIfNeeded()

    // then: resizing and scrolling keep the resolved value
    expect(view.bounds.size) == CGSize(width: 160, height: 100)
    expect(view.content.sizeThatFits(view.bounds.size)) == CGSize(width: 90, height: 50)
    expect(providerCalls) == 1

    // when: the same node is removed and inserted again before a refresh
    contentView.contentOffset = .zero
    contentView.layoutIfNeeded()
    expect(view.superview) == nil
    renderedView = nil
    contentView.contentOffset = CGPoint(x: 0, y: 150)
    contentView.layoutIfNeeded()

    // then: the new host receives the existing resolved content
    let reinsertedView = try renderedView.unwrap()
    expect(reinsertedView.content.sizeThatFits(reinsertedView.bounds.size)) == CGSize(width: 90, height: 50)
    expect(providerCalls) == 1

    // when: the visible node is explicitly refreshed without changing its frame
    contentView.refresh(animated: false)

    // then: the provider is reevaluated for the new refresh
    expect(reinsertedView.content.sizeThatFits(reinsertedView.bounds.size)) == CGSize(width: 110, height: 50)
    expect(providerCalls) == 2
  }

  func test_dynamic_rebuiltNode_refreshUpdatesMeasuredAndHostedContent() throws {
    // given: a builder that constructs a node from the current content size
    var suppliedSize = CGSize(width: 80, height: 50)
    var providerCalls = 0
    var renderedView: MutableSwiftUIHostingView?
    let contentView = ComposeView {
      SwiftUIViewNode {
        providerCalls += 1
        return SwiftUI.Color.red.frame(width: suppliedSize.width, height: suppliedSize.height)
      }
      .fixedSize()
      .onUpdate { renderable, _ in
        renderedView = renderable.view as? MutableSwiftUIHostingView
      }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 200, height: 200)
    contentView.refresh(animated: false)
    let view = try renderedView.unwrap()

    // when: external content changes and the container resizes
    suppliedSize = CGSize(width: 140, height: 70)
    contentView.frame.size = CGSize(width: 250, height: 250)
    contentView.setNeedsLayout()
    contentView.layoutIfNeeded()

    // then: resizing reuses both the measured and hosted content
    expect(renderedView) === view
    expect(view.bounds.size) == CGSize(width: 80, height: 50)
    expect(view.content.sizeThatFits(contentView.bounds.size)) == CGSize(width: 80, height: 50)
    expect(providerCalls) == 1

    // when: refreshing constructs a new node
    contentView.refresh(animated: false)

    // then: the reused host and its layout receive the new supplied value
    expect(renderedView) === view
    expect(view.bounds.size) == suppliedSize
    expect(view.content.sizeThatFits(contentView.bounds.size)) == suppliedSize
    expect(providerCalls) == 2
  }

  func test_dynamic_offscreenIntrinsicContent_isResolvedDuringMeasurement() throws {
    // given: an offscreen node whose intrinsic size requires its content
    var suppliedSize = CGSize(width: 80, height: 50)
    var providerCalls = 0
    let node = SwiftUIViewNode {
      providerCalls += 1
      return SwiftUI.Color.red.frame(width: suppliedSize.width, height: suppliedSize.height)
    }
    .fixedSize()
    var renderedView: MutableSwiftUIHostingView?
    let contentView = ComposeView {
      VStack {
        Spacer(width: 0, height: 100)
        node.onInsert { renderable, _ in
          renderedView = renderable.view as? MutableSwiftUIHostingView
        }
      }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)

    // then: construction defers the provider
    expect(providerCalls) == 0
    expect(renderedView) == nil

    // when: external content changes before the offscreen layout
    suppliedSize = CGSize(width: 140, height: 70)
    contentView.refresh(animated: false)

    // then: the offscreen node remains unmounted
    expect(renderedView) == nil
    expect(providerCalls) == 1

    // when: scrolling reveals the node after its external data changes again
    suppliedSize = CGSize(width: 160, height: 90)
    contentView.contentOffset = CGPoint(x: 0, y: 100)
    contentView.layoutIfNeeded()

    // then: late insertion mounts the same content that determined its intrinsic size
    let view = try renderedView.unwrap()
    expect(view.bounds.size) == CGSize(width: 140, height: 70)
    expect(view.content.sizeThatFits(contentView.bounds.size)) == CGSize(width: 140, height: 70)
    expect(providerCalls) == 1
  }

  func test_dynamic_layout_repeatedProposals_reuseResolvedContent() {
    // given: all fixed and flexible sizing combinations laid out with one context
    let proposals = [CGSize(width: 20, height: 10), CGSize(width: 400, height: 300), .zero, CGSize(width: 20, height: 10)]
    for (fixedWidth, fixedHeight) in [(true, true), (true, false), (false, true), (false, false)] {
      var suppliedSize = CGSize(width: 80, height: 50)
      var node = SwiftUIViewNode {
        SwiftUI.Color.red.frame(width: suppliedSize.width, height: suppliedSize.height)
      }
      .fixedSize(width: fixedWidth, height: fixedHeight)
      let context = ComposeNodeLayoutContext(scaleFactor: 1)

      for proposal in proposals {
        // when: laying out the same node at small, large, zero, and repeated sizes with the same context
        let sizing = node.layout(containerSize: proposal, context: context)

        // then: intrinsic dimensions reuse the first resolved content and flexible dimensions use the proposal
        expect(node.size) == CGSize(width: fixedWidth ? 80 : proposal.width, height: fixedHeight ? 50 : proposal.height)
        expect(sizing) == ComposeNodeSizing(width: fixedWidth ? .fixed(80) : .flexible, height: fixedHeight ? .fixed(50) : .flexible)
        suppliedSize = CGSize(width: 140, height: 70)
      }
    }
  }

  func test_dynamic_layout_newContext_resolvesContentAgain() {
    // given: intrinsic content whose external data changes between layouts
    var suppliedSize = CGSize(width: 80, height: 50)
    var providerCalls = 0
    var node = SwiftUIViewNode {
      providerCalls += 1
      return SwiftUI.Color.red.frame(width: suppliedSize.width, height: suppliedSize.height)
    }
    .fixedSize()
    let proposal = CGSize(width: 400, height: 300)

    // when: laying out with a new context after the data changes
    _ = node.layout(containerSize: proposal, context: ComposeNodeLayoutContext(scaleFactor: 1))
    suppliedSize = CGSize(width: 140, height: 70)
    _ = node.layout(containerSize: proposal, context: ComposeNodeLayoutContext(scaleFactor: 1))

    // then: each context starts a new content evaluation, so the node measures the latest content
    expect(node.size) == CGSize(width: 140, height: 70)
    expect(providerCalls) == 2
  }

  func test_dynamic_layout_flexibleContent_usesCurrentProposal() {
    // given: flexible SwiftUI content in every sizing combination
    let proposals = [CGSize(width: 20, height: 10), CGSize(width: 400, height: 300), .zero, CGSize(width: 20, height: 10)]
    for (fixedWidth, fixedHeight) in [(true, true), (true, false), (false, true), (false, false)] {
      var node = SwiftUIViewNode { SwiftUI.Color.red }
        .fixedSize(width: fixedWidth, height: fixedHeight)

      for proposal in proposals {
        // when: laying out the same content with a new proposal
        let sizing = node.layout(containerSize: proposal, context: ComposeNodeLayoutContext(scaleFactor: 1))

        // then: measurement reflects the current proposal instead of a previous layout
        expect(node.size) == proposal
        expect(sizing) == ComposeNodeSizing(width: fixedWidth ? .fixed(proposal.width) : .flexible, height: fixedHeight ? .fixed(proposal.height) : .flexible)
      }
    }
  }

  func test_dynamic_measurement_doesNotReplaceMountedContent() throws {
    // given: a preconstructed node with mounted intrinsic content
    var width: CGFloat = 80
    var providerCalls = 0
    let node = SwiftUIViewNode {
      providerCalls += 1
      return SwiftUI.Color.red.frame(width: width, height: 300)
    }.fixedSize()
    var renderedView: MutableSwiftUIHostingView?
    let contentView = ComposeView {
      node.onInsert { renderable, _ in
        renderedView = renderable.view as? MutableSwiftUIHostingView
      }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    contentView.refresh(animated: false)
    let view = try renderedView.unwrap()

    // when: measuring fresh content after external data changes
    width = 140
    let measuredSize = contentView.sizeThatFits(CGSize(width: 240, height: 100))
    contentView.contentOffset = CGPoint(x: 0, y: 20)
    contentView.layoutIfNeeded()
    contentView.frame.size.width = 240
    contentView.setNeedsLayout()
    contentView.layoutIfNeeded()

    // then: measurement sees fresh data without changing the mounted layout or supplied value
    expect(measuredSize) == CGSize(width: 140, height: 300)
    expect(view.bounds.size) == CGSize(width: 80, height: 300)
    expect(view.content.sizeThatFits(view.bounds.size)) == CGSize(width: 80, height: 300)
    expect(providerCalls) == 2

    // when: another measurement runs while a content refresh is pending
    width = 160
    contentView.setNeedsRefresh(animated: false)
    let pendingSize = contentView.sizeThatFits(CGSize(width: 260, height: 100))

    // then: measurement does not consume the pending refresh or change the mounted value
    expect(pendingSize) == CGSize(width: 160, height: 300)
    expect(view.bounds.size) == CGSize(width: 80, height: 300)
    expect(view.content.sizeThatFits(view.bounds.size)) == CGSize(width: 80, height: 300)
    expect(providerCalls) == 3

    // when: layout performs the pending refresh
    contentView.setNeedsLayout()
    contentView.layoutIfNeeded()

    // then: refresh resolves its own value for both measurement and rendering
    expect(view.bounds.size) == CGSize(width: 160, height: 300)
    expect(view.content.sizeThatFits(view.bounds.size)) == CGSize(width: 160, height: 300)
    expect(providerCalls) == 4
  }

  func test_dynamic_preconstructedNode_resolvesIndependentlyForEachHost() throws {
    // given: one preconstructed node supplied to two independent hosts
    var width: CGFloat = 80
    var providerCalls = 0
    let node = SwiftUIViewNode {
      providerCalls += 1
      return SwiftUI.Color.red.frame(width: width, height: 300)
    }.fixedSize()
    var firstView: MutableSwiftUIHostingView?
    var secondView: MutableSwiftUIHostingView?
    let first = ComposeView {
      node.onInsert { renderable, _ in
        firstView = renderable.view as? MutableSwiftUIHostingView
      }
    }
    let second = ComposeView {
      node.onInsert { renderable, _ in
        secondView = renderable.view as? MutableSwiftUIHostingView
      }
    }
    first.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    second.frame = first.frame

    // when: the hosts are refreshed with different external data
    first.refresh(animated: false)
    width = 140
    second.refresh(animated: false)
    let firstHost = try firstView.unwrap()
    let secondHost = try secondView.unwrap()

    // then: each host measures and renders its own resolved content
    expect(firstHost.bounds.width) == 80
    expect(firstHost.content.sizeThatFits(firstHost.bounds.size)) == CGSize(width: 80, height: 300)
    expect(secondHost.bounds.width) == 140
    expect(secondHost.content.sizeThatFits(secondHost.bounds.size)) == CGSize(width: 140, height: 300)
    expect(providerCalls) == 2

    // when: the first host resizes and scrolls after the second host's refresh
    first.frame.size.width = 240
    first.setNeedsLayout()
    first.layoutIfNeeded()
    first.contentOffset = CGPoint(x: 0, y: 20)
    first.layoutIfNeeded()

    // then: another host's evaluation does not invalidate the first host's value
    expect(firstHost.bounds.width) == 80
    expect(firstHost.content.sizeThatFits(firstHost.bounds.size)) == CGSize(width: 80, height: 300)
    expect(providerCalls) == 2

    // when: only the first host is explicitly refreshed
    width = 160
    first.refresh(animated: false)

    // then: only that host receives the new content
    expect(firstHost.bounds.width) == 160
    expect(firstHost.content.sizeThatFits(firstHost.bounds.size)) == CGSize(width: 160, height: 300)
    expect(secondHost.bounds.width) == 140
    expect(secondHost.content.sizeThatFits(secondHost.bounds.size)) == CGSize(width: 140, height: 300)
    expect(providerCalls) == 3
  }

  func test_dynamic_unlaidOutNode_assertsWithoutEvaluatingContent() {
    // given: a lazy node that has not been laid out and a test assertion failure handler
    var providerCalls = 0
    let node = SwiftUIViewNode {
      providerCalls += 1
      return SwiftUI.Color.red
    }

    var assertionCount = 0
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      expect(message) == "render(visibleBounds:into:) is called before layout(containerSize:context:)."
      assertionCount += 1
    }

    // when: requesting renderable items before layout
    let items = node.renderableItems(in: CGRect(x: 0, y: 0, width: 100, height: 100))

    // then: the assertion is triggered and no renderable or content value is created
    expect(items.isEmpty) == true
    expect(assertionCount) == 1
    expect(providerCalls) == 0

    Assert.resetTestAssertionFailureHandler()
  }

  func test_dynamic_layoutContext_replacesValueWithoutChangingEarlierItems() throws {
    // given: a measured node and a render item using its standalone content
    var width: CGFloat = 80
    var providerCalls = 0
    var node = SwiftUIViewNode {
      providerCalls += 1
      return SwiftUI.Color.red.frame(width: width, height: 50)
    }.fixedSize()
    let proposal = CGSize(width: 200, height: 100)
    let standalone = ComposeNodeLayoutContext(scaleFactor: 1)
    _ = node.layout(containerSize: proposal, context: standalone)
    let firstItem = try node.renderableItems(in: CGRect(origin: .zero, size: proposal)).first.unwrap()

    // when: the same mutable node is measured in a new content context
    width = 140
    let refreshed = ComposeNodeLayoutContext(scaleFactor: 1, contentEvaluation: ContentEvaluation())
    _ = node.layout(containerSize: proposal, context: refreshed)
    let secondItem = try node.renderableItems(in: CGRect(origin: .zero, size: proposal)).first.unwrap()
    let firstRenderable = firstItem.make(RenderableMakeContext(initialFrame: firstItem.frame, contentView: nil))
    let secondRenderable = secondItem.make(RenderableMakeContext(initialFrame: secondItem.frame, contentView: nil))
    firstItem.update(firstRenderable, RenderableUpdateContext(updateType: .insert, oldFrame: .zero, newFrame: firstItem.frame, previousRenderBounds: .zero, renderBounds: .zero, animationTiming: nil, contentView: nil, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision.disabled))
    secondItem.update(secondRenderable, RenderableUpdateContext(updateType: .insert, oldFrame: .zero, newFrame: secondItem.frame, previousRenderBounds: .zero, renderBounds: .zero, animationTiming: nil, contentView: nil, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision.disabled))
    let firstHost = try (firstRenderable.view as? MutableSwiftUIHostingView).unwrap()
    let secondHost = try (secondRenderable.view as? MutableSwiftUIHostingView).unwrap()

    // then: each item keeps the content that determined its own frame
    expect(firstHost.bounds.size) == CGSize(width: 80, height: 50)
    expect(firstHost.content.sizeThatFits(proposal)) == CGSize(width: 80, height: 50)
    expect(secondHost.bounds.size) == CGSize(width: 140, height: 50)
    expect(secondHost.content.sizeThatFits(proposal)) == CGSize(width: 140, height: 50)
    expect(providerCalls) == 2

    // when: another proposal uses the same content context
    width = 160
    _ = node.layout(containerSize: CGSize(width: 240, height: 100), context: refreshed)

    // then: bounds changes keep that context's resolved value
    expect(node.size) == CGSize(width: 140, height: 50)
    expect(providerCalls) == 2

    // when: direct standalone layout resumes with the earlier context
    _ = node.layout(containerSize: proposal, context: standalone)

    // then: the node returns to that context's resolved content without evaluating again or changing either item
    expect(node.size) == CGSize(width: 80, height: 50)
    expect(firstHost.content.sizeThatFits(proposal)) == CGSize(width: 80, height: 50)
    expect(secondHost.content.sizeThatFits(proposal)) == CGSize(width: 140, height: 50)
    expect(providerCalls) == 2
  }

  func test_dynamic_nestedInsertion_reusesParentMeasuredContent() throws {
    // given: intrinsic content that changes after parent measurement but before the nested view renders
    var width: CGFloat = 80
    var providerCalls = 0
    var innerHost: MutableSwiftUIHostingView?
    var nestedView: ComposeView?
    let contentView = ComposeView {
      ComposeViewNode {
        SwiftUIViewNode {
          providerCalls += 1
          return SwiftUI.Color.red.frame(width: width, height: 50)
        }
        .fixedSize()
        .onInsert { renderable, _ in
          innerHost = renderable.view as? MutableSwiftUIHostingView
        }
      }
      .onUpdate { renderable, _ in
        nestedView = renderable.view as? ComposeView
        width = 140
      }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 200, height: 100)

    // when: the parent inserts the nested view, which renders within the parent's render pass
    contentView.refresh(animated: false)
    let view = try innerHost.unwrap()

    // then: the nested host renders the value used to measure its parent's frame
    expect(nestedView?.visibleSize) == CGSize(width: 80, height: 50)
    expect(view.content.sizeThatFits(view.bounds.size)) == CGSize(width: 80, height: 50)
    expect(providerCalls) == 1

    // when: the nested view independently requests a refresh after receiving its content
    let child = try nestedView.unwrap()
    child.refresh(animated: false)

    // then: the child's refresh resolves a new value without requiring a new node
    expect(view.content.sizeThatFits(view.bounds.size)) == CGSize(width: 140, height: 50)
    expect(providerCalls) == 2
  }

  func test_dynamic_nestedUpdate_usesPassEvaluationInsteadOfHostState() throws {
    for updateType in [RenderableUpdateType.insert, .refresh] {
      // given: nested content already measured for a pass whose host has since refreshed
      var width: CGFloat = 80
      var providerCalls = 0
      var innerHost: MutableSwiftUIHostingView?
      var node = ComposeViewNode {
        SwiftUIViewNode {
          providerCalls += 1
          return SwiftUI.Color.red.frame(width: width, height: 50)
        }
        .fixedSize()
        .onUpdate { renderable, _ in
          innerHost = renderable.view as? MutableSwiftUIHostingView
        }
      }
      let evaluation = ContentEvaluation()
      let proposal = CGSize(width: 200, height: 100)
      _ = node.layout(containerSize: proposal, context: ComposeNodeLayoutContext(scaleFactor: 1, contentEvaluation: evaluation))
      let item = try unwrap(node.renderableItems(in: CGRect(origin: .zero, size: proposal)).first)
      let parent = ComposeView { ColorNode(.blue) }
      parent.frame = CGRect(origin: .zero, size: proposal)
      width = 140
      parent.refresh(animated: false)
      let renderable = item.make(RenderableMakeContext(initialFrame: item.frame, contentView: parent))
      let child = try unwrap(renderable.view as? ComposeView)

      // when: the original pass supplies its content to the nested view after the parent's state changed
      item.update(renderable, RenderableUpdateContext(updateType: updateType, oldFrame: .zero, newFrame: item.frame, previousRenderBounds: .zero, renderBounds: .zero, animationTiming: nil, contentView: parent, contentEvaluation: evaluation, animationDecision: ComposeView.AnimationDecision.disabled))
      child.setNeedsLayout()
      child.layoutIfNeeded()

      // then: the child uses the value measured by the pass rather than evaluating against the new host state
      let host = try unwrap(innerHost)
      expect(child.visibleSize) == CGSize(width: 80, height: 50)
      expect(host.content.sizeThatFits(host.bounds.size)) == CGSize(width: 80, height: 50)
      expect(providerCalls) == 1
    }
  }

  func test_dynamic_publicSetContent_replacesInheritedContentWithNewEvaluation() throws {
    // given: measured content displayed with its parent's evaluation
    var width: CGFloat = 80
    let evaluation = ContentEvaluation()
    var renderedView: MutableSwiftUIHostingView?
    var node = SwiftUIViewNode {
      SwiftUI.Color.red.frame(width: width, height: 50)
    }
    .fixedSize()
    .onUpdate { renderable, _ in
      renderedView = renderable.view as? MutableSwiftUIHostingView
    }
    _ = node.layout(containerSize: CGSize(width: 200, height: 100), context: ComposeNodeLayoutContext(scaleFactor: 1, contentEvaluation: evaluation))
    let contentView = ComposeView()
    contentView.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    contentView.setPreparedContent(node, contentEvaluation: evaluation, animationDecision: ComposeView.AnimationDecision.disabled)
    let view = try renderedView.unwrap()
    expect(view.bounds.size) == CGSize(width: 80, height: 50)

    // when: the application replaces the inherited content through the public API after its data changes
    width = 140
    contentView.setContent { node }
    contentView.setNeedsLayout()
    contentView.layoutIfNeeded()

    // then: the application refresh reuses the host but evaluates the content anew instead of reusing the inherited value
    expect(renderedView) === view
    expect(view.bounds.size) == CGSize(width: 140, height: 50)
    expect(view.content.sizeThatFits(view.bounds.size)) == CGSize(width: 140, height: 50)
  }

  func test_refreshOwnedCache_releasesProviderWhenHostIsReleased() {
    // given: a provider retained by an intrinsic node and the host's refresh cache
    weak var weakProbe: NSObject?
    weak var weakHost: ComposeView?
    autoreleasepool {
      let probe = NSObject()
      weakProbe = probe
      let node = SwiftUIViewNode { [probe] in
        _ = probe
        return SwiftUI.Color.red.frame(width: 80, height: 50)
      }.fixedSize()
      let contentView = ComposeView { node }
      weakHost = contentView
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)

      // when: the host resolves content, renders, and leaves scope
      contentView.refresh(animated: false)
    }

    // then: the host, content evaluation, provider, and cached item do not form a retain cycle
    expect(weakHost).toEventually(beNil())
    expect(weakProbe).toEventually(beNil())
  }

  func test_nestedContent_releasesProviderWhenHostIsReleased() {
    // given: a provider retained by a SwiftUI node in the content of a nested compose view
    weak var weakProbe: NSObject?
    weak var weakHost: ComposeView?
    autoreleasepool {
      let probe = NSObject()
      weakProbe = probe
      let contentView = ComposeView {
        ComposeViewNode {
          SwiftUIViewNode { [probe] in
            _ = probe
            return SwiftUI.Color.red.frame(width: 80, height: 50)
          }.fixedSize()
        }
      }
      weakHost = contentView
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)

      // when: the host renders, and leaves scope
      contentView.refresh(animated: false)
    }

    // then: the host's cached items don't keep the nested content, which keeps the provider
    expect(weakHost).toEventually(beNil())
    expect(weakProbe).toEventually(beNil())
  }

  func test_nestedContentInAReferenceTypeNode_releasesProviderWhenHostIsReleased() {
    // given: a provider retained by a SwiftUI node in a reference-type node, in the content of a nested compose view,
    // whose captured content shares the node that its layout changes
    weak var weakProbe: NSObject?
    weak var weakHost: ComposeView?
    autoreleasepool {
      let probe = NSObject()
      weakProbe = probe
      let contentView = ComposeView {
        ComposeViewNode {
          ReferenceNode(
            SwiftUIViewNode { [probe] in
              _ = probe
              return SwiftUI.Color.red.frame(width: 80, height: 50)
            }.fixedSize()
          )
        }
      }
      weakHost = contentView
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)

      // when: the host renders, and leaves scope
      contentView.refresh(animated: false)
    }

    // then: the host's cached items don't keep the nested content alive, though the captured content shares the node
    expect(weakHost).toEventually(beNil())
    expect(weakProbe).toEventually(beNil())
  }

  func test_measuredAndDroppedNodes_releaseTheirContentAfterRefresh() {
    // given: a node that measures many SwiftUI rows, each of which captures an object, and keeps none of them
    let probes = Probes()
    var measuredHeight: CGFloat = 0
    let contentView = ComposeView {
      MeasuringNode { containerSize, context in
        measuredHeight = 0
        for _ in 0 ..< 1000 {
          var row = SwiftUIViewNode { [probe = probes.make()] in
            _ = probe
            return SwiftUI.Color.red.frame(width: 80, height: 50)
          }
          .fixedSize()
          _ = row.layout(containerSize: containerSize, context: context)
          measuredHeight += row.size.height
        }
      }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)

    // when: refreshing the view
    contentView.refresh(animated: false)

    // then: the rows were measured, and nothing keeps their content until the next refresh
    expect(measuredHeight) == 50000
    expect(probes.aliveCount) == 0
  }

  func test_measuredAndDroppedContainers_releaseTheirContentAfterRefresh() {
    // given: a node that measures SwiftUI content in a nested compose view and in a button, and keeps neither
    let probes = Probes()
    var measuredSizes: [CGSize] = []
    let contentView = ComposeView {
      MeasuringNode { containerSize, context in
        var nestedView = ComposeViewNode {
          SwiftUIViewNode { [probe = probes.make()] in
            _ = probe
            return SwiftUI.Color.red.frame(width: 80, height: 50)
          }
          .fixedSize()
        }
        _ = nestedView.layout(containerSize: containerSize, context: context)

        var button = ButtonNode { [probe = probes.make()] _ in
          SwiftUIViewNode {
            _ = probe
            return SwiftUI.Color.red.frame(width: 60, height: 40)
          }
          .fixedSize()
        } onTap: {}
        _ = button.layout(containerSize: containerSize, context: context)

        measuredSizes = [nestedView.size, button.size]
      }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)

    // when: refreshing the view
    contentView.refresh(animated: false)

    // then: both were measured, and nothing keeps their content until the next refresh
    expect(measuredSizes) == [CGSize(width: 80, height: 50), CGSize(width: 60, height: 40)]
    expect(probes.aliveCount) == 0
  }

  func test_measuredCopy_sharesContentWithTheOriginal() throws {
    // given: a node whose copy is measured and dropped, as a stack measures a child, before the node itself renders
    var suppliedWidth: CGFloat = 80
    var providerCalls = 0
    var renderedView: MutableSwiftUIHostingView?
    var measuredSize: CGSize = .zero
    let contentView = ComposeView {
      let node = SwiftUIViewNode {
        providerCalls += 1
        return SwiftUI.Color.red.frame(width: suppliedWidth, height: 50)
      }
      .fixedSize()

      VStack {
        MeasuringNode { containerSize, context in
          var copy = node
          _ = copy.layout(containerSize: containerSize, context: context)
          measuredSize = copy.size
          suppliedWidth = 140
        }
        .frame(width: .flexible, height: 10)

        node.onUpdate { renderable, _ in
          renderedView = renderable.view as? MutableSwiftUIHostingView
        }
      }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 200, height: 100)

    // when: refreshing the view, with the external data changing after the copy is measured
    contentView.refresh(animated: false)

    // then: the node shows the content that its copy measured
    let view = try renderedView.unwrap()
    expect(measuredSize) == CGSize(width: 80, height: 50)
    expect(view.bounds.size) == CGSize(width: 80, height: 50)
    expect(view.content.sizeThatFits(contentView.bounds.size)) == CGSize(width: 80, height: 50)
    expect(providerCalls) == 1
  }

  func test_keptItem_keepsItsContentWithoutTheNode() throws {
    // given: an item of a node that's measured, rendered and dropped
    let probes = Probes()
    var suppliedWidth: CGFloat = 80
    var providerCalls = 0
    let evaluation = ContentEvaluation()
    var items: [RenderableItem] = []
    do {
      var node = SwiftUIViewNode { [probe = probes.make()] in
        _ = probe
        providerCalls += 1
        return SwiftUI.Color.red.frame(width: suppliedWidth, height: 50)
      }
      .fixedSize()
      _ = node.layout(containerSize: CGSize(width: 200, height: 100), context: ComposeNodeLayoutContext(scaleFactor: 1, contentEvaluation: evaluation))
      node.render(visibleBounds: CGRect(x: 0, y: 0, width: 200, height: 100), into: &items)
    }
    suppliedWidth = 140

    // when: the item updates its view after the node is gone
    try autoreleasepool {
      let item = try items.first.unwrap()
      let renderable = item.make(RenderableMakeContext(initialFrame: item.frame, contentView: nil))
      item.update(
        renderable,
        RenderableUpdateContext(
          updateType: .insert,
          oldFrame: item.frame,
          newFrame: item.frame,
          previousRenderBounds: nil,
          renderBounds: item.frame,
          animationTiming: nil,
          contentView: nil,
          contentEvaluation: evaluation,
          animationDecision: .disabled
        )
      )

      // then: the view shows the content that the node measured
      let view = try (renderable.view as? MutableSwiftUIHostingView).unwrap()
      expect(view.content.sizeThatFits(CGSize(width: 200, height: 100))) == CGSize(width: 80, height: 50)
      expect(providerCalls) == 1
      expect(probes.aliveCount) == 1
    }

    // when: the item is released
    items = []

    // then: its content is released, while the evaluation lives
    withExtendedLifetime(evaluation) {
      expect(probes.aliveCount).toEventually(beEqual(to: 0))
    }
  }
}

/// A flexible node that only measures other nodes in its layout.
private struct MeasuringNode: ComposeNode {

  private let measure: (CGSize, ComposeNodeLayoutContext) -> Void

  init(measure: @escaping (CGSize, ComposeNodeLayoutContext) -> Void) {
    self.measure = measure
  }

  var id: ComposeNodeId = .custom("measuring")

  private(set) var size: CGSize = .zero

  mutating func layout(containerSize: CGSize, context: ComposeNodeLayoutContext) -> ComposeNodeSizing {
    measure(containerSize, context)
    size = containerSize
    return ComposeNodeSizing(width: .flexible, height: .flexible, dependence: [.width, .height])
  }

  func render(visibleBounds: CGRect, into items: inout [RenderableItem]) {}
}

/// Makes objects for content to capture, and counts the ones that are alive.
private final class Probes {

  /// The number of objects made that are alive.
  private(set) var aliveCount = 0

  /// Makes an object that only its user keeps.
  func make() -> AnyObject {
    aliveCount += 1
    return Probe { [self] in
      aliveCount -= 1
    }
  }

  private final class Probe {

    private let onDeinit: () -> Void

    init(onDeinit: @escaping () -> Void) {
      self.onDeinit = onDeinit
    }

    deinit {
      onDeinit()
    }
  }
}

/// A node that's a class, so that its copies share the child that its layout changes.
private final class ReferenceNode: ComposeNode {

  private var child: any ComposeNode

  init(_ child: any ComposeNode) {
    self.child = child
  }

  var id: ComposeNodeId = .custom("reference")

  var size: CGSize {
    child.size
  }

  func layout(containerSize: CGSize, context: ComposeNodeLayoutContext) -> ComposeNodeSizing {
    child.layout(containerSize: containerSize, context: context)
  }

  func render(visibleBounds: CGRect, into items: inout [RenderableItem]) {
    child.render(visibleBounds: visibleBounds, into: &items)
  }
}
