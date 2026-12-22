import XCTest

@MainActor
final class CourseDemoTests: XCTestCase {
    func testRecordCourseDemo() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["ENDGAME_UI_RUN"] = UUID().uuidString
        app.launchArguments += ["-training.theme", "淺色", "-training.language", "zh-Hant"]
        app.launch()

        let start = app.buttons["home.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        pause(0.35)
        mark("start")
        shot("Home")
        pause(1.6)
        start.tap()

        let rook = app.buttons["square-b1"]
        XCTAssertTrue(rook.waitForExistence(timeout: 5))
        rook.tap()
        let target = app.buttons["square-a1"]
        XCTAssertTrue((target.value as? String)?.contains("合法") == true)
        app.buttons["training.hint"].tap()
        let hint = app.staticTexts["training.hintText"]
        XCTAssertTrue(hint.waitForExistence(timeout: 5))
        shot("Hint")
        pause(2.1)
        target.tap()
        XCTAssertTrue(app.staticTexts["training.result"].waitForExistence(timeout: 5))
        shot("Result")
        pause(2.0)

        app.buttons["下一題"].tap()
        let source = app.buttons["square-d4"]
        XCTAssertTrue(source.waitForExistence(timeout: 5))
        source.tap()
        app.buttons["square-d3"].tap()
        let status = app.staticTexts["training.status"]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "輪到白方"), object: status)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 5), .completed)
        XCTAssertEqual(app.staticTexts["training.playerMoves"].label, "1 步")
        pause(2.0)
        app.buttons["training.undo"].tap()
        XCTAssertEqual(app.staticTexts["training.playerMoves"].label, "0 步")
        pause(1.0)
        app.buttons["training.leave"].tap()
        app.buttons["儲存並離開"].tap()
        app.tabBars.buttons["統計"].tap()
        XCTAssertTrue(app.staticTexts["100%"].waitForExistence(timeout: 5))
        shot("Statistics")
        pause(2.8)
        mark("end")
    }

    func testFirstMoveTip() throws {
        let app = XCUIApplication()
        app.launchEnvironment["ENDGAME_UI_RUN"] = UUID().uuidString
        app.launchArguments += ["-training.language", "zh-Hant"]
        app.launch()
        app.buttons["home.start"].tap()
        let tip = app.staticTexts["先選棋子，再選落點"]
        XCTAssertTrue(tip.waitForExistence(timeout: 6))
        app.buttons["square-b1"].tap()
        app.buttons["square-a1"].tap()
        XCTAssertTrue(app.staticTexts["training.result"].waitForExistence(timeout: 5))
        XCTAssertFalse(tip.exists)
    }

    func testEnglishLessonsAndPractice() {
        let app = XCUIApplication()
        app.launchEnvironment["ENDGAME_UI_RUN"] = UUID().uuidString
        app.launchArguments += ["-training.language", "en", "-training.theme", "淺色"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Start Practice"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Seal the Final Rank"].exists)
        app.buttons["home.start"].tap()
        XCTAssertTrue(app.staticTexts["White to move"].waitForExistence(timeout: 5))
        app.buttons["square-b1"].tap()
        XCTAssertEqual(app.buttons["square-a1"].value as? String, "Legal Destination")
        app.buttons["square-a1"].tap()
        XCTAssertTrue(app.staticTexts["Checkmate"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["White covered every escape square and delivered checkmate."].exists)
        shot("EnglishResult")
        app.buttons["training.leave"].tap()
        app.tabBars.buttons["Stats"].tap()
        XCTAssertTrue(app.staticTexts["Practice Statistics"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["100%"].exists)
    }

    func testGoogleSignInEntry() {
        let app = XCUIApplication()
        app.launchEnvironment["ENDGAME_UI_RUN"] = UUID().uuidString
        app.launchArguments += ["-training.language", "zh-Hant"]
        app.launch()
        app.tabBars.buttons["設定"].tap()
        XCTAssertTrue(app.staticTexts["訪客模式"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["account.signIn"].exists)
        shot("GoogleSignIn")
        app.buttons["account.signIn"].tap()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let continueLabel = NSPredicate(format: "label IN %@", ["Continue", "繼續"])
        let appAllow = app.buttons.matching(continueLabel).firstMatch
        let systemAllow = system.buttons.matching(continueLabel).firstMatch
        if appAllow.waitForExistence(timeout: 3) {
            appAllow.tap()
        } else if systemAllow.waitForExistence(timeout: 3) {
            systemAllow.tap()
        } else {
            // The consent sheet can be drawn by AuthenticationServices outside the app's AX tree.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.67, dy: 0.59)).tap()
        }
        pause(5)
        shot("GoogleConsentPage")
        let oauth = app.webViews.firstMatch
        let browser = XCUIApplication(bundleIdentifier: "com.apple.SafariViewService")
        let authentication = XCUIApplication(bundleIdentifier: "com.apple.AuthenticationServicesUI")
        let opened = oauth.exists || browser.webViews.firstMatch.exists || authentication.webViews.firstMatch.exists
            || app.textFields.firstMatch.exists || browser.textFields.firstMatch.exists
            || authentication.textFields.firstMatch.exists
        XCTAssertTrue(opened, "Google OAuth should open a system web view")
    }

    func testRestoreGoogleSessionAndSignOut() throws {
        guard ProcessInfo.processInfo.environment["ENDGAME_VERIFY_GOOGLE_SIGNOUT"] == "1" else {
            throw XCTSkip("Requires an existing Google session on the simulator.")
        }
        let app = XCUIApplication()
        app.launchEnvironment["ENDGAME_UI_RUN"] = UUID().uuidString
        app.launchArguments += ["-training.language", "zh-Hant"]
        app.launch()
        app.tabBars.buttons["設定"].tap()
        let signOut = app.buttons["account.signOut"]
        XCTAssertTrue(signOut.waitForExistence(timeout: 15), "The saved Google session did not restore.")
        guard signOut.exists else { return }
        mark("google-session-restored")
        signOut.tap()
        let guest = app.staticTexts["訪客模式"]
        if !guest.exists { app.tabBars.buttons["設定"].tap() }
        XCTAssertTrue(guest.waitForExistence(timeout: 8))
        XCTAssertFalse(signOut.exists)
        XCTAssertTrue(app.buttons["account.signIn"].exists)
        app.terminate()
        app.launch()
        app.tabBars.buttons["設定"].tap()
        XCTAssertTrue(guest.waitForExistence(timeout: 8))
        XCTAssertFalse(signOut.exists)
        mark("google-signout-verified")
    }

    func testRecordGeminiAndLanguages() throws {
        guard ProcessInfo.processInfo.environment["ENDGAME_RUN_GEMINI_LIVE"] == "1" else {
            throw XCTSkip("Requires the live Gemini test key in the simulator.")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
        let run = UUID().uuidString
        app.launchEnvironment["ENDGAME_UI_RUN"] = run
        app.launchEnvironment["ENDGAME_GEMINI_TEST_NAMESPACE"] = run
        app.launchEnvironment["ENDGAME_GEMINI_PREFILL_TEST_FIELD"] = "1"
        app.launchArguments += ["-training.theme", "淺色", "-training.language", "zh-Hant"]
        app.launch()
        app.tabBars.buttons["設定"].tap()
        let saveKey = app.descendants(matching: .any)["gemini.saveKey"].firstMatch
        for _ in 0..<2 where !saveKey.isHittable { app.swipeUp() }
        XCTAssertTrue(saveKey.waitForExistence(timeout: 8))
        XCTAssertTrue(saveKey.isEnabled)
        saveKey.tap()
        func keyStored() -> XCUIElement {
            app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@", "gemini.keyStored")).firstMatch
        }
        XCTAssertTrue(keyStored().waitForExistence(timeout: 8), "Gemini key was not saved to Keychain")
        app.terminate()
        app.launchEnvironment.removeValue(forKey: "ENDGAME_GEMINI_PREFILL_TEST_FIELD")
        app.launch()
        app.tabBars.buttons["設定"].tap()
        if !keyStored().exists { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(keyStored().waitForExistence(timeout: 8), "Gemini key did not survive relaunch")
        mark("v11-start")
        shot("Account")
        pause(2)
        app.tabBars.buttons["訓練"].tap()
        app.buttons["home.start"].tap()
        XCTAssertTrue(app.buttons["training.hint"].waitForExistence(timeout: 6))
        let explain = app.buttons["gemini.explain"]
        for _ in 0..<4 where !explain.isHittable { app.swipeUp() }
        XCTAssertTrue(explain.isHittable)
        shot("GeminiEntry")
        pause(2)
        explain.tap()
        let response = app.staticTexts["gemini.response"]
        XCTAssertTrue(response.waitForExistence(timeout: 30), app.staticTexts["gemini.error"].exists
                     ? app.staticTexts["gemini.error"].label : "No Gemini response")
        guard response.exists else { return }
        XCTAssertTrue(response.label.count > 15)
        for _ in 0..<3 where !response.isHittable { app.swipeUp() }
        shot("Gemini")
        pause(4)
        app.terminate()
        app.launchArguments = ["-training.theme", "淺色", "-training.language", "en"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Start Practice"].waitForExistence(timeout: 8))
        shot("EnglishHome")
        pause(2)
        app.tabBars.buttons["Stats"].tap()
        XCTAssertTrue(app.staticTexts["Practice Statistics"].waitForExistence(timeout: 5))
        shot("EnglishStats")
        pause(2)
        mark("v11-end")
        app.tabBars.buttons["Settings"].tap()
        let removeKey = app.descendants(matching: .any)["gemini.removeKey"].firstMatch
        XCTAssertTrue(removeKey.waitForExistence(timeout: 8))
        removeKey.tap()
        XCTAssertFalse(keyStored().exists)
        mark("gemini-key-removed")
    }

    private func shot(_ title: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = title
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func mark(_ label: String) {
        print("COURSE_DEMO_\(label):\(Date().timeIntervalSince1970)")
        fflush(stdout)
    }
}
