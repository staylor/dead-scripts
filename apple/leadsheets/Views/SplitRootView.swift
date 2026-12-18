#if os(iOS) || os(macOS)
import DeadSheetsKit
import SwiftData
import SwiftUI

/// The library and the selected lead sheet. On iPhone the split view collapses into a stack.
struct SplitRootView: View {
    @SceneStorage("category") private var category: LibraryCategory = .songs
    @SceneStorage("songFilter") private var songFilter: SongFilter = .all
    @State private var path: [LibraryRoute] = []
    @State private var searchText = ""
    @State private var openSong = OpenSong()
    @State private var columnVisibility: NavigationSplitViewVisibility = .automatic
    @State private var showsSettings = false

    var body: some View {
        LibrarySplitView(columnVisibility: $columnVisibility, compactColumn: $openSong.compactColumn) {
            LibraryColumn(
                category: $category,
                songFilter: $songFilter,
                path: $path,
                searchText: $searchText,
                selection: $openSong.choice,
                showsSettings: $showsSettings
            )
        } detail: {
            OpenSongView(
                openSong: $openSong,
                category: category,
                songFilter: songFilter,
                route: path.last,
                searchText: searchText,
                sidebarVisibility: $columnVisibility
            )
        }
        #if os(iOS)
        .sheet(isPresented: $showsSettings) {
            SettingsView()
        }
        #endif
        .playbackAlerts()
        .onChange(of: category) {
            path = []
        }
        .modifier(RestoresOpenSong(openSong: $openSong, category: $category, songFilter: $songFilter))
        .modifier(OpensRequestedSongs(openSong: $openSong))
    }
}

private struct LibrarySplitView<Library: View, Detail: View>: View {
    @Binding var columnVisibility: NavigationSplitViewVisibility
    @Binding var compactColumn: NavigationSplitViewColumn
    @ViewBuilder let library: Library
    @ViewBuilder let detail: Detail

    var body: some View {
        #if os(iOS)
        // This asks about the device rather than the size because the split view has to stay the same one as the
        // device turns. The lyrics hide a large iPhone's sidebar in landscape. On iPad, binding the visibility replaces
        // the system's choice of columns: on iOS 27 the sidebar then covers the sheet in portrait.
        if UIDevice.current.userInterfaceIdiom == .phone {
            NavigationSplitView(columnVisibility: $columnVisibility, preferredCompactColumn: $compactColumn) {
                library
            } detail: {
                detail
            }
        } else {
            NavigationSplitView(preferredCompactColumn: $compactColumn) {
                library
            } detail: {
                detail
            }
        }
        #else
        NavigationSplitView(preferredCompactColumn: $compactColumn) {
            library
        } detail: {
            detail
        }
        .navigationSplitViewStyle(.balanced)
        #endif
    }
}

/// The category's list, and the album, artist, singer, writers or setlist opened from it.
private struct LibraryColumn: View {
    @Binding var category: LibraryCategory
    @Binding var songFilter: SongFilter
    @Binding var path: [LibraryRoute]
    @Binding var searchText: String
    @Binding var selection: Song.ID?
    /// The Mac has its own settings window.
    @Binding var showsSettings: Bool

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    var body: some View {
        NavigationStack(path: $path) {
            LibraryList(category: category, searchText: searchText, songFilter: songFilter, selection: $selection)
                .navigationTitle(category == .songs ? songFilter.title : category.title)
                .navigationDestination(for: LibraryRoute.self) { route in
                    if case .setlist(let setlistID) = route {
                        SetlistView(setlistID: setlistID, selection: $selection)
                    } else {
                        LibraryRouteView(route: route, selection: $selection)
                    }
                }
                .searchable(
                    text: $searchText, placement: searchPlacement,
                    prompt: category == .songs && songFilter == .covers ? LibraryCategory.covers.searchPrompt : category.searchPrompt
                )
                .safeAreaBar(edge: .top) {
                    CategoryPicker(selection: $category)
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                }
                .toolbar {
                    if category == .songs {
                        ToolbarItem {
                            SongFilterMenu(filter: $songFilter)
                        }
                    }
                    #if os(iOS)
                    ToolbarSpacer(.fixed, placement: .primaryAction)
                    ToolbarItem(placement: .primaryAction) {
                        Button("Settings", systemImage: "gearshape") {
                            showsSettings = true
                        }
                    }
                    #endif
                }
        }
        .navigationSplitViewColumnWidth(min: 360, ideal: 400, max: 480)
    }

    private var searchPlacement: SearchFieldPlacement {
        #if os(macOS)
        .sidebar
        #else
        horizontalSizeClass == .regular ? .navigationBarDrawer(displayMode: .always) : .automatic
        #endif
    }
}

private struct SongFilterMenu: View {
    @Binding var filter: SongFilter

    var body: some View {
        Menu {
            Picker("Show", selection: $filter) {
                ForEach(SongFilter.allCases) { filter in
                    Label(filter.title, systemImage: filter.systemImage)
                        .tag(filter)
                }
            }
        } label: {
            Label("Filter", systemImage: "line.3.horizontal.decrease")
                .symbolVariant(filter == .all ? .none : .circle.fill)
        }
    }
}

