#if os(iOS) || os(macOS)
import DeadSheetsKit
import os
import SwiftData
import SwiftUI

struct SetlistsList: View {
    let searchText: String

    @Environment(\.modelContext) private var context
    @Query(sort: \Setlist.createdAt, order: .reverse) private var setlists: [Setlist]
    @State private var isNaming = false

    private var matchingSetlists: [Setlist] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return query.isEmpty ? setlists : setlists.filter { $0.name.localizedStandardContains(query) }
    }

    var body: some View {
        let matches = matchingSetlists
        List {
            ForEach(matches) { setlist in
                NavigationLink(value: LibraryRoute.setlist(setlist.id)) {
                    SetlistRow(setlist: setlist)
                }
                .accessibilityIdentifier("setlist-\(setlist.name)")
            }
            .onDelete { offsets in
                for offset in offsets {
                    context.delete(matches[offset])
                }
            }
        }
        .overlay {
            if matches.isEmpty, !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ContentUnavailableView.search(text: searchText)
                    .accessibilityIdentifier("setlist-search-empty")
            } else if setlists.isEmpty {
                ContentUnavailableView {
                    Label("No Setlists", systemImage: LibraryCategory.setlists.systemImage)
                } description: {
                    Text("Put songs in the order you'll play them, then step through them on stage.")
                } actions: {
                    Button("New Setlist") {
                        isNaming = true
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem {
                Button("New Setlist", systemImage: "plus") {
                    isNaming = true
                }
            }
        }
        .newSetlistAlert(isPresented: $isNaming)
    }
}

private struct SetlistRow: View {
    let setlist: Setlist

    @Environment(\.catalog) private var catalog

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(setlist.name)
            Text(Counts.songs(setlist.songIDs.count { catalog.song(id: $0) != nil }))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Asks for a name and creates a setlist, optionally starting with a song.
    func newSetlistAlert(isPresented: Binding<Bool>, startingWith songID: Song.ID? = nil) -> some View {
        modifier(NewSetlistAlert(isPresented: isPresented, songID: songID))
    }
}

private struct NewSetlistAlert: ViewModifier {
    @Binding var isPresented: Bool
    let songID: Song.ID?

    @Environment(\.catalog) private var catalog
    @Environment(\.modelContext) private var context
    @State private var name = ""

    func body(content: Content) -> some View {
        content.alert("New Setlist", isPresented: $isPresented) {
            TextField("Name", text: $name)
            Button("Create") {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                context.insert(Setlist(name: trimmed.isEmpty ? "Untitled Setlist" : trimmed, songIDs: songID.map { [$0] } ?? []))
                do {
                    try context.save()
                } catch {
                    Logger.userData.error("Couldn't save the new setlist: \(error.localizedDescription, privacy: .public)")
                }
                name = ""
            }
            Button("Cancel", role: .cancel) {
                name = ""
            }
        }
    }
}
#endif
