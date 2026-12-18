#if os(iOS) || os(macOS)
import DeadSheetsKit
import SwiftUI

/// The song open in one window, and the column that shows when there's room for one. This is a value kept in view state
/// rather than an observable object because a split view doesn't follow a column that an object changes.
struct OpenSong {
    var songID: Song.ID?
    var compactColumn: NavigationSplitViewColumn = .sidebar

    /// The open song as this device's lists and buttons set it, which also tells other devices. A list that clears its
    /// selection leaves the song open.
    var choice: Song.ID? {
        get { songID }
        set {
            guard let newValue else { return }
            show(newValue)
            #if os(iOS)
            WatchConnectivityManager.shared.sendSelectedSong(id: newValue)
            #endif
            CloudSyncManager.shared.sendSelectedSong(id: newValue)
        }
    }

    /// Shows a song selected on another device. Returns whether the open song changed.
    @discardableResult
    mutating func follow(_ songID: Song.ID, in catalog: Catalog) -> Bool {
        guard songID != self.songID, catalog.song(id: songID) != nil else { return false }
        show(songID)
        return true
    }

    private mutating func show(_ songID: Song.ID) {
        self.songID = songID
        compactColumn = .detail
    }
}

/// Moves to the song before or after the open one, in the list it was opened from.
struct SongNavigation {
    @Binding private var openSong: OpenSong
    private var previousID: Song.ID?
    private var nextID: Song.ID?

    init(from songID: Song.ID, in songs: [Song], openSong: Binding<OpenSong>) {
        _openSong = openSong
        if let index = songs.firstIndex(where: { $0.id == songID }) {
            previousID = songs[..<index].last?.id
            nextID = songs[(index + 1)...].first?.id
        }
    }

    var hasPrevious: Bool { previousID != nil }
    var hasNext: Bool { nextID != nil }

    func openPrevious() {
        openSong.choice = previousID
    }

    func openNext() {
        openSong.choice = nextID
    }
}
#endif
