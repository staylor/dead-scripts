#if os(iOS) || os(macOS)
import DeadSheetsKit
import SwiftUI

extension FocusedValues {
    @Entry var shownSong: Song?
    @Entry var showsLyrics: Binding<Bool>?
    @Entry var songNavigation: SongNavigation?
}

/// The Song menu on the Mac, and in the iPad menu bar and keyboard shortcut list.
struct SongCommands: Commands {
    @FocusedValue(\.shownSong) private var song
    @FocusedValue(\.showsLyrics) private var showsLyrics
    @FocusedValue(\.songNavigation) private var navigation

    var body: some Commands {
        CommandMenu("Song") {
            PlayPauseCommand(appleMusicID: song?.appleMusicID, title: song?.title ?? "")

            Button("Previous Song") {
                navigation?.openPrevious()
            }
            .keyboardShortcut("[", modifiers: .command)
            .disabled(navigation?.hasPrevious != true)

            Button("Next Song") {
                navigation?.openNext()
            }
            .keyboardShortcut("]", modifiers: .command)
            .disabled(navigation?.hasNext != true)

            Divider()

            Button(showsLyrics?.wrappedValue == true ? "Hide Lyrics" : "Show Lyrics") {
                showsLyrics?.wrappedValue.toggle()
            }
            .keyboardShortcut("l", modifiers: [.command, .option])
            .disabled(showsLyrics == nil)
        }
    }
}

private struct PlayPauseCommand: View {
    let appleMusicID: String?
    let title: String

    private let player = MusicPlayerService.shared

    var body: some View {
        let isPlaying = appleMusicID.map(player.isPlayingSong) ?? false
        let isLoading = appleMusicID.map(player.isLoadingSong) ?? false

        Button(isPlaying ? "Pause" : "Play in Apple Music") {
            guard let appleMusicID else { return }
            if isPlaying {
                player.pause()
            } else {
                Task {
                    await player.play(appleMusicID: appleMusicID, title: title)
                }
            }
        }
        .keyboardShortcut("p", modifiers: [.command, .option])
        .disabled(appleMusicID == nil || isLoading)
    }
}
#endif
