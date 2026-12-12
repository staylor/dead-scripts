#if os(iOS) || os(macOS)
import CloudKit

public struct CloudSongSelection: Equatable, Sendable {
    public let songID: Song.ID
    public let sender: String?
    public let date: Date

    public init(songID: Song.ID, sender: String, date: Date) {
        self.songID = songID
        self.sender = sender
        self.date = date
    }

    public init?(record: CKRecord) {
        guard let songID = record["slug"] as? String, !songID.isEmpty,
            let date = record["timestamp"] as? Date
        else { return nil }
        self.songID = songID
        self.sender = record["sender"] as? String
        self.date = date
    }

    /// Both the first save and a conflict retry must respect the selection already on the server.
    public func updateIfNewer(_ record: CKRecord) -> Bool {
        if let stored = record["timestamp"] as? Date, stored >= date { return false }
        record["slug"] = songID
        record["sender"] = sender
        record["timestamp"] = date
        return true
    }
}
#endif
