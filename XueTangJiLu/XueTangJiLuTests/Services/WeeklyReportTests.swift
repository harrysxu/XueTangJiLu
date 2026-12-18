import Foundation
import PDFKit
import StoreKit
import SwiftData
import Testing
@testable import XueTangJiLu

@MainActor
struct WeeklyReportTests {
    @Test func sampleCoversSevenDaysAndCountsReadingsRatherThanTime() throws {
        let shanghai = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let report = SampleWeeklyReport(timeZone: shanghai)
        let calendar = report.week.calendar

        #expect(report.week.start == date(2025, 12, 29, calendar: calendar))
        #expect(report.week.end == date(2026, 1, 5, calendar: calendar))
        #expect(report.week.filenameDate == "2025-12-29")
        #expect(report.summary.days.map(\.count) == [2, 1, 2, 1, 2, 2, 2])
        #expect(report.summary.recordedDays == 7)
        #expect(report.summary.inRangeCount == 10)
        #expect(report.summary.inRangeFraction == 10.0 / 12.0)
        #expect(report.summary.pairs.count == 5)

        let average = try #require(report.summary.average)
        #expect(GlucoseUnitConverter.displayString(mmolLValue: average, in: .mmolL) == TestDataFactory.expectedDecimal("6.8"))
        #expect(GlucoseUnitConverter.displayString(mmolLValue: average, in: .mgdL) == "122")
        let fallingPair = try #require(report.summary.pairs.last)
        #expect(WeeklyReportSummary.displayChange(fallingPair.change, unit: .mmolL) == TestDataFactory.expectedDecimal("−0.2"))
        #expect(WeeklyReportSummary.displayChange(fallingPair.change, unit: .mgdL) == "−4")
        #expect(WeeklyReportSummary.displayChange(0.01, unit: .mgdL) == "0")

        for locale in ["zh-Hans-CN", "zh-Hant-TW", "en-US"] {
            let label = report.week.dateLabel(locale: Locale(identifier: locale))
            #expect(label.contains("2025") && label.contains("2026"))
            #expect(!label.contains(":"))
        }
    }

    @Test func halfOpenBoundaryAndDSTUseCalendarWeeks() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let anchor = date(2026, 3, 8, hour: 12, calendar: calendar)
        let week = try #require(ReportWeek(containing: anchor, calendar: calendar))
        #expect(week.end.timeIntervalSince(week.start) == 167 * 3600)
        #expect(!week.contains(week.start.addingTimeInterval(-1)))
        #expect(week.contains(week.start))
        #expect(week.contains(week.end.addingTimeInterval(-1)))
        #expect(!week.contains(week.end))

