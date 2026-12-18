import StoreKitTest
import XCTest

/// Real navigation and local StoreKit only. No health or production data.
final class LocalizationUITests: XCTestCase {
    @MainActor func testGerman() async throws {
        try await capture("de", "DE", "Tagebuch", "Profil", "Statistik", "Vor und nach dem Essen", "Fiktive", "5,9")
    }
    @MainActor func testSpanish() async throws {
        try await capture("es", "ES", "Registro", "Perfil", "Estadísticas", "Antes y después de comer", "ficticios", "5,9")
    }
    @MainActor func testJapanese() async throws {
        try await capture("ja", "JP", "記録", "マイページ", "統計", "食前・食後の比較", "架空", "5.9")
    }
    @MainActor func testEnglish() async throws {
        try await capture("en", "US", "Log", "Profile", "Statistics", "Pre/Post Meal Pairs", "Fictional", "5.9")
    }
    @MainActor func testTraditionalChinese() async throws {
        try await capture("zh-Hant", "TW", "記錄", "我的", "統計", "餐前餐後配對", "虛構", "5.9")
    }
    @MainActor func testSimplifiedChinese() async throws {
        try await capture("zh-Hans", "CN", "记录", "我的", "统计", "餐前餐后配对", "虚构", "5.9")
    }

    @MainActor
    private func capture(_ language: String, _ region: String, _ log: String, _ profile: String,
                         _ stats: String, _ pairTitle: String, _ notice: String, _ decimal: String) async throws {
        continueAfterFailure = false
        let store = try ReportQA.localStore()
        defer { store.clearTransactions() }
        let app = ReportQA.launch(language: language, region: region, extra: ["--report-ui-fixture", "--report-ui-regional"])
        let usesMg = region != "CN"
        let logTab = ReportQA.tab(app, log)
        XCTAssertTrue(logTab.waitForExistence(timeout: 20))
        logTab.tap()
        let value = usesMg ? "106 mg/dL" : "\(decimal) mmol/L"
        let latest = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", value)).firstMatch
        XCTAssertTrue(latest.waitForExistence(timeout: 6), "Expected \(value) in \(language)")
        ReportQA.screenshot("store-\(language)-01-log", app: app, test: self)

        ReportQA.open(app, "profile.weekly_report", profile: profile)
        let sample = app.buttons["weekly.sample.open"]
        XCTAssertTrue(sample.waitForExistence(timeout: 6))
        sample.tap()
        XCTAssertTrue(ReportQA.require(app, "weekly.sample.notice").label.contains(notice))
        let average = ReportQA.require(app, "weekly.sample.average")
        XCTAssertEqual(average.label, usesMg ? "122 mg/dL" : "6.8 mmol/L")
        ReportQA.screenshot("store-\(language)-02-sample", app: app, test: self)
        if usesMg {
            app.segmentedControls["weekly.sample.unit"].buttons["mmol/L"].tap()
            XCTAssertTrue(average.wait(for: \.label, toEqual: decimal.contains(",") ? "6,8 mmol/L" : "6.8 mmol/L", timeout: 5))
        }
        ReportQA.back(app)
        XCTAssertTrue(sample.waitForExistence(timeout: 8))
        ReportQA.back(app)
        XCTAssertTrue(app.buttons["subscription.upgrade"].waitForExistence(timeout: 10))
        let product = "com.xxl.xuetang.lifetime"
        _ = try await store.buyProduct(identifier: product)
        XCTAssertTrue(store.allTransactions().contains { $0.productIdentifier == product })
        XCTAssertTrue(app.staticTexts["subscription.premium"].waitForExistence(timeout: 30))
        ReportQA.tab(app, stats).tap()
        let help = app.buttons["metric.help.time_in_range"]
        XCTAssertTrue(help.waitForExistence(timeout: 6))
        help.tap()
        let close = app.buttons["metric.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 6))
        ReportQA.screenshot("review-\(language)-metric", app: app, test: self)
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        let heading = app.staticTexts[pairTitle].firstMatch
        ReportQA.scrollTo(heading, app: app)
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.75))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.45))
        for _ in 0..<3 where UIDevice.current.userInterfaceIdiom != .pad && heading.frame.midY > app.frame.height * 0.50 {
            start.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0)
        }
        XCTAssertTrue(app.staticTexts.matching(identifier: "statistics.mealPair.delta").firstMatch.isHittable)
        // Let transient scroll indicators fade before capturing the chart.
        try await Task.sleep(for: .seconds(1))
        ReportQA.screenshot("store-\(language)-03-pairs", app: app, test: self)
        ReportQA.open(app, "profile.pdf_report", profile: profile)
        XCTAssertTrue(app.buttons["pdf.personal.share"].waitForExistence(timeout: 15))
        ReportQA.screenshot("store-\(language)-04-pdf", app: app, test: self)
    }
}

