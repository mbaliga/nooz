import XCTest

/// The app on a simulator, used as a reader would use it.
final class CoreLoopTests: XCTestCase {
    private let app = XCUIApplication()
    private var isPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    override func setUp() { continueAfterFailure = false }

    private func start(_ more: [String] = []) {
        app.launchArguments = ["-fixtures", "-AppleLanguages", "(en)", "-AppleLocale", "en_GB"] + more
        app.launch()
    }

    /// Kept where the workflow can print it into its log.
    private func picture(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        Thread.sleep(forTimeInterval: 0.6)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }
    private func any(_ words: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", words, words)).firstMatch }
    /// The start of an article, which UIKit sets.
    private func paragraph(_ words: String) -> XCUIElement { app.textViews.matching(NSPredicate(format: "value CONTAINS %@", words)).firstMatch }
    private func story(_ words: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }

    private func addTheSource() {
        let choose = app.buttons["Choose your sources"]
        XCTAssertTrue(choose.waitForExistence(timeout: 30))
        picture("1-first-run")
        choose.tap()
        let field = app.textFields["Feed or site URL"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("one.example/feed\n")
        let added = app.alerts.firstMatch
        XCTAssertTrue(added.waitForExistence(timeout: 10))
        XCTAssertTrue(added.label.contains("The One Example"), added.label)
        added.buttons.firstMatch.tap()
        app.navigationBars["Sources"].buttons["Done"].tap()
        XCTAssertTrue(story("Harbour reopens").waitForExistence(timeout: 10))
    }
    /// From the count over the article to one of the words it counts.
    private func ask(_ count: XCUIElement, _ word: String) {
        count.tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", word)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.buttons["Stop marking it"].waitForExistence(timeout: 5))
    }
    private func done() {
        app.buttons["Done"].firstMatch.tap()
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.buttons["Stop marking it"])
        wait(for: [gone], timeout: 5)
    }
    private func back() { app.navigationBars.buttons.element(boundBy: 0).tap() }

    func testTheCoreLoop() {
        start()
        addTheSource()
        picture("2-front")
        app.swipeUp()
        picture("3-front-below")
        app.swipeDown()

        story("Harbour reopens").tap()
        XCTAssertTrue(paragraph("Paragraph 3 of the whole story").waitForExistence(timeout: 10))
        app.buttons["Save this story"].firstMatch.tap()
        picture("4-article")

        // On an iPad the list is beside the story by now.
        if isPhone { back(); app.buttons["All stories, newest first"].firstMatch.tap() }
        let search = isPhone ? app.searchFields.firstMatch : app.textFields["search"]
        if !search.waitForExistence(timeout: 3) { app.swipeDown() }
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        picture("5-list")
        search.tap()
        search.typeText("budget")
        XCTAssertTrue(any("Parliament votes").waitForExistence(timeout: 5))
        if isPhone {
            let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: any("Cricket"))
            wait(for: [gone], timeout: 5)
        }
    }

    func testTheLensAndTheDictionary() {
        start()
        addTheSource()
        app.buttons["Settings"].firstMatch.tap()
        let download = app.buttons["Download"]
        for _ in 0..<4 where !download.isHittable { app.swipeUp() }
        picture("6-settings")
        download.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10))
        app.alerts.buttons.firstMatch.tap()
        app.navigationBars["Settings"].buttons["Done"].tap()

        story("Harbour reopens").tap()
        let first = paragraph("Paragraph 1 of the whole story")
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["4 charged words"].exists, "off until it is switched on")
        app.buttons["Lens: loaded-language highlighting"].firstMatch.tap()
        let count = app.buttons["4 charged words"]
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        picture("7-lens")
        ask(count, "slammed")
        XCTAssertTrue(app.staticTexts["Loaded verb"].exists)
        picture("8-mark")
        let suggest = app.buttons["Suggest a neutral rewrite"]
        XCTAssertTrue(suggest.waitForExistence(timeout: 5))
        suggest.tap()
        XCTAssertTrue(any("the minister criticised the so-called reform").waitForExistence(timeout: 10))
        picture("8b-rewrite")
        done()

        // A wording that brings a number of its own is not shown.
        ask(count, "critics say")
        XCTAssertTrue(suggest.waitForExistence(timeout: 5))
        suggest.tap()
        XCTAssertTrue(app.staticTexts["No plainer wording that keeps every fact came back."].waitForExistence(timeout: 10))
        XCTAssertFalse(any("40 critics").exists)
        done()

        // This one goes to whatever model the machine has. It may take its time or say no, but the app goes on answering.
        ask(count, "utterly")
        XCTAssertTrue(suggest.waitForExistence(timeout: 5))
        suggest.tap()
        done()

        ask(count, "slammed")
        app.buttons["Stop marking it"].tap()
        XCTAssertTrue(app.buttons["3 charged words"].waitForExistence(timeout: 5))

        // The first line begins "Paragraph 1 of the whole story: the minister": a double tap chooses a word.
        first.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 30, dy: 12)).doubleTap()
        let define = app.menuItems["Define Paragraph"].firstMatch
        let button = app.buttons["Define Paragraph"].firstMatch
        XCTAssertTrue(define.waitForExistence(timeout: 5) || button.exists, app.debugDescription)
        (define.exists ? define : button).tap()
        XCTAssertTrue(app.staticTexts["No definition for this word in your dictionary."].waitForExistence(timeout: 5))
    }

    func testTheLoomInTheDark() {
        start(["-dark"])
        addTheSource()
        // On an iPad nothing is read first, which the Loom draws in its own way.
        if isPhone {
            story("Harbour reopens").tap()
            XCTAssertTrue(paragraph("Paragraph 3 of the whole story").waitForExistence(timeout: 10))
            back()
        }
        let bar = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Open the Loom'")).firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        picture("9-front-dark")
        bar.tap()
        XCTAssertTrue(any("14 stories flowed from your 1 source").waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1.2)
        picture("10-loom-dark")
        app.buttons["Contrast"].tap()
        XCTAssertTrue(app.staticTexts["Reach"].waitForExistence(timeout: 5))
        picture("11-contrast-dark")
        app.buttons["7 days"].tap()
        XCTAssertTrue(app.staticTexts["Reach"].exists)
    }

    func testTheWidgets() {
        start(["-widgets"])
        XCTAssertTrue(any("End · the newest 5 from your 1 source").waitForExistence(timeout: 30))
        picture("12-widgets")
    }
}