        let newYear = date(2026, 1, 1, hour: 23, calendar: calendar)
        let recent = ReportWeek.recent(relativeTo: newYear, calendar: calendar)
        #expect(recent.count == 12)
        #expect(recent.first?.start == date(2025, 12, 29, calendar: calendar))
        #expect(zip(recent, recent.dropFirst()).allSatisfy { later, earlier in later.start == earlier.end })
    }

    @Test func mealPairingRespectsMealDateWindowAndSingleUse() throws {
        let utc = try #require(TimeZone(secondsFromGMT: 0))
        let week = SampleWeeklyReport(timeZone: utc).week
        func reading(_ hour: Double, _ scene: MealContext, _ value: Double = 5.6) -> WeeklyReportReading {
            WeeklyReportReading(date: week.start.addingTimeInterval(hour * 3600), mmolL: value, sceneID: scene.rawValue)
        }
        let exactWindow = reading(12, .afterBreakfast, 8)
        let correctBefore = reading(8, .beforeBreakfast, 4)
        let summary = WeeklyReportSummary(week: week, readings: [
            reading(-2, .beforeBreakfast), reading(1, .afterBreakfast),
            reading(23, .beforeLunch), reading(25, .afterLunch),
            correctBefore, reading(11, .beforeDinner), exactWindow,
            reading(12.1, .afterBreakfast), reading(15.1, .afterDinner),
            reading(32, .afterBreakfast), reading(32, .beforeBreakfast),
            reading(166, .beforeDinner), reading(168, .afterDinner)
        ]) { _ in (4, 8) }

        #expect(summary.recordCount == 11)
        #expect(summary.inRangeCount == 11) // inclusive thresholds
        #expect(summary.pairs.count == 1)
        #expect(summary.pairs.first?.before == correctBefore)
        #expect(summary.pairs.first?.after == exactWindow)
    }

    @Test func sampleDoesNotChangeModelContextOrPersonalExports() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let settings = UserSettings()
        settings.preferredUnit = .mgdL
        context.insert(settings)
        try context.save()
        let sample = SampleWeeklyReport()

        #expect(try context.fetchCount(FetchDescriptor<GlucoseRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<MedicationRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<MealRecord>()) == 0)
        #expect(!context.hasChanges)
        #expect(!settings.healthKitSyncEnabled)
        #expect(settings.preferredUnit == .mgdL)

        let emptyPDF = PDFExportService.generateWeeklyReport(records: [], medications: [], meals: [],
                                                             settings: settings, week: sample.week, unit: .mgdL)
        let text = try #require(PDFDocument(data: emptyPDF)?.string)
        #expect(text.contains(String(localized: "weekly.empty")))
        #expect(!text.contains(String(localized: "weekly.sample.notice")))
        #expect(!text.contains("122 mg/dL"))
        let csv = PDFExportService.generateCSV(records: [], unit: .mgdL, settings: settings)
        #expect(!csv.contains("122"))
    }

    @Test func weeklyPDFUsesPersonalReadingsInTheSelectedWeekAndUnit() throws {
        let week = SampleWeeklyReport().week
        let settings = UserSettings()
        let records = [
            GlucoseRecord(value: 32, timestamp: week.start.addingTimeInterval(-1)),
            GlucoseRecord(value: 5.2, timestamp: week.start, sceneTagId: MealContext.beforeBreakfast.rawValue),
            GlucoseRecord(value: 6.2, timestamp: week.start.addingTimeInterval(2 * 3600), sceneTagId: MealContext.afterBreakfast.rawValue),
            GlucoseRecord(value: 31, timestamp: week.end)
        ]
        for (unit, average) in [(GlucoseUnit.mmolL, "5.7"), (.mgdL, "103")] {
            let data = PDFExportService.generateWeeklyReport(records: records, medications: [], meals: [],
                                                             settings: settings, week: week, unit: unit)
            let text = try #require(PDFDocument(data: data)?.string)
            #expect(text.contains("\(TestDataFactory.expectedDecimal(average)) \(unit.rawValue)"))
            #expect(text.contains(String(format: String(localized: "weekly.coverage"), 2, 1)))
            #expect(!text.contains(String(localized: "weekly.sample.notice")))
        }
    }

    @Test func purchaseCancellationStaysDistinctFromPendingAndFailures() async throws {
        let cancelled = try await StoreManager.purchaseResult { .userCancelled }
        let cancelledError = try await StoreManager.purchaseResult { throw StoreKitError.userCancelled }
        let legacyError = try await StoreManager.purchaseResult { throw SKError(.paymentCancelled) }
        for result in [cancelled, cancelledError, legacyError] {
            guard case .userCancelled = result else {
                Issue.record("Cancellation must leave the purchase uncompleted.")
                return
            }
        }
        let pending = try await StoreManager.purchaseResult { .pending }
        guard case .pending = pending else {
            Issue.record("An approval request must remain pending.")
            return
        }
        await #expect(throws: URLError.self) {
            _ = try await StoreManager.purchaseResult { throw URLError(.notConnectedToInternet) }
        }
    }

    @Test func entitlementsKeepBasicHistoryFreeAndGatePersonalExport() {
        #expect(FeatureManager.canAccessFeature(.unlimitedRecords, isPremium: false))
        #expect(FeatureManager.dailyRecordLimit(isPremium: false) == nil)
        #expect(FeatureManager.historyDaysLimit(isPremium: false) == nil)
        for feature in [Feature.pdfExport, .csvExport, .advancedCharts, .iCloudSync] {
            #expect(!FeatureManager.canAccessFeature(feature, isPremium: false))
            #expect(FeatureManager.canAccessFeature(feature, isPremium: true))
        }
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }
}