final class RegionalEntryUITests: XCTestCase {
    @MainActor func testGermanOnboardingAndEntry() throws {
        try enter(language: "de", region: "DE", start: "Los geht’s", next: "Weiter", skip: "Später", log: "Tagebuch")
    }

    @MainActor func testSpanishOnboardingAndEntry() throws {
        try enter(language: "es", region: "ES", start: "Empezar", next: "Siguiente", skip: "Más tarde", log: "Registro")
    }

    @MainActor
    private func enter(language: String, region: String, start: String, next: String, skip: String, log: String) throws {
        continueAfterFailure = false
        let store = try ReportQA.localStore()
        defer { store.clearTransactions() }
        let app = ReportQA.launch(language: language, region: region, extra: ["--report-ui-onboarding", "--report-ui-regional"])
        func advance(_ button: XCUIElement) {
            XCTAssertTrue(button.waitForExistence(timeout: 10))
            ReportQA.scrollTo(button, app: app)
            button.tap()
        }
        advance(app.buttons[start])
        let suggested = app.buttons["onboarding.unit.mg/dL"]
        XCTAssertTrue(suggested.wait(for: \.isSelected, toEqual: true, timeout: 6))
        let alternate = app.buttons["onboarding.unit.mmol/L"]
        advance(alternate)
        XCTAssertTrue(alternate.isSelected)
        advance(app.buttons[next].firstMatch)
        advance(app.buttons[next].firstMatch)
        let skipButton = app.buttons[skip]
        XCTAssertTrue(skipButton.waitForExistence(timeout: 8))
        ReportQA.scrollTo(skipButton, app: app)
        ReportQA.screenshot("qa-\(language)-health", app: app, test: self)
        skipButton.tap()
        advance(app.buttons["addRecord"])
        let separator = app.buttons["keypad_dot"]
        XCTAssertTrue(separator.waitForExistence(timeout: 5))
        XCTAssertEqual(separator.label, ",")
        for key in ["keypad_5", "keypad_dot", "keypad_6"] { advance(app.buttons[key]) }
        XCTAssertEqual(ReportQA.require(app, "glucosePreview").label, "5,6")
        ReportQA.screenshot("qa-\(language)-decimal", app: app, test: self)
        advance(app.buttons["saveRecord"])
        advance(app.tabBars.buttons[log])
        XCTAssertTrue(ReportQA.reading("5,6", app: app).waitForExistence(timeout: 6))
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }
}

