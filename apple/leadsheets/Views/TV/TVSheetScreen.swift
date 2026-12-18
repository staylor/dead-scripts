#if os(tvOS)
import DeadSheetsKit
import SwiftUI

/// A song's lead sheet beside its lyrics. Swiping scrolls whichever has focus, pressing zooms the sheet, and Back
/// zooms out before it leaves.
struct TVSheetScreen: View {
    let song: Song

    @State private var zoom = SheetZoom.fit
    @State private var playbackFailure: PlaybackFailure?
    @FocusState private var focus: SheetFocus?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let player = MusicPlayerService.shared

    var body: some View {
        VStack(spacing: 24) {
            HStack(spacing: zoom == .fit ? 36 : 0) {
                LeadSheet(url: song.sheetURL, fileName: song.sheetFileName, zoom: $zoom, focus: $focus)
                // Keep the scroll view at reading width while the panel closes, so Back returns to the same verse.
                LyricsPanel(song: song, focus: $focus)
                    .frame(width: 640)
                    .frame(width: zoom == .fit ? 640 : 0, alignment: .leading)
                    .clipped()
                    .opacity(zoom == .fit ? 1 : 0)
                    .disabled(zoom != .fit)
                    .accessibilityHidden(zoom != .fit)
            }
            RemoteGuide(
                title: song.title,
                hasLyrics: !song.lyrics.isEmpty,
                appleMusicID: song.appleMusicID,
                zoom: zoom,
                isReadingLyrics: isReadingLyrics
            )
        }
        // Keep the score at the overscan margin as the tab bar slides away.
        .padding(.top, 60)
        .ignoresSafeArea(.container, edges: .top)
        .background {
            Backdrop(appleMusicID: song.albumAppleMusicID)
        }
        .environment(\.colorScheme, .dark)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .defaultFocus($focus, .sheet)
        .onExitCommand(
            perform: zoom.previous.map { previous in
                {
                    withAnimation(SheetZoom.animation(reduceMotion: reduceMotion)) {
                        zoom = previous
                    }
                }
            }
        )
        .onPlayPauseCommand(perform: togglePlayback)
        .alert(isPresented: $playbackFailure.isPresented, error: playbackFailure) { _ in
            Button("OK", role: .cancel) {}
        } message: { failure in
            Text(failure.failureReason ?? "")
        }
        .keepsScreenOn()
    }

    private var isReadingLyrics: Bool {
        if case .stanza = focus { true } else { false }
    }

    /// tvOS has no subscription offer, so someone without Apple Music is told they need it.
    private func togglePlayback() {
        guard let appleMusicID = song.appleMusicID, !player.isLoadingSong(appleMusicID) else { return }
        if player.isPlayingSong(appleMusicID) {
            player.pause()
            return
        }
        Task {
            switch await player.start(appleMusicID: appleMusicID, title: song.title) {
            case .playing, .superseded:
                break
            case .needsSubscription:
                playbackFailure = PlaybackFailure(songTitle: song.title, appleMusicID: appleMusicID, reason: .noSubscription)
            case .failed(let failure):
                playbackFailure = failure
            }
        }
    }
}

private struct LeadSheet: View {
    let url: URL?
    let fileName: String
    @Binding var zoom: SheetZoom
    let focus: FocusState<SheetFocus?>.Binding

    @State private var viewport = SheetViewport()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let url {
            ZoomableSheet(url: url, magnification: zoom == .close ? 2 : 1, viewport: viewport)
                .clipShape(.rect(cornerRadius: 24))
                .shadow(color: .black.opacity(0.5), radius: 30, y: 12)
                .overlay {
                    if zoom == .fit, focus.wrappedValue == .sheet {
                        RoundedRectangle(cornerRadius: 29)
                            .strokeBorder(.white.opacity(0.8), lineWidth: 3)
                            .padding(-6)
                            .allowsHitTesting(false)
                    }
                }
                .focusable()
                .focused(focus, equals: .sheet)
                .focusEffectDisabled()
                // Sideways at fit there's nothing to pan, and the focus engine moves to the lyrics beside it.
                .onMoveCommand { direction in
                    viewport.scroll(direction)
                }
                .onTapGesture {
                    withAnimation(SheetZoom.animation(reduceMotion: reduceMotion)) {
                        zoom = zoom.next
                    }
                }
                .accessibilityLabel("Lead sheet")
                .accessibilityValue(zoom.name)
                .accessibilityHint(zoom.hint)
                .accessibilityIdentifier("sheet")
        } else {
            ContentUnavailableView(
                "Lead Sheet Missing",
                systemImage: "doc.questionmark",
                description: Text("“\(fileName)” isn’t in this build.")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .glassEffect(in: .rect(cornerRadius: 24))
        }
    }
}

