import Foundation

struct CatalogSearchQuery {
    let terms: [String]
    let phrase: String

    init(_ query: String) {
        terms = query.foldingApostrophes.split(whereSeparator: \.isWhitespace).map(String.init)
        phrase = terms.joined(separator: " ")
    }

    var isEmpty: Bool {
        terms.isEmpty
    }

    func matches(_ fields: [String]) -> Bool {
        terms.allSatisfy { term in
            fields.contains { $0.containsSearchTerm(term) }
        }
    }

    /// Words that are all in the metadata rank first, then the whole query as a phrase, such as a lyric line, then words
    /// found anywhere. Common lyric words would otherwise bury an artist's recording among their other songs.
    func ranked(_ songs: [Song], metadata: (Song) -> [String]) -> [Song] {
        var tiers: [[Song]] = [[], [], []]
        for song in songs {
            let fields = metadata(song)
            var usedLyrics = false
            let matchesAll = terms.allSatisfy { term in
                if fields.contains(where: { $0.containsSearchTerm(term) }) { return true }
                usedLyrics = true
                return song.lyrics.containsSearchTerm(term)
            }
            guard matchesAll else { continue }
            if !usedLyrics {
                tiers[0].append(song)
            } else if terms.count == 1 || song.lyrics.containsSearchTerm(phrase) {
                tiers[1].append(song)
            } else {
                tiers[2].append(song)
            }
        }
        return tiers.flatMap { $0 }
    }
}

extension String {
    fileprivate var foldingApostrophes: String {
        replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'")
    }

    fileprivate func containsSearchTerm(_ term: String) -> Bool {
        if localizedStandardContains(term) { return true }
        guard term.contains("'"), contains("’") || contains("‘") else { return false }
        return foldingApostrophes.localizedStandardContains(term)
    }
}

extension Catalog {
    /// Recordings whose title, artist and album contain every search word come first, in title order.
    public func songs(matching query: String) -> [Song] {
        rankedSongs(songs, matching: query)
    }

    /// Searches only the supplied recordings, with the same ranking as the full library.
    public func songs(matching query: String, among ids: Set<Song.ID>) -> [Song] {
        rankedSongs(songs.filter { ids.contains($0.id) }, matching: query)
    }

    private func rankedSongs(_ candidates: [Song], matching query: String) -> [Song] {
        let query = CatalogSearchQuery(query)
        guard !query.isEmpty else { return candidates }
        return query.ranked(candidates) { [$0.title, $0.artistName, $0.albumTitle] }
    }

    /// Ranked like `songs(matching:)`, with the singer as metadata.
    public func covers(matching query: String) -> [Song] {
        let covers = songs.filter(\.isCover)
        let query = CatalogSearchQuery(query)
        guard !query.isEmpty else { return covers }
        return query.ranked(covers) { [$0.title, $0.artistName, $0.albumTitle, $0.singer?.name ?? ""] }
    }

    public func albums(matching query: String) -> [Album] {
        let query = CatalogSearchQuery(query)
        guard !query.isEmpty else { return albums }
        return albums.filter { query.matches([$0.title, $0.artistName]) }
    }

    public func artists(matching query: String) -> [Artist] {
        let query = CatalogSearchQuery(query)
        guard !query.isEmpty else { return artists }
        return artists.filter { query.matches([$0.name]) }
    }

    public func singers(matching query: String) -> [Person] {
        let query = CatalogSearchQuery(query)
        guard !query.isEmpty else { return singers }
        return singers.filter { query.matches([$0.name]) }
    }
}