final class CompactExportUITests: XCTestCase {
    @MainActor func testGermanRecordFilters() async throws {
        continueAfterFailure = false
        let session = try ReportQA.localStore()
        defer { session.clearTransactions() }
        _ = try await session.buyProduct(identifier: "com.xxl.xuetang.lifetime")
        let app = ReportQA.launch(language: "de", region: "DE", extra: ["--report-ui-regional", "--report-ui-fixture"])
        let profile = app.tabBars.buttons["Profil"]
        XCTAssertTrue(profile.waitForExistence(timeout: 15))
        profile.tap()
        XCTAssertTrue(app.staticTexts["subscription.premium"].waitForExistence(timeout: 15))
        for route in ["profile.pdf_report", "profile.csv_export"] {
            ReportQA.open(app, route, profile: "Profil")
            let menu = app.buttons["export.recordType.menu"]
            XCTAssertTrue(menu.waitForExistence(timeout: 10))
            ReportQA.scrollTo(menu, app: app)
            menu.tap()
            let medication = app.buttons["Medikation"].firstMatch
            XCTAssertTrue(medication.waitForExistence(timeout: 5))
            let kind = route == "profile.pdf_report" ? "pdf" : "csv"
            ReportQA.screenshot("qa-de-\(kind)-filter", app: app, test: self)
            medication.tap()
            XCTAssertTrue(menu.waitForExistence(timeout: 5))
            XCTAssertTrue(menu.label.contains("Medikation") || (menu.value as? String)?.contains("Medikation") == true,
                          "Selected value: \(menu.label), \(String(describing: menu.value))")
            menu.tap()
            let glucose = app.buttons["Blutzucker"].firstMatch
            XCTAssertTrue(glucose.waitForExistence(timeout: 5))
            glucose.tap()
            XCTAssertTrue(menu.waitForExistence(timeout: 5))
            ReportQA.back(app)
        }
    }
}

/// Replay the observed price schedule in StoreKitTest. Never edit the bundled file or call a live store.
final class RegionalPricingUITests: XCTestCase {
    struct PriceSnapshot {
        let storefront: String
        let totals: [String: String]
        let displayed: [String]
        let averages: [String]

        static let japan = Self(storefront: "JPN",
                                totals: ["monthly": "150", "quarterly": "300", "yearly": "600", "lifetime": "1300"],
                                displayed: ["¥600", "¥300", "¥150", "¥1,300"], averages: ["¥50", "¥100"])
        static let china = Self(storefront: "CHN",
                                totals: ["monthly": "6", "quarterly": "12", "yearly": "28", "lifetime": "58"],
                                displayed: ["¥28", "¥12", "¥6", "¥58"], averages: ["¥2.33", "¥4"])
        static func euro(_ storefront: String) -> Self {
            Self(storefront: storefront,
                 totals: ["monthly": "0.99", "quarterly": "1.99", "yearly": "3.99", "lifetime": "8.99"],
                 displayed: ["3,99€", "1,99€", "0,99€", "8,99€"], averages: ["0,33€", "0,66€"])
        }
    }

    @MainActor func testJapan() throws {
        try verify(.japan, language: "ja", region: "JP", profile: "マイページ",
                   names: ["年間プラン", "3か月プラン", "月額プラン", "買い切り"], approximate: "約", quarter: "3か月ごと",
                   subscribe: "定期購入する", buy: "購入する", cancellation: "解約", noRenewal: "自動更新はありません")
    }

    @MainActor func testGermany() throws {
        try verify(.euro("DEU"), language: "de", region: "DE", profile: "Profil",
                   names: ["Jahresabo", "3-Monats-Abo", "Monatsabo", "Dauerzugang"], approximate: "ca.", quarter: "alle 3 Monate",
                   subscribe: "Jetzt abonnieren", buy: "Einmal kaufen", cancellation: "kündigst", noRenewal: "Keine automatische Verlängerung")
    }

    @MainActor func testSpain() throws {
        try verify(.euro("ESP"), language: "es", region: "ES", profile: "Perfil",
                   names: ["Anual", "Trimestral", "Mensual", "De por vida"], approximate: "aprox.", quarter: "cada 3 meses",
                   subscribe: "Suscribirme", buy: "Comprar", cancellation: "canceles", noRenewal: "Sin renovación automática")
    }

    @MainActor func testChina() throws {
        try verify(.china, language: "zh-Hans", region: "CN", profile: "我的",
                   names: ["年订阅", "季订阅", "月订阅", "终身买断"], approximate: "约", quarter: "按季订阅",
                   subscribe: "立即订阅", buy: "一次性购买", cancellation: "取消", noRenewal: "不会自动续费")
    }

