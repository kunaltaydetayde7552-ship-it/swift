// RUN: %target-run-simple-swift( -target %target-swift-5.1-abi-triple %import-libdispatch -parse-as-library) | %FileCheck %s
// REQUIRES: executable_test
// REQUIRES: concurrency
// REQUIRES: concurrency_runtime
// REQUIRES: libdispatch
// UNSUPPORTED: back_deployment_runtime

import Dispatch
import Foundation

// Exercise cancellation while the operation is leaving its handler scope.  The
// runtime publishes the cancellation bit before walking status records, so the
// operation can observe cancellation and remove its record in that interval.
// The handler must still run exactly once.
final class Probe: @unchecked Sendable {
  let entered = DispatchSemaphore(value: 0)
  private let lock = NSLock()
  private var count = 0

  func increment() {
    lock.lock()
    count += 1
    lock.unlock()
  }

  func value() -> Int {
    lock.lock()
    defer { lock.unlock() }
    return count
  }
}

func runCancellationHandlerRemovalRace() async {
  var missed = 0
  var duplicated = 0

  for _ in 0..<2_000 {
    let probe = Probe()
    let task = Task.detached {
      await withTaskCancellationHandler {
        probe.entered.signal()
        while !Task.isCancelled {}
      } onCancel: {
        probe.increment()
      }
    }

    precondition(probe.entered.wait(timeout: .now() + 10) == .success)
    task.cancel()
    await task.value

    if probe.value() == 0 { missed += 1 }
    if probe.value() > 1 { duplicated += 1 }
  }

  print("missed: \(missed), duplicated: \(duplicated)")
  // CHECK: missed: 0, duplicated: 0
}

@main struct Main {
  static func main() async {
    await runCancellationHandlerRemovalRace()
  }
}
