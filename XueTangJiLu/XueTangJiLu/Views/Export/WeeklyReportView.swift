import SwiftUI
import SwiftData
import CoreTransferable
import UniformTypeIdentifiers

struct WeeklyReportView: View {
    @Environment(SubscriptionManager.self) private var subscriptionManager

    var body: some View {
        Group {
            if FeatureManager.canAccessFeature(.pdfExport, isPremium: subscriptionManager.isPremiumUser) {
                PersonalWeeklyReportView()
            } else {
                WeeklyReportLockView()
            }
        }
        .navigationTitle("weekly.title")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color.pageBackground)
    }
}

private struct WeeklyReportLockView: View {
    @State private var showingPaywall = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppConstants.Spacing.md) {
                Label("weekly.personal.title", systemImage: "lock")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text("weekly.personal.locked")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                NavigationLink {
                    SampleWeeklyReportView()
                } label: {
                    Label("weekly.sample.open", systemImage: "doc.text.magnifyingglass")
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("weekly.sample.open")

                Button {
                    showingPaywall = true
                } label: {
                    Label("feature.button.unlock", systemImage: "crown")
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("weekly.upgrade")
            }
            .padding(AppConstants.Spacing.lg)
            .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: AppConstants.CornerRadius.card))
            .padding(AppConstants.Spacing.lg)
        }
        .sheet(isPresented: $showingPaywall) { PaywallView() }
    }
}

private struct PersonalWeeklyReportView: View {
    @Query(sort: \GlucoseRecord.timestamp, order: .reverse) private var records: [GlucoseRecord]
    @Query(sort: \MedicationRecord.timestamp, order: .reverse) private var medications: [MedicationRecord]
    @Query(sort: \MealRecord.timestamp, order: .reverse) private var meals: [MealRecord]
    @Query private var settingsArray: [UserSettings]

    @State private var referenceDate = Date.now
    @State private var selectedWeekIndex = 0
    @State private var pdfData: Data?

    private var settings: UserSettings { settingsArray.first ?? UserSettings() }
    private var weeks: [ReportWeek] { ReportWeek.recent(relativeTo: referenceDate) }
    private var selectedWeek: ReportWeek? { weeks.indices.contains(selectedWeekIndex) ? weeks[selectedWeekIndex] : nil }

    var body: some View {
        VStack(spacing: AppConstants.Spacing.lg) {
            if let week = selectedWeek {
                VStack(alignment: .leading, spacing: AppConstants.Spacing.sm) {
                    Text("weekly.select_week")
                        .font(.subheadline.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Picker(selection: $selectedWeekIndex) {
                        ForEach(Array(weeks.enumerated()), id: \.offset) { index, option in
                            Text(option.dateLabel()).tag(index)
                        }
                    } label: {
                        Text("weekly.week_label")
                    }
                    .pickerStyle(.menu)
                    .accessibilityIdentifier("weekly.picker")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppConstants.Spacing.lg)
                .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: AppConstants.CornerRadius.card))

                if let pdfData {
                    PDFKitView(data: pdfData)
                        .clipShape(RoundedRectangle(cornerRadius: AppConstants.CornerRadius.card))
                        .accessibilityIdentifier("weekly.personal.preview")

                    let pdf = PersonalWeeklyPDF(data: pdfData, basename: "\(String(localized: "weekly.filename_prefix"))_\(week.filenameDate)")
                    ShareLink(item: pdf, preview: SharePreview(pdf.basename, image: Image(systemName: "doc.text"))) {
                        Label("weekly.share_button", systemImage: "square.and.arrow.up")
                            .font(.body.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: AppConstants.Size.saveButtonHeight)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("weekly.personal.share")
                } else {
                    ProgressView("weekly.generating")
                        .frame(maxHeight: .infinity)
                }
            } else {
                ContentUnavailableView("weekly.unavailable", systemImage: "calendar.badge.exclamationmark")
            }
        }
        .padding(.horizontal, AppConstants.Spacing.lg)
        .padding(.bottom, AppConstants.Spacing.sm)
        .onAppear(perform: generatePDF)
        .onChange(of: selectedWeekIndex) { generatePDF() }
        .onChange(of: settings.preferredUnit) { generatePDF() }
    }

    private func generatePDF() {
        guard let selectedWeek else {
            pdfData = nil
            return
        }
        let settings = settings
        pdfData = PDFExportService.generateWeeklyReport(
            records: records,
            medications: medications,
            meals: meals,
            settings: settings,
            week: selectedWeek,
            unit: settings.preferredUnit
        )
    }
}

private struct PersonalWeeklyPDF: Transferable, Sendable {
    let data: Data
    let basename: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { $0.data }
            .suggestedFileName { "\($0.basename).pdf" }
    }
}

#Preview("Weekly report lock") {
    NavigationStack {
        WeeklyReportLockView()
            .navigationTitle("weekly.title")
    }
}
