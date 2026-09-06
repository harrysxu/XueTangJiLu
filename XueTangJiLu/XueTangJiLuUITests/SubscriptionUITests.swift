import StoreKitTest
import XCTest

final class SubscriptionUITests: XCTestCase {
    // Manual device smoke test: Chinese UI, a recent reading, and historical
    // 2025 readings in at least two scenes (three readings per scene).
    @MainActor
    func testPurchaseStatisticsAndRefund() throws {
        continueAfterFailure = false
        let configuration = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Products", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: configuration)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.storefront = "CHN"
        session.locale = Locale(identifier: "zh_CN")
        session.clearTransactions()
        defer { session.clearTransactions() }

        let app = XCUIApplication()
        app.launchArguments = ["--uitesting"]
        app.launch()
        switchToTab("我的", in: app)
        let upgrade = app.buttons["subscription.upgrade"]
        XCTAssertTrue(upgrade.waitForExistence(timeout: 15))
        upgrade.tap()

        let lifetime = app.buttons["paywall.product.com.xxl.xuetang.lifetime"]
        XCTAssertTrue(lifetime.waitForExistence(timeout: 20))
        scrollTo(lifetime, in: app)
        lifetime.tap()
        XCTAssertTrue(lifetime.isSelected)
        let purchase = app.buttons["paywall.purchase"]
        scrollTo(purchase, in: app)
        XCTAssertTrue(purchase.isEnabled)
        attachScreenshot("Local StoreKit purchase", app: app)
        purchase.tap()

        let transactions = XCTAttachment(string: session.allTransactions().map {
            "\($0.productIdentifier): \($0.identifier), state=\($0.state.rawValue)"
        }.joined(separator: "\n"))
        transactions.name = "Local StoreKit transactions"
        transactions.lifetime = .keepAlways
        add(transactions)

        let premium = app.staticTexts["subscription.premium"]
        XCTAssertTrue(premium.waitForExistence(timeout: 20))
        let transaction = try XCTUnwrap(session.allTransactions().first { $0.productIdentifier == "com.xxl.xuetang.lifetime" })
        attachScreenshot("Premium membership", app: app)

        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["我的"].waitForExistence(timeout: 20))
        switchToTab("我的", in: app)
        XCTAssertTrue(premium.waitForExistence(timeout: 15))
        switchToTab("统计", in: app)
        let range = app.segmentedControls["statistics.timeRange"]
        XCTAssertTrue(range.waitForExistence(timeout: 10))
        range.buttons["30天"].press(forDuration: 0.2)
        XCTAssertTrue(range.buttons["30天"].wait(for: \.isSelected, toEqual: true, timeout: 5))
        let average = app.descendants(matching: .any)["statistics.metric.average_glucose"].firstMatch
        scrollTo(average, in: app)
        XCTAssertFalse(average.label.contains("--"))
        attachScreenshot("Premium statistics metrics", app: app)

        range.buttons["自定义"].tap()
        let startDate = app.datePickers["statistics.startDate"]
        XCTAssertTrue(startDate.waitForExistence(timeout: 5))
        startDate.buttons.firstMatch.tap()
        let monthHeading = app.buttons["DatePicker.Show"]
        XCTAssertTrue(monthHeading.waitForExistence(timeout: 5))
        monthHeading.tap()
        let yearWheel = app.pickerWheels.matching(NSPredicate(format: "value CONTAINS '2026'")).firstMatch
        XCTAssertTrue(yearWheel.waitForExistence(timeout: 5))
        yearWheel.adjust(toPickerWheelValue: "2025年")
        let monthWheel = app.pickerWheels.matching(NSPredicate(format: "value ENDSWITH '月'")).firstMatch
        monthWheel.adjust(toPickerWheelValue: "1月")
        // Dismiss the calendar inside the sheet so the sheet keeps its draft dates.
        let dismissCalendar = app.buttons["PopoverDismissRegion"]
        XCTAssertTrue(dismissCalendar.exists)
        dismissCalendar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
        let confirmDates = app.buttons["statistics.confirmDates"]
        XCTAssertTrue(confirmDates.wait(for: \.isHittable, toEqual: true, timeout: 5))
        attachScreenshot("Historical date range", app: app)
        confirmDates.press(forDuration: 0.2)
        XCTAssertTrue(confirmDates.waitForNonExistence(timeout: 5), "自定义日期必须提交并关闭弹窗")

