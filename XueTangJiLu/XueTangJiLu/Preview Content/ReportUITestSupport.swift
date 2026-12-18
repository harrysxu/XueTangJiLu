#if DEBUG && targetEnvironment(simulator)
import Foundation
import SwiftData

/// Test launches have their own in-memory store with no CloudKit configuration.
enum ReportUITestSupport {
    private static var arguments: [String] { ProcessInfo.processInfo.arguments }
    static var isEnabled: Bool { arguments.contains("--report-ui-isolated") }

    static func prepare(_ context: ModelContext) {
        let settings = UserSettings()
        settings.hasCompletedOnboarding = !arguments.contains("--report-ui-onboarding")
        settings.preferredUnit = arguments.contains("--report-ui-regional") ? .systemDefault : .mmolL
        if arguments.contains("--report-ui-professional") {
            settings.displayMode = .professional
        }
        context.insert(settings)
        guard arguments.contains("--report-ui-fixture") else { return }

        // The same fictitious readings are used for all store localizations.
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let entries: [(day: Int, hour: Int, scene: MealContext, value: Double)] = [
            (1, 7, .beforeBreakfast, 5.6), (1, 9, .afterBreakfast, 7.6),
            (1, 18, .beforeDinner, 6.1), (1, 20, .afterDinner, 7.1),
            (2, 7, .beforeBreakfast, 5.8), (2, 9, .afterBreakfast, 8.8),
            (3, 7, .beforeBreakfast, 5.5), (3, 9, .afterBreakfast, 7.4),
            (4, 18, .beforeDinner, 6.8), (4, 20, .afterDinner, 6.6)
        ]
        for entry in entries {
            guard let date = calendar.date(byAdding: .day, value: -entry.day, to: today),
                  let time = calendar.date(bySettingHour: entry.hour, minute: 30, second: 0, of: date)
            else { continue }
            context.insert(GlucoseRecord(value: entry.value, timestamp: time, sceneTagId: entry.scene.rawValue))
        }
        context.insert(GlucoseRecord(value: 5.9, timestamp: .now, sceneTagId: MealContext.fasting.rawValue))
    }
}
#endif