/// What the remote's buttons do now. It's kept outside the score so it never covers a staff or a lyric line.
private struct RemoteGuide: View {
    let title: String
    let hasLyrics: Bool
    let appleMusicID: String?
    let zoom: SheetZoom
    let isReadingLyrics: Bool

    private let player = MusicPlayerService.shared

    var body: some View {
        HStack(spacing: 36) {
            if zoom == .fit {
                Label(isReadingLyrics ? "Lyrics" : "Lead sheet", systemImage: isReadingLyrics ? "text.quote" : "music.note.list")
                    .fontWeight(.semibold)
            } else {
                Text(title)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(zoom.name)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 16)
            Group {
                if isReadingLyrics {
                    Label("Lead sheet", systemImage: "arrow.left")
                } else {
                    if zoom == .fit, hasLyrics {
                        Label("Lyrics", systemImage: "arrow.right")
                    }
                    if zoom != .fit {
                        Label("Zoom out", systemImage: "chevron.backward.circle")
                    }
                    Label(
                        zoom == .close ? "Press to fit" : "Press to zoom",
                        systemImage: zoom == .close ? "minus.magnifyingglass" : "plus.magnifyingglass")
                }
                Label(
                    zoom == .close ? "Pan" : "Scroll",
                    systemImage: zoom == .close ? "arrow.up.and.down.and.arrow.left.and.right" : "arrow.up.and.down")
                if let appleMusicID {
                    Label(player.isPlayingSong(appleMusicID) ? "Pause" : "Play", systemImage: "playpause.fill")
                }
            }
            .foregroundStyle(.white.opacity(0.8))
            .fixedSize()
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("remote-guide")
    }
}

private enum SheetFocus: Hashable {
    case sheet
    case stanza(Stanza.ID)
}

extension SheetZoom {
    fileprivate static func animation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.3)
    }

    fileprivate var name: String {
        switch self {
        case .fit: "Beside the lyrics"
        case .fill: "Full width"
        case .close: "Zoomed in"
        }
    }

    fileprivate var hint: String {
        switch self {
        case .fit: "Swipe to scroll  ·  Press to zoom"
        case .fill: "Press to zoom in  ·  Back for the lyrics"
        case .close: "Swipe to look around  ·  Press to see the whole page"
        }
    }
}

/// The lyrics, a stanza at a time: moving through them scrolls the panel, and the one in focus stands out.
private struct LyricsPanel: View {
    let song: Song
    let focus: FocusState<SheetFocus?>.Binding

    var body: some View {
        let stanzas = song.stanzas
        VStack(alignment: .leading, spacing: 0) {
            LyricsPanelHeader(title: song.title, artistAndAlbum: song.artistAndAlbum)
                .padding(32)
            Divider()
                .padding(.horizontal, 32)

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    LyricsPanelCredits(credits: song.creditsText, singerName: song.singer?.name)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 12)
                    if stanzas.isEmpty {
                        Text("No Lyrics")
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 20)
                    }
                    ForEach(stanzas) { stanza in
                        StanzaView(lines: stanza.lines, isFocused: focus.wrappedValue == .stanza(stanza.id))
                            .focusable()
                            .focused(focus, equals: .stanza(stanza.id))
                            .focusEffectDisabled()
                            .accessibilityIdentifier("stanza-\(stanza.id)")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 24)
                .padding(.horizontal, 12)
            }
        }
        .clipShape(.rect(cornerRadius: 24))
        .glassEffect(in: .rect(cornerRadius: 24))
    }
}

private struct LyricsPanelHeader: View {
    let title: String
    let artistAndAlbum: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            Text(artistAndAlbum)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}

private struct LyricsPanelCredits: View {
    let credits: String
    let singerName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(credits)
            if let singerName {
                Text("Sung by \(singerName)")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

private struct StanzaView: View {
    let lines: [Stanza.Line]
    let isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(lines) { line in
                Text(line.text)
                    .bold(line.isChorusHeading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .foregroundStyle(isFocused ? Color.black : .white)
        .background(isFocused ? Color.white : .clear, in: .rect(cornerRadius: 16))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isFocused)
        .accessibilityElement(children: .combine)
    }
}

/// The album's cover, blurred, so the glass has some color to pick up.
private struct Backdrop: View {
    let appleMusicID: String?

    var body: some View {
        ZStack {
            LinearGradient(colors: [.accentColor.opacity(0.15), .black], startPoint: .topTrailing, endPoint: .bottomLeading)
                .background(.black)
            TVArtwork(appleMusicID: appleMusicID, placeholder: nil)
                .blur(radius: 80)
                .opacity(0.55)
        }
        .ignoresSafeArea()
    }
}
#endif
