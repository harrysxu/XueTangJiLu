import SwiftUI

/// PDF and CSV share four equal-width segments. Use a menu when even one
/// translated label would be truncated, or at accessibility text sizes.
struct ExportRecordTypePicker: View {
    let title: String
    @Binding var selection: ExportRecordType
    @Environment(\.dynamicTypeSize) private var textSize

    private var segmentedWidth: CGFloat {
        let labels = ExportRecordType.allCases.map { type in
            (type.localizedName as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 13, weight: .medium)]).width
        }
        return (ceil(labels.max() ?? 0) + 12) * CGFloat(labels.count)
    }

    private var picker: some View {
        Picker(title, selection: $selection) {
            ForEach(ExportRecordType.allCases) { type in
                Text(type.localizedName).tag(type)
            }
        }
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if !textSize.isAccessibilitySize {
                picker.pickerStyle(.segmented).frame(minWidth: segmentedWidth)
            }
            picker.pickerStyle(.menu)
                .accessibilityIdentifier("export.recordType.menu")
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
