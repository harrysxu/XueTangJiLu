import StoreKitTest
import XCTest

final class WeeklyReportUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testEmptyStorePreviewAndUnitSwitch() throws {
        let session = try ReportQA.localStore()
        defer { session.clearTransactions() }
        let app = ReportQA.launch()
        let log = app.tabBars.buttons["记录"]
        XCTAssertTrue(log.waitForExistence(timeout: 10))
        log.tap()
        ReportQA.require(app, "log.empty")

        ReportQA.open(app, "profile.weekly_report")
        ReportQA.require(app, "weekly.sample.open")
        ReportQA.screenshot("qa-weekly-lock-zh-Hans", app: app, test: self)
        app.buttons["weekly.sample.open"].tap()
        let dates = ReportQA.require(app, "weekly.sample.dates")
        XCTAssertTrue(dates.label.contains("2025") && dates.label.contains("2026"))
        let notice = ReportQA.require(app, "weekly.sample.notice")
        XCTAssertTrue(notice.label.contains("虚构"))
        let average = ReportQA.require(app, "weekly.sample.average")
        XCTAssertEqual(average.label, "6.8 mmol/L")
        XCTAssertEqual(ReportQA.require(app, "weekly.sample.in_range").label, "83%")
        XCTAssertTrue(ReportQA.require(app, "weekly.sample.method").label.contains("12"))
        XCTAssertFalse(app.buttons["weekly.personal.share"].exists)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        ReportQA.screenshot("qa-sample-mmolL-zh-Hans", app: app, test: self)

        let unit = app.segmentedControls["weekly.sample.unit"]
        unit.buttons["mg/dL"].tap()
        XCTAssertTrue(average.wait(for: \.label, toEqual: "122 mg/dL", timeout: 5))
        ReportQA.screenshot("qa-sample-mgdL-zh-Hans", app: app, test: self)

        ReportQA.back(app)
        ReportQA.require(app, "weekly.sample.open")
        app.buttons["weekly.sample.open"].tap()
        XCTAssertEqual(ReportQA.require(app, "weekly.sample.average").label, "6.8 mmol/L")
        ReportQA.back(app)
        ReportQA.back(app)
        log.tap()
        ReportQA.require(app, "log.empty")

        app.tabBars.buttons["首页"].tap()
        app.buttons["addRecord"].tap()
        for key in ["keypad_5", "keypad_dot", "keypad_6"] { app.buttons[key].tap() }
        app.buttons["saveRecord"].tap()
        log.tap()
        XCTAssertTrue(ReportQA.reading("5.6", app: app).waitForExistence(timeout: 5))
        XCTAssertFalse(ReportQA.element(app, "log.empty").exists)
        ReportQA.checkFreeTrend(app)

