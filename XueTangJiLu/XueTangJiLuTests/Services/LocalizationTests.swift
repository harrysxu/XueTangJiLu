import Foundation
import PDFKit
import Testing
@testable import XueTangJiLu

@MainActor
struct LocalizationTests {
    let languages = ["zh-Hans", "zh-Hant", "en", "ja", "de", "es"]

    @Test func testHostLanguageAndRegion() throws {
        let active = try #require(Bundle.main.preferredLocalizations.first)
        let region = Locale.current.region?.identifier ?? ""
        if let requested = ProcessInfo.processInfo.environment["XTJL_EXPECT_LANGUAGE"] {
            #expect(active == requested)
            #expect(region == ProcessInfo.processInfo.environment["XTJL_EXPECT_REGION"])
            #expect(GlucoseUnit.systemDefault == (region == "CN" ? .mmolL : .mgdL))
            #expect(Locale.current.decimalSeparator == (["DE", "ES"].contains(region) ? "," : "."))
            print("L10N-CHECK \(active) \(region)")
        }
        for group in ThresholdGroup.allCases {
            #expect(TagFilter.group(group).localizedDisplayName() == group.localizedDisplayName)
        }
        #expect(TagFilter.tag("breakfast_before").localizedDisplayName() == String(localized: "meal.before_breakfast"))
    }

    @Test func regionalDefaultsAndSavedPreference() {
        for id in ["zh-Hant-TW", "de-DE", "ja-JP", "es-ES", "es-MX", "en-US", "en-AT", "en-IN", "es-CO", "en-IL"] {
            #expect(GlucoseUnit.suggested(for: Locale(identifier: id)) == .mgdL, "\(id)")
        }
        for id in ["zh-Hans-CN", "zh-Hant-HK", "en-GB", "de-CH", "en-CA", "en-AU"] {
            #expect(GlucoseUnit.suggested(for: Locale(identifier: id)) == .mmolL, "\(id)")
        }
        let settings = UserSettings()
        settings.preferredUnit = .mmolL
        _ = GlucoseUnit.suggested(for: Locale(identifier: "zh-TW"))
        settings.initializeLocalizedDefaultTagsIfNeeded()
        #expect(settings.preferredUnit == .mmolL)
        settings.preferredUnit = .mgdL
        _ = SampleWeeklyReport()
        #expect(settings.preferredUnit == .mgdL)
    }

