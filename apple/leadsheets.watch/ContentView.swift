import DeadSheetsKit
import SwiftUI
import WatchKit

struct ContentView: View {
    private let catalog = Catalog.bundled
    private let connectivity = WatchConnectivityManager.shared

    @State private var path: [Song] = []
    @State private var songOpenedFromPhone: Song.ID?

    var body: some View {
        NavigationStack(path: $path) {
            List(catalog.songs) { song in
                NavigationLink(value: song) {
                    SongRow(title: song.title, artistName: song.artistName, albumTitle: song.albumTitle)
                }
            }
            .navigationTitle("Songs")
            .navigationDestination(for: Song.self) { song in
                LyricsDetailView(song: song)
                    .onAppear {
                        if songOpenedFromPhone != song.id {
                            connectivity.sendSelectedSong(id: song.id)
                        }
                        songOpenedFromPhone = nil
                    }
            }
        }
        .onChange(of: connectivity.selection, initial: true) { _, selection in
            guard let songID = selection?.songID, path.last?.id != songID, let song = catalog.song(id: songID) else { return }
            songOpenedFromPhone = songID
            WKInterfaceDevice.current().play(.notification)
            path = [song]
        }
    }
}

private struct SongRow: View {
    let title: String
    let artistName: String
    let albumTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)

            Text(artistName)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(albumTitle)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}
