//
//  ContentEvaluation.swift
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

import Foundation

// TODO: can expose this as a public API so third-party node with closure-built content defer the content evaluation
// until the node is laid out, and share the same content evaluation in layouts and rendering.

/// An object that manages content evaluation.
/// It is used to share the evaluated content between node copies and nested ComposeViews.
///
/// An evaluation keeps the value of a provider for as long as both live.
///
/// Like layout and rendering, it must be used on the main thread only: the value map and the lazy values are not
/// synchronized. A provider can be released on any thread.
final class ContentEvaluation {

  /// A wrapper for a content closure.
  final class Provider<Value> {

    /// The content closure.
    fileprivate let make: () -> Value

    /// The values that evaluations keep for this provider, almost always one.
    fileprivate var keptValues = InlineFirstArray<KeptValue>()

    /// Creates a provider for a content closure, without evaluating it.
    ///
    /// - Parameter make: The closure to make a content.
    init(make: @escaping () -> Value) {
      self.make = make
    }

    deinit {
      // a value is only found through its provider, so nothing can ask for the values anymore
      ContentEvaluation.drop(keptValues)
    }

    #if DEBUG
    /// The number of values that evaluations keep for this provider, for tests.
    var keptValueCount: Int {
      keptValues.count
    }
    #endif
  }

  /// A lazy value wrapper that resolves provider's content on first access.
  final class LazyValue<Value> {

    /// The resolved content.
    private(set) lazy var value: Value = make()

    /// The content closure of the provider. It's kept instead of the provider, whose release drops the value.
    private let make: () -> Value

    /// Creates a lazy value for a provider.
    ///
    /// - Parameter provider: The provider that makes the content.
    init(provider: Provider<Value>) {
      self.make = provider.make
    }
  }

  /// A provider's reference to a lazy value that an evaluation keeps.
  fileprivate struct KeptValue {

    /// The reference to the evaluation that keeps the value.
    let evaluationReference: WeakReference

    /// The value's key in the evaluation.
    let key: ObjectIdentifier
  }

  /// A weak reference to an evaluation.
  fileprivate final class WeakReference {

    /// The evaluation, `nil` once it ended.
    private(set) weak var evaluation: ContentEvaluation?

    /// Creates a weak reference to an evaluation.
    ///
    /// - Parameter evaluation: The evaluation.
    init(_ evaluation: ContentEvaluation) {
      self.evaluation = evaluation
    }
  }

  /// The map of the lazy values by their own identifiers, which stay unique since the map keeps the values.
  private var values: [ObjectIdentifier: AnyObject] = [:]

  /// The weak reference to this evaluation that providers share, which costs less than a weak reference in each.
  private lazy var weakReference = WeakReference(self)

  init() {}

  /// Returns the lazy value for the provider's content.
  ///
  /// - Parameter provider: The provider shared by node copies that should use the same content.
  /// - Returns: The existing or newly created lazy value, which this evaluation keeps while the provider lives.
  func lazyValue<Value>(for provider: Provider<Value>) -> LazyValue<Value> {
    if let keptValue = provider.keptValues.first(where: { $0.evaluationReference === weakReference }),
       let value = values[keptValue.key] as? LazyValue<Value>
    {
      return value
    } else {
      // a preconstructed node's provider gets a kept value in each refresh, so the ones of ended evaluations are left out
      var keptValues = InlineFirstArray<KeptValue>()
      for keptValue in provider.keptValues where keptValue.evaluationReference.evaluation != nil {
        keptValues.append(keptValue)
      }

      let value = LazyValue(provider: provider)
      let key = ObjectIdentifier(value)
      values[key] = value
      keptValues.append(KeptValue(evaluationReference: weakReference, key: key))
      provider.keptValues = keptValues
      return value
    }
  }

  /// Drops the values that evaluations keep for a provider that's released.
  ///
  /// - Parameter keptValues: The provider's kept values.
  private static func drop(_ keptValues: InlineFirstArray<KeptValue>) {
    guard !keptValues.isEmpty else {
      return
    }

    guard Thread.isMain else {
      // the block holds the evaluations weakly, so that a pending drop doesn't keep an evaluation and its content
      DispatchQueue.main.asyncWithoutFlags {
        drop(keptValues)
      }
      return
    }

    for keptValue in keptValues {
      // the value can hold the last copies of other nodes, whose providers drop their values from the same map when
      // they're released, so the value is taken out and released after the access to the map ends
      let value = keptValue.evaluationReference.evaluation?.values.removeValue(forKey: keptValue.key)
      withExtendedLifetime(value) {}
    }
  }
}
