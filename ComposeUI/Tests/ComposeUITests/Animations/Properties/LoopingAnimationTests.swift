//
//  LoopingAnimationTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 12/26/26.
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

import ChouTiTest

@_spi(Private) @testable import ComposeUI

/// Tests that others' additive animations that loop keep running on top of ComposeUI's.
class LoopingAnimationTests: XCTestCase {

  private typealias Change = (name: String, change: (CALayer, Double) -> Void)

  /// A property with the values that it changes through, and what the loop adds at its start. The loop takes the last value
  /// past the range that Core Animation keeps the property in, if any.
  private struct Property {
    let keyPath: String
    let values: [Double]
    let loopOffset: Double
    var value: (Double) -> Any = { $0 }
    var animate: ((CALayer, Double) -> Void)?
  }

  private let linear = AnimationTiming.linear(duration: 1)
  private let spring = AnimationTiming.spring(dampingRatio: 0.5, response: 0.5)

  private let properties: [Property] = [
    Property(keyPath: "cornerRadius", values: [20, 30, 2], loopOffset: -8),
    Property(keyPath: "opacity", values: [1, 0.6, 0], loopOffset: -0.3),
    Property(keyPath: "opacity", values: [0, 0.4, 1], loopOffset: 0.3),
    Property(keyPath: "shadowOpacity", values: [1, 0.6, 0], loopOffset: -0.3),
    Property(keyPath: "borderWidth", values: [10, 20, 2], loopOffset: 6),
    Property(keyPath: "shadowRadius", values: [10, 20, 2], loopOffset: 6),
    Property(
      keyPath: "shadowOffset",
      values: [10, 20, 2],
      loopOffset: 6,
      value: { CGSize(width: $0, height: 1) },
      animate: { $0.animate(keyPath: "shadowOffset", to: CGSize(width: $1, height: 1), timing: .linear(duration: 1)) }
    ),
    Property(
      keyPath: "position",
      values: [10, 20, 2],
      loopOffset: 6,
      value: { CGPoint(x: $0, y: 1) },
      animate: { $0.animate(keyPath: "position", to: CGPoint(x: $1, y: 1), timing: .linear(duration: 1)) }
    ),
  ]

  private let loops: [(name: String, update: (CAAnimation) -> Void)] = [
    ("forever", { $0.repeatCount = .infinity }),
    ("3 times", { $0.repeatCount = 3 }),
    ("for 0.7 seconds", { $0.repeatDuration = 0.7 }),
    ("back and forth", {
      $0.autoreverses = true
      $0.repeatCount = .infinity
    }),
  ]

  func test_change_nextToALoop_keepsItAndGoesOnFromTheShownValue() throws {
    for property in properties {
      let changes = self.changes(of: property)
      for loop in loops {
        for (firstName, first) in changes.filter({ $0.name != "retarget" && $0.name != "retargetOpacity" }) {
          for (name, change) in changes {
            // the loop's first cycle, and a later one
            for time in [1000.15, 1000.4] {
              let description = "\(property.keyPath) to \(property.values[2]), loop \(loop.name), \(firstName), \(name) at \(time)"

              // given: a property with a loop, and a change of it in flight
              let layer = self.layer(property)
              addLoop(to: layer, property, update: loop.update)
              AnimationClock.sharingTime(at: 1000.1) {
                first(layer, property.values[1])
              }
              let shown = try value(of: layer, property.keyPath, at: time)

              // when: changing it again
              AnimationClock.sharingTime(at: time) {
                change(layer, property.values[2])
              }

              // then: the loop keeps running, and the shown value goes on from where it was
              expect(layer.animation(forKey: "loop"), description) != nil
              expect(try value(of: layer, property.keyPath, at: time), description).to(beApproximatelyEqual(to: shown, within: 1e-5))

              // then: the property lands on the loop over the new value, as without a change
              let landed = self.layer(property, value: property.values[2])
              addLoop(to: landed, property, update: loop.update)
              for landedTime in [1010.05, 1010.12] {
                let expected = try value(of: landed, property.keyPath, at: landedTime)
                expect(try value(of: layer, property.keyPath, at: landedTime), description).to(beApproximatelyEqual(to: expected, within: 1e-5))
              }
            }
          }
        }
      }
    }
  }