        for (route, lock, export) in [
            ("profile.pdf_report", "pdf.locked", "pdf.personal.share"),
            ("profile.monthly_report", "monthly.locked", "monthly.personal.share"),
            ("profile.csv_export", "csv.locked", "csv.personal.export")
        ] {
            ReportQA.open(app, route)
            ReportQA.require(app, lock)
            XCTAssertFalse(app.buttons[export].exists)
            ReportQA.back(app)
        }
    }

    @MainActor
    func testSampleAndExportWhenProductsCannotLoad() async throws {
        let session = try ReportQA.localStore()
        defer { session.resetToDefaultState(); session.clearTransactions() }
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)

        // Use deliberately different personal values and units to detect any mixing.
        let app = ReportQA.launch(language: "en", region: "US", extra: ["--report-ui-fixture"])
        ReportQA.open(app, "profile.weekly_report", profile: "Profile")
        XCTAssertTrue(app.buttons["weekly.upgrade"].waitForExistence(timeout: 10))
        app.buttons["weekly.upgrade"].tap()
        XCTAssertTrue(app.staticTexts["Unable to load products"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["paywall.purchase"].exists)
        app.buttons["paywall.close"].tap()
        let sample = app.buttons["weekly.sample.open"]
        XCTAssertEqual(sample.label, "View Sample Weekly Report")
        sample.tap()
        XCTAssertTrue(ReportQA.require(app, "weekly.sample.notice").label.contains("Fictional"))
        XCTAssertEqual(ReportQA.require(app, "weekly.sample.average").label, "122 mg/dL")
        XCTAssertTrue(ReportQA.require(app, "weekly.sample.method").label.contains("10 of 12"))
        ReportQA.screenshot("qa-sample-offline-en", app: app, test: self)
        ReportQA.back(app)
        ReportQA.back(app)
        for (route, lock) in [("profile.pdf_report", "pdf.locked"), ("profile.csv_export", "csv.locked")] {
            ReportQA.open(app, route, profile: "Profile")
            ReportQA.require(app, lock)
            ReportQA.back(app)
        }
        app.tabBars.buttons["Log"].tap()
        XCTAssertTrue(ReportQA.reading("5.9", app: app).waitForExistence(timeout: 10))

        app.terminate()
        try await session.setSimulatedError(nil, forAPI: .loadProducts)
        _ = try await session.buyProduct(identifier: "com.xxl.xuetang.lifetime")
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        app.launch()
        let profile = app.tabBars.buttons["Profile"]
        XCTAssertTrue(profile.waitForExistence(timeout: 15))
        profile.tap()
        XCTAssertTrue(app.staticTexts["subscription.premium"].waitForExistence(timeout: 15))
        for (route, export) in [
            ("profile.weekly_report", "weekly.personal.share"),
            ("profile.pdf_report", "pdf.personal.share"), ("profile.csv_export", "csv.personal.export")
        ] {
            ReportQA.open(app, route, profile: "Profile")
            let button = app.buttons[export]
            XCTAssertTrue(button.waitForExistence(timeout: 10))
            XCTAssertTrue(button.isEnabled)
            XCTAssertFalse(app.buttons["weekly.sample.open"].exists)
            ReportQA.back(app)
        }
    }

    @MainActor
    func testTraditionalChineseLargeText() throws {
        let session = try ReportQA.localStore()
        defer { session.clearTransactions() }
        let app = ReportQA.launch(language: "zh-Hant", region: "TW", extra: [
            "--report-ui-professional",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM"
        ])
        ReportQA.open(app, "profile.weekly_report", profile: "我的")
        let open = app.buttons["weekly.sample.open"]
        XCTAssertEqual(open.label, "查看範例週報")
        ReportQA.screenshot("qa-weekly-lock-zh-Hant-large-text", app: app, test: self)
        open.tap()

        let notice = ReportQA.require(app, "weekly.sample.notice")
        XCTAssertTrue(notice.label.contains("虛構範例資料"))
        let date = ReportQA.require(app, "weekly.sample.dates")
        XCTAssertTrue(date.label.contains("2025") && date.label.contains("2026"))
        let avg = ReportQA.require(app, "weekly.sample.average")
        XCTAssertEqual(avg.label, "122 mg/dL")
        for item in [notice, date, avg] {
            XCTAssertGreaterThanOrEqual(item.frame.minX, app.frame.minX)
            XCTAssertLessThanOrEqual(item.frame.maxX, app.frame.maxX)
        }
        ReportQA.screenshot("qa-sample-zh-Hant-large-text", app: app, test: self)

        let pair = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "每筆讀數只使用一次")).firstMatch
        ReportQA.scrollTo(pair, app: app)
        XCTAssertTrue(notice.isHittable, "The sample label must remain visible while scrolling.")
        ReportQA.screenshot("qa-pairing-zh-Hant-large-text", app: app, test: self)
        XCTAssertFalse(app.buttons["weekly.personal.share"].exists)
    }

    @MainActor
    func testPlansPurchaseWeeklyShareAndRefund() throws {
        let session = try ReportQA.localStore()
        defer { session.clearTransactions() }
        let app = ReportQA.launch(extra: ["--report-ui-fixture"])
        ReportQA.open(app, "profile.weekly_report")
        app.buttons["weekly.upgrade"].tap()
        let yearly = app.buttons["paywall.product.com.xxl.xuetang.yearly"]
        XCTAssertTrue(yearly.wait(for: \.isSelected, toEqual: true, timeout: 20))
        let quarterly = app.buttons["paywall.product.com.xxl.xuetang.quarterly"]
        let lifetime = app.buttons["paywall.product.com.xxl.xuetang.lifetime"]
        ReportQA.scrollTo(quarterly, app: app)
        XCTAssertTrue(quarterly.label.contains("15"))
        quarterly.tap()
        XCTAssertTrue(quarterly.isSelected)
        ReportQA.scrollTo(lifetime, app: app)
        XCTAssertTrue(lifetime.label.contains("68"))
        lifetime.tap()
        XCTAssertTrue(lifetime.isSelected)
        ReportQA.screenshot("qa-quarterly-lifetime-zh-Hans", app: app, test: self)
        let purchase = app.buttons["paywall.purchase"]
        ReportQA.scrollTo(purchase, app: app)
        purchase.tap()

        let share = app.buttons["weekly.personal.share"]
        XCTAssertTrue(share.waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["weekly.sample.open"].exists)
        let picker = app.buttons["weekly.picker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        let firstTitle = picker.label
        let firstValue = picker.value as? String
        ReportQA.screenshot("qa-personal-weekly-report", app: app, test: self)
        picker.tap()
        let options = app.buttons.matching(NSPredicate(format: "label MATCHES %@", ".*[0-9].*[0-9].*"))
        XCTAssertGreaterThanOrEqual(options.count, 2)
        options.element(boundBy: 1).tap()
        let changed = NSPredicate { _, _ in picker.label != firstTitle || picker.value as? String != firstValue }
        expectation(for: changed, evaluatedWith: nil)
        waitForExpectations(timeout: 5)

        share.tap()
        let actions = app.descendants(matching: .any).matching(
            NSPredicate(format: "label IN %@", ["拷贝", "复制", "存储到文件", "儲存到檔案", "Copy", "Save to Files"])
        )
        let showedActions = actions.firstMatch.waitForExistence(timeout: 10)
        ReportQA.screenshot("qa-personal-weekly-share", app: app, test: self)
        XCTAssertTrue(showedActions, "Expected the system sheet to offer an action for the PDF.")
        app.terminate()
        app.launch()
        for (route, export) in [
            ("profile.pdf_report", "pdf.personal.share"), ("profile.monthly_report", "monthly.personal.share"),
            ("profile.csv_export", "csv.personal.export")
        ] {
            ReportQA.open(app, route)
            ReportQA.scrollTo(app.buttons[export], app: app)
            XCTAssertTrue(app.buttons[export].isEnabled)
            ReportQA.back(app)
        }

        let transaction = try XCTUnwrap(session.allTransactions().first {
            $0.productIdentifier == "com.xxl.xuetang.lifetime"
        })
        try session.refundTransaction(identifier: transaction.identifier)
        XCTAssertTrue(app.buttons["subscription.upgrade"].waitForExistence(timeout: 20))

        for (route, lock, export) in [
            ("profile.weekly_report", "weekly.sample.open", "weekly.personal.share"),
            ("profile.pdf_report", "pdf.locked", "pdf.personal.share"),
            ("profile.monthly_report", "monthly.locked", "monthly.personal.share"),
            ("profile.csv_export", "csv.locked", "csv.personal.export")
        ] {
            ReportQA.open(app, route)
            ReportQA.require(app, lock)
            XCTAssertFalse(app.buttons[export].exists)
            ReportQA.back(app)
        }
        app.tabBars.buttons["记录"].tap()
        XCTAssertTrue(ReportQA.reading("5.9", app: app).waitForExistence(timeout: 5), "The history remains available after refund.")
        ReportQA.checkFreeTrend(app)
    }

    @MainActor
    func testCancelAndPendingKeepExportGatesLocked() async throws {
        let session = try ReportQA.localStore()
        defer { session.clearTransactions() }
        let app = ReportQA.launch(extra: ["--report-ui-fixture"])
        let profile = app.tabBars.buttons["我的"]
        XCTAssertTrue(profile.waitForExistence(timeout: 10))
        profile.tap()
        let upgrade = app.buttons["subscription.upgrade"]
        XCTAssertTrue(upgrade.waitForExistence(timeout: 10))
        upgrade.tap()
        let purchase = app.buttons["paywall.purchase"]
        ReportQA.scrollTo(purchase, app: app)

        try await session.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        purchase.tap()
        // Some StoreKitTest runtimes surface the injected cancellation as a
        // generic purchase error. Either outcome must leave the app locked.
        let cancellation = app.alerts.firstMatch
        if cancellation.waitForExistence(timeout: 3) {
            XCTAssertTrue(cancellation.staticTexts["购买失败，请稍后重试"].exists)
            ReportQA.screenshot("qa-local-store-simulated-cancel", app: app, test: self)
            cancellation.buttons.firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["paywall.close"].exists)
        XCTAssertFalse(app.staticTexts["subscription.premium"].exists)
        XCTAssertFalse(session.allTransactions().contains { $0.state == .purchased })
        XCTAssertTrue(purchase.wait(for: \.isEnabled, toEqual: true, timeout: 10))

        try await session.setSimulatedError(nil, forAPI: .purchase)
        session.askToBuyEnabled = true
        purchase.tap()
        let pending = app.alerts.firstMatch
        XCTAssertTrue(pending.waitForExistence(timeout: 15))
        XCTAssertTrue(pending.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "等待家长批准")).firstMatch.exists)
        ReportQA.screenshot("qa-local-store-pending", app: app, test: self)
        pending.buttons.firstMatch.tap()
        app.buttons["paywall.close"].tap()
        XCTAssertTrue(upgrade.waitForExistence(timeout: 10))

        ReportQA.open(app, "profile.pdf_report")
        ReportQA.require(app, "pdf.locked")
        ReportQA.back(app)
        ReportQA.open(app, "profile.csv_export")
        ReportQA.require(app, "csv.locked")
        ReportQA.back(app)
        app.tabBars.buttons["记录"].tap()
        XCTAssertTrue(ReportQA.reading("5.9", app: app).waitForExistence(timeout: 5))
        ReportQA.checkFreeTrend(app)
    }

    @MainActor
    func testRestoreKeepsLocalPurchaseAvailable() async throws {
        let session = try ReportQA.localStore()
        defer { session.clearTransactions() }
        let app = ReportQA.launch()
        let profile = app.tabBars.buttons["我的"]
        XCTAssertTrue(profile.waitForExistence(timeout: 10))
        profile.tap()
        let upgrade = app.buttons["subscription.upgrade"]
        XCTAssertTrue(upgrade.waitForExistence(timeout: 10))
        upgrade.tap()
        XCTAssertTrue(app.buttons["paywall.close"].waitForExistence(timeout: 10))
        _ = try await session.buyProduct(identifier: "com.xxl.xuetang.lifetime")
        let restore = app.buttons["paywall.restore"]
        ReportQA.scrollTo(restore, app: app)
        restore.tap()
        let restored = app.alerts.firstMatch
        XCTAssertTrue(restored.waitForExistence(timeout: 15))
        XCTAssertTrue(restored.staticTexts["恢复成功"].exists)
        ReportQA.screenshot("qa-local-store-restored", app: app, test: self)
        restored.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["subscription.premium"].waitForExistence(timeout: 10))
    }
}

