//
//  ModifierNodeTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 11/17/24.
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

import ChouTiTest

@_spi(Private) @testable import ComposeUI

class ModifierNodeTests: XCTestCase {

  // MARK: - ComposeNode

  func test_id() {
    // test that id property delegates to underlying node

    // given: a modifier node wrapping a base node
    let baseNode = ViewNode()
    let originalId = baseNode.id

    let modifierNode = baseNode.opacity(0.5)

    // then: the initial id should match the base node
    expect(modifierNode.id) == originalId

    // when: setting a new id on the modifier node
    // setting id on modifier should affect the inner node, hence the renderable items
    let newId = ComposeNodeId.custom("new")
    var mutableModifierNode = modifierNode
    mutableModifierNode.id = newId

    // then: the modifier node reports the new id
    expect(mutableModifierNode.id) == newId

    // when: laying out and getting renderable items
    let containerSize = CGSize(width: 100, height: 50)
    let context = ComposeNodeLayoutContext(scaleFactor: 2)
    mutableModifierNode.layout(containerSize: containerSize, context: context)
    let renderableItems = mutableModifierNode.renderableItems(in: CGRect(x: 0, y: 0, width: 100, height: 50))

    // then: the renderable items use the new id
    expect(renderableItems.first?.id) == newId
  }

  func test_size() {
    // test that size property delegates to underlying node

    // initial size should be zero
    do {
      // given: a modifier node on a base node without layout
      let baseNode = ViewNode()
      let modifierNode = baseNode.opacity(0.5)

      // then: the size is zero, matching the base node
      expect(modifierNode.size) == .zero
      expect(modifierNode.size) == baseNode.size
    }

    // modifier node with pre-layout node
    do {
      // given: a modifier node on a laid out base node
      var baseNode = ViewNode()

      let containerSize = CGSize(width: 100, height: 50)
      let context = ComposeNodeLayoutContext(scaleFactor: 2)

      _ = baseNode.layout(containerSize: containerSize, context: context)

      let modifierNode = baseNode.opacity(0.5)

      // then: the size matches the laid out base node
      expect(modifierNode.size) == containerSize
      expect(modifierNode.size) == baseNode.size
    }
  }

  // MARK: - Life cycle calls

  func test_lifeCycleCalls() {
    // given: a view node with many modifiers
    var willInsertCalls: [String] = []
    var didInsertCalls: [String] = []
    var willUpdateCalls: [String] = []
    var updateCalls: [String] = []
    var willRemoveCalls: [String] = []
    var didRemoveCalls: [String] = []

    let node = ViewNode()
      .willInsert { _, _ in willInsertCalls.append("first") }
      .onInsert { _, _ in didInsertCalls.append("first") }
      .willUpdate { _, _ in willUpdateCalls.append("first") }
      .onUpdate { _, _ in updateCalls.append("first") }
      .willRemove { _, _ in willRemoveCalls.append("first") }
      .onRemove { _, _ in didRemoveCalls.append("first") }
      .willInsert { _, _ in willInsertCalls.append("second") }
      .onInsert { _, _ in didInsertCalls.append("second") }
      .willUpdate { _, _ in willUpdateCalls.append("second") }
      .onUpdate { _, _ in updateCalls.append("second") }
      .willRemove { _, _ in willRemoveCalls.append("second") }
      .onRemove { _, _ in didRemoveCalls.append("second") }

    // then: the modifiers are coalescing
    expect(
      String(describing: node).hasPrefix("ModifierNode(node: ComposeUI.ViewNode<")
    ) == true

    // when: the compose view is refreshed
    let composeView = ComposeView { node }
    composeView.frame = CGRect(x: 0, y: 0, width: 500, height: 500)

    composeView.refresh(animated: false)

    // then: the modifier calls are called in order
    expect(willInsertCalls) == ["first", "second"]
    expect(didInsertCalls) == ["first", "second"]
    expect(willUpdateCalls) == ["first", "second"]
    expect(updateCalls) == ["first", "second"]
    expect(willRemoveCalls) == []
    expect(didRemoveCalls) == []

    // when: the content is removed
    composeView.setContent { Empty() }
    composeView.refresh(animated: false)

    // then: the remove modifier calls are called in order
    expect(willInsertCalls) == ["first", "second"]
    expect(didInsertCalls) == ["first", "second"]
    expect(willUpdateCalls) == ["first", "second"]
    expect(updateCalls) == ["first", "second"]
    expect(willRemoveCalls) == ["first", "second"]
    expect(didRemoveCalls) == ["first", "second"]
  }

  // MARK: - Animation

  func test_animation() {
    // given: a view node with multiple animations
    let expectation = expectation(description: "animation")

    var updateCount = 0
    let node = ViewNode()
      .animation(.easeInEaseOut(duration: 1))
      .animation(.easeInEaseOut(duration: 2))
      .onUpdate { View, context in
        updateCount += 1
        switch updateCount {
        case 1:
          // initial insert update
          expect(context.animationTiming) == nil
        case 2:
          // then the inner animation is used
          expect(
            context.animationTiming?.timing
          ) == .timingFunction(1, CAMediaTimingFunction(name: .easeInEaseOut))
          expectation.fulfill()
        default:
          fail("Unexpected update count: \(updateCount)")
        }
      }

    // when: the compose view is refreshed twice
    let composeView = ComposeView { node }
    composeView.frame = CGRect(x: 0, y: 0, width: 500, height: 500)

    composeView.refresh(animated: true)
    composeView.refresh(animated: true)

    // then: the second update uses the inner animation timing
    wait(for: [expectation], timeout: 1)
  }

  // MARK: - Transition

  func test_transition() {
    // basic transition
    do {
      // given: a layer node with a custom transition
      var insertionCompleted = false
      var removalCompleted = false

      let transition = RenderableTransition(
        insert: RenderableTransition.InsertTransition { renderable, context, completion in
          renderable.setFrame(context.targetFrame)
          insertionCompleted = true
          completion()
        },
        remove: RenderableTransition.RemoveTransition { renderable, context, completion in
          removalCompleted = true
          completion()
        }
      )

      let contentView = ComposeView {
        LayerNode()
          .transition(transition)
      }

      // when: the view is sized and refreshed animated
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh(animated: true)

      // then: the insert transition is performed
      expect(insertionCompleted) == true
      expect(removalCompleted) == false

      // when: the content is removed to test the removal transition
      contentView.setContent { Empty() }
      contentView.refresh(animated: true)

      // then: the remove transition is performed
      expect(insertionCompleted) == true
      expect(removalCompleted) == true
    }

    // multiple transitions (inner one wins)
    do {
      // given: a layer node with two transitions
      var firstTransitionUsed = false
      var secondTransitionUsed = false

      let firstTransition = RenderableTransition(
        insert: RenderableTransition.InsertTransition { renderable, context, completion in
          renderable.setFrame(context.targetFrame)
          firstTransitionUsed = true
          completion()
        },
        remove: RenderableTransition.RemoveTransition { renderable, context, completion in
          completion()
        }
      )

      let secondTransition = RenderableTransition(
        insert: RenderableTransition.InsertTransition { renderable, context, completion in
          renderable.setFrame(context.targetFrame)
          secondTransitionUsed = true
          completion()
        },
        remove: RenderableTransition.RemoveTransition { renderable, context, completion in
          completion()
        }
      )

      let contentView = ComposeView {
        LayerNode()
          .transition(firstTransition) // this should win
          .transition(secondTransition)
      }

      // when: the view is sized and refreshed animated
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh(animated: true)

      // then: only the inner transition is used
      expect(firstTransitionUsed) == true
      expect(secondTransitionUsed) == false
    }

    // predefined opacity transition
    do {
      // given: a layer node with the predefined opacity transition
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .transition(.opacity(from: 0, to: 1, timing: .easeInEaseOut(duration: 0.1)))
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed animated
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh(animated: true)

      // then: the layer should eventually have full opacity after the transition
      expect(layer?.opacity).toEventually(beEqual(to: 1.0))
    }
  }

  // MARK: - Background Color

