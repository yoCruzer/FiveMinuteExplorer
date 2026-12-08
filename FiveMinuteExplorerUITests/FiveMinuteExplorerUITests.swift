import XCTest

@MainActor
final class FiveMinuteExplorerUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 {
            if element.isHittable && app.frame.contains(element.frame.center) { return }
            app.swipeUp()
        }
    }

    private func launch(large: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["FME_UI_TEST_STORE"] = UUID().uuidString
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-has-seen-intro-v0", "NO"]
        if large {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        return app
    }

    func testBrowseSaveRestoreAndSearch() throws {
        let app = launch()
        let start = app.buttons["开始探索"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        capture(app, "store-01-intro")
        reveal(start, in: app)
        start.tap()
        let explore = app.buttons["探索更多"]
        reveal(explore, in: app)
        explore.tap()
        let listen = app.buttons["shelf-explore_state:listen"]
        XCTAssertTrue(app.buttons["library-saved"].waitForExistence(timeout: 8))
        capture(app, "store-03-directory")
        reveal(listen, in: app)
        listen.tap()
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "library-quest-")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        let rowID = row.identifier
        capture(app, "store-04-listening")
        row.tap()
        let title = app.staticTexts["quest-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let expected = title.label
        capture(app, "store-02-focus")
        let bookmark = app.buttons["quest-bookmark"]
        reveal(bookmark, in: app)
        if bookmark.label.contains("取消") { bookmark.tap() }
        bookmark.tap()
        app.terminate()
        app.launchArguments.removeLast(2)
        app.launch()
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        XCTAssertEqual(title.label, expected)
        reveal(explore, in: app)
        explore.tap()
        app.buttons["library-saved"].tap()
        XCTAssertTrue(app.buttons[rowID].waitForExistence(timeout: 5))
        app.buttons[rowID].tap()
        XCTAssertEqual(title.label, expected)
        reveal(bookmark, in: app)
        bookmark.tap()
        reveal(explore, in: app)
        explore.tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("qqxxzz")
        XCTAssertTrue(app.staticTexts["没有找到相关探索"].waitForExistence(timeout: 5))
        app.buttons["清除搜索"].tap()
        XCTAssertTrue(app.buttons["library-saved"].waitForExistence(timeout: 5))
        field.tap()
        field.typeText("最抢眼的颜色")
        let color = app.buttons["library-quest-1"]
        XCTAssertTrue(color.waitForExistence(timeout: 5))
        color.tap()
        XCTAssertEqual(title.label, "最抢眼的颜色")
    }

    func testPrivacyExportAndEraseConfirmation() throws {
        let app = launch()
        app.buttons["开始探索"].tap()
        let bookmark = app.buttons["quest-bookmark"]
        reveal(bookmark, in: app)
        if !bookmark.label.contains("取消") { bookmark.tap() }
        app.buttons["app-info"].tap()
        let privacy = app.buttons["app-privacy"]
        reveal(privacy, in: app)
        privacy.tap()
        XCTAssertTrue(app.navigationBars["隐私政策"].waitForExistence(timeout: 5))
        app.navigationBars["隐私政策"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["使用说明与数据"].waitForExistence(timeout: 5))
        let export = app.buttons["生成使用记录文件"]
        reveal(export, in: app)
        export.tap()
        XCTAssertTrue(app.buttons["分享 JSON 文件"].waitForExistence(timeout: 8))
        let erase = app.buttons["erase-local-data"]
        reveal(erase, in: app)
        erase.tap()
        app.alerts.buttons["取消"].tap()
        app.buttons["完成"].tap()
        XCTAssertTrue(bookmark.label.contains("取消"))
        app.buttons["app-info"].tap()
        reveal(erase, in: app)
        erase.tap()
        app.alerts.buttons["删除所有记录"].tap()
        XCTAssertTrue(app.buttons["开始探索"].waitForExistence(timeout: 5))
        app.buttons["开始探索"].tap()
        app.buttons["探索更多"].tap()
        app.buttons["library-saved"].tap()
        XCTAssertTrue(app.staticTexts["还没有收藏"].waitForExistence(timeout: 5))
    }

    func testLaunchPerformance() throws {
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        let app = XCUIApplication()
        app.launchEnvironment["FME_UI_TEST_STORE"] = UUID().uuidString
        measure(metrics: [XCTApplicationLaunchMetric()], options: options) { app.launch() }
    }

    func testStabilizationLargeTextFlow() throws {
        let app = launch(large: true)
        let start = app.buttons["开始探索"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        reveal(start, in: app)
        capture(app, "large-01-intro")
        start.tap()
        let explore = app.buttons["探索更多"]
        reveal(explore, in: app)
        capture(app, "large-02-home")
        explore.tap()
        let listen = app.buttons["shelf-explore_state:listen"]
        reveal(listen, in: app)
        listen.tap()
        let quest = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "library-quest-")).firstMatch
        XCTAssertTrue(quest.waitForExistence(timeout: 5))
        capture(app, "large-03-shelf")
        quest.tap()
        XCTAssertTrue(app.staticTexts["quest-title"].waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        // A busy simulator can acknowledge Home long before the app leaves the foreground.
        // Start the real absence only after the OS reports a background state.
        guard app.wait(for: .runningBackground, timeout: 5)
                || app.wait(for: .runningBackgroundSuspended, timeout: 45)
                || app.state == .runningBackground else {
            return XCTFail("Expected the app to enter the background, got \(app.state)")
        }
        Thread.sleep(forTimeInterval: 65)
        app.activate()
        let dismiss = app.buttons["暂不回答"]
        XCTAssertTrue(dismiss.waitForExistence(timeout: 10))
        let notTried = app.buttons["没做"]
        reveal(notTried, in: app)
        capture(app, "large-04-feedback")
        notTried.tap()
        XCTAssertTrue(explore.waitForExistence(timeout: 5))
    }
}

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}
