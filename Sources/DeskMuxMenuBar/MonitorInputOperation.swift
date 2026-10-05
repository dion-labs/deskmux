import Foundation

/// Runs on a background thread under MonitorDDC's exclusive transaction lock.
/// All dependencies are injectable so transient failures need no real display.
enum MonitorInputOperation {
  static func perform(
    target: Int?, read: () throws -> Int, write: (Int) throws -> Void,
    sleep: (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) },
    now: () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
    trace: (String) -> Void = { _ in }
  ) throws -> Int {
    let deadline = now() + 30
    var current: Int?
    var lastError = "No reply"
    for attempt in 1...3 {
      do {
        current = try read()
        trace("initial read \(attempt): \(current!)")
        break
      } catch {
        lastError = error.localizedDescription
        trace("initial read \(attempt) failed: \(lastError)")
        if attempt < 3 { sleep(Double(attempt) * 0.5) }
      }
    }
    guard let current else {
      throw failure("Could not read the monitor after 3 attempts. No switch was sent. Last reply: \(lastError)")
    }
    guard let target else { return current }
    var stable = current == target ? 1 : 0
    if current != target {
      trace("writing input \(target)")
      try write(target)
    }
    while now() < deadline {
      sleep(min(3, deadline - now()))
      guard now() < deadline else { break }
      do {
        let value = try read()
        trace("verification: \(value)")
        stable = value == target ? stable + 1 : 0
        lastError = "Monitor reported input \(value)"
        if stable >= 3 { return target }
      } catch {
        stable = 0
        lastError = error.localizedDescription
        trace("verification failed: \(lastError)")
      }
    }
    throw failure("Could not confirm a stable input. No automatic switch-back was sent. Last reply: \(lastError)")
  }

  private static func failure(_ text: String) -> NSError {
    NSError(domain: "Monitor", code: 4, userInfo: [NSLocalizedDescriptionKey: text])
  }
}