  func test_backgroundColor() {
    // solid color
    do {
      // given: a layer node with a solid background color
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .backgroundColor(.red)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer has the background color
      expect(layer?.backgroundColor) == Color.red.cgColor
    }

    // themed color
    do {
      // given: a layer node with a themed background color
      var layer: CALayer?
      let themedColor = ThemedColor(light: .blue, dark: .green)
      let contentView = ComposeView {
        LayerNode()
          .backgroundColor(themedColor)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

      // when: refreshed with the dark theme
      contentView.overrideTheme = .dark
      contentView.refresh()

      // then: the layer uses the dark color
      expect(layer?.backgroundColor) == Color.green.cgColor

      // when: refreshed with the light theme
      contentView.overrideTheme = .light
      contentView.refresh()

      // then: the layer uses the light color
      expect(layer?.backgroundColor) == Color.blue.cgColor
    }

    // multiple modifiers (last one wins)
    do {
      // given: a layer node with two background color modifiers
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .backgroundColor(.red)
          .backgroundColor(.blue) // this should win
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the last background color wins
      expect(layer?.backgroundColor) == Color.blue.cgColor
    }

    // with animation
    do {
      // given: a layer node with a background color and an animation
      var layer: CALayer?
      var color: Color = .red
      let contentView = ComposeView {
        LayerNode()
          .backgroundColor(color)
          .animation(.easeInEaseOut(duration: 1))
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed animated, then refreshed animated with a new color
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh(animated: true)
      color = .blue
      contentView.refresh(animated: true)

      // then: the layer animates to the new color
      expect(layer?.backgroundColor) == Color.blue.cgColor
      expect(layer?.animationKeys()?.contains("backgroundColor")) == true
    }

    // bounds changes keep configuration
    do {
      // given: a layer node with a captured background color
      var layer: CALayer?
      var color: Color = .red

      let contentView = ComposeView {
        LayerNode()
          .backgroundColor(color)
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh() // initial refresh

      // then: the layer has the initial color
      expect(layer?.backgroundColor) == Color.red.cgColor

      // when: the bounds change with a new color set
      color = .blue
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: the frame changes but the configured color is kept
      expect(layer?.frame) == CGRect(x: 0, y: 0, width: 100, height: 60)
      expect(layer?.backgroundColor) == Color.red.cgColor
      expect(layer?.animation(forKey: "backgroundColor")) == nil

      // when: the view is refreshed with a new color set
      color = .green
      contentView.refresh()

      // then: the refresh should set the new color
      expect(layer?.backgroundColor) == Color.green.cgColor
    }
  }

  // MARK: - Opacity

  func test_render_afterAnotherChildsItems_modifiesOnlyItsChildsItems() {
    // given: a stack of a layer, a layer with an opacity and an insert block, and a layer with only an update block,
    // whose modifiers apply to their children's items after the items of the children before them in the render pass's
    // array
    var firstLayer: CALayer?
    var insertedLayers: [CALayer] = []
    var updatedLayers: [CALayer] = []
    let contentView = ComposeView {
      VStack {
        LayerNode()
          .frame(width: .flexible, height: 10)
          .onInsert { renderable, _ in
            firstLayer = renderable.layer
          }
        LayerNode()
          .frame(width: .flexible, height: 10)
          .opacity(0.5)
          .onInsert { renderable, _ in
            insertedLayers.append(renderable.layer)
          }
        LayerNode()
          .frame(width: .flexible, height: 10)
          .onUpdate { renderable, _ in
            updatedLayers.append(renderable.layer)
          }
      }
    }

    // when: the view is sized and refreshed
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    contentView.refresh()

    // then: the first layer keeps its opacity, and each block runs only for the layer of its own child
    expect(firstLayer?.opacity) == 1
    expect(insertedLayers.count) == 1
    expect(insertedLayers.first) !== firstLayer
    expect(insertedLayers.first?.opacity) == 0.5
    expect(updatedLayers.count) == 1
    expect(updatedLayers.first) !== firstLayer
    expect(updatedLayers.first) !== insertedLayers.first
  }

  func test_opacity() {
    // normal opacity value
    do {
      // given: a layer node with an opacity modifier
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .opacity(0.5)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer has the opacity
      expect(layer?.opacity) == 0.5
    }

    // themed opacity
    do {
      // given: a layer node with a themed opacity
      var layer: CALayer?
      let themedOpacity = Themed<CGFloat>(light: 0.8, dark: 0.3)
      let contentView = ComposeView {
        LayerNode()
          .opacity(themedOpacity)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

      // when: refreshed with the light theme
      contentView.overrideTheme = .light
      contentView.refresh()

      // then: the layer uses the light opacity
      expect(layer?.opacity) == 0.8

      // when: refreshed with the dark theme
      contentView.overrideTheme = .dark
      contentView.refresh()

      // then: the layer uses the dark opacity
      expect(layer?.opacity) == 0.3
    }

    // multiple modifiers (last one wins)
    do {
      // given: a layer node with two opacity modifiers
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .opacity(0.3)
          .opacity(0.7) // this should win
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the last opacity wins
      expect(layer?.opacity) == 0.7
    }

    // with animation
    do {
      // given: a layer node with an opacity and an animation
      var layer: CALayer?
      var opacity: CGFloat = 0.6
      let contentView = ComposeView {
        LayerNode()
          .opacity(opacity)
          .animation(.easeInEaseOut(duration: 1))
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed animated, then refreshed animated with a new opacity
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh(animated: true)
      opacity = 0.3
      contentView.refresh(animated: true)

      // then: the layer animates to the new opacity
      expect(layer?.opacity) == 0.3
      expect(layer?.animationKeys()?.contains("opacity")) == true
    }

    // bounds changes keep configuration
    do {
      // given: a layer node with a captured opacity
      var layer: CALayer?
      var opacity: CGFloat = 0.5

      let contentView = ComposeView {
        LayerNode()
          .opacity(opacity)
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh() // initial refresh

      // then: the layer has the initial opacity
      expect(layer?.opacity) == 0.5

      // when: the bounds change with a new opacity set
      opacity = 0.8
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: the frame changes but the configured opacity is kept
      expect(layer?.frame) == CGRect(x: 0, y: 0, width: 100, height: 60)
      expect(layer?.opacity) == 0.5
      expect(layer?.animation(forKey: "opacity")) == nil

      // when: the view is refreshed with a new opacity set
      opacity = 0.3
      contentView.refresh()

      // then: the refresh should set the new opacity
      expect(layer?.opacity) == 0.3
    }
  }

  // MARK: - Border

  func test_border() {
    // basic border
    do {
      // given: a layer node with a border
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .border(color: .red, width: 2)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer has the border color and width
      expect(layer?.borderColor) == Color.red.cgColor
      expect(layer?.borderWidth) == 2
    }

    // themed border
    do {
      // given: a layer node with a themed border
      var layer: CALayer?
      let themedColor = ThemedColor(light: .green, dark: .orange)
      let themedWidth = Themed<CGFloat>(light: 1, dark: 3)
      let contentView = ComposeView {
        LayerNode()
          .border(color: themedColor, width: themedWidth)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

      // when: refreshed with the light theme
      contentView.overrideTheme = .light
      contentView.refresh()

      // then: the layer uses the light border
      expect(layer?.borderColor) == Color.green.cgColor
      expect(layer?.borderWidth) == 1

      // when: refreshed with the dark theme
      contentView.overrideTheme = .dark
      contentView.refresh()

      // then: the layer uses the dark border
      expect(layer?.borderColor) == Color.orange.cgColor
      expect(layer?.borderWidth) == 3
    }

    // multiple modifiers (last one wins)
    do {
      // given: a layer node with two border modifiers
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .border(color: .red, width: 1)
          .border(color: .blue, width: 3) // this should win
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the last border wins
      expect(layer?.borderColor) == Color.blue.cgColor
      expect(layer?.borderWidth) == 3
    }

    // with animation
    do {
      // given: a layer node with a border and an animation
      var layer: CALayer?
      var color: Color = .cyan
      var width: CGFloat = 4
      let contentView = ComposeView {
        LayerNode()
          .border(color: color, width: width)
          .animation(.easeInEaseOut(duration: 1))
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed animated, then refreshed animated with a new border
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh(animated: true)
      color = .magenta
      width = 6
      contentView.refresh(animated: true)

      // then: the layer animates to the new border
      expect(layer?.borderColor) == Color.magenta.cgColor
      expect(layer?.borderWidth) == 6
      expect(layer?.animationKeys()?.contains("borderColor")) == true
      expect(layer?.animationKeys()?.contains("borderWidth")) == true
    }

    // bounds changes keep configuration
    do {
      // given: a layer node with a captured border
      var layer: CALayer?
      var borderColor: Color = .red
      var borderWidth: CGFloat = 2

      let contentView = ComposeView {
        LayerNode()
          .border(color: borderColor, width: borderWidth)
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh() // initial refresh

      // then: the layer has the initial border
      expect(layer?.borderColor) == Color.red.cgColor
      expect(layer?.borderWidth) == 2

      // when: the bounds change with a new border set
      borderColor = .blue
      borderWidth = 5
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: the frame changes but the configured border is kept
      expect(layer?.frame) == CGRect(x: 0, y: 0, width: 100, height: 60)
      expect(layer?.borderColor) == Color.red.cgColor
      expect(layer?.borderWidth) == 2
      expect(layer?.animation(forKey: "borderColor")) == nil
      expect(layer?.animation(forKey: "borderWidth")) == nil

      // when: the view is refreshed with a new border set
      borderColor = .green
      borderWidth = 3
      contentView.refresh()

      // then: the refresh should set the new border
      expect(layer?.borderColor) == Color.green.cgColor
      expect(layer?.borderWidth) == 3
    }
  }

  // MARK: - Corner Radius

  func test_cornerRadius() {
    // default cornerCurve
    do {
      // given: a layer node with a corner radius
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .cornerRadius(10)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer has the corner radius with the continuous corner curve
      expect(layer?.cornerRadius) == 10
      expect(layer?.cornerCurve) == .continuous
    }

    // explicit cornerCurve
    do {
      // given: a layer node with a corner radius and an explicit corner curve
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .cornerRadius(15, cornerCurve: .circular)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer has the corner radius with the explicit corner curve
      expect(layer?.cornerRadius) == 15
      expect(layer?.cornerCurve) == .circular
    }

    // with animation
    do {
      // given: a layer node with a corner radius and an animation
      var layer: CALayer?
      var radius: CGFloat = 15
      let contentView = ComposeView {
        LayerNode()
          .cornerRadius(radius)
          .animation(.easeInEaseOut(duration: 1))
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed animated, then refreshed animated with a new corner radius
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh(animated: true)
      radius = 25
      contentView.refresh(animated: true)

      // then: the layer animates to the new corner radius
      expect(layer?.cornerRadius) == 25
      expect(layer?.animationKeys()?.contains("cornerRadius")) == true
    }

    // bounds changes keep configuration
    do {
      // given: a layer node with a captured corner radius and curve
      var layer: CALayer?
      var cornerRadius: CGFloat = 10
      var cornerCurve: CALayerCornerCurve = .continuous

      let contentView = ComposeView {
        LayerNode()
          .cornerRadius(cornerRadius, cornerCurve: cornerCurve)
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh() // initial refresh

      // then: the layer has the initial corner radius and curve
      expect(layer?.cornerRadius) == 10
      expect(layer?.cornerCurve) == .continuous

      // when: the bounds change with a new corner radius and curve set
      cornerRadius = 20
      cornerCurve = .circular
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: the frame changes but the configured corner radius and curve are kept
      expect(layer?.frame) == CGRect(x: 0, y: 0, width: 100, height: 60)
      expect(layer?.cornerRadius) == 10
      expect(layer?.cornerCurve) == .continuous
      expect(layer?.animation(forKey: "cornerRadius")) == nil

      // when: the view is refreshed with a new corner radius and curve set
      cornerRadius = 8
      cornerCurve = .continuous
      contentView.refresh()

      // then: the refresh applies the new corner radius and curve
      expect(layer?.cornerRadius) == 8
      expect(layer?.cornerCurve) == .continuous
    }
  }

  // MARK: - Masks To Bounds

  func test_masksToBounds() {
    // default value (true)
    do {
      // given: a layer node with the default masksToBounds modifier
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .masksToBounds()
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer masks to bounds
      expect(layer?.masksToBounds) == true
    }

    // explicit true
    do {
      // given: a layer node with masksToBounds enabled explicitly
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .masksToBounds(true)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer masks to bounds
      expect(layer?.masksToBounds) == true
    }

    // explicit false
    do {
      // given: a layer node with masksToBounds disabled explicitly
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .masksToBounds(false)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer does not mask to bounds
      expect(layer?.masksToBounds) == false
    }

    // update from true to false
    do {
      // given: a layer node with masksToBounds enabled
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .masksToBounds(true)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer masks to bounds
      expect(layer?.masksToBounds) == true

      // when: the content is updated to masksToBounds false
      contentView.setContent {
        LayerNode()
          .masksToBounds(false)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }
      contentView.refresh()

      // then: the layer does not mask to bounds
      expect(layer?.masksToBounds) == false
    }

    // multiple modifiers (last one wins)
    do {
      // given: a layer node with two masksToBounds modifiers
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .masksToBounds(true)
          .masksToBounds(false) // This should win
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the last masksToBounds wins
      expect(layer?.masksToBounds) == false
    }

    // bounds changes keep configuration
    do {
      // given: a layer node with a captured masksToBounds
      var layer: CALayer?
      var masksToBounds: Bool = true

      let contentView = ComposeView {
        LayerNode()
          .masksToBounds(masksToBounds)
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh() // initial refresh

      // then: the layer has the initial masksToBounds
      expect(layer?.masksToBounds) == true

      // when: the bounds change with a new masksToBounds set
      masksToBounds = false
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: the frame changes but the configured mask is kept
      expect(layer?.frame) == CGRect(x: 0, y: 0, width: 100, height: 60)
      expect(layer?.masksToBounds) == true

      // when: the bounds change with masksToBounds enabled
      masksToBounds = true
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 70)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: another bounds change keeps the configured mask
      expect(layer?.masksToBounds) == true

      // when: the view is refreshed with a new masksToBounds set
      masksToBounds = false
      contentView.refresh()

      // then: the refresh should set the new masksToBounds
      expect(layer?.masksToBounds) == false
    }
  }

  // MARK: - Shadow

  func test_shadow() {
    // basic shadow
    do {
      // given: a layer node with a shadow
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .shadow(color: .red, opacity: 0.5, radius: 4, offset: CGSize(width: 2, height: 2), path: nil)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer has the shadow and does not mask to bounds
      expect(layer?.shadowColor) == Color.red.cgColor
      expect(layer?.shadowOpacity) == 0.5
      expect(layer?.shadowRadius) == 4
      expect(layer?.shadowOffset) == CGSize(width: 2, height: 2)
      expect(layer?.masksToBounds) == false
    }

    // themed shadow
    do {
      // given: a layer node with a themed shadow
      var layer: CALayer?
      let themedColor = ThemedColor(light: .gray, dark: .white)
      let themedOpacity = Themed<CGFloat>(light: 0.3, dark: 0.8)
      let themedRadius = Themed<CGFloat>(light: 2, dark: 6)
      let themedOffset = Themed<CGSize>(light: CGSize(width: 1, height: 1), dark: CGSize(width: 4, height: 4))

      let contentView = ComposeView {
        LayerNode()
          .shadow(color: themedColor, opacity: themedOpacity, radius: themedRadius, offset: themedOffset, path: nil)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

      // when: refreshed with the light theme
      contentView.overrideTheme = .light
      contentView.refresh()

      // then: the layer uses the light shadow
      expect(layer?.shadowColor) == Color.gray.cgColor
      expect(layer?.shadowOpacity) == 0.3
      expect(layer?.shadowRadius) == 2
      expect(layer?.shadowOffset) == CGSize(width: 1, height: 1)
      expect(layer?.shadowPath) == nil

      // when: refreshed with the dark theme
      contentView.overrideTheme = .dark
      contentView.refresh()

      // then: the layer uses the dark shadow
      expect(layer?.shadowColor) == Color.white.cgColor
      expect(layer?.shadowOpacity) == 0.8
      expect(layer?.shadowRadius) == 6
      expect(layer?.shadowOffset) == CGSize(width: 4, height: 4)
      expect(layer?.shadowPath) == nil
    }

    // shadow with custom path
    do {
      // given: a layer node with a shadow using a custom path
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .shadow(color: .blue, opacity: 0.7, radius: 3, offset: .zero, path: { renderable in
            return BezierPath(rect: CGRect(x: 0, y: 0, width: 50, height: 25)).cgPath
          })
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer has the shadow with the custom path
      expect(layer?.shadowColor) == Color.blue.cgColor
      expect(layer?.shadowOpacity) == 0.7
      expect(layer?.shadowRadius) == 3
      expect(layer?.shadowOffset) == .zero
      expect(layer?.shadowPath) == BezierPath(rect: CGRect(x: 0, y: 0, width: 50, height: 25)).cgPath
    }

    // multiple modifiers (last one wins)
    do {
      // given: a layer node with two shadow modifiers
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .shadow(color: .red, opacity: 0.1, radius: 1, offset: .zero, path: nil)
          .shadow(color: .blue, opacity: 0.6, radius: 5, offset: CGSize(width: 2, height: 3), path: nil) // this should win
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the last shadow wins
      expect(layer?.shadowColor) == Color.blue.cgColor
      expect(layer?.shadowOpacity) == 0.6
      expect(layer?.shadowRadius) == 5
      expect(layer?.shadowOffset) == CGSize(width: 2, height: 3)
    }

    // with animation
    do {
      // given: a layer node with a shadow and an animation
      var layer: CALayer?
      var color: Color = .orange
      var opacity: CGFloat = 0.5
      var radius: CGFloat = 6
      var offset = CGSize(width: 3, height: 3)
      let contentView = ComposeView {
        LayerNode()
          .shadow(color: color, opacity: opacity, radius: radius, offset: offset, path: nil)
          .animation(.easeInEaseOut(duration: 1))
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed animated, then refreshed animated with a new shadow
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh(animated: true)
      color = .purple
      opacity = 0.7
      radius = 9
      offset = CGSize(width: 4, height: 5)
      contentView.refresh(animated: true)

      // then: the layer animates to the new shadow
      expect(layer?.shadowColor) == Color.purple.cgColor
      expect(layer?.shadowOpacity) == 0.7
      expect(layer?.shadowRadius) == 9
      expect(layer?.shadowOffset) == CGSize(width: 4, height: 5)
      expect(layer?.animationKeys()?.contains("shadowColor")) == true
      expect(layer?.animationKeys()?.contains("shadowOpacity")) == true
      expect(layer?.animationKeys()?.contains("shadowRadius")) == true
      expect(layer?.animationKeys()?.contains("shadowOffset")) == true
    }

    // early return when for scroll update
    do {
      // given: a layer node with a captured shadow
      var layer: CALayer?
      var shadowColor: Color = .red
      var shadowOpacity: CGFloat = 0.5
      var shadowRadius: CGFloat = 4
      var shadowOffset: CGSize = CGSize(width: 2, height: 2)

      let contentView = ComposeView {
        LayerNode()
          .shadow(color: shadowColor, opacity: shadowOpacity, radius: shadowRadius, offset: shadowOffset, path: { renderable in
            CGPath(rect: renderable.layer.bounds, transform: nil)
          })
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh() // initial refresh

      // then: the layer has the initial shadow
      expect(layer?.shadowColor) == Color.red.cgColor
      expect(layer?.shadowOpacity) == 0.5
      expect(layer?.shadowRadius) == 4
      expect(layer?.shadowOffset) == CGSize(width: 2, height: 2)
      expect(layer?.shadowPath) == CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 50), transform: nil)

      // when: the view scrolls with a new shadow set
      shadowColor = .blue
      shadowOpacity = 0.8
      shadowRadius = 8
      shadowOffset = CGSize(width: 5, height: 5)
      contentView.frame = CGRect(x: 0, y: 2, width: 100, height: 50)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: the scroll should not set the new shadow
      expect(layer?.shadowColor) == Color.red.cgColor
      expect(layer?.shadowOpacity) == 0.5
      expect(layer?.shadowRadius) == 4
      expect(layer?.shadowOffset) == CGSize(width: 2, height: 2)

      // when: the bounds change
      contentView.frame = CGRect(x: 0, y: 2, width: 100, height: 60)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: the shadow frame and path update while its configuration is kept
      expect(layer?.frame) == CGRect(x: 0, y: 0, width: 100, height: 60)
      expect(layer?.shadowPath) == CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 60), transform: nil)
      expect(layer?.shadowColor) == Color.red.cgColor
      expect(layer?.shadowOpacity) == 0.5
      expect(layer?.shadowRadius) == 4
      expect(layer?.shadowOffset) == CGSize(width: 2, height: 2)

      // when: the view is refreshed with a new shadow set
      shadowColor = .red
      shadowOpacity = 0.4
      shadowRadius = 7
      shadowOffset = CGSize(width: 2, height: 3)
      contentView.refresh()

      // then: the refresh should set the new shadow
      expect(layer?.shadowColor) == Color.red.cgColor
      expect(layer?.shadowOpacity) == 0.4
      expect(layer?.shadowRadius) == 7
      expect(layer?.shadowOffset) == CGSize(width: 2, height: 3)
    }
  }

  func test_shadow_boundsChange_updatesPathOnlyForRenderableResize() throws {
    for animationTiming in [nil, AnimationTiming.easeInEaseOut()] {
      // given: a layer with a local shadow path and an external input that requires refresh
      let window = TestWindow()
      let contentView = ComposeView()
      let viewport = CGRect(x: 0, y: 0, width: 200, height: 200)
      let frame = CGRect(x: 0, y: 0, width: 40, height: 40)
      var inset: CGFloat = 0
      var node = LayerNode().shadow(color: .red, opacity: 0.5, radius: 4, offset: .zero, path: { renderable in
        CGPath(rect: renderable.layer.bounds.insetBy(dx: inset, dy: inset), transform: nil)
      })
      _ = node.layout(containerSize: frame.size, context: ComposeNodeLayoutContext(scaleFactor: 1))
      let item = try unwrap(node.renderableItems(in: frame).first)
      let renderable = item.make(RenderableMakeContext(initialFrame: frame, contentView: contentView))
      let layer = renderable.layer
      window.layer.addSublayer(layer)

      // when: inserting at the already assigned frame
      item.update(renderable, RenderableUpdateContext(updateType: .insert, oldFrame: frame, newFrame: frame, previousRenderBounds: nil, renderBounds: viewport, animationTiming: nil, contentView: contentView, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision.disabled))

      // then: the initial shadow is applied without a size change
      let initialPath = CGPath(rect: layer.bounds, transform: nil)
      expect(layer.shadowPath) == initialPath
      expect(layer.shadowColor) == Color.red.cgColor
      expect(layer.shadowOpacity) == 0.5
      CATransaction.flush()
      inset = 2

      // when: only the viewport changes, including missing viewport history
      for previousBounds in [viewport, nil] {
        item.update(renderable, RenderableUpdateContext(updateType: .boundsChange, oldFrame: frame, newFrame: frame, previousRenderBounds: previousBounds, renderBounds: CGRect(x: 0, y: 20, width: 300, height: 250), animationTiming: animationTiming, contentView: contentView, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision(allowsTransitions: animationTiming != nil, allowsAnimations: animationTiming != nil, followsResize: animationTiming != nil)))

        // then: no path or animation update occurs without a renderable-size change
        expect(layer.shadowPath) == initialPath
        expect(layer.animationKeys()) == nil
      }

      // when: moving the renderable without changing its size
      let movedFrame = frame.offsetBy(dx: 10, dy: 20)
      layer.disableActions { layer.frame = movedFrame }
      item.update(renderable, RenderableUpdateContext(updateType: .boundsChange, oldFrame: frame, newFrame: movedFrame, previousRenderBounds: viewport, renderBounds: viewport, animationTiming: animationTiming, contentView: contentView, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision(allowsTransitions: animationTiming != nil, allowsAnimations: animationTiming != nil, followsResize: animationTiming != nil)))

      // then: the shadow path remains unchanged during position-only updates
      expect(layer.shadowPath) == initialPath
      expect(layer.animationKeys()) == nil

      // when: each dimension changes without a viewport resize, replacing any preceding path animation
      for size in [CGSize(width: 60, height: 40), CGSize(width: 60, height: 80)] {
        let oldFrame = layer.frame
        let previousPath = layer.presentation()?.shadowPath
        layer.disableActions { layer.frame.size = size }
        item.update(renderable, RenderableUpdateContext(updateType: .boundsChange, oldFrame: oldFrame, newFrame: layer.frame, previousRenderBounds: viewport, renderBounds: viewport, animationTiming: animationTiming, contentView: contentView, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision(allowsTransitions: animationTiming != nil, allowsAnimations: animationTiming != nil, followsResize: animationTiming != nil)))

        // then: the path is recalculated from the new local bounds
        let expectedPath = CGPath(rect: layer.bounds.insetBy(dx: inset, dy: inset), transform: nil)
        expect(layer.shadowPath) == expectedPath
        if animationTiming != nil {
          let animation = try unwrap(layer.animation(forKey: "shadowPath") as? CABasicAnimation)
          expect(try CFEqual(unwrap(animation.fromValue) as CFTypeRef, unwrap(previousPath))) == true
          expect(try CFEqual(unwrap(animation.toValue) as CFTypeRef, expectedPath)) == true
        } else {
          expect(layer.animation(forKey: "shadowPath")) == nil
        }
      }

      // when: explicit refresh changes an external input without changing the renderable's size
      inset = 4
      item.update(renderable, RenderableUpdateContext(updateType: .refresh, oldFrame: layer.frame, newFrame: layer.frame, previousRenderBounds: viewport, renderBounds: viewport, animationTiming: animationTiming, contentView: contentView, contentEvaluation: nil, animationDecision: ComposeView.AnimationDecision(allowsTransitions: animationTiming != nil, allowsAnimations: animationTiming != nil, followsResize: animationTiming != nil)))

      // then: refresh applies the path independently of the size comparison
      expect(layer.shadowPath) == CGPath(rect: layer.bounds.insetBy(dx: inset, dy: inset), transform: nil)
      expect(layer.shadowColor) == Color.red.cgColor
      expect(layer.animation(forKey: "shadowPath") != nil) == (animationTiming != nil)
      layer.removeAllAnimations()
    }
  }

  func test_shadows_followRenderableSizeDuringHostUpdates() throws {
    for hasFixedWidth in [true, false] {
      // given: all shadow APIs render local paths with a configurable inset
      var inset: CGFloat = 0
      var directLayer: CALayer?
      var viewLayer: CALayer?
      var dropLayer: CALayer?
      var innerLayer: CALayer?
      var directContext: RenderableUpdateContext?
      let width: FrameSize = hasFixedWidth ? .fixed(40) : .flexible
      let contentView = ComposeView {
        VStack(spacing: 0) {
          LayerNode()
            .shadow(color: .red, opacity: 0.5, radius: 4, offset: .zero, path: { renderable in
              CGPath(rect: renderable.layer.bounds.insetBy(dx: inset, dy: inset), transform: nil)
            })
            .frame(width: width, height: 40)
            .onUpdate { renderable, context in
              directLayer = renderable.layer
              directContext = context
            }
          ViewNode<BaseView>()
            .shadow(color: .red, opacity: 0.5, radius: 4, offset: .zero, path: { renderable in
              CGPath(rect: renderable.layer.bounds.insetBy(dx: inset, dy: inset), transform: nil)
            })
            .frame(width: width, height: 40)
            .onUpdate { renderable, _ in
              viewLayer = renderable.layer
            }
          DropShadowNode(color: .red, opacity: 0.5, radius: 4, offset: .zero, path: { size in
            CGPath(rect: CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset), transform: nil)
          })
          .frame(width: width, height: 40)
          .onUpdate { renderable, _ in
            dropLayer = renderable.layer
          }
          InnerShadowNode(color: .red, opacity: 0.5, radius: 4, offset: .zero, path: { size in
            CGPath(rect: CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset), transform: nil)
          })
          .frame(width: width, height: 40)
          .onUpdate { renderable, _ in
            innerLayer = renderable.layer
          }
        }
      }
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 200)
      contentView.refresh(animated: false)
      let layers = try [unwrap(directLayer), unwrap(viewLayer), unwrap(dropLayer), unwrap(innerLayer)]
      let initialWidth: CGFloat = hasFixedWidth ? 40 : 100

      // then: initial insertion configures the path even when the initial frame is already assigned
      for layer in layers {
        expect(layer.shadowPath) == CGPath(rect: CGRect(x: 0, y: 0, width: initialWidth, height: 40), transform: nil)
        expect(layer.shadowColor) == Color.red.cgColor
      }

      // when: the host resizes while the external path input changes without a refresh
      inset = 2
      contentView.frame.size.width = 200
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: flexible shadows update, while fixed-size shadows keep their old paths
      expect(directContext?.updateType) == .boundsChange
      expect(directLayer) === layers[0]
      expect(viewLayer) === layers[1]
      expect(dropLayer) === layers[2]
      expect(innerLayer) === layers[3]
      let resizedWidth: CGFloat = hasFixedWidth ? 40 : 200
      let expectedInset: CGFloat = hasFixedWidth ? 0 : inset
      for layer in layers {
        let rect = CGRect(x: 0, y: 0, width: resizedWidth, height: 40).insetBy(dx: expectedInset, dy: expectedInset)
        expect(layer.bounds.size) == CGSize(width: resizedWidth, height: 40)
        expect(layer.shadowPath) == CGPath(rect: rect, transform: nil)
      }

      // when: an explicit refresh applies the external input without another size change
      inset = 4
      contentView.refresh(animated: false)

      // then: all shadow APIs apply the new path
      expect(directContext?.updateType) == .refresh
      for layer in layers {
        let rect = CGRect(x: 0, y: 0, width: resizedWidth, height: 40).insetBy(dx: inset, dy: inset)
        expect(layer.shadowPath) == CGPath(rect: rect, transform: nil)
      }
    }
  }

  // MARK: - Z-Index

  func test_zIndex() {
    // the render pass computes the layer's `zPosition` as the z-index band plus a small items-order fraction,
    // so the tests assert the band via `floor`.

    // positive z index
    do {
      // given: a layer node with a z-index
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .zIndex(5)
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the layer's z position band matches the z-index
      expect(layer.map { floor($0.zPosition) }) == 5
    }

    // multiple modifiers (the outermost one wins)
    do {
      // given: a layer node with two z-index modifiers
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .zIndex(2)
          .zIndex(8) // this should win
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the outermost z-index wins
      expect(layer.map { floor($0.zPosition) }) == 8
    }

    // the outermost z-index wins across other modifiers in between
    do {
      // given: a layer node with two z-index modifiers separated by another modifier
      var layer: CALayer?
      let contentView = ComposeView {
        LayerNode()
          .zIndex(2)
          .frame(width: 50, height: 50)
          .zIndex(8) // this should win
          .onInsert { renderable, _ in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the outermost z-index wins
      expect(layer.map { floor($0.zPosition) }) == 8
    }

    // the z-index is re-applied on every render pass
    do {
      // given: a layer node with a captured z-index
      var layer: CALayer?
      var zIndex: CGFloat = 5

      let contentView = ComposeView {
        LayerNode()
          .zIndex(zIndex)
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh() // initial refresh

      // then: the layer uses the initial z-index
      expect(layer.map { floor($0.zPosition) }) == 5

      // when: the bounds change with a new z-index set
      zIndex = 10
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: the bounds change keeps the configured z-index
      expect(layer.map { floor($0.zPosition) }) == 5

      // when: the view is refreshed with a new z-index set
      zIndex = 3
      contentView.refresh()

      // then: the refresh picks up the new z-index
      expect(layer.map { floor($0.zPosition) }) == 3
    }
  }

  // MARK: - Interactive

  func test_interactive() {
    do {
      // given: a view node with the default interactive modifier
      var view: View?
      let contentView = ComposeView {
        ViewNode()
          .interactive()
          .onInsert { renderable, _ in
            view = renderable.view
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the view is interactive
      #if canImport(AppKit)
      expect(view?.ignoreHitTest) == false
      #endif

      #if canImport(UIKit)
      expect(view?.isUserInteractionEnabled) == true
      #endif
    }

    do {
      // given: a view node with interactive disabled
      var view: View?
      let contentView = ComposeView {
        ViewNode()
          .interactive(false)
          .onInsert { renderable, _ in
            view = renderable.view
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()

      // then: the view is not interactive
      #if canImport(AppKit)
      expect(view?.ignoreHitTest) == true
      #endif

      #if canImport(UIKit)
      expect(view?.isUserInteractionEnabled) == false
      #endif
    }

    // bounds changes keep configuration
    do {
      // given: a view node with a captured interactive state
      var view: View?
      var isInteractive: Bool = true

      let contentView = ComposeView {
        ViewNode()
          .interactive(isInteractive)
          .onUpdate { renderable, context in
            view = renderable.view
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh() // initial refresh

      // then: the view has the initial interactive state
      #if canImport(AppKit)
      expect(view?.ignoreHitTest) == false
      #endif

      #if canImport(UIKit)
      expect(view?.isUserInteractionEnabled) == true
      #endif

      // when: the bounds change with a new interactive state set
      isInteractive = false
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: the frame changes but interaction remains enabled
      expect(view?.frame) == CGRect(x: 0, y: 0, width: 100, height: 60)
      #if canImport(AppKit)
      expect(view?.ignoreHitTest) == false
      #endif

      #if canImport(UIKit)
      expect(view?.isUserInteractionEnabled) == true
      #endif

      // when: the bounds change with interaction enabled
      isInteractive = true
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 70)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: another bounds change keeps the configured interaction state
      #if canImport(AppKit)
      expect(view?.ignoreHitTest) == false
      #endif

      #if canImport(UIKit)
      expect(view?.isUserInteractionEnabled) == true
      #endif

      // when: the view is refreshed with a new interactive state set
      isInteractive = false
      contentView.refresh()

      // then: the refresh should set the new interactive state
      #if canImport(AppKit)
      expect(view?.ignoreHitTest) == true
      #endif

      #if canImport(UIKit)
      expect(view?.isUserInteractionEnabled) == false
      #endif
    }
  }

  func test_interactive_viewsWithSubviews_leaveTouchesAndClicksToTheContentBehind() throws {
    let contents: [(name: String, content: ComposeContent)] = [
      ("button", ButtonNode { _ in ColorNode(.red) } onTap: {}),
      ("compose view", ComposeViewNode { ViewNode() }),
      ("view with a subview", ViewNode(make: { _ in ViewWithSubview() })),
      ("stack", VStack { ButtonNode { _ in ColorNode(.red) } onTap: {} }),
    ]

    for (name, content) in contents {
      // given: content that is interactive over a view
      var isInteractive = true
      let viewBehind = View(frame: CGRect(x: 0, y: 0, width: 100, height: 50))
      let view = ComposeView {
        ZStack {
          ViewNode(viewBehind)
          VStack { content }.interactive(isInteractive)
        }
      }
      view.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      view.refresh(animated: false)
      let contentView = try unwrap(view.contentContainerView.subviews.last, name)
      contentView.layoutIfNeeded()

      // then: a view in the content is hit
      expect(contentView, name) !== viewBehind
      let contentHitView = try unwrap(hitView(in: view), name)
      expect(contentHitView.isDescendant(of: contentView), name) == true
      if contentView is ViewWithSubview {
        expect(contentHitView, name) !== contentView
      }

      // when: the content isn't interactive
      isInteractive = false
      view.refresh(animated: false)

      // then: the view behind it is hit instead
      expect(hitView(in: view), name) === viewBehind

      // when: the content is interactive again
      isInteractive = true
      view.refresh(animated: false)

      // then: the same view is hit again
      expect(hitView(in: view), name) === contentHitView
    }
  }

  func test_interactive_viewsWithSubviews_inFrontOfOthers() {
    // given: a small view with a subview between two wide ones that aren't interactive
    var bottomIsInteractive = false
    var topIsInteractive = false
    let views = [200, 50, 200].map { ViewWithSubview(frame: CGRect(x: 0, y: 0, width: $0, height: 50)) }
    let view = ComposeView {
      ZStack {
        ViewNode(views[0]).interactive(bottomIsInteractive)
        ViewNode(views[1])
        ViewNode(views[2]).interactive(topIsInteractive)
      }
    }
    view.frame = CGRect(x: 0, y: 0, width: 200, height: 50)
    view.refresh(animated: false)
    views.forEach { $0.layoutIfNeeded() }

    // then: the small view is hit through the top one, and none of them is hit beside it
    expect(hitView(in: view, at: CGPoint(x: 100, y: 25))?.isDescendant(of: views[1])) == true
    let viewBesideSmallView = hitView(in: view, at: CGPoint(x: 10, y: 25))
    expect(viewBesideSmallView) != nil
    for candidate in views {
      expect(viewBesideSmallView?.isDescendant(of: candidate)) == false
    }

    // when: the bottom view is interactive
    bottomIsInteractive = true
    view.refresh(animated: false)

    // then: the small view is still hit in front of it, and the bottom one is hit beside it
    expect(hitView(in: view, at: CGPoint(x: 100, y: 25))?.isDescendant(of: views[1])) == true
    expect(hitView(in: view, at: CGPoint(x: 10, y: 25))?.isDescendant(of: views[0])) == true

    // when: the top view is interactive
    topIsInteractive = true
    view.refresh(animated: false)

    // then: it's hit everywhere
    expect(hitView(in: view, at: CGPoint(x: 100, y: 25))?.isDescendant(of: views[2])) == true
    expect(hitView(in: view, at: CGPoint(x: 10, y: 25))?.isDescendant(of: views[2])) == true
  }

  /// Returns the view in a compose view that gets a touch or a click at a point, the center by default.
  private func hitView(in view: ComposeView, at point: CGPoint? = nil) -> View? {
    let point = point ?? CGPoint(x: view.bounds.midX, y: view.bounds.midY)
    #if canImport(AppKit)
    return view.hitTest(point)
    #endif

    #if canImport(UIKit)
    return view.hitTest(point, with: nil)
    #endif
  }

  // MARK: - Rasterization

  func test_rasterize() {
    // given: a layer node with rasterization disabled
    var layer: CALayer?
    let contentView = ComposeView {
      LayerNode()
        .rasterize(nil)
        .onInsert { renderable, _ in
          layer = renderable.layer
        }
    }

    // when: the view is sized and refreshed
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    contentView.refresh()

    // then: the layer is not rasterized
    expect(layer?.shouldRasterize) == false
    expect(layer?.rasterizationScale) == 1

    // when: the content is updated with a rasterization scale
    contentView.setContent {
      LayerNode()
        .rasterize(3)
        .onInsert { renderable, _ in
          layer = renderable.layer
        }
    }
    contentView.refresh()

    // then: the layer is rasterized with the scale
    expect(layer?.shouldRasterize) == true
    expect(layer?.rasterizationScale) == 3

    // bounds changes keep configuration
    do {
      // given: a layer node with a captured rasterization scale
      var layer: CALayer?
      var rasterizeScale: CGFloat? = 2

      let contentView = ComposeView {
        LayerNode()
          .rasterize(rasterizeScale)
          .onUpdate { renderable, context in
            layer = renderable.layer
          }
      }

      // when: the view is sized and refreshed
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh() // initial refresh

      // then: the layer has the initial rasterize settings
      expect(layer?.shouldRasterize) == true
      expect(layer?.rasterizationScale) == 2

      // when: the bounds change with new rasterize settings set
      rasterizeScale = nil
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: the frame changes but the configured rasterization is kept
      expect(layer?.frame) == CGRect(x: 0, y: 0, width: 100, height: 60)
      expect(layer?.shouldRasterize) == true
      expect(layer?.rasterizationScale) == 2

      // when: the bounds change with rasterization enabled
      rasterizeScale = 3
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 70)
      contentView.setNeedsLayout()
      contentView.layoutIfNeeded()

      // then: another bounds change keeps the configured rasterization
      expect(layer?.shouldRasterize) == true
      expect(layer?.rasterizationScale) == 2

      // when: the view is refreshed with new rasterize settings set
      rasterizeScale = nil
      contentView.refresh()

      // then: the refresh should set the new rasterize settings
      expect(layer?.shouldRasterize) == false
      expect(layer?.rasterizationScale) == 1
    }
  }

  // MARK: - Update types

  func test_layerModifiers_boundsChanges_keepProperties() throws {
    for isEnabled in [true, false] {
      // given: a layer with properties that differ from the modifier configuration
      let contentView = ComposeView()
      let layer = CALayer()
      layer.backgroundColor = Color.red.cgColor
      layer.opacity = 0.25
      layer.borderColor = Color.green.cgColor
      layer.borderWidth = 2
      layer.cornerRadius = 10
      layer.cornerCurve = .continuous
      layer.masksToBounds = isEnabled
      layer.shouldRasterize = isEnabled
      layer.rasterizationScale = isEnabled ? 2 : 1
      let item = try firstRenderableItem(
        of: LayerNode()
          .backgroundColor(.blue)
          .opacity(0.75)
          .border(color: .yellow, width: 6)
          .cornerRadius(20, cornerCurve: .circular)
          .masksToBounds(!isEnabled)
          .rasterize(isEnabled ? nil : 3)
      ).unwrap()

      let previousRenderBounds = CGRect(x: 0, y: 0, width: 100, height: 50)
      for renderBounds in [previousRenderBounds.offsetBy(dx: 0, dy: 20), CGRect(x: 0, y: 0, width: 100, height: 60)] {
        // when: a bounds change provides an animation timing
        item.update(.layer(layer), RenderableUpdateContext(
          updateType: .boundsChange,
          oldFrame: item.frame,
          newFrame: CGRect(x: 0, y: 0, width: 100, height: 60),
          previousRenderBounds: previousRenderBounds,
          renderBounds: renderBounds,
          animationTiming: .easeInEaseOut(duration: 1),
          contentView: contentView,
          contentEvaluation: nil,
          animationDecision: ComposeView.AnimationDecision.all
        ))

        // then: every property is kept without adding animations
        expect(layer.backgroundColor) == Color.red.cgColor
        expect(layer.opacity) == 0.25
        expect(layer.borderColor) == Color.green.cgColor
        expect(layer.borderWidth) == 2
        expect(layer.cornerRadius) == 10
        expect(layer.cornerCurve) == .continuous
        expect(layer.masksToBounds) == isEnabled
        expect(layer.shouldRasterize) == isEnabled
        expect(layer.rasterizationScale) == (isEnabled ? 2 : 1)
        expect(layer.animationKeys()) == nil
      }

      // when: the same item receives an explicit refresh
      item.update(.layer(layer), RenderableUpdateContext(
        updateType: .refresh,
        oldFrame: item.frame,
        newFrame: item.frame,
        previousRenderBounds: .zero,
        renderBounds: .zero,
        animationTiming: nil,
        contentView: contentView,
        contentEvaluation: nil,
        animationDecision: ComposeView.AnimationDecision.disabled
      ))

      // then: refresh applies every configured property without animation
      expect(layer.backgroundColor) == Color.blue.cgColor
      expect(layer.opacity) == 0.75
      expect(layer.borderColor) == Color.yellow.cgColor
      expect(layer.borderWidth) == 6
      expect(layer.cornerRadius) == 20
      expect(layer.cornerCurve) == .circular
      expect(layer.masksToBounds) == !isEnabled
      expect(layer.shouldRasterize) == !isEnabled
      expect(layer.rasterizationScale) == (isEnabled ? 1 : 3)
      expect(layer.animationKeys()) == nil
    }
  }

  func test_layerModifiers_refresh_animated() throws {
    for hasColors in [false, true] {
      // given: a layer with existing attributes and optional colors
      let contentView = ComposeView()
      let layer = CALayer()
      layer.backgroundColor = hasColors ? Color.red.cgColor : nil
      layer.opacity = 0.25
      layer.borderColor = hasColors ? Color.green.cgColor : nil
      layer.borderWidth = 2
      layer.cornerRadius = 10
      layer.cornerCurve = .continuous
      let item = try firstRenderableItem(
        of: LayerNode()
          .backgroundColor(.blue)
          .opacity(0.75)
          .border(color: .yellow, width: 6)
          .cornerRadius(20, cornerCurve: .circular)
      ).unwrap()

      // when: a refresh applies new attributes with animation
      item.update(.layer(layer), RenderableUpdateContext(
        updateType: .refresh,
        oldFrame: item.frame,
        newFrame: item.frame,
        previousRenderBounds: .zero,
        renderBounds: .zero,
        animationTiming: .easeInEaseOut(duration: 1),
        contentView: contentView,
        contentEvaluation: nil,
        animationDecision: ComposeView.AnimationDecision.all
      ))

      // then: the model layer has the newly supplied attributes
      expect(layer.backgroundColor) == Color.blue.cgColor
      expect(layer.opacity) == 0.75
      expect(layer.borderColor) == Color.yellow.cgColor
      expect(layer.borderWidth) == 6
      expect(layer.cornerRadius) == 20
      expect(layer.cornerCurve) == .circular

      // then: color animations use the previous color or a clear fallback
      let backgroundAnimation = try (layer.animation(forKey: "backgroundColor") as? CABasicAnimation).unwrap()
      expect(backgroundAnimation.fromValue as! CGColor) == (hasColors ? Color.red.cgColor : Color.clear.cgColor) // swiftlint:disable:this force_cast
      expect(backgroundAnimation.toValue as! CGColor) == Color.blue.cgColor // swiftlint:disable:this force_cast
      expect(backgroundAnimation.isAdditive) == false
      let borderColorAnimation = try (layer.animation(forKey: "borderColor") as? CABasicAnimation).unwrap()
      expect(borderColorAnimation.fromValue as! CGColor) == (hasColors ? Color.green.cgColor : Color.clear.cgColor) // swiftlint:disable:this force_cast
      expect(borderColorAnimation.toValue as! CGColor) == Color.yellow.cgColor // swiftlint:disable:this force_cast
      expect(borderColorAnimation.isAdditive) == false

      // then: scalar animations preserve their additive deltas
      let opacityAnimation = try (layer.animation(forKey: "opacity") as? CABasicAnimation).unwrap()
      expect(opacityAnimation.fromValue as? Float) == -0.5
      expect(opacityAnimation.toValue as? Float) == 0
      expect(opacityAnimation.isAdditive) == true
      let borderWidthAnimation = try (layer.animation(forKey: "borderWidth") as? CABasicAnimation).unwrap()
      expect(borderWidthAnimation.fromValue as? CGFloat) == -4
      expect(borderWidthAnimation.toValue as? CGFloat) == 0
      expect(borderWidthAnimation.isAdditive) == true
      let cornerRadiusAnimation = try (layer.animation(forKey: "cornerRadius") as? CABasicAnimation).unwrap()
      expect(cornerRadiusAnimation.fromValue as? CGFloat) == -10
      expect(cornerRadiusAnimation.toValue as? CGFloat) == 0
      expect(cornerRadiusAnimation.isAdditive) == true
      for animation in [backgroundAnimation, opacityAnimation, borderColorAnimation, borderWidthAnimation, cornerRadiusAnimation] {
        expect(animation.duration) == 1
        expect(animation.timingFunction) == CAMediaTimingFunction(name: .easeInEaseOut)
      }
    }
  }

  func test_interactive_boundsChanges_keepState() throws {
    for isEnabled in [true, false] {
      // given: a view whose interaction state differs from the modifier configuration
      let contentView = ComposeView()
      let view = View()
      #if canImport(AppKit)
      view.ignoreHitTest = !isEnabled
      #endif
      #if canImport(UIKit)
      view.isUserInteractionEnabled = isEnabled
      #endif
      let item = try firstRenderableItem(of: ViewNode().interactive(!isEnabled)).unwrap()

      let previousRenderBounds = CGRect(x: 0, y: 0, width: 100, height: 50)
      for renderBounds in [previousRenderBounds.offsetBy(dx: 0, dy: 20), CGRect(x: 0, y: 0, width: 100, height: 60)] {
        // when: the modifier receives a bounds change
        item.update(.view(view), RenderableUpdateContext(
          updateType: .boundsChange,
          oldFrame: item.frame,
          newFrame: CGRect(x: 0, y: 0, width: 100, height: 60),
          previousRenderBounds: previousRenderBounds,
          renderBounds: renderBounds,
          animationTiming: nil,
          contentView: contentView,
          contentEvaluation: nil,
          animationDecision: ComposeView.AnimationDecision.disabled
        ))

        // then: the existing interaction state is kept
        #if canImport(AppKit)
        expect(view.ignoreHitTest) == !isEnabled
        #endif
        #if canImport(UIKit)
        expect(view.isUserInteractionEnabled) == isEnabled
        #endif
      }

      // when: the same item receives an explicit refresh
      item.update(.view(view), RenderableUpdateContext(
        updateType: .refresh,
        oldFrame: item.frame,
        newFrame: item.frame,
        previousRenderBounds: .zero,
        renderBounds: .zero,
        animationTiming: nil,
        contentView: contentView,
        contentEvaluation: nil,
        animationDecision: ComposeView.AnimationDecision.disabled
      ))

      // then: refresh applies the configured interaction state
      #if canImport(AppKit)
      expect(view.ignoreHitTest) == isEnabled
      #endif
      #if canImport(UIKit)
      expect(view.isUserInteractionEnabled) == !isEnabled
      #endif
    }
  }

  func test_interactive_nonView_preservesLayer() throws {
    for isEnabled in [true, false] {
      // given: an interactive modifier applied to a non-view renderable
      let contentView = ComposeView()
      let layer = CALayer()
      layer.opacity = 0.5
      layer.backgroundColor = Color.red.cgColor
      let item = try firstRenderableItem(of: LayerNode().interactive(isEnabled)).unwrap()

      let previousRenderBounds = CGRect(x: 0, y: 0, width: 100, height: 50)
      let scenarios: [(RenderableUpdateType, CGRect)] = [
        (.insert, previousRenderBounds),
        (.refresh, previousRenderBounds),
        (.boundsChange, previousRenderBounds.offsetBy(dx: 0, dy: 20)),
        (.boundsChange, CGRect(x: 0, y: 0, width: 100, height: 60)),
      ]
      for (updateType, renderBounds) in scenarios {
        // when: the modifier receives an update for the layer
        item.update(.layer(layer), RenderableUpdateContext(
          updateType: updateType,
          oldFrame: item.frame,
          newFrame: item.frame,
          previousRenderBounds: previousRenderBounds,
          renderBounds: renderBounds,
          animationTiming: nil,
          contentView: contentView,
          contentEvaluation: nil,
          animationDecision: ComposeView.AnimationDecision.disabled
        ))

        // then: the non-view renderable keeps its properties
        expect(layer.opacity) == 0.5
        expect(layer.backgroundColor) == Color.red.cgColor
      }

      // when: the modifier resets the non-view renderable for reuse
      item.resetForReuse?(.layer(layer))

      // then: the layer properties are unchanged
      expect(layer.opacity) == 0.5
      expect(layer.backgroundColor) == Color.red.cgColor
    }
  }

  // MARK: - Reset for reuse

  func test_resetForReuse_border_defaultColorWithAWidth_resetsTheWidth() {
    // given: a layer with the default border color and a border width
    let layer = CALayer()
    layer.borderWidth = 2

    // when: resetting the border for reuse
    RenderableUpdateKey.border.resetForReuse(.layer(layer))

    // then: the border width is reset, and the border color stays a fresh layer's
    expect(layer.borderWidth) == 0
    expect(layer.borderColor) == CALayer().borderColor
  }

  func test_layerModifiers_resetForReuse_resetsModifiedProperties() {
    // an item with a built-in layer modifier has a `resetForReuse` block that resets the property the modifier set
    // back to the value a freshly made layer would have, so a recycled layer never leaks state into a
    // differently-configured reuse.

    // backgroundColor
    do {
      // given: a layer with a background color set
      let layer = CALayer()
      layer.backgroundColor = Color.red.cgColor

      // when: the reset for reuse block runs
      firstRenderableItem(of: LayerNode().backgroundColor(.red))?.resetForReuse?(.layer(layer))

      // then: the background color is reset
      expect(layer.backgroundColor) == nil
    }

    // opacity
    do {
      // given: a layer with an opacity set
      let layer = CALayer()
      layer.opacity = 0.3

      // when: the reset for reuse block runs
      firstRenderableItem(of: LayerNode().opacity(0.3))?.resetForReuse?(.layer(layer))

      // then: the opacity is reset
      expect(layer.opacity) == 1
    }

    // border
    do {
      // given: a layer with a border set
      let layer = CALayer()
      layer.borderColor = Color.red.cgColor
      layer.borderWidth = 4

      // when: the reset for reuse block runs
      firstRenderableItem(of: LayerNode().border(color: .red, width: 4))?.resetForReuse?(.layer(layer))

      // then: the border is reset
      expect(layer.borderColor) == CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
      expect(layer.borderWidth) == 0
    }

    // cornerRadius
    do {
      // given: a layer with a corner radius set
      let layer = CALayer()
      layer.cornerRadius = 10
      layer.cornerCurve = .circular

      // when: the reset for reuse block runs
      firstRenderableItem(of: LayerNode().cornerRadius(10))?.resetForReuse?(.layer(layer))

      // then: the corner radius and corner curve are reset
      expect(layer.cornerRadius) == 0
      expect(layer.cornerCurve) == .continuous
    }

    // masksToBounds
    do {
      // given: a layer with masksToBounds set
      let layer = CALayer()
      layer.masksToBounds = true

      // when: the reset for reuse block runs
      firstRenderableItem(of: LayerNode().masksToBounds(true))?.resetForReuse?(.layer(layer))

      // then: masksToBounds is reset
      expect(layer.masksToBounds) == false
    }

    // shadow
    do {
      // given: a layer with a shadow set
      let layer = CALayer()
      layer.shadowColor = Color.red.cgColor
      layer.shadowOpacity = 0.8
      layer.shadowRadius = 12
      layer.shadowOffset = CGSize(width: 5, height: 5)
      layer.shadowPath = CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil)

      // when: the reset for reuse block runs
      firstRenderableItem(of: LayerNode().shadow(color: .red, opacity: 0.8, radius: 12, offset: CGSize(width: 5, height: 5), path: nil))?
        .resetForReuse?(.layer(layer))

      // then: the shadow is reset
      expect(layer.shadowOpacity) == 0
      expect(layer.shadowColor) == CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
      expect(layer.shadowRadius) == 3
      expect(layer.shadowOffset) == CGSize(width: 0, height: -3)
      expect(layer.shadowPath) == nil
    }

    // zIndex: the modifier sets the item's z-index attribute instead of modifying the layer, so it adds no
    // `resetForReuse`. the render pass owns the layer's `zPosition` and resets it when the renderable is pooled
    // (see `ComposeView_RenderReuseTests.test_pooledRenderable_zPositionIsReset`).
    do {
      // given: a renderable item from a node with a z-index
      let item = firstRenderableItem(of: LayerNode().zIndex(7))

      // then: the item has the z-index attribute and no reset block
      expect(item?.zIndex) == 7
      expect(item?.resetForReuse) == nil
    }

    // interactive
    do {
      // given: a view with interaction disabled
      let view = View()
      #if canImport(AppKit)
      view.ignoreHitTest = true
      #endif
      #if canImport(UIKit)
      view.isUserInteractionEnabled = false
      #endif

      // when: the reset for reuse block runs
      firstRenderableItem(of: ViewNode().interactive(true))?.resetForReuse?(.view(view))

      // then: the interaction state is reset
      #if canImport(AppKit)
      expect(view.ignoreHitTest) == false
      #endif
      #if canImport(UIKit)
      expect(view.isUserInteractionEnabled) == true
      #endif
    }

    // rasterize
    do {
      // given: a layer with rasterization set
      let layer = CALayer()
      layer.shouldRasterize = true
      layer.rasterizationScale = 3

      // when: the reset for reuse block runs
      firstRenderableItem(of: LayerNode().rasterize(3))?.resetForReuse?(.layer(layer))

      // then: the rasterization is reset
      expect(layer.shouldRasterize) == false
      expect(layer.rasterizationScale) == 1
    }
  }

  // MARK: - Animated and Non-animated Updates

  func test_layerModifiers_animatedUpdate_animatesOnlyTheChangedValue() throws {
    let baseItem = try styledItem()
    let changedItems: [(keyPath: String, item: RenderableItem)] = try [
      ("backgroundColor", styledItem(backgroundColor: .yellow)),
      ("opacity", styledItem(opacity: 0.8)),
      ("borderColor", styledItem(borderColor: .yellow)),
      ("borderWidth", styledItem(borderWidth: 5)),
      ("cornerRadius", styledItem(cornerRadius: 8)),
      ("shadowColor", styledItem(shadowColor: .yellow)),
      ("shadowOpacity", styledItem(shadowOpacity: 0.9)),
      ("shadowRadius", styledItem(shadowRadius: 6)),
      ("shadowOffset", styledItem(shadowOffset: CGSize(width: 3, height: 4))),
      ("shadowPath", styledItem(shadowPathInset: 2)),
    ]
    for (keyPath, changedItem) in changedItems {
      // given: a layer styled by every layer modifier without animation
      let layer = CALayer()
      layer.frame = baseItem.frame
      refresh(.layer(layer), with: baseItem, animationTiming: nil)

      // when: refreshing with animation and nothing changed
      refresh(.layer(layer), with: baseItem, animationTiming: .easeInEaseOut(duration: 1))

      // then: nothing animates
      expect(layer.animationKeys(), keyPath) == nil

      // when: refreshing with animation and one value changed
      refresh(.layer(layer), with: changedItem, animationTiming: .easeInEaseOut(duration: 1))

      // then: only that value animates
      expect(layer.animationKeys(), keyPath) == [keyPath]
      let animation = try layer.animation(forKey: keyPath).unwrap()

      // when: refreshing with animation again while the change animates, nothing changed
      refresh(.layer(layer), with: changedItem, animationTiming: .easeInEaseOut(duration: 2))

      // then: the in-flight animation is kept, instead of being replaced or joined by one that changes nothing
      expect(layer.animationKeys(), keyPath) == [keyPath]
      expect(layer.animation(forKey: keyPath), keyPath) === animation
    }
  }

  func test_layerModifiers_nonAnimatedUpdate_continuesInFlightAnimationsToTheNewValue() throws {
    let baseItem = try styledItem()
    let insetPath = CGPath(rect: baseItem.frame.insetBy(dx: 4, dy: 4), transform: nil)
    let changes: [(keyPath: String, changedItem: RenderableItem, newItem: RenderableItem, newValue: Any)] = try [
      ("backgroundColor", styledItem(backgroundColor: .yellow), styledItem(backgroundColor: .cyan), Color.cyan.cgColor),
      ("opacity", styledItem(opacity: 0.8), styledItem(opacity: 0.2), Float(0.2)),
      ("borderColor", styledItem(borderColor: .yellow), styledItem(borderColor: .cyan), Color.cyan.cgColor),
      ("borderWidth", styledItem(borderWidth: 5), styledItem(borderWidth: 7), CGFloat(7)),
      ("cornerRadius", styledItem(cornerRadius: 8), styledItem(cornerRadius: 12), CGFloat(12)),
      ("shadowColor", styledItem(shadowColor: .yellow), styledItem(shadowColor: .cyan), Color.cyan.cgColor),
      ("shadowOpacity", styledItem(shadowOpacity: 0.9), styledItem(shadowOpacity: 0.6), Float(0.6)),
      ("shadowRadius", styledItem(shadowRadius: 6), styledItem(shadowRadius: 9), CGFloat(9)),
      ("shadowOffset", styledItem(shadowOffset: CGSize(width: 3, height: 4)), styledItem(shadowOffset: CGSize(width: 5, height: 6)), CGSize(width: 5, height: 6)),
      ("shadowPath", styledItem(shadowPathInset: 2), styledItem(shadowPathInset: 4), insetPath),
    ]
    for (keyPath, changedItem, newItem, newValue) in changes {
      // given: a layer with one value animating to a new one over a second
      let layer = CALayer()
      layer.frame = baseItem.frame
      refresh(.layer(layer), with: baseItem, animationTiming: nil)
      refresh(.layer(layer), with: changedItem, animationTiming: .easeInEaseOut(duration: 1))

      // when: a non-animated update sets another value
      refresh(.layer(layer), with: newItem, animationTiming: nil)

      // then: an ease-out glide to the other value replaces the animation, landing when it would have
      expect((layer.value(forKeyPath: keyPath) as AnyObject).isEqual(newValue), keyPath) == true
      expect(layer.animationKeys(), keyPath) == [keyPath]
      let glide = try (layer.animation(forKey: keyPath) as? CABasicAnimation).unwrap()
      expect(glide.timingFunction, keyPath) == CAMediaTimingFunction(name: .easeOut)
      expect(glide.duration, keyPath) == 1

      // when: another non-animated update with the same values
      refresh(.layer(layer), with: newItem, animationTiming: nil)

      // then: the glide is kept
      expect(layer.animation(forKey: keyPath), keyPath) === glide
    }
  }

  func test_shadow_nonAnimatedUpdate_withoutPath_removesTheInFlightPathAnimation() throws {
    // given: a layer whose shadow path animates to an inset path
    let layer = CALayer()
    let baseItem = try styledItem()
    layer.frame = baseItem.frame
    refresh(.layer(layer), with: baseItem, animationTiming: nil)
    try refresh(.layer(layer), with: styledItem(shadowPathInset: 2), animationTiming: .easeInEaseOut(duration: 1))
    expect(layer.animation(forKey: "shadowPath")) != nil

    // when: a non-animated update removes the path
    let item = try firstRenderableItem(of: LayerNode().shadow(color: .blue, opacity: 0.3, radius: 3, offset: CGSize(width: 1, height: 2), path: nil)).unwrap()
    refresh(.layer(layer), with: item, animationTiming: nil)

    // then: the shadow follows the layer's content right away, instead of the animation heading on to the old path
    expect(layer.shadowPath) == nil
    expect(layer.animation(forKey: "shadowPath")) == nil
  }

  func test_opacity_resetForReuse_resetsTheBackingViewAlpha() throws {
    // given: a view-backed renderable whose opacity modifier animated to 0.3, which sets the layer's opacity and the
    // view's alpha
    let view = BaseView()
    let renderable = Renderable.view(view)
    let item = try firstRenderableItem(of: ViewNode(view).opacity(0.3)).unwrap()
    refresh(renderable, with: item, animationTiming: .easeInEaseOut(duration: 1))
    expect(view.alpha).to(beApproximatelyEqual(to: 0.3, within: 1e-6))

    // when: the reset for reuse block runs
    item.resetForReuse?(renderable)

    // then: the view's alpha is back to 1 along with the layer's opacity, so a reuse without the modifier isn't faded
    expect(view.alpha) == 1
    expect(renderable.layer.opacity) == 1
  }

  func test_opacity_nonAnimatedUpdate_keepsTheBackingViewAlphaInSync() throws {
    // given: a view-backed renderable whose opacity modifier animated to 0.3, which sets the layer's opacity and the
    // view's alpha
    let view = BaseView()
    let renderable = Renderable.view(view)
    try refresh(renderable, with: firstRenderableItem(of: ViewNode(view).opacity(0.3)).unwrap(), animationTiming: .easeInEaseOut(duration: 1))
    expect(view.alpha).to(beApproximatelyEqual(to: 0.3, within: 1e-6))

    // when: a non-animated update sets the opacity back to 1
    let item = try firstRenderableItem(of: ViewNode(view).opacity(1)).unwrap()
    refresh(renderable, with: item, animationTiming: nil)

    // then: the view's alpha follows the layer's opacity
    expect(renderable.layer.opacity) == 1
    expect(view.alpha) == 1

    // when: the reset for reuse block runs, with the layer's opacity already at 1
    item.resetForReuse?(renderable)

    // then: the view isn't left faded
    expect(view.alpha) == 1
  }

  // MARK: - Stacked Modifiers

  func test_stackedModifiers_applyOnlyTheOutermost() throws {
    // each case stacks two modifiers of one property with an `onUpdate` block between them, which checks whether the
    // property still has its default value where the inner modifier would have set it
    struct Case {
      let name: String
      let renderable: Renderable
      let node: (_ checkBetween: @escaping (Renderable) -> Void) -> any ComposeNode
      let hasDefaultValue: (Renderable) -> Bool
      let hasOuterValue: (Renderable) -> Bool
    }

    let view = BaseView()
    let cases: [Case] = [
      Case(
        name: "backgroundColor",
        renderable: .layer(CALayer()),
        node: { checkBetween in
          LayerNode().backgroundColor(.red).onUpdate { renderable, _ in checkBetween(renderable) }.backgroundColor(.blue)
        },
        hasDefaultValue: { $0.layer.backgroundColor == nil },
        hasOuterValue: { $0.layer.backgroundColor == Color.blue.cgColor }
      ),
      Case(
        name: "opacity",
        renderable: .layer(CALayer()),
        node: { checkBetween in
          LayerNode().opacity(0.3).onUpdate { renderable, _ in checkBetween(renderable) }.opacity(0.6)
        },
        hasDefaultValue: { $0.layer.opacity == 1 },
        hasOuterValue: { $0.layer.opacity == 0.6 }
      ),
      Case(
        name: "border",
        renderable: .layer(CALayer()),
        node: { checkBetween in
          LayerNode().border(color: .red, width: 1).onUpdate { renderable, _ in checkBetween(renderable) }.border(color: .blue, width: 2)
        },
        hasDefaultValue: { $0.layer.borderWidth == 0 },
        hasOuterValue: { $0.layer.borderWidth == 2 && $0.layer.borderColor == Color.blue.cgColor }
      ),
      Case(
        name: "cornerRadius",
        renderable: .layer(CALayer()),
        node: { checkBetween in
          LayerNode().cornerRadius(4).onUpdate { renderable, _ in checkBetween(renderable) }.cornerRadius(8)
        },
        hasDefaultValue: { $0.layer.cornerRadius == 0 },
        hasOuterValue: { $0.layer.cornerRadius == 8 }
      ),
      Case(
        name: "masksToBounds",
        renderable: .layer(CALayer()),
        node: { checkBetween in
          LayerNode().masksToBounds(true).onUpdate { renderable, _ in checkBetween(renderable) }.masksToBounds(true)
        },
        hasDefaultValue: { !$0.layer.masksToBounds },
        hasOuterValue: { $0.layer.masksToBounds }
      ),
      Case(
        name: "shadow",
        renderable: .layer(CALayer()),
        node: { checkBetween in
          LayerNode()
            .shadow(color: .red, opacity: 0.3, radius: 2, offset: CGSize(width: 1, height: 1), path: nil)
            .onUpdate { renderable, _ in checkBetween(renderable) }
            .shadow(color: .blue, opacity: 0.6, radius: 4, offset: CGSize(width: 2, height: 2), path: nil)
        },
        hasDefaultValue: { $0.layer.shadowOpacity == 0 },
        hasOuterValue: { $0.layer.shadowOpacity == 0.6 && $0.layer.shadowRadius == 4 && $0.layer.shadowColor == Color.blue.cgColor }
      ),
      Case(
        name: "interactive",
        renderable: .view(view),
        node: { checkBetween in
          ViewNode(view).interactive(false).onUpdate { renderable, _ in checkBetween(renderable) }.interactive(false)
        },
        hasDefaultValue: { $0.isInteractive },
        hasOuterValue: { !$0.isInteractive }
      ),
      Case(
        name: "rasterize",
        renderable: .layer(CALayer()),
        node: { checkBetween in
          LayerNode().rasterize(2).onUpdate { renderable, _ in checkBetween(renderable) }.rasterize(3)
        },
        hasDefaultValue: { !$0.layer.shouldRasterize },
        hasOuterValue: { $0.layer.shouldRasterize && $0.layer.rasterizationScale == 3 }
      ),
    ]

    for testCase in cases {
      // given: the stacked modifiers' renderable item
      var hasDefaultValueBetween: Bool?
      let item = try firstRenderableItem(of: testCase.node { hasDefaultValueBetween = testCase.hasDefaultValue($0) }).unwrap()

      // when: a non-animated update
      refresh(testCase.renderable, with: item, animationTiming: nil)

      // then: the inner modifier doesn't apply its value, and the outer one does
      expect(hasDefaultValueBetween, testCase.name) == true
      expect(testCase.hasOuterValue(testCase.renderable), testCase.name) == true

      // when: an animated update with the same values
      refresh(testCase.renderable, with: item, animationTiming: .easeInEaseOut(duration: 1))

      // then: nothing animates, as the inner value never reaches the layer to animate through
      expect(testCase.renderable.layer.animationKeys(), testCase.name) == nil
    }
  }

  func test_stackedModifiers_splitByANode_applyOnlyTheOutermost() throws {
    // given: two opacity modifiers split by a padding node, which the modifiers don't coalesce across, with an
    // `onUpdate` block after the inner one
    var opacityBetween: Float?
    let renderable = Renderable.layer(CALayer())
    let item = try firstRenderableItem(
      of: LayerNode()
        .opacity(0.3)
        .onUpdate { renderable, _ in opacityBetween = renderable.layer.opacity }
        .padding(4)
        .opacity(0.6)
    ).unwrap()

    // when: a non-animated update
    refresh(renderable, with: item, animationTiming: nil)

    // then: the inner modifier doesn't apply its value, and the outer one does
    expect(opacityBetween) == 1
    expect(renderable.layer.opacity) == 0.6

    // when: an animated update with the same value
    refresh(renderable, with: item, animationTiming: .easeInEaseOut(duration: 1))

    // then: nothing animates
    expect(renderable.layer.animationKeys()) == nil
  }

  func test_stackedOpacity_animatedRefresh_doesNotAnimateThroughTheInnerValue() {
    // given: a rendered layer node with two opacity modifiers and an animation
    var layer: CALayer?
    let contentView = ComposeView {
      LayerNode()
        .opacity(0.3)
        .opacity(1)
        .animation(.easeInEaseOut(duration: 1))
        .onUpdate { renderable, _ in
          layer = renderable.layer
        }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    contentView.refresh()

    // when: an animated refresh with the same values
    contentView.refresh(animated: true)

    // then: the layer shows the outer opacity without animating, where it used to add opposing opacity animations
    // that the render server showed as a dip to the inner value
    expect(layer?.opacity) == 1
    expect(layer?.animationKeys()) == nil
  }

  // MARK: - Opacity Animations

  func test_opacity_animatedUpdate_goesOnFromTheShownOpacity() throws {
    // given: a layer fading from 1 to 0.2, halfway through at 0.6
    let layer = CALayer()
    let renderable = Renderable.layer(layer)
    try refresh(renderable, with: opacityItem(0.2), animationTiming: nil)
    addInFlightOpacityAnimation(to: layer, from: 0.8, progress: 0.5, duration: 10)

    // when: an animated update reverses the change
    try refresh(renderable, with: opacityItem(1), animationTiming: .linear(duration: 1))

    // then: one animation goes on from the shown 0.6 to 1, over the update's duration
    try layer.expectOneFade(from: 0.6, to: 1, duration: 1)
  }

  func test_opacity_nonAnimatedUpdate_continuesTheInFlightAnimation() throws {
    // given: a layer fading from 1 to 0.2 over 10 s, halfway through at 0.6
    let layer = CALayer()
    let renderable = Renderable.layer(layer)
    try refresh(renderable, with: opacityItem(0.2), animationTiming: nil)
    addInFlightOpacityAnimation(to: layer, from: 0.8, progress: 0.5, duration: 10)

    // when: a non-animated update sets the opacity to 1
    try refresh(renderable, with: opacityItem(1), animationTiming: nil)

    // then: an ease-out glide replaces the fade, from the shown 0.6 to 1, landing when the fade would have
    let animations = layer.basicAnimations(forKeyPath: "opacity")
    expect(animations.count) == 1
    let glide = try animations.first.unwrap()
    expect(glide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
    try layer.expectOneFade(from: 0.6, to: 1, duration: 5)
  }

  #if canImport(AppKit)
  func test_opacity_animatedReversal_showsAContinuousOpacity() throws {
    // given: a rendered layer animating from 1 to 0.2 over 1 s
    let renderer = try PausedLayerRenderer(time: 10)
    let renderable = Renderable.layer(renderer.layer)
    try refresh(renderable, with: opacityItem(1), animationTiming: nil)
    try refresh(renderable, with: opacityItem(0.2), animationTiming: .linear(duration: 1))
    renderer.commit()

    // when: halfway, an animated update reverses the change
    renderer.move(to: 10.5)
    let opacityBeforeReversal = renderer.renderedOpacity()
    try refresh(renderable, with: opacityItem(1), animationTiming: .linear(duration: 1))

    // then: it goes on from the shown 0.6, where the fade out and the fade in cancel out until the fade out lands, and
    // rises to 1
    expect(opacityBeforeReversal).to(beApproximatelyEqual(to: 0.6, within: 0.01))
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.6, within: 0.01))
    renderer.move(to: 11)
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.6, within: 0.01))
    renderer.move(to: 11.25)
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.8, within: 0.01))
    renderer.move(to: 11.5)
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 1, within: 0.01))
  }

  func test_opacity_animatedThenNonAnimatedThenAnimatedUpdates_showAContinuousOpacity() throws {
    // given: a rendered layer animating from 0.2 to 0.4 over 1 s
    let renderer = try PausedLayerRenderer(time: 10)
    let renderable = Renderable.layer(renderer.layer)
    try refresh(renderable, with: opacityItem(0.2), animationTiming: nil)
    try refresh(renderable, with: opacityItem(0.4), animationTiming: .linear(duration: 1))
    renderer.commit()

    // when: a quarter in, a non-animated update sets 0.6
    renderer.move(to: 10.25)
    let opacityBeforeNonAnimatedUpdate = renderer.renderedOpacity()
    try refresh(renderable, with: opacityItem(0.6), animationTiming: nil)

    // then: the opacity doesn't jump
    expect(opacityBeforeNonAnimatedUpdate).to(beApproximatelyEqual(to: 0.25, within: 0.01))
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: opacityBeforeNonAnimatedUpdate, within: 0.01))

    // when: halfway, an animated update sets 0.8
    renderer.move(to: 10.5)
    let opacityBeforeAnimatedUpdate = renderer.renderedOpacity()
    try refresh(renderable, with: opacityItem(0.8), animationTiming: .linear(duration: 1))

    // then: the opacity doesn't jump, and rises to 0.8
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: opacityBeforeAnimatedUpdate, within: 0.01))
    renderer.move(to: 11.5)
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.8, within: 0.01))
  }

  func test_shadow_twoAnimatedUpdatesBeforeACommit_showAContinuousShadowOpacity() throws {
    // given: a rendered layer showing only its white shadow, at 0.3
    let renderer = try PausedLayerRenderer(time: 10)
    renderer.layer.disableActions(for: "backgroundColor") {
      renderer.layer.backgroundColor = nil
    }
    let renderable = Renderable.layer(renderer.layer)
    try refresh(renderable, with: whiteShadowItem(opacity: 0.3), animationTiming: nil)
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.3, within: 0.01))