  func test_change_nextToALoop_movesAsWithoutIt() throws {
    for property in properties {
      let changes = self.changes(of: property)
      for (firstName, first) in changes.filter({ !$0.name.hasPrefix("retarget") }) {
        for (name, change) in changes {
          // given: two layers with a change in flight, one with a small loop that stays in the property's range
          let description = "\(property.keyPath), \(firstName), \(name)"
          let middle = (property.values[0] + property.values[2]) / 2
          let scale = abs(property.values[0] - property.values[2]) / 100
          let layers = [self.layer(property, value: middle), self.layer(property, value: middle)]
          addLoop(to: layers[0], property, offset: scale)
          for layer in layers {
            AnimationClock.sharingTime(at: 1000.1) {
              first(layer, middle + 10 * scale)
            }

            // when: changing it again
            AnimationClock.sharingTime(at: 1000.25) {
              change(layer, middle - 10 * scale)
            }
          }

          // then: the loop only adds to the motion, so a spring keeps its momentum
          for time in [1000.25, 1000.3, 1000.45, 1000.7, 1001] {
            let phase = ((time - 1000) / 0.2).truncatingRemainder(dividingBy: 1)
            let difference = try value(of: layers[0], property.keyPath, at: time) - value(of: layers[1], property.keyPath, at: time)
            expect(difference, "\(description) at \(time)").to(beApproximatelyEqual(to: scale * (1 - phase), within: 1e-3 * scale))
          }
        }
      }
    }
  }

  func test_change_withOnlyALoopInFlight() throws {
    for property in properties {
      for (name, change) in changes(of: property) {
        // given: a property with only a loop in flight
        let description = "\(property.keyPath) to \(property.values[2]), \(name)"
        let layer = self.layer(property)
        addLoop(to: layer, property)
        let shown = try value(of: layer, property.keyPath, at: 1000.15)

        // when: changing it
        AnimationClock.sharingTime(at: 1000.15) {
          change(layer, property.values[2])
        }

        // then: the loop keeps running. an animated change goes on from the shown value, and another sets it at once
        expect(layer.animation(forKey: "loop"), description) != nil
        if name.hasPrefix("retarget") {
          expect(layer.animationKeys(), description) == ["loop"]
        } else {
          expect(try value(of: layer, property.keyPath, at: 1000.15), description).to(beApproximatelyEqual(to: shown, within: 1e-5))
        }
      }
    }
  }

  func test_change_nextToALoop_overAnAnimationThatCannotBeAddedUp() throws {
    for property in properties {
      for (name, change) in changes(of: property) {
        // given: a property with a loop, and an app's additive keyframes in flight
        let description = "\(property.keyPath) to \(property.values[2]), \(name)"
        let layer = self.layer(property)
        addLoop(to: layer, property)
        let keyframes = CAKeyframeAnimation(keyPath: property.keyPath)
        keyframes.values = [property.loopOffset / 2, 0].map(property.value)
        keyframes.isAdditive = true
        keyframes.duration = 1
        keyframes.beginTime = 1000.1
        layer.add(keyframes, forKey: "keyframes")
        let shown = try value(of: layer, property.keyPath, at: 1000.4)

        // when: changing it
        AnimationClock.sharingTime(at: 1000.4) {
          change(layer, property.values[2])
        }

        // then: the loop isn't covered, and the shown value goes on from where it was
        expect(layer.animation(forKey: "loop"), description) != nil
        expect(layer.basicAnimations(forKeyPath: property.keyPath).allSatisfy(\.isAdditive), description) == true
        expect(try value(of: layer, property.keyPath, at: 1000.4), description).to(beApproximatelyEqual(to: shown, within: 1e-5))
      }
    }
  }

  func test_animateOpacity_freshStartValue_withALoop() throws {
    // given: an opacity of 1 with a loop, and no change in flight
    let property = properties[1]
    let layer = self.layer(property)
    addLoop(to: layer, property)

    // when: fading it in from 0
    AnimationClock.sharingTime(at: 1000.15) {
      layer.animateOpacity(to: 1, timing: linear, freshStartValue: 0)
    }

    // then: it starts from 0 instead of the shown opacity
    expect(try value(of: layer, "opacity", at: 1000.15)).to(beApproximatelyEqual(to: 0, within: 1e-6))
    expect(layer.animation(forKey: "loop")) != nil
  }

  func test_retarget_rectWithALoop_isNotAdditive() throws {
    // given: bounds that animate, with a loop
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 10, height: 10)
    let loop = CABasicAnimation(keyPath: "bounds")
    loop.fromValue = CGRect(x: 0, y: 0, width: 2, height: 2)
    loop.toValue = CGRect.zero
    loop.isAdditive = true
    loop.duration = 1
    loop.repeatCount = .infinity
    layer.add(loop, forKey: "loop")
    let change = CABasicAnimation(keyPath: "bounds")
    change.fromValue = CGRect(x: 0, y: 0, width: 5, height: 5)
    change.duration = 1
    layer.add(change, forKey: "change")

