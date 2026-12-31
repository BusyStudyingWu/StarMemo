import AppKit
import StarMemoCore

final class BookmarkButton: NSButton {
    static let size = CGSize(width: 28, height: 102)
    var palette = NoteColorPalette(appearance: .clear) {
        didSet { needsDisplay = true }
    }

    var right = false { didSet { needsDisplay = true } }
    var onDrop: ((CGRect, CGSize) -> Void)?
    private var press: (point: CGPoint, frame: CGRect)?
    private var dragging = false

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        press = (window.convertPoint(toScreen: event.locationInWindow), window.frame)
        dragging = false
        highlight(true)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let press, let window else { return }
        let p = window.convertPoint(toScreen: event.locationInWindow)
        let dx = p.x - press.point.x, dy = p.y - press.point.y
        guard dragging || hypot(dx, dy) >= 4 else { return }
        dragging = true
        highlight(false)
        window.setFrameOrigin(CGPoint(x: press.frame.minX + dx, y: press.frame.minY + dy))
    }

    override func mouseUp(with event: NSEvent) {
        guard let press, let window else { return }
        let p = window.convertPoint(toScreen: event.locationInWindow)
        self.press = nil
        highlight(false)
        let delta = CGSize(width: p.x - press.point.x, height: p.y - press.point.y)
        if dragging || hypot(delta.width, delta.height) >= 4 {
            onDrop?(press.frame, delta)
        } else {
            sendAction(action, to: target)
        }
    }

    static func position(on screen: CGRect, near top: CGFloat, right: Bool, occupied: [CGRect]) -> CGPoint {
        let edge = right ? screen.maxX - size.width : screen.minX
        let low = screen.minY + size.height
        let target = min(max(top, low), screen.maxY)
        var candidates: [CGFloat] = [target, low, screen.maxY]
        for frame in occupied {
            candidates.append(frame.minY - 6)
            candidates.append(frame.maxY + size.height + 6)
        }
        candidates.removeAll { $0 < low || $0 > screen.maxY }
        candidates.sort { abs($0 - target) < abs($1 - target) }
        for column in 0...occupied.count {
            let x = edge + (right ? -1 : 1) * CGFloat(column) * (size.width + 2)
            for y in candidates {
                let rect = CGRect(x: x, y: y - size.height, width: size.width, height: size.height)
                if !occupied.contains(where: { $0.intersects(rect) }) { return CGPoint(x: x, y: y) }
            }
        }
        return CGPoint(x: edge, y: target)
    }

    override var isFlipped: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        // Extend past the clipped left edge so only the free corners are round.
        let ribbon = NSBezierPath(roundedRect: bounds.insetBy(dx: -5, dy: 0).offsetBy(dx: right ? 5 : -5, dy: 0),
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