    // when: two animated updates change it to 0.6, then to 0.2, before a commit
    try refresh(renderable, with: whiteShadowItem(opacity: 0.6), animationTiming: .linear(duration: 1))
    try refresh(renderable, with: whiteShadowItem(opacity: 0.2), animationTiming: .linear(duration: 1))

    // then: it animates from the shown 0.3 to 0.2
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.3, within: 0.01))
    renderer.move(to: 10.5)
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.25, within: 0.01))
    renderer.move(to: 11)
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.2, within: 0.01))
  }
  #endif

  func test_opacity_animatedUpdate_overAKeyframeAnimation_continuesFromTheOpacityItShows() throws {
    // given: a layer at 0.8 with an additive keyframe opacity animation added outside the modifier, which shows 0.2 as
    // it begins
    let layer = CALayer()
    let renderable = Renderable.layer(layer)
    try refresh(renderable, with: opacityItem(0.8), animationTiming: nil)
    let keyframeAnimation = CAKeyframeAnimation(keyPath: "opacity")
    keyframeAnimation.values = [-0.6, 0.0]
    keyframeAnimation.duration = 2
    keyframeAnimation.isAdditive = true
    layer.add(keyframeAnimation, forKey: "keyframes")

    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessage = message
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: an animated update sets 0.9
    try refresh(renderable, with: opacityItem(0.9), animationTiming: .linear(duration: 1))

    // then: one animation to 0.9 replaces the keyframe animation, from the 0.2 that it shows, without an assertion
    expect(assertionMessage) == nil
    expect(layer.animation(forKey: "keyframes")) == nil
    try layer.expectOneFade(from: 0.2, to: 0.9, duration: 1)
  }

  func test_opacity_nonAnimatedUpdate_overAKeyframeAnimation_glidesFromTheOpacityItShows() throws {
    // given: a layer at 0.8 with an additive keyframe opacity animation added outside the modifier, which shows 0.2 as
    // it begins
    let layer = CALayer()
    let renderable = Renderable.layer(layer)
    try refresh(renderable, with: opacityItem(0.8), animationTiming: nil)
    let keyframeAnimation = CAKeyframeAnimation(keyPath: "opacity")
    keyframeAnimation.values = [-0.6, 0.0]
    keyframeAnimation.duration = 2
    keyframeAnimation.isAdditive = true
    layer.add(keyframeAnimation, forKey: "keyframes")

    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _ in
      assertionMessage = message
    }
    defer {
      Assert.resetTestAssertionFailureHandler()
    }

    // when: a non-animated update sets 0.9
    try refresh(renderable, with: opacityItem(0.9), animationTiming: nil)

    // then: one glide to 0.9 replaces the keyframe animation, from the 0.2 that it shows, over the two seconds that it
    // has left, without an assertion
    expect(assertionMessage) == nil
    expect(layer.animation(forKey: "keyframes")) == nil
    try layer.expectOneFade(from: 0.2, to: 0.9, duration: 2)
  }

  func test_shadow_pathProvider_readsTheShadowOpacityBeingSet() throws {
    // given: a layer whose shadow path provider makes the path as wide as 100 times the shadow opacity
    let layer = CALayer()
    let renderable = Renderable.layer(layer)

    // when: a non-animated update sets 0.2
    try refresh(renderable, with: shadowOpacityWidthItem(opacity: 0.2), animationTiming: nil)

    // then: the path is 20 wide
    expect(try unwrap(layer.shadowPath).boundingBox.width).to(beApproximatelyEqual(to: 20, within: 1e-3))

    // when: a non-animated update sets 0.8
    try refresh(renderable, with: shadowOpacityWidthItem(opacity: 0.8), animationTiming: nil)

    // then: the path is 80 wide
    expect(try unwrap(layer.shadowPath).boundingBox.width).to(beApproximatelyEqual(to: 80, within: 1e-3))

    // when: a non-animated update sets 0.8 again
    try refresh(renderable, with: shadowOpacityWidthItem(opacity: 0.8), animationTiming: nil)

    // then: the path stays 80 wide
    expect(try unwrap(layer.shadowPath).boundingBox.width).to(beApproximatelyEqual(to: 80, within: 1e-3))

    // when: an animated update sets 0.5
    try refresh(renderable, with: shadowOpacityWidthItem(opacity: 0.5), animationTiming: .linear(duration: 1))

    // then: the path is 50 wide, as the provider reads the new opacity either way
    expect(try unwrap(layer.shadowPath).boundingBox.width).to(beApproximatelyEqual(to: 50, within: 1e-3))
  }

  func test_opacity_stackedModifiers_unchangedNonAnimatedRefresh_keepsTheInsertFade() throws {
    // given: a layer node with two opacity modifiers, fading in over 10 s
    var layer: CALayer?
    var didInsert = false
    let contentView = ComposeView {
      LayerNode()
        .opacity(0.3)
        .opacity(1)
        .transition(.opacity(timing: .linear(duration: 10)))
        .onInsert { _, _ in
          didInsert = true
        }
        .onUpdate { renderable, _ in
          layer = renderable.layer
        }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    contentView.refresh(animated: true)
    let fade = try layer.unwrap().animation(forKey: "opacity").unwrap()

    // when: a non-animated refresh with the same values
    contentView.refresh(animated: false)

    // then: the fade and its pending completion are kept
    expect(layer?.animation(forKey: "opacity")) === fade
    expect(layer?.opacity) == 1
    expect(didInsert) == false
  }

  func test_shadow_animatedUpdate_replacesTheInFlightShadowOpacityAnimation() throws {
    // given: a layer animating its shadow opacity from 0.3 to 0.6
    let renderable = Renderable.layer(CALayer())
    try refresh(renderable, with: shadowItem(opacity: 0.3), animationTiming: nil)
    try refresh(renderable, with: shadowItem(opacity: 0.6), animationTiming: .linear(duration: 10))

    // when: an animated update reverses the change
    try refresh(renderable, with: shadowItem(opacity: 0.2), animationTiming: .linear(duration: 10))

    // then: one non-additive animation to 0.2 replaces the in-flight one
    let animations = renderable.layer.basicAnimations(forKeyPath: "shadowOpacity")
    expect(animations.count) == 1
    let animation = try animations.first.unwrap()
    expect(animation.isAdditive) == false
    expect(animation.toValue as? Float) == 0.2
    expect(renderable.layer.shadowOpacity) == 0.2
  }

  func test_shadow_nonAnimatedUpdate_continuesTheInFlightShadowOpacityAnimation() throws {
    // given: a layer animating its shadow opacity from 0.3 to 0.6 over 10 s
    let renderable = Renderable.layer(CALayer())
    try refresh(renderable, with: shadowItem(opacity: 0.3), animationTiming: nil)
    try refresh(renderable, with: shadowItem(opacity: 0.6), animationTiming: .linear(duration: 10))

    // when: a non-animated update sets the shadow opacity to 0.2
    try refresh(renderable, with: shadowItem(opacity: 0.2), animationTiming: nil)

    // then: an ease-out glide to 0.2 replaces the animation, landing when it would have
    let animations = renderable.layer.basicAnimations(forKeyPath: "shadowOpacity")
    expect(animations.count) == 1
    let glide = try animations.first.unwrap()
    expect(glide.isAdditive) == true
    expect(try AdditiveValue(glide.fromValue.unwrap()).unwrap().components.x).to(beApproximatelyEqual(to: 0.1, within: 1e-6))
    expect(try AdditiveValue(glide.toValue.unwrap()).unwrap().isZero) == true
    expect(glide.duration) == 10
    expect(glide.timingFunction) == CAMediaTimingFunction(name: .easeOut)
    expect(renderable.layer.shadowOpacity) == 0.2
  }

  func test_colors_animatedUpdate_colorsInFlight_startFromTheColorsAtTheClocksTime() throws {
    // given: a layer whose background and border colors animate from red to blue over two seconds, from 1000
    let renderable = Renderable.layer(CALayer())
    func item(_ color: Color) throws -> RenderableItem {
      try firstRenderableItem(of: LayerNode().backgroundColor(color).border(color: color, width: 1)).unwrap()
    }
    try AnimationClock.sharingTime(at: 1000) {
      try refresh(renderable, with: item(.red), animationTiming: nil)
      try refresh(renderable, with: item(.blue), animationTiming: .linear(duration: 2))
    }

    // when: an animated update to green a quarter of the way, where the layer has no presentation layer to read
    try AnimationClock.sharingTime(at: 1000.5) {
      try refresh(renderable, with: item(.green), animationTiming: .linear(duration: 2))
    }

    // then: the new animations start from the colors the layer shows at the clock's time, instead of the model colors
    for keyPath in ["backgroundColor", "borderColor"] {
      let animation = try (renderable.layer.animation(forKey: keyPath) as? CABasicAnimation).unwrap()
      try expectExtendedSRGBComponents(of: colorValue(animation.fromValue), toBe: [0.75, 0, 0.25, 1])
    }
  }

  func test_shadow_animatedUpdate_shadowInFlight_startsFromTheShadowAtTheClocksTime() throws {
    // given: a layer whose shadow color animates from red to blue, opacity from 0 to 1, and path from 100 to 200 points
    // wide, over two seconds from 1000
    let renderable = Renderable.layer(CALayer())
    func item(color: Color, opacity: CGFloat, width: CGFloat) throws -> RenderableItem {
      try firstRenderableItem(of: LayerNode().shadow(color: color, opacity: opacity, radius: 2, offset: .zero, path: { _ in
        CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 10), transform: nil)
      })).unwrap()
    }
    try AnimationClock.sharingTime(at: 1000) {
      try refresh(renderable, with: item(color: .red, opacity: 0, width: 100), animationTiming: nil)
      try refresh(renderable, with: item(color: .blue, opacity: 1, width: 200), animationTiming: .linear(duration: 2))
    }

    // when: an animated update a quarter of the way, where the layer has no presentation layer to read
    try AnimationClock.sharingTime(at: 1000.5) {
      try refresh(renderable, with: item(color: .green, opacity: 0.5, width: 300), animationTiming: .linear(duration: 2))
    }

    // then: the new animations start from the color, opacity and path the layer shows at the clock's time, instead of
    // the model values
    let layer = renderable.layer
    let colorAnimation = try (layer.animation(forKey: "shadowColor") as? CABasicAnimation).unwrap()
    try expectExtendedSRGBComponents(of: colorValue(colorAnimation.fromValue), toBe: [0.75, 0, 0.25, 1])
    let opacityAnimation = try (layer.animation(forKey: "shadowOpacity") as? CABasicAnimation).unwrap()
    expect(opacityAnimation.fromValue as? Float) == 0.25
    let pathAnimation = try (layer.animation(forKey: "shadowPath") as? CABasicAnimation).unwrap()
    expect(try PathPoints(pathValue(pathAnimation.fromValue))) == PathPoints(CGPath(rect: CGRect(x: 0, y: 0, width: 125, height: 10), transform: nil))
  }

  func test_colorsAndShadowPath_animatedUpdate_unevaluableAnimationsWithoutPresentation_startFromTheModelValues() throws {
    // given: a layer with red colors and a 100 point wide shadow path, and cubic keyframe animations of each, which the
    // shown value can't evaluate, while the layer has no presentation layer to fall back to
    let renderable = Renderable.layer(CALayer())
    func path(width: CGFloat) -> CGPath {
      CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 10), transform: nil)
    }
    func item(_ color: Color, pathWidth: CGFloat) throws -> RenderableItem {
      try firstRenderableItem(of: LayerNode()
        .backgroundColor(color)
        .border(color: color, width: 1)
        .shadow(color: color, opacity: 1, radius: 2, offset: .zero, path: { _ in path(width: pathWidth) })).unwrap()
    }
    try refresh(renderable, with: item(.red, pathWidth: 100), animationTiming: nil)
    let layer = renderable.layer
    for (keyPath, value) in [("backgroundColor", Color.green.cgColor), ("borderColor", Color.green.cgColor), ("shadowColor", Color.green.cgColor), ("shadowPath", path(width: 50))] as [(String, Any)] {
      let keyframeAnimation = CAKeyframeAnimation(keyPath: keyPath)
      keyframeAnimation.values = [value, value]
      keyframeAnimation.calculationMode = .cubic
      keyframeAnimation.duration = 10
      layer.add(keyframeAnimation, forKey: "keyframe-\(keyPath)")
    }

    // when: an animated update to blue colors and a 200 point wide shadow path
    try refresh(renderable, with: item(.blue, pathWidth: 200), animationTiming: .linear(duration: 2))

    // then: the new animations start from the model values, instead of from clear and no path
    for keyPath in ["backgroundColor", "borderColor", "shadowColor"] {
      let animation = try (layer.animation(forKey: keyPath) as? CABasicAnimation).unwrap()
      expect(try colorValue(animation.fromValue), keyPath) == Color.red.cgColor
    }
    let pathAnimation = try (layer.animation(forKey: "shadowPath") as? CABasicAnimation).unwrap()
    expect(try pathValue(pathAnimation.fromValue)) == path(width: 100)
  }

  func test_shadow_animatedUpdate_withoutShadowColor_animatesTheColorFromClear() throws {
    // given: a layer without a shadow color
    let layer = CALayer()
    layer.shadowColor = nil
    let renderable = Renderable.layer(layer)

    // when: an animated update sets a black shadow
    try refresh(renderable, with: shadowItem(opacity: 0.5), animationTiming: .linear(duration: 1))

    // then: the shadow color animates from clear
    let animation = try (layer.animation(forKey: "shadowColor") as? CABasicAnimation).unwrap()
    expect(try colorValue(animation.fromValue)) == Color.clear.cgColor
  }

  // MARK: - Transform

  func test_transform_appliesAboutTheCenter() throws {
    // given: a layer node and a view node, each turned a quarter turn
    var layers: [CALayer] = []
    let layerContentView = ComposeView {
      LayerNode()
        .transform(Constants.quarterTurn)
        .onInsert { renderable, _ in
          layers.append(renderable.layer)
        }
    }
    let viewContentView = ComposeView {
      ViewNode<BaseView>()
        .flexibleSize()
        .transform(Constants.quarterTurn)
        .onInsert { renderable, _ in
          layers.append(renderable.layer)
        }
    }

    // when: the views are sized and refreshed
    for contentView in [layerContentView, viewContentView] {
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()
    }

    // then: each renderable keeps its frame and turns about its center, which stays in place, while its top left
    // corner turns to the right of the center, above it
    expect(layers.count) == 2
    for layer in layers {
      expect(layer.untransformedFrame) == CGRect(x: 0, y: 0, width: 100, height: 50)
      expectPoint(layer.convert(point(at: .center, of: layer), to: layer.superlayer), CGPoint(x: 50, y: 25))
      expectPoint(layer.convert(point(at: .topLeft, of: layer), to: layer.superlayer), CGPoint(x: 75, y: -25))
    }
  }

  func test_transform_anchor_appliesAboutTheAnchor() throws {
    // given: a layer node and a view node, each turned a quarter turn about its top left corner
    var layers: [CALayer] = []
    let layerContentView = ComposeView {
      LayerNode()
        .transform(Constants.quarterTurn, anchor: .topLeft)
        .onInsert { renderable, _ in
          layers.append(renderable.layer)
        }
    }
    let viewContentView = ComposeView {
      ViewNode<BaseView>()
        .flexibleSize()
        .transform(Constants.quarterTurn, anchor: .topLeft)
        .onInsert { renderable, _ in
          layers.append(renderable.layer)
        }
    }

    // when: the views are sized and refreshed
    for contentView in [layerContentView, viewContentView] {
      contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
      contentView.refresh()
    }

    // then: each renderable turns about its top left corner, which stays in place, while its center turns below the
    // corner, to the left
    expect(layers.count) == 2
    for layer in layers {
      expectPoint(layer.convert(point(at: .topLeft, of: layer), to: layer.superlayer), CGPoint(x: 0, y: 0))
      expectPoint(layer.convert(point(at: .center, of: layer), to: layer.superlayer), CGPoint(x: -25, y: 50))
    }
  }

  func test_transform_animatedUpdate_ofTheTransform_turnsAboutTheAnchor() throws {
    // given: a layer of 100 x 50 on a paused timeline, anchored at its corner, as an AppKit view's layer is, or at its
    // center, as other layers are
    let size = CGSize(width: 100, height: 50)
    for anchorPoint in [CGPoint.zero, CGPoint(x: 0.5, y: 0.5)] {
      let timeline = PausedTimeline(frame: CGRect(origin: .zero, size: size), anchorPoint: anchorPoint)
      let renderable = Renderable.layer(timeline.layer)

      // when: an animated update turns it a quarter turn about its top left corner over a second
      try render(renderable, with: transformItem(Constants.quarterTurn, anchor: .topLeft, size: size), animationTiming: .linear(duration: 1))

      // then: the layer shows the turn so far about its top left corner, which stays in place
      for time in [0.25, 0.5, 0.75] {
        timeline.show(at: 100 + time)
        let shownTurn = try unwrap(AnimationInterpolation.transform(from: CATransform3DIdentity, to: Constants.quarterTurn, progress: time))
        try expectShownTransform(of: timeline.layer, shownTurn, about: .topLeft, within: 0.01)
      }
    }
  }

  func test_transform_unchangedUpdate_doesNotSetTheTransformAgain() throws {
    // given: a layer turned a quarter turn, and a count of its transform writes
    let layer = CALayer()
    let renderable = Renderable.layer(layer)
    let item = try transformItem(Constants.quarterTurn)
    refresh(renderable, with: item, animationTiming: nil)
    var transformWrites = 0
    let observation = layer.observe(\.transform) { _, _ in
      transformWrites += 1
    }

    // when: an update and an animated update keep the quarter turn
    refresh(renderable, with: item, animationTiming: nil)
    refresh(renderable, with: item, animationTiming: .linear(duration: 1))

    // then: the transform isn't written, and nothing animates
    expect(transformWrites) == 0
    expect(layer.animationKeys()) == nil
    observation.invalidate()
  }

  func test_transform_animatedResize_followsTheFrame() throws {
    // given: a layer of 40 x 20 on a paused timeline, anchored at its corner as an AppKit view's layer is, turned a
    // quarter turn about its center, whose offset from the anchor point follows the layer's size
    let smallSize = CGSize(width: 40, height: 20)
    let timeline = PausedTimeline(frame: CGRect(origin: .zero, size: smallSize), anchorPoint: .zero)
    let renderable = Renderable.layer(timeline.layer)
    try render(renderable, with: transformItem(Constants.quarterTurn, anchor: .center, size: smallSize), animationTiming: nil)

    // when: an animated update makes it 80 x 40 over a second
    try render(renderable, with: transformItem(Constants.quarterTurn, anchor: .center, size: CGSize(width: 80, height: 40)), animationTiming: .linear(duration: 1))

    // then: the layer shows the turn about its center at the size that the frame's animation shows, so the center
    // stays in place
    for time in [0.25, 0.5, 0.75] {
      timeline.show(at: 100 + time)
      try expectShownTransform(of: timeline.layer, Constants.quarterTurn, about: .center, within: 0.01)
    }
  }

  func test_transform_nonAnimatedResizeDuringAnAnimatedResize_followsTheFrame() throws {
    // given: a layer of 40 x 20 on a paused timeline, anchored at its corner as an AppKit view's layer is, turned a
    // quarter turn about its center, which an animated update makes 60 x 30 over 10 seconds
    let smallSize = CGSize(width: 40, height: 20)
    let timeline = PausedTimeline(frame: CGRect(origin: .zero, size: smallSize), anchorPoint: .zero)
    let renderable = Renderable.layer(timeline.layer)
    try render(renderable, with: transformItem(Constants.quarterTurn, anchor: .center, size: smallSize), animationTiming: nil)
    try render(renderable, with: transformItem(Constants.quarterTurn, anchor: .center, size: CGSize(width: 60, height: 30)), animationTiming: .linear(duration: 10))

    // when: 2 seconds in, an update without a timing makes it 80 x 40, which the frame glides to
    timeline.move(to: 102)
    try render(renderable, with: transformItem(Constants.quarterTurn, anchor: .center, size: CGSize(width: 80, height: 40)), animationTiming: nil)

    // then: the layer shows the turn about its center at the size that the frame's glide shows, so the center stays
    // in place
    for time in [102, 104, 107, 112] {
      timeline.show(at: TimeInterval(time))
      try expectShownTransform(of: timeline.layer, Constants.quarterTurn, about: .center, within: 0.01)
    }
  }

  func test_transform_boundsChange_updatesTheTransformForAResize() throws {
    // given: a scrollable view whose top row is turned a quarter turn about its top left corner
    var rowLayer: CALayer?
    let contentView = ComposeView {
      VStack {
        LayerNode()
          .frame(width: .flexible, height: 50)
          .transform(Constants.quarterTurn, anchor: .topLeft)
          .onInsert { renderable, _ in
            rowLayer = renderable.layer
          }
        ColorNode(.blue)
          .frame(width: .flexible, height: 450)
      }
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    contentView.refresh()
    let layer = try unwrap(rowLayer)
    let transformAtTheFirstWidth = layer.transform
    layer.transform = CATransform3DIdentity

    // when: a scroll keeps the row's size
    contentView.contentOffset = CGPoint(x: 0, y: 10)
    contentView.layoutIfNeeded()

    // then: the transform isn't set again
    expect(CATransform3DIsIdentity(layer.transform)) == true

    // when: a resize makes the row wider
    contentView.frame.size.width = 200
    contentView.layoutIfNeeded()

    // then: the transform is set again for the new width, about the row's top left corner
    expect(CATransform3DIsIdentity(layer.transform)) == false
    expect(CATransform3DEqualToTransform(layer.transform, transformAtTheFirstWidth)) == false
    expectPoint(layer.convert(point(at: .topLeft, of: layer), to: layer.superlayer), CGPoint(x: 0, y: 0))
  }

  func test_transform_resetForReuse_restoresTheIdentityTransform() throws {
    // given: a view-backed renderable that the transform modifier turned
    let view = BaseView()
    let renderable = Renderable.view(view)
    let item = try firstRenderableItem(of: ViewNode(view).transform(Constants.quarterTurn)).unwrap()
    refresh(renderable, with: item, animationTiming: nil)
    expect(CATransform3DIsIdentity(view.layer().transform)) == false

    // when: the reset for reuse block runs
    item.resetForReuse?(renderable)

    // then: the transform is identity, so a reuse without the modifier isn't turned
    expect(CATransform3DIsIdentity(view.layer().transform)) == true

    #if canImport(AppKit)
    // when: the transform changes, then becomes identity
    view.layer().transform = Constants.quarterTurn
    view.layer().transform = CATransform3DIdentity

    // then: the transform stays identity, since the layer no longer keeps the modifier's transform
    expect(CATransform3DIsIdentity(view.layer().transform)) == true
    #endif
  }

  func test_transform_stacked_theOutermostWins() throws {
    // given: a layer and a node with two transforms
    let layer = CALayer()
    let renderable = Renderable.layer(layer)
    let item = try firstRenderableItem(of: LayerNode().transform(Constants.quarterTurn).transform(Constants.doubleScale)).unwrap()

    // when: the node updates the layer
    refresh(renderable, with: item, animationTiming: nil)

    // then: the outermost transform is set
    expect(CATransform3DEqualToTransform(layer.transform, Constants.doubleScale)) == true
  }

  #if canImport(AppKit)
  func test_transform_appKitView_keepsTheTransformThroughTheCommitAfterJoiningAWindow() throws {
    // given: a view in a window, whose content turns a view with the modifier, next to a plain turned view, rendered
    let window = makeWindow()
    var viewLayer: CALayer?
    let contentView = ComposeView {
      ViewNode<BaseView>()
        .flexibleSize()
        .transform(Constants.quarterTurn)
        .onInsert { renderable, _ in
          viewLayer = renderable.layer
        }
    }
    let (container, plainView) = makeContainer(of: contentView)
    window.contentView = container
    contentView.refresh()
    let layer = try unwrap(viewLayer)
    let transform = layer.transform

    // when: the transaction commits, where AppKit resets the transform of a view that joined the window
    CATransaction.flush()

    // then: AppKit reset the plain view's transform, while the modifier's transform stays, so no frame shows the view
    // without it
    expect(CATransform3DIsIdentity(plainView.layer().transform)) == true
    expect(CATransform3DEqualToTransform(layer.transform, transform)) == true
  }

  func test_transform_appKitView_insertedOutsideARunLoopBlock_keepsTheTransform() throws {
    // given: a view in a window, whose content turns a view with the modifier, next to a plain turned view, rendered
    // outside a run loop block, as an event handler renders
    let window = makeWindow()
    var viewLayer: CALayer?
    let contentView = ComposeView {
      ViewNode<BaseView>()
        .flexibleSize()
        .transform(Constants.quarterTurn)
        .onInsert { renderable, _ in
          viewLayer = renderable.layer
        }
    }
    let (container, plainView) = makeContainer(of: contentView)
    window.contentView = container
    contentView.refresh()
    let layer = try unwrap(viewLayer)
    let transform = layer.transform

    // when: the run loop turns, which runs its blocks, then commits, where AppKit resets the transform of a view that
    // joined the window
    RunLoop.main.run(until: Date())

    // then: AppKit reset the plain view's transform, while the modifier's transform stays
    expect(CATransform3DIsIdentity(plainView.layer().transform)) == true
    expect(CATransform3DEqualToTransform(layer.transform, transform)) == true
  }

  func test_transform_appKitView_renderedOutsideAWindow_keepsTheTransformAfterJoiningOne() throws {
    // given: a view outside a window, whose content turns a view with the modifier, next to a plain turned view,
    // rendered, with the run loop turned
    var viewLayer: CALayer?
    let contentView = ComposeView {
      ViewNode<BaseView>()
        .flexibleSize()
        .transform(Constants.quarterTurn)
        .onInsert { renderable, _ in
          viewLayer = renderable.layer
        }
    }
    let (container, plainView) = makeContainer(of: contentView)
    contentView.refresh()
    RunLoop.main.run(until: Date())
    let layer = try unwrap(viewLayer)
    let transform = layer.transform

    // when: the views join a window, and the run loop turns
    let window = makeWindow()
    window.contentView = container
    RunLoop.main.run(until: Date())

    // then: AppKit reset the plain view's transform, while the modifier's transform stays
    expect(CATransform3DIsIdentity(plainView.layer().transform)) == true
    expect(CATransform3DEqualToTransform(layer.transform, transform)) == true
  }

  func test_transform_appKitView_changedToIdentity_staysIdentity() throws {
    // given: a view in a window, whose content turns a view, rendered, with the run loop turned
    let window = makeWindow()
    var transform = Constants.quarterTurn
    var viewLayer: CALayer?
    let contentView = ComposeView {
      ViewNode<BaseView>()
        .flexibleSize()
        .transform(transform)
        .onInsert { renderable, _ in
          viewLayer = renderable.layer
        }
    }
    window.contentView = contentView
    contentView.refresh()
    RunLoop.main.run(until: Date())
    let layer = try unwrap(viewLayer)
    expect(CATransform3DIsIdentity(layer.transform)) == false

    // when: the content changes the transform to identity
    transform = CATransform3DIdentity
    contentView.refresh()

    // then: the view has the identity transform, which the layer doesn't replace with the quarter turn it kept
    expect(CATransform3DIsIdentity(layer.transform)) == true
  }

  func test_transform_appKitView_moveAndResize_keepsTheTransformForTheNewFrame() throws {
    // given: a view in a window, whose content turns a view about its center, which an AppKit view's layer doesn't have
    // as its anchor point, so the transform depends on the view's size, rendered, with the run loop turned
    let window = makeWindow()
    var inset: CGFloat = 0
    var turnedView: View?
    let contentView = ComposeView {
      ViewNode<BaseView>()
        .flexibleSize()
        .transform(Constants.quarterTurn)
        .onInsert { renderable, _ in
          turnedView = renderable.view
        }
        .padding(left: inset)
    }
    window.contentView = contentView
    contentView.refresh()
    RunLoop.main.run(until: Date())
    let view = try unwrap(turnedView)
    let layer = view.layer()
    let transformAtTheFirstFrame = layer.transform

    // when: the content moves the view and makes it narrower, and the run loop turns
    inset = 20
    contentView.refresh()
    RunLoop.main.run(until: Date())

    // then: the view is at its new frame, turned about its new center by the transform for its new width, which turns
    // its top left corner to the right of the center, above it
    expect(view.frame) == CGRect(x: 20, y: 0, width: 80, height: 50)
    expect(CATransform3DEqualToTransform(layer.transform, transformAtTheFirstFrame)) == false
    expectPoint(layer.convert(point(at: .center, of: layer), to: layer.superlayer), CGPoint(x: 60, y: 25))
    expectPoint(layer.convert(point(at: .topLeft, of: layer), to: layer.superlayer), CGPoint(x: 85, y: -15))
  }

  func test_transform_appKitView_keepsTheLatestTransform() throws {
    // given: a view in a window, whose content turns a view, rendered, and rendered again with a scale before the
    // transaction commits
    let window = makeWindow()
    var transform = Constants.quarterTurn
    var viewLayer: CALayer?
    let contentView = ComposeView {
      ViewNode<BaseView>()
        .flexibleSize()
        .transform(transform)
        .onInsert { renderable, _ in
          viewLayer = renderable.layer
        }
    }
    window.contentView = contentView
    contentView.refresh()
    transform = Constants.doubleScale
    contentView.refresh()
    let layer = try unwrap(viewLayer)
    let scale = layer.transform

    // when: the run loop turns, which commits, where AppKit resets the transform of a view that joined the window
    RunLoop.main.run(until: Date())

    // then: the view has the scale, not the quarter turn of the insertion
    expect(CATransform3DEqualToTransform(layer.transform, scale)) == true
  }

  func test_transform_appKitView_outsideAWindow_keepsTheTransform() throws {
    // given: a view outside a window, whose content turns a view, and another with the identity transform, rendered
    var viewLayer: CALayer?
    let contentView = ComposeView {
      ViewNode<BaseView>()
        .flexibleSize()
        .transform(Constants.quarterTurn)
        .onInsert { renderable, _ in
          viewLayer = renderable.layer
        }
    }
    let identityContentView = ComposeView {
      ViewNode<BaseView>()
        .flexibleSize()
        .transform(CATransform3DIdentity)
    }
    contentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    identityContentView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    contentView.refresh()
    identityContentView.refresh()
    let layer = try unwrap(viewLayer)
    let quarterTurn = layer.transform

    // when: the transaction commits and the run loop turns
    CATransaction.flush()
    RunLoop.main.run(until: Date())

    // then: AppKit kept the transform, which stays
    expect(CATransform3DEqualToTransform(layer.transform, quarterTurn)) == true
  }

  func test_transform_appKitView_pooled_doesNotKeepTheTransform() throws {
    // given: a view in a window, whose content turns a pooled view, rendered, and rendered again without the view in
    // the same run loop turn, which pools the view
    let window = makeWindow()
    var showsView = true
    var viewLayer: CALayer?
    let contentView = ComposeView {
      if showsView {
        ViewNode<BaseView>()
          .flexibleSize()
          .reuseId("view")
          .transform(Constants.quarterTurn)
          .onInsert { renderable, _ in
            viewLayer = renderable.layer
          }
      }
    }
    window.contentView = contentView
    contentView.refresh()
    showsView = false
    contentView.refresh()
    let layer = try unwrap(viewLayer)

    // when: the run loop turns, which commits
    RunLoop.main.run(until: Date())

    // then: the pooled view stays without the transform
    expect(CATransform3DIsIdentity(layer.transform)) == true

    // when: the pooled view's transform changes, then becomes identity
    layer.transform = Constants.quarterTurn
    layer.transform = CATransform3DIdentity

    // then: the transform stays identity, since the layer no longer keeps the modifier's transform
    expect(CATransform3DIsIdentity(layer.transform)) == true
  }
  #endif

  // MARK: - Helpers

  /// Expects a point to be within a tolerance of another.
  private func expectPoint(_ point: CGPoint, _ expected: CGPoint, file: StaticString = #filePath, line: UInt = #line) {
    expect(point.x, file: file, line: line).to(beApproximatelyEqual(to: expected.x, within: 1e-9))
    expect(point.y, file: file, line: line).to(beApproximatelyEqual(to: expected.y, within: 1e-9))
  }

  /// The point of a layer, in its own coordinates, that shows at a unit point of its bounds with the origin at the top
  /// left, since an AppKit view's layer has flipped geometry, whose origin shows at the bottom left.
  private func point(at unitPoint: UnitPoint, of layer: CALayer) -> CGPoint {
    let bounds = layer.bounds
    let y = layer.isGeometryFlipped ? 1 - unitPoint.y : unitPoint.y
    return CGPoint(x: bounds.minX + CGFloat(unitPoint.x) * bounds.width, y: bounds.minY + CGFloat(y) * bounds.height)
  }

  /// The renderable item of a layer node with a transform modifier.
  private func transformItem(_ transform: CATransform3D) throws -> RenderableItem {
    try firstRenderableItem(of: LayerNode().transform(transform)).unwrap()
  }

  /// The renderable item of a layer node of the size, transformed about the anchor.
  private func transformItem(_ transform: CATransform3D, anchor: UnitPoint, size: CGSize) throws -> RenderableItem {
    try firstRenderableItem(of: LayerNode().transform(transform, anchor: anchor).frame(width: size.width, height: size.height)).unwrap()
  }

  #if canImport(AppKit)
  /// A window to show a view in.
  private func makeWindow() -> NSWindow {
    NSWindow(contentRect: CGRect(x: 0, y: 0, width: 100, height: 50), styleMask: [.titled], backing: .buffered, defer: false)
  }

  /// A container of the content view, sized as the window, and of a plain view that the test turns a quarter turn
  /// outside any node's blocks, so that AppKit's resets of a view's layer transform undo the turn, which tells that a
  /// reset happened.
  private func makeContainer(of contentView: ComposeView) -> (container: BaseView, plainView: BaseView) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 50))
    contentView.frame = container.bounds
    container.addSubview(contentView)
    let plainView = BaseView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
    plainView.layer().transform = Constants.quarterTurn
    container.addSubview(plainView)
    return (container, plainView)
  }
  #endif

  /// The renderable item of a layer node with every layer modifier, with the given values.
  private func styledItem(backgroundColor: Color = .red,
                          opacity: CGFloat = 0.5,
                          borderColor: Color = .green,
                          borderWidth: CGFloat = 2,
                          cornerRadius: CGFloat = 4,
                          shadowColor: Color = .blue,
                          shadowOpacity: CGFloat = 0.3,
                          shadowRadius: CGFloat = 3,
                          shadowOffset: CGSize = CGSize(width: 1, height: 2),
                          shadowPathInset: CGFloat = 0) throws -> RenderableItem
  {
    try firstRenderableItem(
      of: LayerNode()
        .backgroundColor(backgroundColor)
        .opacity(opacity)
        .border(color: borderColor, width: borderWidth)
        .cornerRadius(cornerRadius)
        .shadow(color: shadowColor, opacity: shadowOpacity, radius: shadowRadius, offset: shadowOffset, path: { renderable in
          CGPath(rect: renderable.layer.bounds.insetBy(dx: shadowPathInset, dy: shadowPathInset), transform: nil)
        })
    ).unwrap()
  }

  /// Updates the renderable with the item as the render pass does: its frame first, with the animation timing, then the
  /// item's update.
  private func render(_ renderable: Renderable, with item: RenderableItem, animationTiming: AnimationTiming?) {
    let oldFrame = renderable.frame
    renderable.updateFrame(item.frame, animationTiming: animationTiming)
    refresh(renderable, with: item, oldFrame: oldFrame, animationTiming: animationTiming)
  }

  /// Updates the renderable with the item for a refresh with the animation timing.
  private func refresh(_ renderable: Renderable, with item: RenderableItem, oldFrame: CGRect? = nil, animationTiming: AnimationTiming?) {
    // the context holds the content view weakly, so the view is kept alive through the update
    let contentView = ComposeView()
    withExtendedLifetime(contentView) {
      item.performUpdate(renderable, RenderableUpdateContext(
        updateType: .refresh,
        oldFrame: oldFrame ?? item.frame,
        newFrame: item.frame,
        previousRenderBounds: .zero,
        renderBounds: .zero,
        animationTiming: animationTiming,
        contentView: contentView,
        contentEvaluation: nil,
        animationDecision: animationTiming == nil ? ComposeView.AnimationDecision.disabled : ComposeView.AnimationDecision.all
      ))
    }
  }

  private func firstRenderableItem(of node: some ComposeNode) -> RenderableItem? {
    var node = node
    let size = CGSize(width: 100, height: 50)
    _ = node.layout(containerSize: size, context: ComposeNodeLayoutContext(scaleFactor: 2))
    return node.renderableItems(in: CGRect(origin: .zero, size: size)).first
  }

  /// The renderable item of a layer node with an opacity modifier.
  private func opacityItem(_ opacity: CGFloat) throws -> RenderableItem {
    try firstRenderableItem(of: LayerNode().opacity(opacity)).unwrap()
  }

  /// The renderable item of a layer node with a shadow modifier of the given opacity.
  private func shadowItem(opacity: CGFloat) throws -> RenderableItem {
    try firstRenderableItem(of: LayerNode().shadow(color: .black, opacity: opacity, radius: 2, offset: .zero, path: nil)).unwrap()
  }

  /// The renderable item of a layer node with a shadow of the given opacity, whose path is as wide as 100 times the
  /// layer's shadow opacity when the path provider runs.
  private func shadowOpacityWidthItem(opacity: CGFloat) throws -> RenderableItem {
    try firstRenderableItem(of: LayerNode().shadow(color: .black, opacity: opacity, radius: 0, offset: .zero, path: { renderable in
      CGPath(rect: CGRect(x: 0, y: 0, width: CGFloat(renderable.layer.shadowOpacity) * 100, height: 10), transform: nil)
    })).unwrap()
  }

  #if canImport(AppKit)
  /// The renderable item of a layer node with a sharp white shadow of the given opacity under `PausedLayerRenderer`'s
  /// layer, so the rendered opacity is the shadow opacity.
  private func whiteShadowItem(opacity: CGFloat) throws -> RenderableItem {
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: 4, height: 4), transform: nil)
    return try firstRenderableItem(of: LayerNode().shadow(color: .white, opacity: opacity, radius: 0, offset: .zero, path: { _ in path })).unwrap()
  }
  #endif

  /// Adds a linear additive opacity animation from `from` to 0 that is `progress` of the way through.
  private func addInFlightOpacityAnimation(to layer: CALayer, from: Double, progress: Double, duration: TimeInterval) {
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = from
    animation.toValue = 0.0
    animation.duration = duration
    animation.timingFunction = CAMediaTimingFunction(name: .linear)
    animation.isAdditive = true
    animation.beginTime = layer.currentTime - duration * progress
    layer.add(animation, forKey: "opacity")
  }

  // MARK: - Constants

  private enum Constants {

    /// A quarter turn, clockwise on screen.
    static let quarterTurn = CATransform3DMakeRotation(CGFloat.pi / 2, 0, 0, 1)

    /// A scale to twice the size.
    static let doubleScale = CATransform3DMakeScale(2, 2, 1)

    /// A move to the right.
    static let translation = CATransform3DMakeTranslation(20, 0, 0)
  }
}

private extension Renderable {

  /// Whether the renderable's view takes user interaction, as the `interactive` modifier sets it.
  var isInteractive: Bool {
    #if canImport(AppKit)
    return view?.ignoreHitTest != true
    #endif

    #if canImport(UIKit)
    return view?.isUserInteractionEnabled != false
    #endif
  }
}

/// A view whose subview fills it.
private final class ViewWithSubview: BaseView {

  private let subview = View()

  override init(frame: CGRect) {
    super.init(frame: frame)
    addSubview(subview)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    subview.frame = bounds
  }
}