    @Test func recordingDaysCountLocalDatesAndStopAtGaps() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 1)))
        // Two readings today, one on Dec 31 and one on Dec 29. Dec 30 is missing.
        let records = [0, -1, -2, -72].map { offset in
            GlucoseRecord(value: 5.6, timestamp: now.addingTimeInterval(TimeInterval(offset * 3600)))
        }
        let days = GlucoseCalculator.recordingDays(records: records, asOf: now, calendar: calendar)
        #expect(days.total == 3)
        #expect(days.streak == 2)
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: now))
        let gap = GlucoseCalculator.recordingDays(records: records, asOf: tomorrow, calendar: calendar)
        #expect(gap.total == 3)
        #expect(gap.streak == 0)
        let empty = GlucoseCalculator.recordingDays(records: [], asOf: now, calendar: calendar)
        #expect(empty.total == 0 && empty.streak == 0)
    }

    @Test func riseAtThresholdDoesNotRoundIntoHighlight() {
        #expect(!GlucoseCalculator.exceedsMealRiseThreshold(8.8 - 5.8))
        #expect(!GlucoseCalculator.exceedsMealRiseThreshold(GlucoseUnitConverter.toMmolL(54)))
        #expect(GlucoseCalculator.exceedsMealRiseThreshold(GlucoseUnitConverter.toMmolL(55)))
        #expect(GlucoseCalculator.exceedsMealRiseThreshold(8.9 - 5.8))
    }

    @Test func localeAndDecimalEntry() {
        for id in ["de_DE", "es_ES"] {
            let locale = Locale(identifier: id)
            #expect(GlucoseUnitConverter.displayString(mmolLValue: 5.6, in: .mmolL, locale: locale) == "5,6")
            #expect(GlucoseUnitConverter.displayString(mmolLValue: 5.6, in: .mgdL, locale: locale) == "101")
        }
        #expect(GlucoseUnitConverter.displayValue(mmolLValue: 5.6, in: .mmolL) == 5.6)
        #expect(GlucoseUnitConverter.displayValue(mmolLValue: 5.6, in: .mgdL) == GlucoseUnitConverter.toMgDL(5.6))
        #expect(DecimalEntry.localized("5.6", separator: ",") == "5,6")
        #expect(DecimalEntry.localized("5,6", separator: ".") == "5.6")
        for raw in ["5.6", "5,6"] {
            let glucose = GlucoseViewModel()
            glucose.validateInput(raw, unit: .mmolL)
            #expect(glucose.normalizedValue(unit: .mmolL) == 5.6)
            #expect(!glucose.isSaveEnabled(unit: .mgdL))
            let medication = MedicationViewModel()
            medication.validateDosageInput(raw)
            #expect(medication.dosageValue == 5.6)
        }
        for invalid in ["5,6.2", "5.6,7", "1,000", "56,0", "2,5 mg", "2e2", "-5", "."] {
            #expect(DecimalEntry.value(invalid, places: 0) == nil)
        }
        #expect(DecimalEntry.value("5,6.2") == nil)
        #expect(DecimalEntry.value("5,67") == nil)
    }

    @Test func allLocalizedMetricsAndPermissions() throws {
        for language in languages {
            let folder = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
            let bundle = try #require(Bundle(path: folder))
            for type in MetricType.allCases {
                let fields = ["title", "brief", "meaning", "use"] + (type == .glucoseDistribution ? [] : ["formula"])
                for field in fields {
                    let key = "metric.\(type.rawValue).\(field)"
                    let text = bundle.localizedString(forKey: key, value: nil, table: nil)
                    #expect(!text.isEmpty && text != key, "\(language): \(key)")
                }
            }
            for key in ["CFBundleDisplayName", "NSCameraUsageDescription", "NSHealthUpdateUsageDescription", "NSHealthShareUsageDescription"] {
                let text = bundle.localizedString(forKey: key, value: nil, table: "InfoPlist")
                #expect(!text.isEmpty && text != key, "\(language): \(key)")
            }
        }
        for type in MetricType.allCases {
            let explanation = try #require(MetricExplanationLibrary.explanation(for: type))
            #expect(!explanation.title.hasPrefix("metric."))
            #expect((explanation.formula == nil) == (type == .glucoseDistribution))
        }
    }

    @Test func readingLegacyTagNamesDoesNotMutateStorage() throws {
        let settings = UserSettings()
        let id = MealContext.beforeBreakfast.rawValue
        var original = SceneTag.fromMealContext(.beforeBreakfast, label: "Vor dem Frühstück", sortOrder: 1)
        var custom = SceneTag.fromMealContext(.beforeDinner, label: "Familienessen", sortOrder: 2)
        custom.isBuiltIn = false
        settings.sceneTags = [original, custom]
        var notes = AnnotationTag.localizedDefaults()
        notes[0].label = "Tras el ejercicio"
        notes[1].label = "My own stress tag"
        settings.annotationTags = notes
        let archived = settings.sceneTagsData
        let noteData = settings.annotationTagsData
        #expect(settings.displayName(for: id) == MealContext.beforeBreakfast.localizedDisplayName)
        #expect(settings.sceneTags.last?.label == "Familienessen")
        #expect(settings.annotationTags[0].label == String(localized: "note.exercise"))
        #expect(settings.annotationTags[1].label == "My own stress tag")
        #expect(settings.sceneTagsData == archived)
        #expect(settings.annotationTagsData == noteData)
        original.usesCustomLabel = true
        settings.sceneTags = [original]
        #expect(settings.displayName(for: id) == "Vor dem Frühstück")
    }

    @Test func csvColumnsEscapingAndConvertedThresholds() throws {
        let settings = UserSettings()
        let tag = MealContext.beforeBreakfast.rawValue
        settings.setThreshold(for: tag, low: 4.0, high: 6.5)
        let glucose = GlucoseRecord(value: 5.6, sceneTagId: tag)
        let medicine = MedicationRecord(name: "Demo", dosage: 1.5)
        let meal = MealRecord(mealDescription: "Rice")
        let csv = PDFExportService.generateCSV(records: [glucose], unit: .mgdL, settings: settings, medications: [medicine], meals: [meal])
        let rows = csv.split(separator: "\n").map { $0.split(separator: ",", omittingEmptySubsequences: false).map(String.init) }
        #expect(rows.count == 4)
        try #require(rows.allSatisfy { $0.count == 14 })
        #expect(rows.contains { $0[3] == "101" && $0[4] == "mg/dL" && $0[6] == "72-117" })
        #expect(rows.contains { $0[9] == "Demo" && $0[10].hasPrefix("1.5 ") })
        #expect(rows.contains { $0[11] == "Rice" && $0[12] == meal.carbLevel.localizedDisplayName })
        glucose.note = "eins, \"dos\"\n三"
        let escaped = PDFExportService.generateCSV(records: [glucose], unit: .mmolL, settings: settings)
        #expect(escaped.contains(",5.6,mmol/L,"))
        #expect(escaped.contains("\"eins, \"\"dos\"\"\n三\""))
    }

    @Test func monthlyPDFConvertsRangesChangesAndLabels() throws {
        let settings = UserSettings()
        let day = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 7)))
        let id = MealContext.beforeBreakfast.rawValue
        settings.setThreshold(for: id, low: 4, high: 6.5)
        let records = [GlucoseRecord(value: 5.6, timestamp: day, sceneTagId: id),
                       GlucoseRecord(value: 7.6, timestamp: day.addingTimeInterval(7200), sceneTagId: MealContext.afterBreakfast.rawValue)]
        for (unit, range, change) in [(GlucoseUnit.mgdL, "72-117 mg/dL", "+36"), (.mmolL, "4.0-6.5 mmol/L", "+2.0")] {
            let data = PDFExportService.generateMonthlyReport(records: records, medications: [], settings: settings, month: day, unit: unit)
            let text = try #require(PDFDocument(data: data)?.string)
            #expect(text.contains(String(localized: "weekly.medication_days")))
            #expect(text.contains(DecimalEntry.localized(range)))
            #expect(text.contains(DecimalEntry.localized(change)))
            #expect(!text.contains("%d"))
        }
    }
}

