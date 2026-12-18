import Foundation

struct ReportWeek: Identifiable {
    let start: Date
    let end: Date
    let calendar: Calendar

    var id: Date { start }

    init?(containing date: Date, calendar: Calendar = .current) {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: date) else { return nil }
        start = interval.start
        end = interval.end
        self.calendar = calendar
    }

    static func recent(count: Int = 12, relativeTo date: Date, calendar: Calendar = .current) -> [Self] {
        (0..<count).compactMap { offset in
            guard let day = calendar.date(byAdding: .weekOfYear, value: -offset, to: date) else { return nil }
            return Self(containing: day, calendar: calendar)
        }
    }

    func contains(_ date: Date) -> Bool {
        start <= date && date < end
    }

    func dateLabel(locale: Locale = .current) -> String {
        let formatter = DateIntervalFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        let lastDay = calendar.date(byAdding: .day, value: -1, to: end) ?? start
        return formatter.string(from: start, to: lastDay)
    }

    var filenameDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: start)
    }
}

struct WeeklyReportReading: Equatable {
    let date: Date
    let mmolL: Double
    let sceneID: String
}

struct WeeklyReportSummary {
    struct Day: Identifiable {
        let date: Date
        let count: Int
        var id: Date { date }
    }

    struct MealPair {
        let before: WeeklyReportReading
        let after: WeeklyReportReading
        var change: Double { after.mmolL - before.mmolL }
    }

    let recordCount: Int
    let inRangeCount: Int
    let average: Double?
    let days: [Day]
    let pairs: [MealPair]

    var recordedDays: Int { days.filter { $0.count > 0 }.count }
    var inRangeFraction: Double? {
        guard recordCount > 0 else { return nil }
        return Double(inRangeCount) / Double(recordCount)
    }

    init(week: ReportWeek, readings: [WeeklyReportReading], range: (String) -> (low: Double, high: Double)) {
        let readings = readings.filter { week.contains($0.date) }
        recordCount = readings.count
        average = readings.isEmpty ? nil : readings.map(\.mmolL).reduce(0, +) / Double(readings.count)
        inRangeCount = readings.filter { reading in
            let limits = range(reading.sceneID)
            return reading.mmolL >= limits.low && reading.mmolL <= limits.high
        }.count

        let counts = Dictionary(grouping: readings) { week.calendar.startOfDay(for: $0.date) }
        days = (0..<7).compactMap { offset in
            guard let day = week.calendar.date(byAdding: .day, value: offset, to: week.start) else { return nil }
            return Day(date: day, count: counts[day]?.count ?? 0)
        }
        pairs = Self.mealPairs(readings, calendar: week.calendar)
    }

    private static func mealPairs(_ readings: [WeeklyReportReading], calendar: Calendar) -> [MealPair] {
        let beforeScene: [MealContext: MealContext] = [
            .afterBreakfast: .beforeBreakfast,
            .afterLunch: .beforeLunch,
            .afterDinner: .beforeDinner
        ]
        var available: [MealContext: [WeeklyReportReading]] = [:]
        var pairs: [MealPair] = []

        for reading in readings.sorted(by: { $0.date < $1.date }) {
            guard let scene = MealContext(rawValue: reading.sceneID) else { continue }
            if let before = beforeScene[scene] {
                guard let index = available[before]?.lastIndex(where: { earlier in
                    let elapsed = reading.date.timeIntervalSince(earlier.date)
                    return elapsed > 0 && elapsed <= 4 * 60 * 60 && calendar.isDate(earlier.date, inSameDayAs: reading.date)
                }), let earlier = available[before]?.remove(at: index) else { continue }
                pairs.append(MealPair(before: earlier, after: reading))
            } else if beforeScene.values.contains(scene) {
                available[scene, default: []].append(reading)
            }
        }
        return pairs
    }

    static func displayChange(_ mmolL: Double, unit: GlucoseUnit) -> String {
        let magnitude = GlucoseUnitConverter.displayString(mmolLValue: abs(mmolL), in: unit)
        guard magnitude != GlucoseUnitConverter.displayString(mmolLValue: 0, in: unit) else { return magnitude }
        return mmolL < 0 ? "−" + magnitude : "+" + magnitude
    }
}

/// This fixture cannot be inserted or synced. It only contains report values.
struct SampleWeeklyReport {
    static let beforeRange = (low: 4.0, high: 6.5)
    static let afterRange = (low: 4.0, high: 8.0)

    let week: ReportWeek
    let readings: [WeeklyReportReading]
    let summary: WeeklyReportSummary

    init(timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        // A fixed cross-year example, independent of today's date or the user's week settings.
        let anchor = calendar.date(from: DateComponents(year: 2025, month: 12, day: 29, hour: 12))!
        let week = ReportWeek(containing: anchor, calendar: calendar)!
        let entries: [(day: Int, hour: Int, minute: Int, value: Double, scene: MealContext)] = [
            (0, 7, 30, 5.6, .beforeBreakfast), (0, 9, 30, 7.6, .afterBreakfast),
            (1, 12, 10, 6.0, .beforeLunch),
            (2, 7, 35, 5.8, .beforeBreakfast), (2, 9, 35, 8.8, .afterBreakfast),
            (3, 13, 45, 7.9, .afterLunch),
            (4, 18, 0, 6.1, .beforeDinner), (4, 20, 0, 7.1, .afterDinner),
            (5, 7, 35, 5.5, .beforeBreakfast), (5, 9, 30, 7.4, .afterBreakfast),
            (6, 18, 15, 6.8, .beforeDinner), (6, 20, 15, 6.6, .afterDinner)
        ]
        let readings = entries.compactMap { entry -> WeeklyReportReading? in
            guard let day = calendar.date(byAdding: .day, value: entry.day, to: week.start),
                  let time = calendar.date(bySettingHour: entry.hour, minute: entry.minute, second: 0, of: day)
            else { return nil }
            return WeeklyReportReading(date: time, mmolL: entry.value, sceneID: entry.scene.rawValue)
        }
        self.week = week
        self.readings = readings
        self.summary = WeeklyReportSummary(week: week, readings: readings) { sceneID in
            MealContext(rawValue: sceneID)?.thresholdGroup == .postprandial ? Self.afterRange : Self.beforeRange
        }
    }
}
