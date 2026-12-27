//
//  ContentEvaluationTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 9/8/26.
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

@testable import ComposeUI

class ContentEvaluationTests: XCTestCase {

  func test_lazyValue_resolvesProviderOnce() {
    // given: a provider whose output depends on mutable configuration
    var color = Color.red
    var providerCalls = 0
    let provider = ContentEvaluation.Provider {
      providerCalls += 1
      let layer = CALayer()
      layer.backgroundColor = color.cgColor
      return layer
    }
    let evaluation = ContentEvaluation()

    // when: selecting the same provider before its value is needed
    let first = evaluation.lazyValue(for: provider)
    let second = evaluation.lazyValue(for: provider)

    // then: selection shares one lazy value without executing the provider
    expect(first) === second
    expect(providerCalls) == 0

    // when: the value is first accessed after configuration changes
    color = .blue
    let layer = first.value

    // then: resolution uses the configuration at first access
    expect(layer.backgroundColor) == Color.blue.cgColor
    expect(providerCalls) == 1

    // when: accessing the value again after another change
    color = .green
    let retainedLayer = second.value

    // then: the evaluation preserves its existing result
    expect(retainedLayer) === layer
    expect(retainedLayer.backgroundColor) == Color.blue.cgColor
    expect(providerCalls) == 1
  }

  func test_separateEvaluations_keepIndependentValues() {
    // given: a provider reused across independent content evaluations
    var color = Color.red
    let provider = ContentEvaluation.Provider {
      let layer = CALayer()
      layer.backgroundColor = color.cgColor
      return layer
    }
    let first = ContentEvaluation()
    let second = ContentEvaluation()
    let firstLayer = first.lazyValue(for: provider).value

    // when: another evaluation resolves the same provider with new configuration
    color = .blue
    let secondLayer = second.lazyValue(for: provider).value

    // then: returning to the first evaluation retrieves its original content
    expect(firstLayer) !== secondLayer
    expect(first.lazyValue(for: provider).value) === firstLayer
    expect(firstLayer.backgroundColor) == Color.red.cgColor
    expect(secondLayer.backgroundColor) == Color.blue.cgColor
  }

  func test_providers_determineTheirValueTypes() {
    // given: separate providers with matching and different value types
    let red = ContentEvaluation.Provider { Color.red.cgColor }
    let blue = ContentEvaluation.Provider { Color.blue.cgColor }
    let frame = ContentEvaluation.Provider { CGRect(x: 1, y: 2, width: 30, height: 40) }
    let evaluation = ContentEvaluation()

    // when: all providers use the same evaluation
    let redValue = evaluation.lazyValue(for: red)
    let blueValue = evaluation.lazyValue(for: blue)
    let frameValue = evaluation.lazyValue(for: frame)

    // then: provider identity and type keep the values independent
    expect(redValue) !== blueValue
    expect(redValue.value) == Color.red.cgColor
    expect(blueValue.value) == Color.blue.cgColor
    expect(frameValue.value) == CGRect(x: 1, y: 2, width: 30, height: 40)
    expect(evaluation.lazyValue(for: frame)) === frameValue
  }

  func test_optionalNil_isAResolvedValue() {
    // given: a provider that initially returns no value
    var number: Int?
    var providerCalls = 0
    let provider = ContentEvaluation.Provider {
      providerCalls += 1
      return number
    }
    let evaluation = ContentEvaluation()
    let value = evaluation.lazyValue(for: provider)

    // when: nil is resolved before the supplied value changes
    expect(value.value) == nil
    number = 10

    // then: nil remains cached instead of invoking the provider again
    expect(evaluation.lazyValue(for: provider).value) == nil
    expect(providerCalls) == 1

    // when: a new evaluation resolves the same provider
    let refreshed = ContentEvaluation().lazyValue(for: provider)

    // then: the new evaluation observes the updated configuration
    expect(refreshed.value) == 10
    expect(providerCalls) == 2
  }

  func test_lazyValue_retainsContentClosureButNotProviderOrEvaluation() {
    // given: ordinary objects whose lifetimes are independent of core animation transactions
    weak var weakEvaluation: ContentEvaluation?
    weak var weakProvider: ContentEvaluation.Provider<ContentObject>?
    weak var weakCapturedObject: NSObject?
    weak var weakValue: ContentObject?
    var retainedValue: ContentEvaluation.LazyValue<ContentObject>?
    do {
      let evaluation = ContentEvaluation()
      let capturedObject = NSObject()
      let provider = ContentEvaluation.Provider { ContentObject(holding: capturedObject) }
      weakEvaluation = evaluation
      weakProvider = provider
      weakCapturedObject = capturedObject

      // when: only the selected lazy value is retained, before it's resolved
      retainedValue = evaluation.lazyValue(for: provider)
    }

    // then: the value keeps the content closure without retaining the provider or the evaluation
    expect(weakEvaluation) == nil
    expect(weakProvider) == nil
    expect(weakCapturedObject) != nil

    // when: the value is resolved after the provider is released
    weakValue = retainedValue?.value

    // then: it makes its content once
    expect(weakValue) != nil
    expect(retainedValue?.value) === weakValue

    // when: the last lazy-value reference is released
    retainedValue = nil

    // then: the content closure and the resolved result are released together
    expect(weakCapturedObject) == nil
    expect(weakValue) == nil
  }

