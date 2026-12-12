import Foundation

/// WatchConnectivity retains each direction's application context independently across launches.
struct WatchSelectionHistory {
    let defaults: UserDefaults
    /// The watch reopens the phone's song after a relaunch. The phone restores its own scene, and replaying
    /// the watch's selection there would reopen a closed song and forward it to other devices as a new one.
    let restoresAfterRelaunch: Bool

    private static let localKey = "watchSelection.localTimestamp"
    private static let receivedKey = "watchSelection.receivedTimestamp"

    func recordLocal(at now: TimeInterval) -> TimeInterval {
        let latest = max(defaults.double(forKey: Self.localKey), defaults.double(forKey: Self.receivedKey))
        let timestamp = max(now, latest.nextUp)
        defaults.set(timestamp, forKey: Self.localKey)
        return timestamp
    }

    /// The retained context arrives again after a relaunch, with the timestamp already received.
    /// The outgoing context also covers selections sent before this history was introduced.
    func acceptIncoming(at timestamp: TimeInterval, lastSent: TimeInterval) -> Bool {
        let received = defaults.double(forKey: Self.receivedKey)
        guard timestamp > max(lastSent, defaults.double(forKey: Self.localKey)),
            restoresAfterRelaunch ? timestamp >= received : timestamp > received
        else { return false }
        defaults.set(timestamp, forKey: Self.receivedKey)
        return true
    }
}
