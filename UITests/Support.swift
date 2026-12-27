import XCTest

@MainActor extension XCUIApplication {
    /// Starts with an empty in-memory database and controlled time, calendar, health and reminders.
    static func lento(_ arguments: String..., language: String = "en", now: String = "2026-12-29T14:10:00+01:00") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-lentoTesting", "-now", now, "-AppleLanguages", "(\(language))", "-AppleLocale", language == "de" ? "de_DE" : "en_GB"] + arguments
        app.launch()
        return app
    }

    func element(_ identifier: String) -> XCUIElement { descendants(matching: .any).matching(identifier: identifier).firstMatch }

    func tap(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let element = element(identifier)
        _ = element.waitForExistence(timeout: 4)
        // Lists only create what is close to the screen, so look further down before giving up.
        for _ in 0..<6 where !(element.exists && element.isHittable) { swipeUp(velocity: .slow) }
        XCTAssertTrue(element.exists, "\(identifier) is missing", file: file, line: line)
        element.tap()
    }

    /// The switch itself sits at the end of its row. Tapping the middle of the row does nothing.
    func flip(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let element = element(identifier)
        XCTAssertTrue(element.waitForExistence(timeout: 4), "\(identifier) is missing", file: file, line: line)
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    }

    func expect(_ identifier: String, timeout: Double = 8, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element(identifier).waitForExistence(timeout: timeout), "\(identifier) is missing", file: file, line: line)
    }

    func openTab(_ index: Int) { tabBars.buttons.element(boundBy: index).tap() }
}
