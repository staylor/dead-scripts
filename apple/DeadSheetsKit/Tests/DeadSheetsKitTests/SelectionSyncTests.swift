import Foundation
import Testing

@testable import DeadSheetsKit

#if os(iOS) || os(macOS)
import CloudKit
#endif

struct SelectionSyncTests {
    @Test func `Local watch choice survives relaunch and delayed context`() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let history = WatchSelectionHistory(defaults: defaults, restoresAfterRelaunch: true)
        #expect(history.acceptIncoming(at: 10, lastSent: 0))
        let local = history.recordLocal(at: 9)
        #expect(local > 10)

        let relaunched = WatchSelectionHistory(defaults: try #require(UserDefaults(suiteName: suite)), restoresAfterRelaunch: true)
        #expect(!relaunched.acceptIncoming(at: 10, lastSent: 0))
        #expect(!relaunched.acceptIncoming(at: local, lastSent: 0))
        #expect(relaunched.acceptIncoming(at: 12, lastSent: local))
        #expect(!relaunched.acceptIncoming(at: 11, lastSent: local))
        #expect(relaunched.acceptIncoming(at: 12, lastSent: local))
        #expect(!relaunched.acceptIncoming(at: 13, lastSent: 14))
    }

    @Test func `Phone applies each watch selection once`() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let history = WatchSelectionHistory(defaults: defaults, restoresAfterRelaunch: false)
        #expect(history.acceptIncoming(at: 10, lastSent: 0))

        // WatchConnectivity hands the retained context back on every launch.
        let relaunched = WatchSelectionHistory(defaults: try #require(UserDefaults(suiteName: suite)), restoresAfterRelaunch: false)
        #expect(!relaunched.acceptIncoming(at: 10, lastSent: 0))
        #expect(relaunched.acceptIncoming(at: 11, lastSent: 0))
        #expect(!relaunched.acceptIncoming(at: 11, lastSent: 0))
    }

    #if os(iOS) || os(macOS)
    @Test func `Cloud conflict preserves the newer selection`() {
        let first = CloudSongSelection(songID: "first", sender: "phone", date: Date(timeIntervalSince1970: 1))
        let second = CloudSongSelection(songID: "second", sender: "tablet", date: Date(timeIntervalSince1970: 2))
        let record = CKRecord(recordType: "SongSelection")

        #expect(first.updateIfNewer(record))
        #expect(second.updateIfNewer(record))
        #expect(!first.updateIfNewer(record))
        #expect(!second.updateIfNewer(record))
        #expect(CloudSongSelection(record: record) == second)
    }
    #endif
}
