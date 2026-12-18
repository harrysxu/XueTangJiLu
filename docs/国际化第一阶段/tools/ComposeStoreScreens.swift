import AppKit
import Foundation

struct StoreScreen {
    let category: String
    let headline: String
    let detail: String

    init(_ category: String, _ headline: String, _ detail: String) {
        self.category = category
        self.headline = headline
        self.detail = detail
    }
}

struct Edition {
    let locale: String
    let name: String
    let note: String
    let screens: [StoreScreen]
}

enum CompositionError: Error {
    case noScreenshot(String)
    case encoding(String)
    case wrongDimensions(String)
    case lineTooLong(String)
}

let sources = ["01-log", "02-sample", "03-pairs", "04-pdf"]
let editions = [
    Edition(locale: "zh-Hans", name: "控糖助手", note: "虚构示例数据  ·  mmol/L", screens: [
        .init("免费功能", "记下血糖，随时查历史", "按日期回顾每笔读数和餐前餐后标签"),
        .init("免费预览", "先看一份示例周报", "用一周虚构读数了解记录达标率"),
        .init("高级分析", "对照餐前餐后", "查看同一天配对的两次读数相差多少"),
        .init("高级导出", "带上血糖报告去就诊", "导出个人 PDF，和医生一起回顾")
    ]),
    Edition(locale: "zh-Hant", name: "控糖幫手", note: "虛構範例資料  ·  mg/dL", screens: [
        .init("免費功能", "記下血糖，隨時查歷史", "按日期回顧每筆讀數和餐前餐後標籤"),
        .init("免費預覽", "先看一份範例週報", "用一週的虛構讀數瞭解紀錄達標率"),
        .init("進階分析", "對照餐前餐後", "查看同一天配對的兩次讀數相差多少"),
        .init("進階匯出", "帶著血糖報告去就診", "匯出個人 PDF，和醫師一起回顧")
    ]),
    Edition(locale: "en", name: "Glucose Control Assistant", note: "Fictional readings  ·  mg/dL", screens: [
        .init("Free", "Your glucose diary", "Log readings and look back at any date."),
        .init("Free preview", "Explore a sample week", "See how many readings were in range."),
        .init("Premium", "Before and after meals", "Compare paired readings from the same day."),
        .init("Premium", "A PDF for your visit", "Review your readings with your clinician.")
    ]),
    Edition(locale: "ja", name: "血糖記録アシスタント", note: "架空の測定データ  ·  mg/dL", screens: [
        .init("無料", "毎日の血糖値を記録", "日付を選んで過去の記録を確認できます"),
        .init("無料プレビュー", "週間レポートの例を見る", "架空の測定値のうち何件が目標範囲内かを確認"),
        .init("プレミアム", "食前と食後を比較", "同じ日に測った血糖値の差を確認できます"),
        .init("プレミアム", "受診時に役立つPDF", "自分の記録を医師と一緒に振り返れます")
    ]),
    Edition(locale: "de", name: "Blutzucker-Assistent", note: "Fiktive Messwerte  ·  mg/dL", screens: [
        .init("Kostenlos", "Dein Blutzuckertagebuch", "Finde frühere Messwerte über das Datum."),
        .init("Kostenlose Vorschau", "Eine Beispielwoche", "Wie viele Messwerte lagen im Zielbereich?"),
        .init("Premium", "Vor und nach dem Essen", "Vergleiche zwei Messwerte vom selben Tag."),
        .init("Premium", "Dein Bericht als PDF", "Nimm deine Messwerte mit in die Praxis.")
    ]),
    Edition(locale: "es", name: "Asistente de glucosa", note: "Mediciones ficticias  ·  mg/dL", screens: [
        .init("Gratis", "Tu diario de glucosa", "Anota tus valores y búscalos por fecha."),
        .init("Vista previa gratuita", "Una semana de ejemplo", "¿Cuántos valores están dentro del rango?"),
        .init("Premium", "Antes y después de comer", "Compara dos mediciones del mismo día."),
        .init("Premium", "Un PDF para tu consulta", "Revisa tus mediciones con tu médico.")
    ])
]

let isPad = CommandLine.arguments.dropFirst(3).first == "--ipad"
// Alternate first screenshots are local proofs. Keep them out of release directories.
let firstVariant = CommandLine.arguments.dropFirst(3).first == "--first-variant"
let alternateCopy: [String: StoreScreen] = [
    "zh-Hans": .init("日常记录", "免费记血糖，按日期查历史", "记录不限条数，历史不限天数"),
    "zh-Hant": .init("日常紀錄", "免費記血糖，按日期查紀錄", "紀錄不限筆數，隨時回顧過去的讀數"),
    "en": .init("Daily log", "Log blood sugar for free", "Find past readings by date.")
]
let medium = firstVariant || CommandLine.arguments.dropFirst(3).first == "--medium"
let pixelWidth = isPad ? 2064 : 1320
let pixelHeight = isPad ? 2752 : 2868

func color(_ red: Double, _ green: Double, _ blue: Double) -> NSColor {
    NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
}