    /// Change only displayPrice in a per-run, temporary copy in the UI test runner's sandbox.
    private func configuration(_ snapshot: PriceSnapshot) throws -> URL {
        typealias Object = [String: Any]
        let source = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Products", withExtension: "storekit"))
        var root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: source)) as? Object)
        func replay(_ items: Any?) throws -> [Object] {
            try XCTUnwrap(items as? [Object]).map { item in
                var product = item
                let id = try XCTUnwrap(item["productID"] as? String)
                let key = try XCTUnwrap(id.split(separator: ".").last)
                product["displayPrice"] = try XCTUnwrap(snapshot.totals[String(key)])
                return product
            }
        }
        root["products"] = try replay(root["products"])
        var groups = try XCTUnwrap(root["subscriptionGroups"] as? [Object])
        var group = try XCTUnwrap(groups.first)
        group["subscriptions"] = try replay(group["subscriptions"])
        groups[0] = group
        root["subscriptionGroups"] = groups
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".storekit")
        try JSONSerialization.data(withJSONObject: root).write(to: file, options: .atomic)
        return file
    }

    @MainActor
    private func verify(_ snapshot: PriceSnapshot, language: String, region: String, profile: String,
                        names: [String], approximate: String, quarter: String, subscribe: String,
                        buy: String, cancellation: String, noRenewal: String) throws {
        continueAfterFailure = false
        let file = try configuration(snapshot)
        defer { try? FileManager.default.removeItem(at: file) }
        let store = try SKTestSession(contentsOf: file)
        store.resetToDefaultState()
        store.disableDialogs = true
        store.clearTransactions()
        defer { store.clearTransactions() }
        store.storefront = snapshot.storefront
        store.locale = Locale(identifier: "\(language)_\(region)")
        func compact(_ label: String) -> String {
            label.replacingOccurrences(of: "￥", with: "¥").filter { !$0.isWhitespace }
        }
        let app = ReportQA.launch(language: language, region: region)
        let tab = app.tabBars.buttons[profile]
        XCTAssertTrue(tab.waitForExistence(timeout: 15))
        tab.tap()
        let upgrade = app.buttons["subscription.upgrade"]
        XCTAssertTrue(upgrade.waitForExistence(timeout: 10))
        upgrade.tap()
        let plans = ["yearly", "quarterly", "monthly", "lifetime"].map { app.buttons["paywall.product.com.xxl.xuetang.\($0)"] }
        XCTAssertTrue(plans[0].wait(for: \.isSelected, toEqual: true, timeout: 20))
        ReportQA.scrollTo(plans[0], app: app)
        ReportQA.screenshot("pricing-\(language)-plans", app: app, test: self)
        let expected = snapshot.displayed
        for (index, card) in plans.enumerated() {
            ReportQA.scrollTo(card, app: app)
            print("STOREKIT-LOCAL \(snapshot.storefront) \(card.label)")
            XCTAssertTrue(card.label.contains(names[index]), card.label)
            XCTAssertTrue(compact(card.label).contains(expected[index]), card.label)
            XCTAssertEqual(card.label.contains(approximate), index < 2, card.label)
            if index < 2 {
                let average = compact(card.label).components(separatedBy: approximate).last
                XCTAssertTrue(average?.contains(snapshot.averages[index]) == true, card.label)
            }
            XCTAssertLessThanOrEqual(card.frame.maxX, app.frame.maxX)
            if index == 1 {
                card.tap()
                XCTAssertTrue(card.isSelected)
                XCTAssertTrue(card.label.contains(quarter))
            }
        }
        let purchase = app.buttons["paywall.purchase"]
        let amount = app.staticTexts["paywall.selectedPrice"]
        let terms = app.staticTexts["paywall.billingTerms"]
        ReportQA.scrollTo(terms, app: app)
        XCTAssertEqual(purchase.label, subscribe)
        XCTAssertTrue(amount.label.contains(quarter) && compact(amount.label).contains(expected[1]), amount.label)
        XCTAssertTrue(terms.label.contains(cancellation))
        ReportQA.screenshot("pricing-\(language)-quarter", app: app, test: self)
        let lifetime = plans[3]
        if !lifetime.isHittable { app.swipeDown(velocity: .slow) }
        ReportQA.scrollTo(lifetime, app: app)
        lifetime.tap()
        XCTAssertTrue(lifetime.isSelected)
        ReportQA.scrollTo(terms, app: app)
        XCTAssertEqual(purchase.label, buy)
        XCTAssertTrue(compact(amount.label).contains(expected[3]), amount.label)
        XCTAssertTrue(terms.label.contains(noRenewal))
        XCTAssertTrue(app.buttons["paywall.restore"].exists)
        XCTAssertTrue(store.allTransactions().isEmpty)
        ReportQA.screenshot("pricing-\(language)-lifetime", app: app, test: self)
    }
}

