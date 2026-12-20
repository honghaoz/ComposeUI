//
//  ComposeView+RefreshTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 4/3/25.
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

import QuartzCore

import ChouTi

import ChouTiTest

@testable import ComposeUI

class ComposeView_RefreshTests: XCTestCase {

  func test_refresh() {
    // given: a compose view with render, refresh and animation tracking
    var renderCount = 0
    var refreshCount = 0
    var isAnimated: Bool?
    let view = ComposeView {
      renderCount += 1
      LayerNode()
        .animation(.linear())
        .onUpdate { _, context in
          isAnimated = context.animationTiming != nil
          refreshCount += 1
        }
    }

    view.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

    // when: the view is refreshed
    view.refresh()

    // then: one render is performed, not animated
    expect(renderCount) == 1
    expect(refreshCount) == 1
    expect(isAnimated) == false // initial render is always not animated
    isAnimated = nil

    // when: the view is refreshed again
    view.refresh()

    // then: another render is performed, animated
    expect(renderCount) == 2
    expect(refreshCount) == 2
    expect(isAnimated) == true
    isAnimated = nil

    // when: the view is refreshed without animation
    view.refresh(animated: false)

    // then: another render is performed, not animated
    expect(renderCount) == 3
    expect(refreshCount) == 3
    expect(isAnimated) == false
    isAnimated = nil

    // when: an animated refresh is requested
    view.setNeedsRefresh(animated: true)

    // then: no refresh is performed immediately
    expect(renderCount) == 3
    expect(refreshCount) == 3

    // when: a refresh is requested with the default animation
    view.setNeedsRefresh()

    // then: no refresh is performed immediately
    expect(renderCount) == 3
    expect(refreshCount) == 3

    // when: a non-animated refresh is requested
    view.setNeedsRefresh(animated: false)

    // then: no refresh is performed immediately
    expect(renderCount) == 3
    expect(refreshCount) == 3

    // then: one merged refresh is performed, not animated
    expect(renderCount).toEventually(beEqual(to: 4))
    expect(refreshCount) == 4
    expect(isAnimated) == false // a non-animated request pins the merged refresh to non-animated
  }