    // when: retargeting them to a larger size
    layer.retarget(keyPath: "bounds", to: CGRect(x: 0, y: 0, width: 20, height: 20))

    // then: the glide isn't additive, since Core Animation makes the negative size of its offset positive
    expect(try (layer.animation(forKey: "bounds") as? CABasicAnimation).unwrap().isAdditive) == false
    expect(layer.animation(forKey: "loop")) != nil
  }

  #if canImport(AppKit)
  func test_render_fadeOutAndBackIn_withALoop() throws {
    // given: an opacity of 1 with an additive animation that loops from -0.4 to 0, halfway
    let renderer = try PausedLayerRenderer(time: 10)
    let layer = renderer.layer
    let loop = CABasicAnimation(keyPath: "opacity")
    loop.fromValue = -0.4
    loop.toValue = 0
    loop.isAdditive = true
    loop.duration = 1
    loop.repeatCount = .infinity
    loop.beginTime = 10
    layer.add(loop, forKey: "loop")
    renderer.move(to: 10.5)
    expect(renderer.renderedOpacity()).to(beApproximatelyEqual(to: 0.8, within: 0.008))

    // when: fading it out
    layer.animateOpacity(to: 0, timing: linear)

    // then: it fades out from 0.8, while the loop has nothing to take from the new opacity of 0
    for (time, opacity) in [(10.5, 0.8), (10.75, 0.6), (11, 0.4)] {
      renderer.move(to: time)
      expect(renderer.renderedOpacity(), "\(time)").to(beApproximatelyEqual(to: opacity, within: 0.008))
    }

    // when: fading it back in
    layer.animateOpacity(to: 1, timing: linear)

    // then: it fades in from 0.4 with the loop on top, which goes on after the fade
    for (time, opacity) in [(11, 0.4), (11.5, 0.7), (11.9, 0.94), (12, 0.6), (12.5, 0.8)] {
      renderer.move(to: time)
      expect(renderer.renderedOpacity(), "\(time)").to(beApproximatelyEqual(to: opacity, within: 0.008))
    }
  }
  #endif

  // MARK: - Helpers

  private func changes(of property: Property) -> [Change] {
    let keyPath = property.keyPath
    let retarget: Change = ("retarget", { $0.retarget(keyPath: keyPath, to: property.value($1)) })
    if let animate = property.animate {
      return [("animate", animate), retarget]
    }
    let animations: [Change] = [
      ("animate", { [linear] in $0.animate(keyPath: keyPath, to: $1, timing: linear) }),
      ("animate with a spring", { [spring] in $0.animate(keyPath: keyPath, to: $1, timing: spring) }),
      retarget,
    ]
    guard keyPath == "opacity" else {
      return animations
    }
    return animations + [
      ("animateOpacity", { [linear] in $0.animateOpacity(to: Float($1), timing: linear) }),
      ("animateOpacity with a spring", { [spring] in $0.animateOpacity(to: Float($1), timing: spring) }),
      ("retargetOpacity", { $0.retargetOpacity(to: Float($1)) }),
    ]
  }

  private func layer(_ property: Property, value: Double? = nil) -> CALayer {
    let layer = CALayer()
    layer.disableActions(for: property.keyPath) {
      layer.setValue(property.value(value ?? property.values[0]), forKeyPath: property.keyPath)
    }
    return layer
  }

  /// Adds an additive animation that loops every 0.2 seconds from 1000.
  private func addLoop(to layer: CALayer, _ property: Property, offset: Double? = nil, update: (CAAnimation) -> Void = { $0.repeatCount = .infinity }) {
    let loop = CABasicAnimation(keyPath: property.keyPath)
    loop.fromValue = property.value(offset ?? property.loopOffset)
    loop.toValue = property.value(0)
    loop.isAdditive = true
    loop.duration = 0.2
    loop.beginTime = 1000
    update(loop)
    layer.add(loop, forKey: "loop")
  }

  /// The first component of the value that the layer shows at a time.
  private func value(of layer: CALayer, _ keyPath: String, at time: TimeInterval) throws -> Double {
    try AdditiveValue(layer.shownValue(forKeyPath: keyPath, at: time).unwrap()).unwrap().components.x
  }
}
