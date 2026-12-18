import Foundation
import Testing

@testable import DeadSheetsKit

struct SearchTests {
    let catalog = Fixtures.catalog

    @Test func `Empty query returns everything`() {
        #expect(catalog.songs(matching: "").count == catalog.songs.count)
        #expect(catalog.albums(matching: "").count == catalog.albums.count)
    }

    @Test(arguments: [
        ("rípple", ["ripple"]),
        ("reno", ["friend-of-the-devil"]),
        ("american beauty", ["box-of-rain", "friend-of-the-devil", "ripple"]),
        ("JERRY GARCIA", ["sugaree"]),
    ])
    func `Matches title, artist, album and lyrics, ignoring case and accents`(query: String, expected: [Song.ID]) {
        #expect(catalog.songs(matching: query).map(\.id) == expected)
    }

    @Test func `Covers match their singer`() {
        #expect(catalog.covers(matching: "").map(\.id) == ["big-boss-man", "morning-dew"])
        #expect(catalog.covers(matching: "pigpen").map(\.id) == ["big-boss-man"])
    }

    @Test func `Straight and smart apostrophes find the same recordings`() {
        let query = CatalogSearchQuery("He’s GÓNE")
        #expect(query.matches(["He's Gone"]))
        #expect(CatalogSearchQuery("he's").matches(["He’s Gone"]))
        #expect(catalog.covers(matching: "can’t you").map(\.id) == ["big-boss-man"])
    }

    @Test func `Searching within favorites preserves rank and handles missing songs`() {
        let favorites: Set<Song.ID> = ["ripple", "friend-of-the-devil", "removed"]
        #expect(catalog.songs(matching: "", among: favorites).map(\.id) == ["friend-of-the-devil", "ripple"])
        #expect(catalog.songs(matching: "reno", among: favorites).map(\.id) == ["friend-of-the-devil"])
        #expect(catalog.songs(matching: "sugaree", among: favorites).isEmpty)
        #expect(catalog.songs(matching: "", among: []).isEmpty)
    }

    @Test func `Albums match their artist`() {
        #expect(catalog.albums(matching: "jerry").map(\.id) == ["garcia"])
    }

    @Test func `Singers and artists match by name`() {
        #expect(catalog.singers(matching: "lesh").map(\.id) == ["phil-lesh"])
        #expect(catalog.artists(matching: "dead").map(\.id) == ["grateful-dead"])
    }
}

struct LyricsTests {
    @Test func `Splits stanzas on blank lines`() {
        let stanzas = Fixtures.song("ripple").stanzas
        #expect(stanzas.map { $0.lines.map(\.text) } == [["If my words did glow"], ["Chorus:", "Ripple in still water"]])
    }

    @Test func `Extra blank lines don't make empty stanzas`() throws {
        let stanzas = try lyrics("\n\nOne\n  \n\nTwo\n").stanzas
        #expect(stanzas.map { $0.lines.map(\.text) } == [["One"], ["Two"]])
        #expect(try lyrics("").stanzas.isEmpty)
    }

    @Test func `Repeated stanzas and lines have their own IDs`() throws {
        let stanzas = try lyrics("Fare you well\nFare you well\n\nFare you well\nFare you well").stanzas
        #expect(stanzas.map(\.id) == [0, 1])
        #expect(stanzas.map { $0.lines.map(\.id) } == [[0, 1], [0, 1]])
    }

    @Test func `Recognizes chorus headings`() {
        let lines = Fixtures.song("ripple").stanzas.flatMap(\.lines)
        #expect(lines.filter(\.isChorusHeading).map(\.text) == ["Chorus:"])
    }

    private func lyrics(_ lyrics: String) throws -> Song {
        let song = ["name": "Song", "slug": "song", "fileName": "Song.pdf", "lyrics": lyrics]
        let artist: [String: Any] = ["name": "Artist", "albums": [["name": "Album", "slug": "album", "songs": [song]]]]
        let seeds: [String: Any] = ["artists": [artist], "singers": [], "writers": []]
        let catalog = try Catalog(seedData: JSONSerialization.data(withJSONObject: seeds))
        return try #require(catalog.song(id: "song"))
    }
}
