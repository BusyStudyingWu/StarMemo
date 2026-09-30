import AppKit

/// Display geometry only. The source string and its indices never change.
struct HorizontalRulePresentation {
    let font: NSFont
    let advance: CGFloat
    let count: Int
    var width: CGFloat { CGFloat(count) * advance }
    var text: String { String(repeating: "-", count: count) }

    init(availableWidth: CGFloat, fontSize: CGFloat) {
        font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        advance = ("-" as NSString).size(withAttributes: [.font: font]).width
        count = availableWidth.isFinite && advance > 0
            ? max(0, Int(floor(max(0, availableWidth) / advance)) - 1) : 0
    }
}
