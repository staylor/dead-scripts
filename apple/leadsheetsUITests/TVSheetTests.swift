import XCTest

#if os(tvOS)
/// Apple TV flows, driven with the Siri Remote.
final class TVSheetTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testTheSheetAndLyricsScrollAndTheSheetZooms() {
        let remote = XCUIRemote.shared
        let app = XCUIApplication()
        app.launchArguments += ["-inMemoryUserData", "-noArtwork"]
        app.launch()
        let row = element("song-alabama-getaway", in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        press(.down, untilFocusIsOn: app.cells.containing(.any, identifier: "song-alabama-getaway").firstMatch)
        remote.press(.select)

        let sheet = element("sheet", in: app)
        XCTAssertTrue(sheet.waitForExistence(timeout: 10))
        waitForFocus(on: sheet)
        XCTAssertFalse(app.buttons["Albums"].isHittable)
        XCTAssertEqual(sheet.value as? String, "Beside the lyrics")
        let guide = element("remote-guide", in: app)
        XCTAssertTrue(guide.exists)
        XCTAssertGreaterThanOrEqual(guide.frame.minY, sheet.frame.maxY)
        attachScreenshot("Sheet", of: app)
        remote.press(.down)
        remote.press(.down)
        attachScreenshot("Sheet scrolled", of: app)

        // The focus engine picks the stanza beside the middle of the sheet.
        remote.press(.right)
        let stanza = focusedStanza(in: app)
        for offset in 1...3 {
            press(.down, untilFocusIsOn: element("stanza-\(stanza + offset)", in: app))
        }
        let verse = element("stanza-\(stanza + 3)", in: app)
        attachScreenshot("Lyrics", of: app)

        press(.left, untilFocusIsOn: sheet)
        let verseTop = verse.frame.minY
        remote.press(.select)
        waitForValue("Full width", of: sheet)
        XCTAssertFalse(element("stanza-0", in: app).exists)
        XCTAssertGreaterThanOrEqual(guide.frame.minY, sheet.frame.maxY)
        attachScreenshot("Full width", of: app)

        remote.press(.select)
        waitForValue("Zoomed in", of: sheet)
        remote.press(.right)
        remote.press(.down)
        attachScreenshot("Zoomed in", of: app)

        remote.press(.menu)
        waitForValue("Full width", of: sheet)
        remote.press(.menu)
        waitForValue("Beside the lyrics", of: sheet)
        XCTAssertTrue(verse.waitForExistence(timeout: 5))
        XCTAssertEqual(verse.frame.minY, verseTop, accuracy: 4)
        remote.press(.menu)
        XCTAssertTrue(row.waitForExistence(timeout: 10))
    }

    @MainActor
    func testSearchTabShowsTheSearchField() {
        let app = XCUIApplication()
        app.launchArguments += ["-inMemoryUserData", "-noArtwork"]
        app.launch()
        XCTAssertTrue(element("song-alabama-getaway", in: app).waitForExistence(timeout: 10))
        for title in ["Albums", "Artists", "Singers", "Writers", "Covers", "Search"] {
            press(.right, untilFocusIsOn: app.buttons[title])
        }
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 10))
        attachScreenshot("Search", of: app)
    }

    @MainActor
    func testAlbumsAndArtistsOpenTheirSongs() {
        let remote = XCUIRemote.shared
        let app = XCUIApplication()
        app.launchArguments += ["-inMemoryUserData", "-noArtwork"]
        app.launch()
        XCTAssertTrue(element("song-alabama-getaway", in: app).waitForExistence(timeout: 10))

        remote.press(.right)
        let ace = element("album-ace", in: app)
        XCTAssertTrue(ace.waitForExistence(timeout: 10))
        press(.down, untilFocusIsOn: ace)
        attachScreenshot("Albums", of: app)
        remote.press(.select)
        let firstSong = app.cells.containing(.any, identifier: "song-greatest-story-ever-told").firstMatch
        waitForFocus(on: firstSong)
        attachScreenshot("Album", of: app)
        remote.press(.select)
        waitForFocus(on: element("sheet", in: app))
        XCTAssertTrue(app.staticTexts["Greatest Story Ever Told"].exists)

        remote.press(.menu)
        waitForFocus(on: firstSong)
        remote.press(.menu)
        waitForFocus(on: ace)
        press(.up, untilFocusIsOn: app.buttons["Albums"])
        press(.right, untilFocusIsOn: app.buttons["Artists"])
        let garcia = element("artist-jerry-garcia", in: app)
        XCTAssertTrue(garcia.waitForExistence(timeout: 10))
        press(.down, untilFocusIsOn: garcia)
        remote.press(.select)
        waitForFocus(on: app.cells.containing(.any, identifier: "song-bird-song").firstMatch)
        attachScreenshot("Artist", of: app)
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    @MainActor
    private func waitForFocus(on element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let focused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasFocus == true"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [focused], timeout: 10), .completed, "\(element) didn't get focus", file: file, line: line)
    }

    @MainActor
    private func focusedStanza(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> Int {
        let stanza = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'stanza-' AND hasFocus == true")).firstMatch
        XCTAssertTrue(stanza.waitForExistence(timeout: 10), "No stanza got focus", file: file, line: line)
        return Int(stanza.identifier.dropFirst("stanza-".count)) ?? -1
    }

    /// A press can be lost while an animation is still running, so press until the focus moves.
    @MainActor
    private func press(
        _ button: XCUIRemote.Button,
        untilFocusIsOn element: XCUIElement,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let focused = NSPredicate(format: "hasFocus == true")
        for _ in 0..<3 where !element.hasFocus {
            XCUIRemote.shared.press(button)
            _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: focused, object: element)], timeout: 3)
        }
        XCTAssertTrue(element.hasFocus, "\(element) didn't get focus", file: file, line: line)
    }

    @MainActor
    private func waitForValue(_ value: String, of element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let matches = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [matches], timeout: 10), .completed, "\(element) isn't \(value)", file: file, line: line)
    }

    @MainActor
    private func attachScreenshot(_ name: String, of app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
#endif
