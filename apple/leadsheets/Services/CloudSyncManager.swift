#if os(iOS) || os(macOS)
import CloudKit
import DeadSheetsKit
import Foundation
import Observation
import os
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// Shares the selected song between devices on the same iCloud account through a single CloudKit record.
///
/// Nothing touches CloudKit or APNs until sync is turned on. While the app is active it polls the record,
/// because CloudKit's silent pushes arrive too late to follow along; in the background it relies on
/// a query subscription.
@Observable
final class CloudSyncManager {
    static let shared = CloudSyncManager()

    /// The song most recently selected on another device. Selecting the same song again is a new selection.
    private(set) var selection: CloudSongSelection?

    enum FetchResult {
        case newData
        case noData
        case failed(retryAfter: Duration)
    }

    var isEnabled: Bool = UserDefaults.standard.bool(forKey: DefaultsKey.enabled) {
        didSet {
            guard isEnabled != oldValue else { return }
            UserDefaults.standard.set(isEnabled, forKey: DefaultsKey.enabled)
            if isEnabled {
                registerForRemoteNotifications()
                Task { await saveSubscription() }
            } else {
                sendTask?.cancel()
                sendTask = nil
                Task { await deleteSubscription() }
            }
            updatePolling()
        }
    }

    @ObservationIgnored private var isAppActive = false
    @ObservationIgnored private var latestDate: Date = .distantPast
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var sendTask: Task<Void, Never>?

    private static let pollInterval: Duration = .seconds(3)
    private static let errorBackoff: Duration = .seconds(30)
    private static let recordType = "SongSelection"
    private static let subscriptionID = "song-selection-changes"
    private static let recordID = CKRecord.ID(recordName: "currentSelection")

    private enum DefaultsKey {
        static let enabled = "syncWithOtherDevices"
        static let deviceID = "syncDeviceID"
    }

