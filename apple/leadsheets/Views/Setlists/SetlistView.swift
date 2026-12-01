#if os(iOS) || os(macOS)
import DeadSheetsKit
import SwiftData
import SwiftUI

/// A setlist's songs in playing order. Opening one steps through the rest with Previous and Next.
struct SetlistView: View {
    @Binding var selection: Song.ID?

    @Environment(\.catalog) private var catalog
    @Query private var setlists: [Setlist]
    @State private var isAddingSongs = false

    init(setlistID: Setlist.ID, selection: Binding<Song.ID?>) {
        _selection = selection
        _setlists = Query(filter: #Predicate<Setlist> { $0.id == setlistID })
    }

    var body: some View {
        Group {
            if let setlist = setlists.first {
                content(for: setlist)
            } else {
                ContentUnavailableView("Setlist Deleted", systemImage: LibraryCategory.setlists.systemImage)
            }
        }
        .libraryBackBar(title: setlists.first?.name ?? "")
    }

    private func content(for setlist: Setlist) -> some View {
        // Songs removed from the catalog drop out, and reordering or deleting tidies them away.
        let songs = setlist.songIDs.compactMap(catalog.song(id:))

        return List(selection: $selection) {
            ForEach(songs) { song in
                SongRow(song: song)
            }
            .onMove { offsets, destination in
                var reordered = songs
                reordered.move(fromOffsets: offsets, toOffset: destination)
                setlist.songIDs = reordered.map(\.id)
            }
            .onDelete { offsets in
                let removed = Set(offsets.map { songs[$0].id })
                setlist.songIDs = songs.map(\.id).filter { !removed.contains($0) }
            }
        }
        .overlay {
            if songs.isEmpty {
                ContentUnavailableView {
                    Label("No Songs", systemImage: "music.note.list")
                } actions: {
                    Button("Add Songs") {
                        isAddingSongs = true
                    }
                }
            }
        }
        .navigationTitle(setlist.name)
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .topBarTrailing) {
                EditButton()
            }
            #endif
            ToolbarItem {
                Button("Add Songs", systemImage: "plus") {
                    isAddingSongs = true
                }
            }
        }
        .sheet(isPresented: $isAddingSongs) {
            SongPicker(setlist: setlist)
        }
    }
}

/// Adds and removes songs from a setlist; new songs go at the end.
private struct SongPicker: View {
    let setlist: Setlist

    @Environment(\.dismiss) private var dismiss
    @Environment(\.catalog) private var catalog
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            let songs = catalog.songs(matching: searchText)
            let addedIDs = Set(setlist.songIDs)
            List(songs) { song in
                let isAdded = addedIDs.contains(song.id)
                Button {
                    if isAdded {
                        setlist.songIDs.removeAll { $0 == song.id }
                    } else {
                        setlist.songIDs.append(song.id)
                    }
                } label: {
                    HStack {
                        SongRow(song: song)
                        Spacer()
                        Image(systemName: isAdded ? "checkmark.circle.fill" : "plus.circle")
                            .foregroundStyle(.tint)
                            .imageScale(.large)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isAdded ? .isSelected : [])
            }
            .emptyState(isEmpty: songs.isEmpty, category: .songs, searchText: searchText)
            .searchable(text: $searchText, prompt: LibraryCategory.songs.searchPrompt)
            .navigationTitle("Add Songs")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        dismiss()
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 520)
        #endif
    }
}
#endif