extension LocalizationTests {
    @Test func localizedInsulinDoseAndCSV() throws {
        let singular = String(localized: "med.unit_insulin_one")
        let plural = String(localized: "med.unit_insulin")
        for type in [MedicationType.rapidInsulin, .longInsulin, .mixedInsulin] {
            let record = MedicationRecord(medicationType: type, dosage: 1)
            #expect(record.displayDosage == "1 \(singular)")
            record.dosage = 1.5
            #expect(record.displayDosage == "\(TestDataFactory.expectedDecimal("1.5")) \(plural)")
            let csv = PDFExportService.generateCSV(records: [], unit: .mgdL, settings: UserSettings(), medications: [record])
            #expect(csv.contains(",1.5 \(plural),"))
            #expect(csv.contains(type.localizedDisplayName))
        }
        #expect(MedicationType.oralMedicine.unitLabel(for: 1) == "mg")
    }

    @Test func pdfEstimatesUseRecordedMeasurements() throws {
        let records = [GlucoseRecord(value: 3), GlucoseRecord(value: 6), GlucoseRecord(value: 9), GlucoseRecord(value: 12)]
        let data = PDFExportService.generateReport(records: records, dateRange: "2026-01", unit: .mgdL)
        let report = try #require(PDFDocument(data: data)?.string).filter { !$0.isWhitespace }
        for (key, value) in [("pdf.tir", 50.0), ("pdf.tar", 25.0), ("pdf.tbr", 25.0),
                             ("pdf.estimated_a1c", 6.3), ("pdf.cv", 51.6)] {
            let line = String(format: NSLocalizedString(key, comment: ""), locale: .current, value)
            #expect(report.contains(line.filter { !$0.isWhitespace }), "Missing \(line) in \(report.prefix(250))")
        }
    }

    @Test func measurementAndEstimateTerms() throws {
        for (language, rapid, duration, singular) in [
            ("ja", "超速効型インスリン", "時間", "単位"),
            ("de", "Schnell wirkendes Insulin", "Wie lange", "Einheit"),
            ("es", "Insulina de acción rápida", "cuánto tiempo", "unidad")
        ] {
            let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
            let bundle = try #require(Bundle(path: path))
            func localized(_ key: String) -> String { bundle.localizedString(forKey: key, value: nil, table: nil) }
            #expect(localized("med.rapid_insulin") == rapid)
            #expect(localized("med.unit_insulin_one") == singular)
            #expect(localized("metric.time_in_range.meaning").contains(duration))
            #expect(localized("metric.estimated_a1c.meaning").contains("GMI"))
            for key in ["statistics.eA1C", "metric.estimated_a1c.title", "pdf.estimated_a1c"] {
                #expect(localized(key).contains("HbA1c"))
            }
            for key in ["statistics.tir", "metric.time_in_range.title", "pdf.tir", "weekly.sample.method", "pdf.tar", "pdf.tbr"] {
                for acronym in ["TIR", "TAR", "TBR"] { #expect(!localized(key).contains(acronym)) }
            }
            #expect(localized("weekly.pairing.method").contains("4"))
            #expect(localized("metric.meal_pair.formula").contains("4"))
        }
    }
}