    /// Identifies this install, so a device ignores its own selection but still follows another device of
    /// the same kind.
    private let deviceID: String = {
        if let id = UserDefaults.standard.string(forKey: DefaultsKey.deviceID) {
            return id
        }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: DefaultsKey.deviceID)
        return id
    }()

    private var database: CKDatabase {
        CKContainer.default().privateCloudDatabase
    }

    private init() {
        #if os(iOS)
        let didBecomeActive = UIApplication.didBecomeActiveNotification
        let willResignActive = UIApplication.willResignActiveNotification
        #elseif os(macOS)
        let didBecomeActive = NSApplication.didBecomeActiveNotification
        let willResignActive = NSApplication.willResignActiveNotification
        #endif
        let center = NotificationCenter.default
        center.addObserver(forName: didBecomeActive, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                CloudSyncManager.shared.isAppActive = true
                CloudSyncManager.shared.updatePolling()
            }
        }
        center.addObserver(forName: willResignActive, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                CloudSyncManager.shared.isAppActive = false
                CloudSyncManager.shared.updatePolling()
            }
        }
    }

    /// Called by the app delegate when launch finishes. Reading the app's state and registering for pushes
    /// need `UIApplication.shared`, which doesn't exist yet while `LeadSheetsApp.init` runs.
    func applicationDidFinishLaunching() {
        #if os(iOS)
        isAppActive = UIApplication.shared.applicationState == .active
        #elseif os(macOS)
        isAppActive = NSApplication.shared.isActive
        #endif
        guard isEnabled else { return }
        registerForRemoteNotifications()
        Task { await saveSubscription() }
        updatePolling()
    }

    func isAccountAvailable() async -> Bool {
        do {
            return try await CKContainer.default().accountStatus() == .available
        } catch {
            Logger.sync.error("Couldn't check the iCloud account: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func sendSelectedSong(id: Song.ID) {
        guard isEnabled else { return }
        // A local choice follows any selection this device already observed, even if the clocks differ.
        latestDate = max(Date(), latestDate.addingTimeInterval(0.001))
        let outgoing = CloudSongSelection(songID: id, sender: deviceID, date: latestDate)
        sendTask?.cancel()
        sendTask = Task {
            do {
                let record = try await existingRecord() ?? CKRecord(recordType: Self.recordType, recordID: Self.recordID)
                do {
                    try await save(outgoing, to: record)
                } catch let error as CKError where error.code == .serverRecordChanged {
                    guard let serverRecord = error.serverRecord else { throw error }
                    try await save(outgoing, to: serverRecord)
                }
            } catch is CancellationError {
            } catch {
                Logger.sync.error("Couldn't save the selection: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func save(_ outgoing: CloudSongSelection, to record: CKRecord) async throws {
        try Task.checkCancellation()
        guard outgoing.date == latestDate else { return }
        guard outgoing.updateIfNewer(record) else {
            _ = apply(record)
            return
        }
        _ = try await database.save(record)
    }

    /// Called by the app delegate for CloudKit's silent pushes.
    @discardableResult
    func handleRemoteNotification(userInfo: [AnyHashable: Any]) async -> FetchResult {
        guard isEnabled,
            let notification = CKNotification(fromRemoteNotificationDictionary: userInfo),
            notification.subscriptionID == Self.subscriptionID
        else { return .noData }
        return await fetchSelection()
    }

    private func registerForRemoteNotifications() {
        #if os(iOS)
        UIApplication.shared.registerForRemoteNotifications()
        #elseif os(macOS)
        NSApplication.shared.registerForRemoteNotifications()
        #endif
    }

    // MARK: - Polling

    private func updatePolling() {
        if isEnabled && isAppActive {
            guard pollTask == nil else { return }
            pollTask = Task {
                while !Task.isCancelled {
                    let result = await fetchSelection()
                    let delay = if case .failed(let retryAfter) = result { retryAfter } else { Self.pollInterval }
                    try? await Task.sleep(for: delay)
                }
            }
        } else {
            pollTask?.cancel()
            pollTask = nil
        }
    }

    private func fetchSelection() async -> FetchResult {
        do {
            guard let record = try await existingRecord(), isEnabled, !Task.isCancelled else { return .noData }
            return apply(record) ? .newData : .noData
        } catch {
            if let retryAfter = (error as? CKError)?.retryAfterSeconds {
                return .failed(retryAfter: .seconds(retryAfter))
            }
            Logger.sync.error("Couldn't fetch the selection: \(error.localizedDescription, privacy: .public)")
            return .failed(retryAfter: Self.errorBackoff)
        }
    }

    private func apply(_ record: CKRecord) -> Bool {
        guard let incoming = CloudSongSelection(record: record),
            incoming.sender != deviceID, incoming.date > latestDate
        else { return false }
        latestDate = incoming.date
        selection = incoming
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .phone {
            WatchConnectivityManager.shared.sendSelectedSong(id: incoming.songID)
        }
        #endif
        return true
    }

    private func existingRecord() async throws -> CKRecord? {
        do {
            return try await database.record(for: Self.recordID)
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
    }

    // MARK: - Subscription

    private func saveSubscription() async {
        do {
            let subscriptions = try await database.allSubscriptions()
            guard !subscriptions.contains(where: { $0.subscriptionID == Self.subscriptionID }) else { return }

            let subscription = CKQuerySubscription(
                recordType: Self.recordType,
                predicate: NSPredicate(value: true),
                subscriptionID: Self.subscriptionID,
                options: [.firesOnRecordCreation, .firesOnRecordUpdate]
            )
            let notificationInfo = CKSubscription.NotificationInfo()
            notificationInfo.shouldSendContentAvailable = true
            subscription.notificationInfo = notificationInfo
            _ = try await database.save(subscription)
        } catch {
            Logger.sync.error("Couldn't save the subscription: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func deleteSubscription() async {
        do {
            try await database.deleteSubscription(withID: Self.subscriptionID)
        } catch let error as CKError where error.code == .unknownItem {
        } catch {
            Logger.sync.error("Couldn't delete the subscription: \(error.localizedDescription, privacy: .public)")
        }
    }
}
#endif
