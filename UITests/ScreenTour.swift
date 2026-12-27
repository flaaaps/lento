import XCTest

/// Walks through the app and saves a picture of every screen. Runs only when asked to, see Scripts/tour.sh.
final class ScreenTour: XCTestCase {
    private var folder: URL?
    private var prefix = ""

    override func setUpWithError() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let path = environment["LENTO_SCREENS"] else { throw XCTSkip("Set LENTO_SCREENS to a folder") }
        folder = URL(filePath: path)
        continueAfterFailure = true
    }

    @MainActor private func save(_ name: String) {
        Thread.sleep(forTimeInterval: 0.7)
        let picture = XCUIScreen.main.screenshot().pngRepresentation
        try? picture.write(to: folder!.appending(path: "\(prefix)\(name).png"))
    }

    @MainActor func testTour() {
        let environment = ProcessInfo.processInfo.environment
        let language = environment["LENTO_LANGUAGE"] ?? "de"
        prefix = environment["LENTO_PREFIX"] ?? ""
        let extra = (environment["LENTO_ARGUMENTS"] ?? "").split(separator: "|").map(String.init)
        func launch(_ arguments: [String]) -> XCUIApplication {
            let app = XCUIApplication()
            app.launchArguments = ["-lentoTesting", "-now", "2026-12-29T14:10:00+01:00", "-AppleLanguages", "(\(language))", "-AppleLocale", language == "de" ? "de_DE" : "en_GB"] + arguments + extra
            app.launch()
            return app
        }

        var app = launch([])
        app.expect("onboarding-begin")
        save("01-welcome")
        app.tap("onboarding-begin")
        app.tap("goal-lessStress")
        for step in ["02-goals", "03-you", "04-day", "05-guidance", "06-safety", "07-routine", "08-first"] {
            save(step)
            if step != "08-first" { app.tap("onboarding-next") }
        }

        app = launch(["-history"])
        app.expect("recommendation-headline")
        save("10-today")
        app.swipeUp()
        save("11-today-lower")
        app.swipeDown()
        app.tap("why-this")
        save("12-why")
        app.swipeDown(velocity: .fast)
        app.tap("check-in-details")
        save("13-check-in")
        app.terminate()

        app = launch(["-history"])
        app.openTab(1)
        save("20-explore")
        app.tap("protocol-long-exhale")
        save("21-technique")
        app.swipeUp()
        save("22-technique-middle")
        app.swipeUp()
        app.swipeUp()
        save("23-technique-sources")
        app.openTab(2)
        save("30-routine")
        app.tap("connect-calendar")
        save("32-calendar-connected")
        app.tap("calendar-details")
        save("33-calendar")
        app.flip("calendar-toggle-Team")
        save("35-calendar-off")
        app.tap("calendar-missing")
        save("36-calendar-missing")
        app.swipeUp()
        save("34-calendar-lower")
        app.buttons[language == "de" ? "Fertig" : "Done"].firstMatch.tap()
        app.tap("edit-slot-evening")
        save("31-slot")
        app.terminate()

        app = launch(["-history"])
        app.openTab(3)
        save("40-insights")
        app.swipeUp()
        save("41-insights-lower")
        app.openTab(1)
        app.segmentedControls.buttons.element(boundBy: 1).tap()
        save("24-learn")
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'article-'")).firstMatch.tap()
        save("25-article")
        app.openTab(0)
        app.tap("open-settings")
        save("50-settings")
        app.tap("open-data")
        save("51-data")
        app.terminate()

        app = launch(["-history", "-speed", "1"])
        app.tap("begin-recommendation")
        save("60-prepare")
        Thread.sleep(forTimeInterval: 6)
        save("61-session")
        Thread.sleep(forTimeInterval: 5)
        save("62-session-immersive")
        app.terminate()

        app = launch(["-history", "-speed", "25"])
        app.tap("quick-1")
        app.expect("reflection-done", timeout: 20)
        save("63-reflection")
        app.tap("pace-tooFast")
        app.expect("pace-note")
        save("64-reflection-pace")
    }
}
