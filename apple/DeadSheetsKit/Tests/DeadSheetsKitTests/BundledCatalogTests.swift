import Foundation
import Testing

@testable import DeadSheetsKit

/// Checks the real `seeds.json` and the files the app bundles, which `pnpm apple` generates.
struct BundledCatalogTests {
    let catalog = Catalog.bundled

    static let suppliedAppleMusicIDs =
        Catalog.bundled.songs.compactMap(\.appleMusicID) + Catalog.bundled.albumAppleMusicIDs + Catalog.bundled.artistAppleMusicIDs

    static let appleDirectory = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    static func files(in folder: String, withExtension pathExtension: String) -> Set<String> {
        let contents = try? FileManager.default.contentsOfDirectory(
            atPath: appleDirectory.appending(path: folder).path(percentEncoded: false))
        return Set((contents ?? []).filter { $0.hasSuffix(".\(pathExtension)") })
    }

    @Test func `Loads without problems`() {
        #expect(!catalog.songs.isEmpty)
        #expect(catalog.problems == [])
    }

    @Test(arguments: Catalog.bundled.songs.map(\.sheetFileName))
    func `Every song has a sheet`(fileName: String) {
        #expect(fileName.hasSuffix(".pdf"))
    }

    @Test(arguments: suppliedAppleMusicIDs)
    func `Supplied Apple Music IDs are valid`(id: String) {
        #expect(Int(id) != nil)
    }

    @Test func `Schema has a score for every song`() throws {
        let schema = try JSONDecoder().decode(
            [String: String].self,
            from: Data(contentsOf: Self.appleDirectory.appending(path: "Sheets/schema.json"))
        )
        let songIDs = Set(catalog.songs.map(\.id))
        #expect(songIDs.subtracting(schema.keys).sorted() == [], "songs without a score")
        #expect(Set(schema.keys).subtracting(songIDs).sorted() == [], "scores for songs that aren't in the catalog")
    }

    @Test func `Every song has a PDF and nothing else does`() {
        let expected = Set(catalog.songs.map(\.sheetFileName))
        let pdfs = Self.files(in: "Sheets/pdfs", withExtension: "pdf")
        #expect(expected.subtracting(pdfs).sorted() == [], "missing from Sheets/pdfs")
        #expect(pdfs.subtracting(expected).sorted() == [], "in Sheets/pdfs but not in the catalog")
    }
}
