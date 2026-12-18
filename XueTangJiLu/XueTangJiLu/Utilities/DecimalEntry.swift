import Foundation

/// Accept a decimal point or comma, never grouping. Reject ambiguous pasted
/// values rather than removing punctuation and changing the magnitude.
enum DecimalEntry {
    static var separator: String { Locale.current.decimalSeparator ?? "." }

    static func localized(_ text: String, separator: String = separator) -> String {
        text.replacingOccurrences(of: ".", with: separator)
            .replacingOccurrences(of: ",", with: separator)
    }

    static func value(_ text: String, places: Int = 1) -> Double? {
        let normalized = text.replacingOccurrences(of: separator, with: ".")
            .replacingOccurrences(of: ",", with: ".")
        let parts = normalized.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 1 || (places > 0 && parts.count == 2 && parts[1].count <= places),
              parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              let number = Double(normalized), number.isFinite else { return nil }
        return number
    }
}
