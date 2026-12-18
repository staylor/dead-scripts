import DeadSheetsKit
import SwiftUI

struct LyricsDetailView: View {
    let song: Song

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                LyricsHeader(title: song.title, artistName: song.artistName, albumTitle: song.albumTitle, credits: song.creditsText)
                    .padding(.bottom, 8)

                Divider()

                if !song.lyrics.isEmpty {
                    Text(song.lyrics)
                        .font(.caption)
                        .lineSpacing(4)
                } else {
                    Text("No lyrics available")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .italic()
                }
            }
            .padding()
        }
        .navigationTitle("Lyrics")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct LyricsHeader: View {
    let title: String
    let artistName: String
    let albumTitle: String
    let credits: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.title3)
                .fontWeight(.bold)

            Text(artistName)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(albumTitle)
                .font(.caption2)
                .foregroundStyle(.tertiary)

            Text(credits)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
