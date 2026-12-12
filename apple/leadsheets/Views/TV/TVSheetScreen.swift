#if os(tvOS)
import DeadSheetsKit
import SwiftUI

/// A song's lead sheet beside its lyrics. Swiping scrolls whichever has focus, pressing zooms the sheet, and Back
/// zooms out before it leaves.
struct TVSheetScreen: View {
    let song: Song

    @State private var zoom = SheetZoom.fit
    @State private var viewport = SheetViewport()
    @State private var playbackFailure: PlaybackFailure?
    @FocusState private var focus: SheetFocus?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let player = MusicPlayerService.shared

    var body: some View {
        VStack(spacing: 24) {
            HStack(spacing: zoom == .fit ? 36 : 0) {
                sheet
                // Keep the scroll view at reading width while the panel closes, so Back returns to the same verse.
                LyricsPanel(song: song, focus: $focus)
                    .frame(width: 640)
                    .frame(width: zoom == .fit ? 640 : 0, alignment: .leading)
                    .clipped()
                    .opacity(zoom == .fit ? 1 : 0)
                    .disabled(zoom != .fit)
                    .accessibilityHidden(zoom != .fit)
            }
            remoteGuide
        }
        // Keep the score at the overscan margin as the tab bar slides away.
        .padding(.top, 60)
        .ignoresSafeArea(.container, edges: .top)
        .background {
            Backdrop(song: song)
        }
        .environment(\.colorScheme, .dark)
        .toolbar(.hidden, for: .navigationBar)
        .defaultFocus($focus, .sheet)
        .onExitCommand(perform: zoom.previous.map { previous in { setZoom(previous) } })
        .onPlayPauseCommand(perform: togglePlayback)
        .alert(isPresented: isShowingFailure, error: playbackFailure) { _ in
            Button("OK", role: .cancel) {}
        } message: { failure in
            Text(failure.failureReason ?? "")
        }
        .keepsScreenOn()
    }

    @ViewBuilder
    private var sheet: some View {
        if let url = song.sheetURL {
            ZoomableSheet(url: url, magnification: zoom == .close ? 2 : 1, viewport: viewport)
                .clipShape(.rect(cornerRadius: 24))
                .shadow(color: .black.opacity(0.5), radius: 30, y: 12)
                .overlay {
                    if zoom == .fit, focus == .sheet {
                        RoundedRectangle(cornerRadius: 29)
                            .strokeBorder(.white.opacity(0.8), lineWidth: 3)
                            .padding(-6)
                            .allowsHitTesting(false)
                    }
                }
                .focusable()
                .focused($focus, equals: .sheet)
                .focusEffectDisabled()
                // Sideways at fit there's nothing to pan, and the focus engine moves to the lyrics beside it.
                .onMoveCommand { direction in
                    viewport.scroll(direction)
                }
                .onTapGesture {
                    setZoom(zoom.next)
                }
                .accessibilityLabel("Lead sheet")
                .accessibilityValue(zoom.name)
                .accessibilityHint(zoom.hint)
                .accessibilityIdentifier("sheet")
        } else {
            ContentUnavailableView(
                "Lead Sheet Missing",
                systemImage: "doc.questionmark",
                description: Text("“\(song.sheetFileName)” isn’t in this build.")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .glassEffect(in: .rect(cornerRadius: 24))
        }
    }

    /// Kept outside the score so the remote controls never cover a staff or a lyric line.
    private var remoteGuide: some View {
        let readingLyrics = if case .stanza = focus { true } else { false }
        return HStack(spacing: 36) {
            if zoom == .fit {
                Label(readingLyrics ? "Lyrics" : "Lead sheet", systemImage: readingLyrics ? "text.quote" : "music.note.list")
                    .fontWeight(.semibold)
            } else {
                Text(song.title)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(zoom.name)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 16)
            Group {
                if readingLyrics {
                    Label("Lead sheet", systemImage: "arrow.left")
                } else {
                    if zoom == .fit, !song.lyrics.isEmpty {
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
                if song.appleMusicID != nil {
                    Label(isPlaying ? "Pause" : "Play", systemImage: "playpause.fill")
                }
            }
            .foregroundStyle(.white.opacity(0.8))
            .fixedSize()
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("remote-guide")
    }

    private var isPlaying: Bool {
        song.appleMusicID.map(player.isPlayingSong) ?? false
    }

    private var isShowingFailure: Binding<Bool> {
        Binding(
            get: { playbackFailure != nil },
            set: { if !$0 { playbackFailure = nil } }
        )
    }

    /// tvOS has no subscription offer, so someone without Apple Music is told they need it.
    private func togglePlayback() {
        guard let appleMusicID = song.appleMusicID, !player.isLoadingSong(appleMusicID) else { return }
        if isPlaying {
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

    private func setZoom(_ newZoom: SheetZoom) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
            zoom = newZoom
        }
    }
}

private enum SheetFocus: Hashable {
    case sheet
    case stanza(Int)
}

extension SheetZoom {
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
        let paragraphs = song.lyricParagraphs
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(song.title)
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(song.artistAndAlbum)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding(32)
            Divider()
                .padding(.horizontal, 32)

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(song.creditsText)
                        if let singer = song.singer {
                            Text("Sung by \(singer.name)")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                    if paragraphs.isEmpty {
                        Text("No Lyrics")
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 20)
                    }
                    ForEach(paragraphs.indices, id: \.self) { index in
                        Stanza(lines: paragraphs[index], isFocused: focus.wrappedValue == .stanza(index))
                            .focusable()
                            .focused(focus, equals: .stanza(index))
                            .focusEffectDisabled()
                            .accessibilityIdentifier("stanza-\(index)")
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

private struct Stanza: View {
    let lines: [String]
    let isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(lines.indices, id: \.self) { index in
                Text(lines[index])
                    .bold(Song.isChorusHeading(lines[index]))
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
    let song: Song

    var body: some View {
        ZStack {
            LinearGradient(colors: [.accentColor.opacity(0.15), .black], startPoint: .topTrailing, endPoint: .bottomLeading)
                .background(.black)
            TVArtwork(appleMusicID: song.albumAppleMusicID, placeholder: nil)
                .blur(radius: 80)
                .opacity(0.55)
        }
        .ignoresSafeArea()
    }
}
#endif
