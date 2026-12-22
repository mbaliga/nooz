import XCTest

/// Add a source, read a story, save it, find it: on a simulator, as a reader would.
final class CoreLoopTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-fixtures", "-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]
        app.launch()
    }

    /// Kept where the workflow can print it into its log.
    private func picture(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }
    private func text(_ words: String) -> XCUIElement { app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }
    private func row(_ words: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }

    func testTheCoreLoop() {
        let choose = app.buttons["Choose your sources"]
        XCTAssertTrue(choose.waitForExistence(timeout: 30))
        picture("ios-1-first-run")
        choose.tap()

        let field = app.textFields["Feed or site URL"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("one.example/feed\n")
        let added = app.alerts.firstMatch
        XCTAssertTrue(added.waitForExistence(timeout: 10))
        XCTAssertTrue(added.label.contains("The One Example"), added.label)
        added.buttons.firstMatch.tap()
        picture("ios-2-sources")
        app.navigationBars["Sources"].buttons["Done"].tap()

        let story = row("Harbour reopens")
        XCTAssertTrue(story.waitForExistence(timeout: 10))
        picture("ios-3-stand")
        story.tap()
        XCTAssertTrue(text("Paragraph 3 of the whole story").waitForExistence(timeout: 10))
        picture("ios-4-article")
        app.buttons["Save this story"].firstMatch.tap()

        // On an iPad the list is beside the story, so there is nothing to go back to.
        if UIDevice.current.userInterfaceIdiom == .phone { app.navigationBars.buttons.firstMatch.tap() }
        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 3) { app.swipeDown() }
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("budget")
        XCTAssertTrue(row("Parliament votes").waitForExistence(timeout: 5))
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: row("Cricket"))
        wait(for: [gone], timeout: 5)
        app.buttons["Cancel"].firstMatch.tap()

        app.buttons["Saved"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Saved"].waitForExistence(timeout: 5))
        XCTAssertTrue(row("Harbour reopens").exists)
        picture("ios-5-saved")
    }
}