/// The open song's lead sheet, which steps through the list the song was opened from.
private struct OpenSongView: View {
    @Binding var openSong: OpenSong
    let category: LibraryCategory
    let songFilter: SongFilter
    let route: LibraryRoute?
    let searchText: String
    let sidebarVisibility: Binding<NavigationSplitViewVisibility>

    @Environment(\.catalog) private var catalog
    @Query private var favorites: [Favorite]
    @Query private var setlists: [Setlist]

    var body: some View {
        if let song = openSong.songID.flatMap(catalog.song(id:)) {
            SheetView(
                song: song,
                navigation: SongNavigation(from: song.id, in: openedFromSongs, openSong: $openSong),
                sidebarVisibility: sidebarVisibility
            )
        } else {
            ContentUnavailableView(
                "Select a Song",
                systemImage: "music.note",
                description: Text("Choose a song to see its lead sheet.")
            )
        }
    }

    /// The songs of the list the open song was chosen from, in the order shown.
    private var openedFromSongs: [Song] {
        if case .setlist(let setlistID)? = route {
            let setlist = setlists.first { $0.id == setlistID }
            return (setlist?.songIDs ?? []).compactMap(catalog.song(id:))
        }
        if let route {
            return route.songs(in: catalog)
        }
        switch category {
        case .songs: return catalog.songs(matching: searchText, filter: songFilter, favoriteIDs: Set(favorites.map(\.songID)))
        case .covers: return catalog.covers(matching: searchText)
        case .albums, .artists, .singers, .writers, .setlists: return []
        }
    }
}

/// Reopens the song that was open when the window was last used.
private struct RestoresOpenSong: ViewModifier {
    @Binding var openSong: OpenSong
    @Binding var category: LibraryCategory
    @Binding var songFilter: SongFilter

    @SceneStorage("selectedSongID") private var storedSongID: Song.ID?
    #if os(iOS)
    @Environment(\.catalog) private var catalog
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    #endif

    func body(content: Content) -> some View {
        content
            .onAppear {
                openSong.songID = storedSongID
                #if os(iOS)
                restoreSingleWindowLibrary()
                #endif
                if openSong.songID != nil {
                    openSong.compactColumn = .detail
                }
            }
            .onChange(of: openSong.songID) { _, songID in
                storedSongID = songID
            }
            #if os(iOS)
        .onChange(of: scenePhase) { _, phase in
            guard usesSingleWindowState else { return }
            if phase == .background {
                var state = ["category": category.rawValue, "filter": songFilter.rawValue]
                state["song"] = openSong.songID
                UserDefaults.standard.set(state, forKey: Self.singleWindowKey)
            } else if phase == .active {
                UserDefaults.standard.removeObject(forKey: Self.singleWindowKey)
            }
        }
        .onChange(of: openSong.compactColumn) { _, column in
            // Going back to the library on iPhone closes the song, so a relaunch doesn't reopen it.
            if column == .sidebar, horizontalSizeClass == .compact {
                openSong.songID = nil
            }
        }
            #endif
    }

    #if os(iOS)
    // iOS can relaunch the phone app with a fresh scene after background termination.
    // Multiwindow devices restore each window independently through SceneStorage.
    private static let singleWindowKey = "backgroundPhoneLibrary"

    private var usesSingleWindowState: Bool {
        !UIApplication.shared.supportsMultipleScenes
    }

    private func restoreSingleWindowLibrary() {
        guard usesSingleWindowState,
            let state = UserDefaults.standard.dictionary(forKey: Self.singleWindowKey) as? [String: String]
        else { return }
        if let restored = state["category"].flatMap(LibraryCategory.init(rawValue:)) {
            category = restored
        }
        if let restored = state["filter"].flatMap(SongFilter.init(rawValue:)) {
            songFilter = restored
        }
        openSong.songID = state["song"].flatMap(catalog.song(id:))?.id
    }
    #endif
}

/// Opens songs chosen outside the window: by Shortcuts, Siri, Spotlight or Handoff, and on other devices.
private struct OpensRequestedSongs: ViewModifier {
    @Binding var openSong: OpenSong

    @Environment(\.catalog) private var catalog

    private let cloudSync = CloudSyncManager.shared
    private let songRequests = SongRequests.shared
    #if os(iOS)
    private let watchConnectivity = WatchConnectivityManager.shared
    #endif

    func body(content: Content) -> some View {
        content
            .onChange(of: songRequests.pendingSongID, initial: true) { _, songID in
                guard let songID else { return }
                songRequests.pendingSongID = nil
                openSong.choice = songID
            }
            .onContinueUserActivity(SongActivity.type) { activity in
                if let songID = activity.userInfo?[SongActivity.songIDKey] as? String, catalog.song(id: songID) != nil {
                    openSong.choice = songID
                }
            }
            .onChange(of: cloudSync.selection) { _, selection in
                if let selection {
                    openSong.follow(selection.songID, in: catalog)
                }
            }
            #if os(iOS)
        .onChange(of: watchConnectivity.selection) { _, selection in
            guard let songID = selection?.songID, openSong.follow(songID, in: catalog) else { return }
            // Forward the watch's selection so an iPad following along sees it too.
            cloudSync.sendSelectedSong(id: songID)
        }
            #endif
    }
}
#endif
