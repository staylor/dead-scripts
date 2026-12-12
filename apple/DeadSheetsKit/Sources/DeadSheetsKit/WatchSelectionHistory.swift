import Foundation

/// WatchConnectivity retains each direction's application context independently across launches.
struct WatchSelectionHistory {
    let defaults: UserDefaults

    private static let localKey = "watchSelection.localTimestamp"
    private static let receivedKey = "watchSelection.receivedTimestamp"

    func recordLocal(at now: TimeInterval) -> TimeInterval {
        let latest = max(defaults.double(forKey: Self.localKey), defaults.double(forKey: Self.receivedKey))
        let timestamp = max(now, latest.nextUp)
        defaults.set(timestamp, forKey: Self.localKey)
        return timestamp
    }

    /// An equal received timestamp can restore the current remote song after a relaunch.
    /// The outgoing context also covers selections sent before this history was introduced.
    func acceptIncoming(at timestamp: TimeInterval, lastSent: TimeInterval) -> Bool {
        guard timestamp > max(lastSent, defaults.double(forKey: Self.localKey)),
            timestamp >= defaults.double(forKey: Self.receivedKey)
        else { return false }
        defaults.set(timestamp, forKey: Self.receivedKey)
        return true
    }
}
