//
//  CancellableBlockTests.swift
//  ComposéUI
//
//  Created by Honghao Zhang on 11/13/24.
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

class CancellableBlockTests: XCTestCase {

  func test_notCancelled() {
    // given: a cancellable block
    var isExecuted: Bool?
    var isCancelled: Bool?

    let block = CancellableBlock {
      isExecuted = true
    } cancel: {
      isCancelled = true
    }

    // when: executing the block
    block.execute()

    // then: the execute block is called and the cancel block is not
    expect(isExecuted) == true
    expect(isCancelled) == nil
  }

  func test_cancelled() {
    // given: a cancellable block
    var isExecuted: Bool?
    var isCancelled: Bool?

    let block = CancellableBlock {
      isExecuted = true
    } cancel: {
      isCancelled = true
    }

    // when: cancelling the block
    block.cancel()

    // then: the cancel block is called and the execute block is not
    expect(isExecuted) == nil
    expect(isCancelled) == true

    // when: executing the block after cancellation
    block.execute()

    // then: the execute block is still not called
    expect(isExecuted) == nil
    expect(isCancelled) == true
  }

  func test_executedTwice() {
    // given: a cancellable block
    var executionCount = 0
    var cancellationCount = 0
    let block = CancellableBlock {
      executionCount += 1
    } cancel: {
      cancellationCount += 1
    }

    // when: executing the block twice, then cancelling it
    block.execute()
    block.execute()
    block.cancel()

    // then: the execute block is called once, and the cancel block isn't
    expect(executionCount) == 1
    expect(cancellationCount) == 0
  }

  func test_cancelledTwice() {
    // given: a cancellable block
    var cancellationCount = 0
    let block = CancellableBlock {} cancel: { cancellationCount += 1 }

    // when: cancelling the block twice
    block.cancel()
    block.cancel()

    // then: the cancel block is called once
    expect(cancellationCount) == 1
  }
}