  func test_evaluation_keepsValueWhileProviderLives() {
    // given: an evaluation with the values of two providers, of which one is resolved
    let evaluation = ContentEvaluation()
    var providerCalls = 0
    var resolvedProvider: ContentEvaluation.Provider<ContentObject>? = ContentEvaluation.Provider {
      providerCalls += 1
      return ContentObject()
    }
    var unresolvedProvider: ContentEvaluation.Provider<ContentObject>? = ContentEvaluation.Provider { ContentObject() }
    weak var weakResolvedValue = resolvedProvider.map { evaluation.lazyValue(for: $0) }
    weak var weakUnresolvedValue = unresolvedProvider.map { evaluation.lazyValue(for: $0) }
    weak var weakContent = weakResolvedValue?.value

    // then: the evaluation keeps the values that nothing else uses
    expect(weakResolvedValue) != nil
    expect(weakUnresolvedValue) != nil
    expect(weakContent) != nil
    expect(resolvedProvider.map { evaluation.lazyValue(for: $0).value }) === weakContent
    expect(providerCalls) == 1

    // when: the first provider is released
    resolvedProvider = nil

    // then: the evaluation drops its value and keeps the other one
    expect(weakResolvedValue) == nil
    expect(weakContent) == nil
    expect(weakUnresolvedValue) != nil

    // when: the other provider is released
    unresolvedProvider = nil

    // then: the evaluation drops the value that was never resolved too
    expect(weakUnresolvedValue) == nil
  }

  func test_evaluation_releasesValueWithItselfWhileProviderLives() {
    // given: a provider with a resolved value in an evaluation
    let provider = ContentEvaluation.Provider { ContentObject() }
    var evaluation: ContentEvaluation? = ContentEvaluation()
    weak var weakContent = evaluation?.lazyValue(for: provider).value
    expect(weakContent) != nil

    // when: the evaluation is released
    evaluation = nil

    // then: the provider doesn't keep the value
    expect(weakContent) == nil
  }

  func test_providerRelease_dropsValuesOfEveryEvaluation() {
    // given: a provider with values in three evaluations, one of which ended
    var provider: ContentEvaluation.Provider<ContentObject>? = ContentEvaluation.Provider { ContentObject() }
    let first = ContentEvaluation()
    var ended: ContentEvaluation? = ContentEvaluation()
    let last = ContentEvaluation()
    weak var weakFirstContent = provider.map { first.lazyValue(for: $0).value }
    weak var weakEndedContent = provider.flatMap { ended?.lazyValue(for: $0).value }
    weak var weakLastContent = provider.map { last.lazyValue(for: $0).value }
    ended = nil
    expect(weakFirstContent) != nil
    expect(weakEndedContent) == nil
    expect(weakLastContent) != nil

    // when: the provider is released
    provider = nil

    // then: both live evaluations drop their value
    expect(weakFirstContent) == nil
    expect(weakLastContent) == nil
  }

  #if DEBUG
  func test_provider_usedByManyEvaluations_forgetsEndedEvaluations() {
    // given: a provider with a value in an evaluation that stays
    let provider = ContentEvaluation.Provider { ContentObject() }
    let evaluation = ContentEvaluation()
    let content = evaluation.lazyValue(for: provider).value

    // when: the provider is used in many evaluations that end, as a preconstructed node is across refreshes
    for _ in 0 ..< 100 {
      _ = ContentEvaluation().lazyValue(for: provider)
    }

    // then: it refers to the live evaluation and the last one that ended, instead of one more for each
    expect(provider.keptValueCount) == 2
    expect(evaluation.lazyValue(for: provider).value) === content
  }
  #endif

  func test_providerRelease_releasesNestedProvidersOfTheSameEvaluation() {
    // given: content that makes other providers of the same evaluation, two levels deep, and holds the only references
    // to them. a provider that the content closure captures would be released after the drop, with the closure
    let evaluation = ContentEvaluation()
    weak var weakMiddleContent: ContentObject?
    weak var weakInnerContent: ContentObject?
    var outer: ContentEvaluation.Provider<ContentObject>? = ContentEvaluation.Provider {
      let middle = ContentEvaluation.Provider {
        let inner = ContentEvaluation.Provider { ContentObject() }
        weakInnerContent = evaluation.lazyValue(for: inner).value
        return ContentObject(holding: inner)
      }
      weakMiddleContent = evaluation.lazyValue(for: middle).value
      return ContentObject(holding: middle)
    }
    weak var weakOuterContent = outer.map { evaluation.lazyValue(for: $0).value }
    expect(weakOuterContent) != nil
    expect(weakMiddleContent) != nil
    expect(weakInnerContent) != nil

    // when: the outer provider is released, so that dropping its value releases the other providers
    outer = nil

    // then: the evaluation drops every value, without overlapping accesses to its map
    expect(weakOuterContent) == nil
    expect(weakMiddleContent) == nil
    expect(weakInnerContent) == nil
  }