@MainActor
enum ReportQA {
    @discardableResult
    static func require(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 6) -> XCUIElement {
        let item = element(app, id)
        XCTAssertTrue(item.waitForExistence(timeout: timeout), id)
        return item
    }

    static func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    static func reading(_ value: String, app: XCUIApplication) -> XCUIElement {
        app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "\(value) mmol/L")).firstMatch
    }

    static func checkFreeTrend(_ app: XCUIApplication) {
        app.tabBars.buttons["统计"].tap()
        require(app, "statistics.timeRange")
        require(app, "statistics.trend")
        scrollTo(element(app, "statistics.advanced.lock"), app: app)
        XCTAssertFalse(app.staticTexts["餐前餐后配对"].exists)
    }

    static func localStore() throws -> SKTestSession {
        let file = try XCTUnwrap(Bundle(for: WeeklyReportUITests.self).url(forResource: "Products", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: file)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.storefront = "CHN"
        session.locale = Locale(identifier: "zh_CN")
        session.clearTransactions()
        return session
    }

    static func launch(language: String = "zh-Hans", region: String = "CN", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--report-ui-isolated", "-AppleLanguages", "(\(language))",
                               "-AppleLocale", "\(language)_\(region)"] + extra
        app.launch()
        return app
    }

    // Full-width iPad tabs are exposed as buttons outside an XCUIElementTypeTabBar.
    static func tab(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        if UIDevice.current.userInterfaceIdiom == .pad {
            return app.buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch
        }
        return app.tabBars.buttons[title]
    }

    static func open(_ app: XCUIApplication, _ identifier: String, profile: String = "我的") {
        let profileTab = tab(app, profile)
        XCTAssertTrue(profileTab.waitForExistence(timeout: 10))
        if !profileTab.isSelected { profileTab.tap() }
        let route = app.buttons[identifier]
        if !route.isHittable {
            for _ in 0..<3 where !route.isHittable { app.swipeDown(velocity: .slow) }
        }
        scrollTo(route, app: app)
        route.tap()
    }

    static func scrollTo(_ target: XCUIElement, app: XCUIApplication) {
        for _ in 0..<11 {
            if target.isHittable { return }
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(target.isHittable, "Target did not become hittable: \(target)")
    }

    static func back(_ app: XCUIApplication) {
        app.navigationBars.buttons.firstMatch.tap()
    }

    static func screenshot(_ name: String, app: XCUIApplication, test: XCTestCase) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        test.add(attachment)
    }
}
