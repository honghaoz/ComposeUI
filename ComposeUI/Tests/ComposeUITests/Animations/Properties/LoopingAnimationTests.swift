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
          let landed = self.layer(property, value: property.values[2])
          addLoop(to: landed, property)
          let expected = try value(of: landed, property.keyPath, at: 1000.15)
          expect(try value(of: layer, property.keyPath, at: 1000.15), description) == expected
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

  func test_change_nextToALoopAndAGroup_goesOnFromTheShownValue() throws {
    for property in properties {
      let changes = self.changes(of: property)
      for (name, change) in changes {
        // given: a property with a loop, an app's group with an additive animation of it, and a change in flight
        let description = "\(property.keyPath) to \(property.values[2]), \(name)"
        let layer = self.layer(property)
        addLoop(to: layer, property)
        let member = CABasicAnimation(keyPath: property.keyPath)
        member.fromValue = property.value(property.loopOffset / 2)
        member.toValue = property.value(0)
        member.isAdditive = true
        let group = CAAnimationGroup()
        group.animations = [member]
        group.duration = 1
        group.beginTime = 1000
        layer.add(group, forKey: "group")
        AnimationClock.sharingTime(at: 1000.1) {
          changes[0].change(layer, property.values[1])
        }
        let shown = try value(of: layer, property.keyPath, at: 1000.4)

        // when: changing it
        AnimationClock.sharingTime(at: 1000.4) {
          change(layer, property.values[2])
        }

        // then: the group and the loop keep running, and the shown value goes on from where it was
        expect(layer.animation(forKey: "loop"), description) != nil
        expect(layer.animation(forKey: "group"), description) != nil
        expect(try value(of: layer, property.keyPath, at: 1000.4), description).to(beApproximatelyEqual(to: shown, within: 1e-5))
      }
    }
  }

  func test_retarget_toWhereTheChangesAddUpTo_withALoopPastTheRange() throws {
    // given: a corner radius of 2 with a loop that takes it below 0, and a change that has 3 left, which shows 3
    let layer = CALayer()
    layer.cornerRadius = 2
    for (key, from, to) in [("loop", -5.0, -5.0), ("change", 6, 0)] {
      let animation = CABasicAnimation(keyPath: "cornerRadius")
      animation.fromValue = from
      animation.toValue = to
      animation.isAdditive = true
      animation.duration = 1
      animation.beginTime = 1000
      animation.repeatCount = key == "loop" ? .infinity : 0
      layer.add(animation, forKey: key)
    }
    expect(try value(of: layer, "cornerRadius", at: 1000.5)).to(beApproximatelyEqual(to: 3, within: 1e-6))

    // when: setting it to 5, where 2 - 5 + 3 is 0
    AnimationClock.sharingTime(at: 1000.5) {
      layer.retarget(keyPath: "cornerRadius", to: CGFloat(5))
    }

    // then: it glides from 3
    expect(try value(of: layer, "cornerRadius", at: 1000.5)).to(beApproximatelyEqual(to: 3, within: 1e-6))
  }

  func test_animateOpacity_zeroDuration_withALoop() {
    // given: an opacity with a loop, and a change of it in flight
    let property = properties[1]
    let layer = self.layer(property)
    addLoop(to: layer, property)
    layer.animateOpacity(to: 0.6, timing: linear)

    // when: setting it without a duration
    layer.animateOpacity(to: 0, timing: .linear(duration: 0))

    // then: only the loop keeps running
    expect(layer.opacity) == 0
    expect(layer.animationKeys()) == ["loop"]
  }

  func test_opacityTransition_removal_withALoop_startsFromTheShownOpacity() throws {
    // given: a layer at 1 that only a loop animates
    let property = properties[1]
    let layer = self.layer(property)
    addLoop(to: layer, property)
    let shown = try value(of: layer, "opacity", at: 1000.15)
    expect(shown) < 1

    // when: the opacity transition removes it
    let transition = try RenderableTransition.opacity(timing: linear).remove.unwrap()
    AnimationClock.sharingTime(at: 1000.15) {
      transition.animate(renderable: .layer(layer), context: RenderableTransition.RemoveTransition.Context(contentView: nil), completion: {})
    }

    // then: it fades out from the shown opacity
    expect(try value(of: layer, "opacity", at: 1000.15)).to(beApproximatelyEqual(to: shown, within: 1e-5))
    expect(layer.opacity) == 0

    // when: it's reset for reuse
    transition.resetForReuse(renderable: .layer(layer))

    // then: nothing animates its opacity
    expect(layer.propertyAnimations(forKeyPath: "opacity")) == []
    expect(layer.animation(forKey: "loop")) == nil
    expect(layer.opacity) == 1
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

  func test_retarget_boundsWithALoop_replacesIt() throws {
    // given: bounds that animate, with a loop under the key path's own key
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 10, height: 10)
    for (key, size, repeatCount) in [("bounds", 2.0, Float.infinity), ("change", 5, 0)] {
      let animation = CABasicAnimation(keyPath: "bounds")
      animation.fromValue = CGRect(x: 0, y: 0, width: size, height: size)
      animation.toValue = CGRect.zero
      animation.isAdditive = true
      animation.duration = 1
      animation.repeatCount = repeatCount
      animation.beginTime = 1000
      layer.add(animation, forKey: key)
    }
    let shown = try (layer.shownValue(forKeyPath: "bounds", at: 1000.5) as? CGRect).unwrap()
    expect(shown.width) == 13.5

    // when: retargeting them to a larger size
    AnimationClock.sharingTime(at: 1000.5) {
      layer.retarget(keyPath: "bounds", to: CGRect(x: 0, y: 0, width: 20, height: 20))
    }

    // then: one glide that isn't additive goes on from the shown bounds, since Core Animation makes the negative size of
    // an offset positive
    let glide = try (layer.animation(forKey: "bounds") as? CABasicAnimation).unwrap()
    expect(layer.animationKeys()) == ["bounds"]
    expect(glide.isAdditive) == false
    expect(try (layer.shownValue(forKeyPath: "bounds", at: 1000.5) as? CGRect).unwrap().width) == 13.5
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

    // then: it fades in from 0.4 with the loop on top, while the fade out lands, and the loop goes on after the fade
    for (time, opacity) in [(11, 0.4), (11.5, 0.5), (11.9, 0.9), (12, 0.6), (12.5, 0.8)] {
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
