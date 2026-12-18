import DeadSheetsKit
import SwiftData
import SwiftUI

/// The root list of the library for one category.
struct LibraryList: View {
    let category: LibraryCategory
    let searchText: String
    var songFilter: SongFilter = .all
    @Binding var selection: Song.ID?

    @Environment(\.catalog) private var catalog

    var body: some View {
        switch category {
        case .songs:
            FilteredSongList(searchText: searchText, filter: songFilter, selection: $selection)
        case .covers:
            let covers = catalog.covers(matching: searchText)
            SongList(songs: covers, selection: $selection)
                .emptyState(isEmpty: covers.isEmpty, category: category, searchText: searchText)
        case .albums:
            RouteList(routes: catalog.albums(matching: searchText).map(LibraryRoute.album), category: category, searchText: searchText)
        case .artists:
            RouteList(routes: catalog.artists(matching: searchText).map(LibraryRoute.artist), category: category, searchText: searchText)
        case .singers:
            RouteList(routes: catalog.singers(matching: searchText).map(LibraryRoute.singer), category: category, searchText: searchText)
        case .writers:
            RouteList(
                routes: catalog.writerGroups(matching: searchText).map(LibraryRoute.writers), category: category, searchText: searchText)
        case .setlists:
            #if os(iOS) || os(macOS)
            SetlistsList(searchText: searchText)
            #else
            EmptyView()
            #endif
        }
    }
}

/// Every song, the favorites or the covers.
private struct FilteredSongList: View {
    let searchText: String
    let filter: SongFilter
    @Binding var selection: Song.ID?

    @Environment(\.catalog) private var catalog
    #if os(iOS) || os(macOS)
    @Query private var favorites: [Favorite]
    #endif

    var body: some View {
        let songs = catalog.songs(matching: searchText, filter: filter, favoriteIDs: favoriteIDs)
        SongList(songs: songs, selection: $selection)
            .overlay {
                if songs.isEmpty {
                    if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        ContentUnavailableView.search(text: searchText)
                    } else if filter == .favorites {
                        ContentUnavailableView(
                            "No Favorites",
                            systemImage: "heart",
                            description: Text("Tap the heart on a lead sheet to add it here.")
                        )
                    } else {
                        ContentUnavailableView("No \(filter.title)", systemImage: filter.systemImage)
                    }
                }
            }
    }

    private var favoriteIDs: Set<Song.ID> {
        #if os(iOS) || os(macOS)
        Set(favorites.map(\.songID))
        #else
        []
        #endif
    }
}

/// Albums, artists, singers or writers.
private struct RouteList: View {
    let routes: [LibraryRoute]
    let category: LibraryCategory
    let searchText: String

    var body: some View {
        List(routes) { route in
            NavigationLink(value: route) {
                RouteRow(route: route)
            }
        }
        .emptyState(isEmpty: routes.isEmpty, category: category, searchText: searchText)
    }
}

extension Catalog {
    func songs(matching query: String, filter: SongFilter, favoriteIDs: @autoclosure () -> Set<Song.ID>) -> [Song] {
        switch filter {
        case .all: songs(matching: query)
        case .covers: covers(matching: query)
        case .favorites: songs(matching: query, among: favoriteIDs())
        }
    }
}

/// The songs on an album, by an artist, sung by someone or written by someone.
struct LibraryRouteView: View {
    let route: LibraryRoute
    @Binding var selection: Song.ID?

    @Environment(\.catalog) private var catalog

    var body: some View {
        SongList(songs: route.songs(in: catalog), selection: $selection)
            .navigationTitle(route.title)
            .libraryBackBar(title: route.title)
    }
}

/// On iOS and macOS, choosing a song selects it and the split view shows it; on tvOS the row pushes it.
struct SongList: View {
    let songs: [Song]
    @Binding var selection: Song.ID?

    var body: some View {
        #if os(tvOS)
        List(songs) { song in
            NavigationLink(value: song) {
                SongRow(song: song)
            }
        }
        #else
        List(songs, selection: $selection) { song in
            SongRow(song: song)
        }
        .contextMenu(forSelectionType: Song.ID.self) { songIDs in
            if let song = songs.first(where: { songIDs.contains($0.id) }), let appleMusicID = song.appleMusicID {
                Button("Play in Apple Music", systemImage: "play.fill") {
                    Task {
                        await MusicPlayerService.shared.play(appleMusicID: appleMusicID, title: song.title)
                    }
                }
            }
        }
        #endif
    }
}

struct CategoryPicker: View {
    @Binding var selection: LibraryCategory

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let picker = Picker("Browse", selection: $selection) {
            ForEach(LibraryCategory.browsable) { category in
                Label(category.title, systemImage: category.systemImage)
                    .tag(category)
            }
        }
        .labelsHidden()

        // Six segments truncate at accessibility text sizes.
        if dynamicTypeSize.isAccessibilitySize {
            picker
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            picker
                .pickerStyle(.segmented)
                .labelStyle(.titleOnly)
        }
    }
}

extension View {
    func emptyState(isEmpty: Bool, category: LibraryCategory, searchText: String) -> some View {
        overlay {
            if isEmpty {
                if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ContentUnavailableView("No \(category.title)", systemImage: category.systemImage)
                } else {
                    ContentUnavailableView.search(text: searchText)
                }
            }
        }
    }
}
