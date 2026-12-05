import XCTest

final class ReceiverJourneyTests: XCTestCase {
    let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchEnvironment["RECEIVER_TEST_SLOT"] = UUID().uuidString
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()
    }

    func testReceiverJourneyAndScreenshots() throws {
        let open = app.buttons["openChannel"]
        XCTAssertTrue(open.waitForExistence(timeout: 12))
        capture("01-station")
        tap("Settings")
        let speed = app.switches["Fast delivery"]
        XCTAssertTrue(speed.waitForExistence(timeout: 5))
        speed.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertEqual(speed.value as? String, "1")
        capture("02-settings")
        tap("Back")
        tap("openChannel")
        waitForReplies()
        capture("03-field-link")
        tap("reply0")
        waitForReplies()
        XCTAssertTrue(app.buttons["Open Mast photograph"].exists)
        capture("04-photo-transmission")
        app.terminate()
        app.launch()
        tap("openChannel")
        waitForReplies()
        XCTAssertTrue(app.buttons["Open Mast photograph"].exists)
        for _ in 1..<29 {
            tap("reply0")
            waitForReplies()
        }
        XCTAssertTrue(app.buttons["reply1"].label.contains("Stay on the exchange"))
        tap("reply1")
        tap("View recovered ending")
        XCTAssertTrue(app.staticTexts["Night operator"].waitForExistence(timeout: 5))
        tap("Open archive")
        XCTAssertTrue(app.staticTexts["Night operator"].exists)
        capture("08-archive")
        tap("tabChannels")
        XCTAssertTrue(app.buttons["fieldChannel"].exists)
        capture("05-channels")
        tap("tabEvidence")
        tap("clue-mast")
        XCTAssertTrue(app.staticTexts["FIELD NOTES"].waitForExistence(timeout: 5))
        capture("07-mast-photograph")
        tap("Back")
        capture("06-evidence")
        let audioFile = app.buttons["clue-tape"]
        if !audioFile.isHittable { app.swipeUp() }
        tap("clue-tape")
        XCTAssertTrue(app.staticTexts["TRANSCRIPT"].waitForExistence(timeout: 5))
        tap("Play voice record")
        if AudioOutputProbe.deviceUnavailable {
            XCTAssertTrue(app.staticTexts["Playback unavailable. The transcript is below."].waitForExistence(timeout: 3))
            XCTAssertTrue(app.staticTexts["TRANSCRIPT"].exists)
        } else {
            XCTAssertTrue(app.buttons["Stop playback"].waitForExistence(timeout: 3))
        }
        tap("Back")
        tap("Settings")
        let restart = app.buttons["restartStory"]
        if !restart.isHittable { app.swipeUp() }
        tap("restartStory")
        tap("Erase conversation")
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        tap("tabArchive")
        XCTAssertTrue(app.staticTexts["Night operator"].exists)
        tap("tabEvidence")
        XCTAssertTrue(app.staticTexts["No files received"].exists)
    }

    func testPrivacyPolicyReturnsToStation() throws {
        let policy = app.buttons["Privacy Policy"]
        XCTAssertTrue(policy.waitForExistence(timeout: 12))
        XCTAssertTrue(policy.isHittable)
        XCTAssertGreaterThanOrEqual(policy.frame.height, 44)
        policy.tap()
        let browser = app.webViews["browser:https://gtappinfo.top/a-vdm-30/privacy-policy/"]
        XCTAssertTrue(browser.waitForExistence(timeout: 8))
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight] {
            XCUIDevice.shared.orientation = orientation
            let window = app.windows.firstMatch
            let fillsLandscape = NSPredicate { _, _ in
                let screen = window.frame
                let page = browser.frame
                return screen.width > screen.height && abs(page.width - screen.width) < 2 && abs(page.height - screen.height) < 2
            }
            expectation(for: fillsLandscape, evaluatedWith: nil)
            waitForExpectations(timeout: 8)
        }
        tap("Done")
        let portrait = NSPredicate { _, _ in
            let frame = self.app.windows.firstMatch.frame
            return frame.height > frame.width
        }
        expectation(for: portrait, evaluatedWith: nil)
        waitForExpectations(timeout: 8)
        XCTAssertTrue(policy.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["openChannel"].exists)
    }

    func testRestartRequiresConfirmation() throws {
        tap("openChannel")
        waitForReplies()
        tap("Back")
        tap("Settings")
        let restart = app.buttons["restartStory"]
        if !restart.isHittable { app.swipeUp() }
        tap("restartStory")
        tap("Cancel")
        tap("restartStory")
        tap("Erase conversation")
        XCTAssertTrue(app.buttons["openChannel"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Unknown sender"].exists)
    }

    private func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let element = app.buttons[id].firstMatch
        XCTAssertTrue(element.exists || element.waitForExistence(timeout: 9), id, file: file, line: line)
        element.tap()
    }

    private func waitForReplies(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons["reply0"].waitForExistence(timeout: 8), file: file, line: line)
    }

    private func capture(_ name: String) {
        RunLoop.current.run(until: Date().addingTimeInterval(0.7))
        let shot = XCTAttachment(data: XCUIScreen.main.screenshot().pngRepresentation, uniformTypeIdentifier: "public.png")
        shot.name = name + ".png"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