        let advanced = app.staticTexts["各场景达标率"]
        scrollTo(advanced, in: app)
        XCTAssertTrue(advanced.isHittable)
        XCTAssertFalse(app.descendants(matching: .any)["statistics.advanced.lock"].firstMatch.exists)
        let deltas = app.staticTexts.matching(identifier: "statistics.mealPair.delta")
        XCTAssertFalse(deltas.allElementsBoundByIndex.contains { $0.label.contains("+-") })
        attachScreenshot("Advanced scene statistics", app: app)

        selectUnit("mg/dL", app: app)
        switchToTab("统计", in: app)
        XCTAssertTrue(app.staticTexts["升幅 > 54 标红"].waitForExistence(timeout: 10))
        XCTAssertTrue(deltas.allElementsBoundByIndex.allSatisfy { !$0.label.contains(".") })
        attachScreenshot("Advanced statistics in mg per dL", app: app)
        selectUnit("mmol/L", app: app)

        switchToTab("我的", in: app)
        try session.refundTransaction(identifier: transaction.identifier)
        XCTAssertTrue(upgrade.waitForExistence(timeout: 20), "退款后应及时撤销高级权限")
        switchToTab("统计", in: app)
        let lock = app.descendants(matching: .any)["statistics.advanced.lock"].firstMatch
        scrollTo(lock, in: app)
        XCTAssertTrue(lock.isHittable)
        attachScreenshot("Advanced feature locked after refund", app: app)
    }

    @MainActor
    func testCancelledAndPendingPurchaseStayOnPaywall() async throws {
        continueAfterFailure = false
        let configuration = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Products", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: configuration)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }

        let app = XCUIApplication()
        app.launchArguments = ["--uitesting"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["我的"].waitForExistence(timeout: 20))
        switchToTab("我的", in: app)
        let upgrade = app.buttons["subscription.upgrade"]
        XCTAssertTrue(upgrade.waitForExistence(timeout: 15))
        upgrade.tap()
        let purchase = app.buttons["paywall.purchase"]
        XCTAssertTrue(purchase.waitForExistence(timeout: 20))
        scrollTo(purchase, in: app)

        try await session.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        purchase.tap()
        XCTAssertTrue(purchase.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        XCTAssertTrue(app.buttons["paywall.close"].exists)
        XCTAssertTrue(session.allTransactions().allSatisfy { $0.state == .failed })
        XCTAssertFalse(app.alerts.firstMatch.exists)
        attachScreenshot("Cancelled purchase stays on paywall", app: app)

        try await session.setSimulatedError(nil, forAPI: .purchase)
        session.askToBuyEnabled = true
        purchase.tap()
        let pending = app.alerts.firstMatch
        XCTAssertTrue(pending.waitForExistence(timeout: 15))
        attachScreenshot("Pending purchase feedback", app: app)
        pending.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["paywall.close"].exists)
        app.buttons["paywall.close"].tap()
        XCTAssertTrue(upgrade.waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["subscription.premium"].exists)
    }

    @MainActor
    private func selectUnit(_ unit: String, app: XCUIApplication) {
        switchToTab("我的", in: app)
        let unitSettings = app.buttons["profile.unit"]
        scrollTo(unitSettings, in: app)
        unitSettings.tap()
        let choice = app.buttons["unit.\(unit)"]
        XCTAssertTrue(choice.waitForExistence(timeout: 5))
        choice.tap()
        XCTAssertTrue(choice.wait(for: \.isSelected, toEqual: true, timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
    }

    @MainActor
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<10 {
            if element.isHittable { return }
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable)
    }

    @MainActor
    private func attachScreenshot(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
