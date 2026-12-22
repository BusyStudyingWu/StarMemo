import AppKit
import StarMemoCore

final class BookmarkButton: NSButton {
    static let size = CGSize(width: 28, height: 102)
    var palette = NoteColorPalette(appearance: .clear) {
        didSet { needsDisplay = true }
    }

    static func position(on screen: CGRect, near top: CGFloat, occupied: [CGRect]) -> CGPoint {
        let pitch = size.height + 6
        let rows = max(1, Int((screen.height + 6) / pitch))
        let first = screen.maxY - (screen.height - (CGFloat(rows) * pitch - 6)) / 2
        let order = (0..<rows).sorted { abs(first - CGFloat($0) * pitch - top) < abs(first - CGFloat($1) * pitch - top) }
        for column in 0...occupied.count {
            let x = screen.minX + CGFloat(column) * (size.width + 2)
            for row in order {
                let y = first - CGFloat(row) * pitch
                let rect = CGRect(x: x, y: y - size.height, width: size.width, height: size.height)
                if !occupied.contains(where: { $0.intersects(rect) }) { return CGPoint(x: x, y: y) }
            }
        }
        return CGPoint(x: screen.minX, y: first)
    }

    override var isFlipped: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        // Extend past the clipped left edge so only the free corners are round.
        let ribbon = NSBezierPath(roundedRect: bounds.insetBy(dx: -5, dy: 0).offsetBy(dx: -5, dy: 0),
                                  xRadius: 9, yRadius: 9)
        palette.surface.setFill()
        ribbon.fill()
        palette.ink.withAlphaComponent(0.16).setStroke()
        ribbon.stroke()
        if isHighlighted {
            palette.ink.withAlphaComponent(0.12).setFill()
            ribbon.fill()
        }
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: palette.ink, .paragraphStyle: style
        ]
        let label = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if label.range(of: #"[\p{Han}\p{Hiragana}\p{Katakana}\p{Hangul}]"#, options: .regularExpression) != nil {
            let letters = label.count > 6 ? String(label.prefix(5)) + "…" : label
            var y = bounds.midY + CGFloat(letters.count) * 7
            for letter in letters {
                let text = String(letter) as NSString
                let size = text.size(withAttributes: attributes)
                text.draw(at: CGPoint(x: (bounds.width - size.width) / 2, y: y - 7 - size.height / 2),
                          withAttributes: attributes)
                y -= 14
            }
        } else {
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            let transform = NSAffineTransform()
            transform.translateX(by: 0, yBy: bounds.height)
            transform.rotate(byDegrees: -90)
            transform.concat()
            let height = ceil((label as NSString).size(withAttributes: attributes).height)
            (label as NSString).draw(in: CGRect(x: 8, y: (bounds.width - height) / 2,
                                               width: bounds.height - 16, height: height), withAttributes: attributes)
        }
    }
}
