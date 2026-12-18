import Foundation

/// A verse or chorus: the lines between blank ones.
public struct Stanza: Identifiable, Hashable, Sendable {
    /// Its place in the song. Verses and lines repeat, so their words don't identify them.
    public let id: Int
    public let lines: [Line]

    public struct Line: Identifiable, Hashable, Sendable {
        /// Its place in the stanza.
        public let id: Int
        public let text: String

        public var isChorusHeading: Bool {
            text.hasPrefix("Chorus")
        }
    }
}

extension Song {
    public var stanzas: [Stanza] {
        lyrics.components(separatedBy: "\n")
            .split { $0.trimmingCharacters(in: .whitespaces).isEmpty }
            .enumerated()
            .map { index, lines in
                Stanza(id: index, lines: lines.enumerated().map { Stanza.Line(id: $0, text: $1) })
            }
    }
}