  func test_providerRelease_offTheMainThread_dropsValueOnTheMainThread() {
    // given: an evaluation with a value whose provider only another thread holds
    let evaluation = ContentEvaluation()
    var isReleasedOnMainThread: Bool?
    let provider = ProviderBox(ContentEvaluation.Provider {
      ContentObject(onDeinit: { isReleasedOnMainThread = Thread.isMain })
    })
    provider.withProvider { _ = evaluation.lazyValue(for: $0).value }

    // when: the provider is released on another thread
    onNewThread {
      provider.release()
    }

    // then: the value isn't released on that thread
    expect(isReleasedOnMainThread) == nil

    // then: the main thread releases it
    expect(isReleasedOnMainThread).toEventually(beEqual(to: true))
  }

  func test_providerRelease_offTheMainThread_doesNotRetainEvaluation() {
    // given: an evaluation with a value, whose provider is released on another thread
    var evaluation: ContentEvaluation? = ContentEvaluation()
    weak var weakEvaluation = evaluation
    var isReleasedOnMainThread: Bool?
    let provider = ProviderBox(ContentEvaluation.Provider {
      ContentObject(onDeinit: { isReleasedOnMainThread = Thread.isMain })
    })
    provider.withProvider { _ = evaluation?.lazyValue(for: $0).value }
    onNewThread {
      provider.release()
    }

    // when: the evaluation is released before the main queue drops the value
    evaluation = nil

    // then: the pending drop doesn't keep the evaluation or its value
    expect(weakEvaluation) == nil
    expect(isReleasedOnMainThread) == true
  }

  func test_pendingDrop_keepsValuesOfNewProviders() throws {
    // given: an evaluation whose providers are released on another thread, each followed by a new provider, which can
    // get the memory address of a released one
    let evaluation = ContentEvaluation()
    var addresses = Set<ObjectIdentifier>()
    var hasReusedAddress = false
    var providers: [(provider: ContentEvaluation.Provider<ContentObject>, content: ContentObject)] = []
    for _ in 0 ..< 200 {
      let released = ProviderBox(ContentEvaluation.Provider { ContentObject() })
      released.withProvider {
        _ = evaluation.lazyValue(for: $0).value
        addresses.insert(ObjectIdentifier($0))
      }
      onNewThread {
        released.release()
      }

      let provider = ContentEvaluation.Provider { ContentObject() }
      hasReusedAddress = hasReusedAddress || addresses.contains(ObjectIdentifier(provider))

      // when: the evaluation makes the new provider's value while the released one's is still to be dropped
      let content = evaluation.lazyValue(for: provider).value
      providers.append((provider, content))
    }

    // then: every new provider has content of its own
    expect(Set(providers.map { ObjectIdentifier($0.content) }).count) == 200

    // when: the main queue drops the values of the released providers
    let expectation = XCTestExpectation(description: "the main queue drops the values")
    DispatchQueue.main.async {
      expectation.fulfill()
    }
    wait(for: [expectation], timeout: 10)

    // then: the new providers keep theirs
    expect(providers.allSatisfy { evaluation.lazyValue(for: $0.provider).value === $0.content }) == true

    if !hasReusedAddress {
      try skip("the allocator reused no address, as with Address Sanitizer, so the checks above didn't cover it")
    }
  }
}

/// Content that holds an object, and tells when it's released.
private final class ContentObject {

  private let object: AnyObject?
  private let onDeinit: (() -> Void)?

  init(holding object: AnyObject? = nil, onDeinit: (() -> Void)? = nil) {
    self.object = object
    self.onDeinit = onDeinit
  }

  deinit {
    onDeinit?()
  }
}

/// Holds the only reference to a provider, so that a test can release it on another thread.
private final class ProviderBox {

  private var provider: ContentEvaluation.Provider<ContentObject>?

  init(_ provider: ContentEvaluation.Provider<ContentObject>) {
    self.provider = provider
  }

  /// Runs a block with the provider, if it isn't released.
  func withProvider(_ block: (ContentEvaluation.Provider<ContentObject>) -> Void) {
    if let provider {
      block(provider)
    }
  }

  /// Releases the provider on the current thread.
  func release() {
    provider = nil
  }
}
