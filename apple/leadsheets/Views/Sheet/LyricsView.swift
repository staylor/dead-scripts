#if os(iOS) || os(macOS)
import DeadSheetsKit
import SwiftUI

struct LyricsView: View {
    let song: Song

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                LyricsHeader(title: song.title, artistName: song.artistName, credits: song.creditsText, singerName: song.singer?.name)

                Divider()

                if song.lyrics.isEmpty {
                    ContentUnavailableView("No Lyrics", systemImage: "text.quote")
                } else {
                    LyricsText(stanzas: song.stanzas)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
    }
}

private struct LyricsHeader: View {
    let title: String
    let artistName: String
    let credits: String
    let singerName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.title2)
                .bold()
            Group {
                Text(artistName)
                Text(credits)
                if let singerName {
                    Text("Sung by \(singerName)")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }
}

private struct LyricsText: View {
    let stanzas: [Stanza]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(stanzas) { stanza in
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(stanza.lines) { line in
                        Text(line.text)
                            .bold(line.isChorusHeading)
                            .accessibilityAddTraits(line.isChorusHeading ? .isHeader : [])
                    }
                }
            }
        }
        .textSelection(.enabled)
    }
}

#Preview {
    if let song = Catalog.bundled.songs.first {
        LyricsView(song: song)
    }
}
#endif
