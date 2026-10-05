import Testing
import Foundation
@testable import DeskMuxMenuBar

@Test func monitorFollowDebouncesAndKeepsOnlyLatestOwner() {
  var gate = MonitorFollowGate()
  let t = Date(timeIntervalSince1970: 100)
  #expect(gate.target(owner: "Studio", enabled: true, busy: false, now: t) == nil)
  #expect(gate.target(owner: "MacBook", enabled: true, busy: true, now: t.addingTimeInterval(1)) == nil)
  #expect(gate.target(owner: "Studio", enabled: true, busy: true, now: t.addingTimeInterval(2)) == nil)
  #expect(gate.target(owner: "Studio", enabled: true, busy: false, now: t.addingTimeInterval(3)) == nil)
  #expect(gate.target(owner: "Studio", enabled: true, busy: false, now: t.addingTimeInterval(4)) == "Studio")
  gate.nextAllowed = t.addingTimeInterval(10)
  #expect(gate.target(owner: "MacBook", enabled: true, busy: false, now: t.addingTimeInterval(5)) == nil)
  #expect(gate.target(owner: "MacBook", enabled: true, busy: false, now: t.addingTimeInterval(8)) == nil)
  #expect(gate.target(owner: "MacBook", enabled: true, busy: false, now: t.addingTimeInterval(10)) == "MacBook")
}

@Test func monitorFollowNeverActsWhenDisabledOrOwnerUnknown() {
  var gate = MonitorFollowGate()
  let t = Date()
  #expect(gate.target(owner: "Studio", enabled: false, busy: false, now: t) == nil)
  #expect(gate.target(owner: nil, enabled: true, busy: false, now: t) == nil)
  #expect(gate.target(owner: "Unknown", enabled: true, busy: false, now: t) == nil)
  #expect(gate.target(owner: "Studio", enabled: true, busy: false, now: t) == nil)
  #expect(gate.target(owner: nil, enabled: true, busy: false, now: t.addingTimeInterval(5)) == nil)
  #expect(gate.target(owner: "Studio", enabled: true, busy: false, now: t.addingTimeInterval(6)) == nil)
}

@Test func monitorReadbackRejectsErrorsAndInvalidValues() {
  #expect(PhysicalMonitorRoute.parseInput("17\n") == 17)
  #expect(PhysicalMonitorRoute.parseInput("21\n") == 21)
  #expect(PhysicalMonitorRoute.parseInput("Writing 17") == nil)
  #expect(PhysicalMonitorRoute.parseInput("DDC communication failure") == nil)
  #expect(PhysicalMonitorRoute.parseInput("-1") == nil)
  #expect(PhysicalMonitorRoute.parseInput("256") == nil)
  #expect(PhysicalMonitorRoute.parseInput("17\n21") == nil)
}

@Test func monitorMappingMatchesObservedHardwareNotGenericUSBCCode() {
  #expect(PhysicalMonitorRoute.validatedDesk.studioInput == 21)
  #expect(PhysicalMonitorRoute.validatedDesk.macbookInput == 17)
}

@Test func monitorIdentityIsPeerLocalAndRejectsAmbiguousDisplays() {
  #expect(PhysicalMonitorRoute.uniqueLocalDisplay(["macbook-local"]) == "macbook-local")
  #expect(PhysicalMonitorRoute.uniqueLocalDisplay([]) == nil)
  #expect(PhysicalMonitorRoute.uniqueLocalDisplay(["a", "b"]) == nil)
}

private enum FakeMonitorError: Error { case unreadable }

@Test func monitorRetriesTransientPreflightThenVerifiesWithoutDuplicateWrites() throws {
  var replies: [Int?] = [nil, nil, 17, nil, 21, 21, 21]
  var writes: [Int] = []
  var clock = 0.0
  let value = try MonitorInputOperation.perform(target: 21, read: {
    guard let value = replies.removeFirst() else { throw FakeMonitorError.unreadable }
    return value
  }, write: { writes.append($0) }, sleep: { clock += $0 }, now: { clock })
  #expect(value == 21)
  #expect(writes == [21])
  #expect(replies.isEmpty)
}

@Test func monitorNeverWritesWithoutSuccessfulPreflight() {
  var reads = 0
  var writes = 0
  #expect(throws: (any Error).self) {
    try MonitorInputOperation.perform(target: 21, read: {
      reads += 1
      throw FakeMonitorError.unreadable
    }, write: { _ in writes += 1 }, sleep: { _ in })
  }
  #expect(reads == 3)
  #expect(writes == 0)
}

@Test func monitorAlreadySelectedStillRequiresStableReadback() throws {
  var reads = 0
  var writes = 0
  var clock = 0.0
  let value = try MonitorInputOperation.perform(target: 21, read: {
    reads += 1
    return 21
  }, write: { _ in writes += 1 }, sleep: { clock += $0 }, now: { clock })
  #expect(value == 21)
  #expect(reads == 3)
  #expect(writes == 0)
}

@Test func monitorVerificationTimesOutWithoutRollbackOrRepeatedWrites() {
  var clock = 0.0
  var writes: [Int] = []
  #expect(throws: (any Error).self) {
    try MonitorInputOperation.perform(target: 21, read: { 17 },
      write: { writes.append($0) }, sleep: { clock += $0 }, now: { clock })
  }
  #expect(clock == 30)
  #expect(writes == [21])
}

@Test func monitorRefreshRetriesButNeverWrites() throws {
  var reads = 0
  let value = try MonitorInputOperation.perform(target: nil, read: {
    reads += 1
    if reads == 1 { throw FakeMonitorError.unreadable }
    return 17
  }, write: { _ in Issue.record("Refresh must not write") }, sleep: { _ in })
  #expect(value == 17)
  #expect(reads == 2)
}

@Test func monitorTransactionExcludesBackgroundPollingAndAllowsNestedHelperLock() {
  let entered = DispatchSemaphore(value: 0)
  let release = DispatchSemaphore(value: 0)
  let finished = DispatchSemaphore(value: 0)
  let poll = DispatchSemaphore(value: 0)
  Thread.detachNewThread {
    MonitorDDC.exclusively {
      MonitorDDC.exclusively {
        entered.signal()
        release.wait()
      }
    }
    finished.signal()
  }
  defer { release.signal() }
  #expect(entered.wait(timeout: .now() + 2) == .success)
  Thread.detachNewThread {
    MonitorDDC.exclusively { _ = poll.signal() }
  }
  #expect(poll.wait(timeout: .now() + 0.05) == .timedOut)
  release.signal()
  #expect(finished.wait(timeout: .now() + 2) == .success)
  #expect(poll.wait(timeout: .now() + 2) == .success)
}