  func test_refresh_nonAnimated_continuesInFlightAnimations() throws {
    // given: a themed color row rendered in the light theme, then grown and recolored by an animated refresh
    var height: CGFloat = 40
    var layer: CALayer?
    let view = ComposeView {
      ColorNode(ThemedColor(light: .red, dark: .blue))
        .frame(width: .flexible, height: height)
        .animation(.linear(duration: 10))
        .onUpdate { renderable, _ in
          layer = renderable.layer
        }
    }
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    view.overrideTheme = .light
    view.refresh(animated: false)
    let renderable = try unwrap(layer)
    expect(renderable.backgroundColor) == Color.red.cgColor

    view.overrideTheme = .dark
    height = 200
    view.refresh(animated: true)
    expect(renderable.animationKeys()?.sorted()) == ["backgroundColor", "bounds.size", "position"]
    let move = try unwrap(renderable.animation(forKey: "position") as? CABasicAnimation)

    // the frame shown, which hasn't moved yet in this turn of the run loop: the model plus each animation's whole offset
    let sizeOffset = try unwrap(renderable.animation(forKey: "bounds.size") as? CABasicAnimation).fromValue as? CGSize
    let shownHeight = try renderable.bounds.height + unwrap(sizeOffset).height
    let shownY = try renderable.position.y + unwrap(move.fromValue as? CGPoint).y

    // when: a non-animated refresh changes the height and the theme back while the animations are in flight
    view.overrideTheme = .light
    height = 120
    view.refresh(animated: false)

    // then: the model has the new frame and color
    expect(renderable.bounds.size) == CGSize(width: 100, height: 120)
    expect(renderable.backgroundColor) == Color.red.cgColor

    // then: the size glides from the height shown over the remaining time, so it doesn't jump
    expect(renderable.animationKeys()?.sorted()) == ["backgroundColor", "bounds.size", "position", "position-1"]
    let sizeGlide = try unwrap(renderable.animation(forKey: "bounds.size") as? CABasicAnimation)
    expect(sizeGlide.fromValue as? CGSize) == CGSize(width: 0, height: shownHeight - 120)
    expect(sizeGlide.toValue as? CGSize) == .zero
    expect(sizeGlide.duration) == 10
    expect(sizeGlide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
    expect(sizeGlide.isAdditive) == true

    // then: the row moved from y 30, centered in the view, to the top, which the refresh keeps, so the origin's part of
    // the move keeps going as it was, and the position's share of the size glides with the size
    let originMove = try unwrap(renderable.animation(forKey: "position") as? CABasicAnimation)
    expect(originMove.fromValue as? CGPoint) == CGPoint(x: 0, y: 30)
    expect(originMove.beginTime) == move.beginTime
    expect(originMove.duration) == 10
    expect(originMove.timingFunction) == CAMediaTimingFunction(name: .linear)

    let sizeShareGlide = try unwrap(renderable.animation(forKey: "position-1") as? CABasicAnimation)
    expect(sizeShareGlide.fromValue as? CGPoint) == CGPoint(x: 0, y: (shownHeight - 120) / 2)
    expect(sizeShareGlide.duration) == 10
    expect(sizeShareGlide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
    expect(renderable.position.y + 30 + (shownHeight - 120) / 2) == shownY

    // then: the color animation is retargeted to the new color over its remaining time instead of finishing towards the
    // dark one
    let colorAnimation = try unwrap(renderable.animation(forKey: "backgroundColor") as? CABasicAnimation)
    expect(colorAnimation.duration) == 10
    expect(colorAnimation.timingFunction) == CAMediaTimingFunction(name: .easeOut)
    // a Core Foundation type can't be checked at runtime, so the cast is forced
    expect(colorAnimation.toValue as! CGColor) == Color.red.cgColor // swiftlint:disable:this force_cast
    renderable.removeAllAnimations()
  }

  func test_refresh_nonAnimatedAfterAnimatedInOneTurn_findsNoTimePassed() throws {
    // given: a layer with a corner radius of 4, which animates over 10 seconds
    var radius: CGFloat = 4
    var layer: CALayer?
    let view = ComposeView {
      LayerNode()
        .cornerRadius(radius)
        .frame(width: 100, height: 50)
        .animation(.easeInEaseOut(duration: 10))
        .onUpdate { renderable, _ in
          layer = renderable.layer
        }
    }
    view.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    view.refresh(animated: false)
    let renderable = try unwrap(layer)

    // when: in one turn of the run loop, an animated refresh changes the radius to 8, and a non-animated one changes it
    // back to 4
    radius = 8
    view.refresh(animated: true)
    radius = 4
    view.refresh(animated: false)

    // then: the passes read one time, so the animation hasn't begun when the second pass continues it, and the radius
    // shows 4 all along: the animation is removed and the radius is set directly
    expect(renderable.cornerRadius) == 4
    expect(renderable.animationKeys()) == nil

    // when: another non-animated refresh changes the radius to 8
    radius = 8
    view.refresh(animated: false)

    // then: nothing is in flight to continue, so the radius changes at once
    expect(renderable.cornerRadius) == 8
    expect(renderable.animationKeys()) == nil
  }

  func test_refresh_animated_animationsOfThePassBeginAtOneTime() throws {
    // given: a new turn of the run loop, and in it, a drop shadow with a cutout rendered 100 points wide without
    // animation, which reads no time, in a view whose layout then takes 10 ms
    RunLoop.main.run(until: Date())
    var width: CGFloat = 100
    var layer: CALayer?
    let view = ComposeView {
      DropShadowNode(color: .black, opacity: 0.5, radius: 4, offset: .zero, paths: { size in
        let bounds = CGRect(origin: .zero, size: size)
        return DropShadowPaths(shadowPath: CGPath(rect: bounds, transform: nil), cutoutPath: CGPath(rect: bounds.insetBy(dx: 10, dy: 10), transform: nil))
      })
      .frame(width: width, height: 100)
      .animation(.easeInEaseOut(duration: 1))
      .onUpdate { renderable, _ in
        layer = renderable.layer
      }
    }
    view.frame = CGRect(x: 0, y: 0, width: 300, height: 300)
    view.refresh(animated: false)
    let shadowLayer = try unwrap(layer)
    let mask = try unwrap(shadowLayer.mask as? CAShapeLayer)
    var layoutEndTime: CFTimeInterval?
    _ = view.onWillLayout { _, _ in
      Thread.sleep(forTimeInterval: 0.01)
      layoutEndTime = CACurrentMediaTime()
    }

    // when: an animated refresh widens the shadow
    width = 200
    view.refresh(animated: true)

    // then: the frame animations the pass adds, and the shadow path and mask path animations the shadow's update adds,
    // begin at one time
    let beginTimes = try ["position", "bounds.size", "shadowPath"].map { try unwrap(shadowLayer.animation(forKey: $0)).beginTime }
      + [unwrap(mask.animation(forKey: "path")).beginTime]
    expect(beginTimes.count) == 4
    expect(Set(beginTimes).count) == 1

    // then: the time is read when the pass adds its first animation, after the layout, not when the pass starts
    let passBeginTime = try unwrap(beginTimes.first)
    let layoutEnd = try unwrap(layoutEndTime)
    expect(passBeginTime) >= layoutEnd
  }

  func test_refresh_commitsWithCurrentTransaction() throws {
    // given: a view in a window that renders a layer that counts its layouts, and no transaction open
    let testWindow = TestWindow()
    var size: CGFloat = 50
    var renderedLayer: LayoutCountingLayer?
    let view = ComposeView {
      LayerNode<LayoutCountingLayer>(update: { layer, _ in
        renderedLayer = layer
      })
      .frame(width: size, height: size)
    }
    view.frame = CGRect(x: 0, y: 0, width: 200, height: 200)
    testWindow.contentView().addSubview(view)
    view.refresh(animated: false)
    CATransaction.flush()
    let layer = try unwrap(renderedLayer)
    let layoutCount = layer.layoutCount

    // when: a refresh resizes the layer
    size = 80
    view.refresh(animated: false)

    // then: the layer is resized but not laid out, so the pass didn't commit the resize
    expect(layer.bounds.size) == CGSize(width: 80, height: 80)
    expect(layer.layoutCount) == layoutCount

    // when: the transaction commits
    CATransaction.flush()

    // then: the resize is committed with it
    expect(layer.layoutCount) == layoutCount + 1
  }

  func test_setNeedsRefresh_merging() {
    // given: a compose view that has done its initial render
    var renderCount = 0
    var isAnimated: Bool?
    let view = ComposeView {
      renderCount += 1
      LayerNode()
        .animation(.linear())
        .onUpdate { _, context in
          isAnimated = context.animationTiming != nil
        }
    }

    view.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    view.refresh()
    expect(renderCount) == 1
    expect(isAnimated) == false // initial render is always not animated
    isAnimated = nil

    // when: a non-animated request is followed by an animated one in the same run loop window
    view.setNeedsRefresh(animated: false)
    view.setNeedsRefresh(animated: true)

    // then: one merged refresh is performed, non-animated
    // a layout pass performs the pending refresh synchronously, so the test does not depend on run loop timing
    view.setNeedsLayout()
    view.layoutIfNeeded()
    expect(renderCount) == 2
    expect(isAnimated) == false
    isAnimated = nil

    // when: an animated request is followed by a non-animated one in the same run loop window
    view.setNeedsRefresh(animated: true)
    view.setNeedsRefresh(animated: false)

    // then: one merged refresh is performed, non-animated
    view.setNeedsLayout()
    view.layoutIfNeeded()
    expect(renderCount) == 3
    expect(isAnimated) == false
    isAnimated = nil

    // when: all requests in the same run loop window are animated
    view.setNeedsRefresh(animated: true)
    view.setNeedsRefresh(animated: true)

    // then: one merged refresh is performed, animated
    view.setNeedsLayout()
    view.layoutIfNeeded()
    expect(renderCount) == 4
    expect(isAnimated) == true
  }

  func test_setNeedsRefresh() {
    // given: a compose view
    var renderCount = 0
    var refreshCount = 0
    var isAnimated: Bool?
    let view = ComposeView {
      renderCount += 1
      LayerNode()
        .animation(.linear())
        .onUpdate { _, context in
          isAnimated = context.animationTiming != nil
          refreshCount += 1
        }
    }

    view.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

    // when: set needs refresh
    view.setNeedsRefresh()

    // then: expect a pending refresh is scheduled but the refresh is not performed immediately
    expect(DynamicLookup(view).property("pendingRefresh")) != nil
    expect(renderCount) == 0
    expect(refreshCount) == 0
    expect(isAnimated) == nil
    isAnimated = nil

    // wait for next run loop iteration
    wait(timeout: 1e-3)

    // then: expect the refresh is performed
    expect(DynamicLookup(view).property("pendingRefresh")) == nil
    expect(renderCount) == 1
    expect(refreshCount) == 1
    expect(isAnimated) == false
    isAnimated = nil

    // when: set needs refresh again
    view.setNeedsRefresh()

    expect(DynamicLookup(view).property("pendingRefresh")) != nil
    expect(renderCount) == 1
    expect(refreshCount) == 1
    expect(isAnimated) == nil
    isAnimated = nil

    // when: refresh the view
    view.refresh()

    // then: expect the refresh is performed and the pending refresh is cancelled
    expect(DynamicLookup(view).property("pendingRefresh")) == nil
    expect(renderCount) == 2
    expect(refreshCount) == 2
    expect(isAnimated) == true
  }

  func test_subview_order() {
    // verify that the subviews are in the correct order after a refresh.

    // given: a compose view showing three views in an horizontal stack
    let view1 = BaseView()
    let view2 = BaseView()
    let view3 = BaseView()

    let contentView = ComposeView(frame: CGRect(x: 0, y: 0, width: 300, height: 100))

    contentView.setContent {
      HStack {
        ViewNode(view1, update: { _, _ in })
          .frame(width: 100, height: 100)
        ViewNode(view2, update: { _, _ in })
          .frame(width: 100, height: 100)
        ViewNode(view3, update: { _, _ in })
          .frame(width: 100, height: 100)
      }
    }

    // when: the view is refreshed
    contentView.refresh(animated: false)

    // then: the subviews are in the content order
    expect(contentView.contentContainerView.subviews) == [view1, view2, view3]

    // when: the view is refreshed again
    contentView.refresh(animated: false)

    // then: the subviews keep the same order
    expect(contentView.contentContainerView.subviews) == [view1, view2, view3]

    // when: the content changes the order of the views and the view is refreshed
    contentView.setContent {
      HStack {
        ViewNode(view3, update: { _, _ in })
          .frame(width: 100, height: 100)
        ViewNode(view2, update: { _, _ in })
          .frame(width: 100, height: 100)
      }
    }

    contentView.refresh(animated: false)

    // then: the subviews are in the new order
    expect(contentView.contentContainerView.subviews) == [view3, view2]
  }
}