/// An existing auto-renewable subscription can overlap a non-consumable purchase.
final class PlanStatusUITests: XCTestCase {
    @MainActor func testGerman() async throws {
        try await verify("de", "DE", "Profil", "Jahresabo", "Dauerzugang", "aktives Abo", "Keine automatische Verlängerung")
    }

    @MainActor func testSpanish() async throws {
        try await verify("es", "ES", "Perfil", "Anual", "Acceso de por vida", "suscripción activa", "Sin renovación automática")
    }

    @MainActor func testJapanese() async throws {
        try await verify("ja", "JP", "マイページ", "年間プラン", "買い切り版", "解約されません", "自動更新はありません")
    }

    @MainActor
    private func verify(_ language: String, _ region: String, _ profile: String, _ yearly: String,
                        _ lifetime: String, _ separate: String, _ noRenewal: String) async throws {
        continueAfterFailure = false
        let store = try ReportQA.localStore()
        defer { store.clearTransactions() }
        let id = "com.xxl.xuetang.yearly"
        _ = try await store.buyProduct(identifier: id)
        // One fixture has 11 readings over 5 consecutive days. The others start empty.
        let populated = language == "es"
        let app = ReportQA.launch(language: language, region: region, extra: populated ? ["--report-ui-fixture"] : [])
        let tab = app.tabBars.buttons[profile]
        XCTAssertTrue(tab.waitForExistence(timeout: 15))
        tab.tap()
        let manage = app.buttons["subscription.manage"]
        let summary = app.staticTexts["subscription.summary"]
        let info = app.staticTexts["subscription.lifetime.info"]
        XCTAssertTrue(manage.waitForExistence(timeout: 15))
        XCTAssertTrue(summary.label.contains(yearly), summary.label)
        XCTAssertFalse(info.exists)
        XCTAssertEqual(app.staticTexts["profile.totalDays"].label, populated ? "5" : "0")
        XCTAssertEqual(app.staticTexts["profile.streakDays"].label, populated ? "5" : "0")
        for (goal, completed) in [(1, 1), (3, 3), (30, 11), (100, 11)] {
            let count = populated ? completed : 0
            XCTAssertEqual(app.staticTexts["achievement.progress.\(goal)"].label, "\(count)/\(goal)")
        }
        _ = try await store.buyProduct(identifier: "com.xxl.xuetang.lifetime")
        XCTAssertTrue(info.waitForExistence(timeout: 12))
        XCTAssertEqual(summary.label, lifetime)
        XCTAssertTrue(info.label.contains(separate), info.label)
        XCTAssertTrue(manage.isHittable)
        ReportQA.screenshot("status-\(language)-both", app: app, test: self)
        let subscription = try XCTUnwrap(store.allTransactions().first { $0.productIdentifier == id })
        try store.refundTransaction(identifier: subscription.identifier)
        XCTAssertTrue(manage.waitForNonExistence(timeout: 15))
        XCTAssertEqual(summary.label, lifetime)
        XCTAssertTrue(info.label.contains(noRenewal), info.label)
        ReportQA.screenshot("status-\(language)-lifetime", app: app, test: self)
    }
}