func compose(_ source: URL, edition: Edition, screen: StoreScreen, order: Int) throws -> Data {
    guard let image = NSImage(contentsOf: source) else { throw CompositionError.noScreenshot(source.path) }
    guard let input = image.representations.first, input.pixelsWide == pixelWidth, input.pixelsHigh == pixelHeight else {
        throw CompositionError.wrongDimensions(source.path)
    }
    let exportWidth = medium ? 1206 : pixelWidth
    let exportHeight = medium ? 2622 : pixelHeight
    guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
          let canvas = CGContext(data: nil, width: exportWidth, height: exportHeight, bitsPerComponent: 8,
                                 bytesPerRow: 0, space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { throw CompositionError.encoding(source.path) }

    let context = NSGraphicsContext(cgContext: canvas, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    defer { NSGraphicsContext.restoreGraphicsState() }

    let paper = [color(0.970, 0.978, 0.984), color(0.944, 0.966, 0.990), color(0.945, 0.973, 0.966), color(0.970, 0.966, 0.980)][order]
    let accent = [color(0.285, 0.248, 0.700), color(0.140, 0.316, 0.585), color(0.088, 0.400, 0.365), color(0.345, 0.257, 0.560)][order]
    let ink = color(0.079, 0.115, 0.167)
    let muted = color(0.260, 0.311, 0.378)
    let edge = color(0.815, 0.837, 0.870)
    func text(_ value: String, x: CGFloat, top: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) throws {
        for pointSize in stride(from: size, through: size * 0.76, by: -1) {
            let suffix = weight == .semibold ? "Semibold" : "Regular"
            let face: String
            switch edition.locale {
            case "zh-Hant": face = "PingFangTC-\(suffix)"
            case "zh-Hans": face = "PingFangSC-\(suffix)"
            case "ja": face = weight == .semibold ? "HiraginoSans-W6" : "HiraginoSans-W3"
            default: face = ""
            }
            let font = NSFont(name: face, size: pointSize) ?? .systemFont(ofSize: pointSize, weight: weight)
            let run = NSAttributedString(string: value, attributes: [.font: font, .foregroundColor: color])
            let line = run.size()
            guard x + line.width <= CGFloat(pixelWidth) - 90 else { continue }
            run.draw(at: NSPoint(x: x, y: CGFloat(pixelHeight) - top - line.height))
            return
        }
        throw CompositionError.lineTooLong(value)
    }

    paper.setFill()
    NSRect(x: 0, y: 0, width: exportWidth, height: exportHeight).fill()
    if medium {
        // Fit the full phone capture proportionally, padding with the existing paper color.
        let scale = CGFloat(exportWidth) / CGFloat(pixelWidth)
        canvas.translateBy(x: 0, y: (CGFloat(exportHeight) - CGFloat(pixelHeight) * scale) / 2)
        canvas.scaleBy(x: scale, y: scale)
    }
    accent.setFill()
    let inset: CGFloat = isPad ? 216 : 90
    NSRect(x: inset, y: CGFloat(pixelHeight) - 167, width: 70, height: 6).fill()
    try text(edition.name, x: inset, top: 78, size: isPad ? 48 : 41, weight: .semibold, color: ink)
    try text(String(format: "%02d  ·  %@", order + 1, screen.category),
             x: inset, top: 202, size: isPad ? 52 : 42, weight: .semibold, color: accent)
    try text(screen.headline, x: inset, top: isPad ? 280 : 273, size: isPad ? 118 : 86, weight: .semibold, color: ink)
    try text(screen.detail, x: inset, top: isPad ? 449 : 395, size: isPad ? 62 : 47, weight: .regular, color: muted)

    let width: CGFloat = isPad ? 1536 : 1026
    let height = width * CGFloat(pixelHeight) / CGFloat(pixelWidth)
    let frame = NSRect(x: (CGFloat(pixelWidth) - width) / 2, y: 122, width: width, height: height)
    // The iPad system bar shows the simulator's language even for localized launches.
    // Trim only that strip from the visible frame. Keep the app at its native aspect ratio.
    let systemBar: CGFloat = isPad ? 48 * width / CGFloat(pixelWidth) : 0
    let visibleFrame = NSRect(x: frame.minX, y: frame.minY, width: width, height: height - systemBar)
    let clip = NSBezierPath(roundedRect: visibleFrame, xRadius: 55, yRadius: 55)
    NSGraphicsContext.saveGraphicsState()
    clip.addClip()
    image.draw(in: frame, from: .zero, operation: .copy, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
    edge.setStroke()
    clip.lineWidth = 3
    clip.stroke()

    try text(edition.note,
             x: frame.minX, top: CGFloat(pixelHeight) - 88, size: isPad ? 38 : 32, weight: .regular, color: muted)
    guard let drawn = canvas.makeImage(),
          let png = NSBitmapImageRep(cgImage: drawn).representation(using: .png, properties: [:])
    else { throw CompositionError.encoding(source.path) }
    return png
}

guard CommandLine.arguments.count == 3 || (CommandLine.arguments.count == 4 && (isPad || medium)) else {
    print("Usage: swift ComposeStoreScreens.swift <captures> <output directory> [--ipad|--medium|--first-variant]")
    exit(64)
}
let input = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let output = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
do {
    for edition in editions {
        let screens = firstVariant ? alternateCopy[edition.locale].map { [$0] } ?? [] : edition.screens
        guard !screens.isEmpty else { continue }
        let base = firstVariant ? output.appendingPathComponent("首图备选", isDirectory: true) : output
        let destination = base.appendingPathComponent(edition.locale, isDirectory: true)
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        for (index, screen) in screens.enumerated() {
            try autoreleasepool {
                let filename = sources[index] + ".png"
                let source = input.appendingPathComponent("store-\(edition.locale)-\(filename)")
                let png = try compose(source, edition: edition, screen: screen, order: index)
                try png.write(to: destination.appendingPathComponent(filename), options: .atomic)
            }
        }
        print(edition.locale, screens.count)
    }
} catch {
    print(error)
    exit(1)
}
