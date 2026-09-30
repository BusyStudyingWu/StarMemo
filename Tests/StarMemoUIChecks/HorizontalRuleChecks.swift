import AppKit
import StarMemoCore
import StarMemoUI
import StarMemoTestSupport

@MainActor
private func ruleEditor(_ view: NSView) -> NSTextView? {
    (view as? NSTextView) ?? view.subviews.lazy.compactMap { ruleEditor($0) }.first
}

let horizontalRuleChecks: [Check] = [
    Check("horizontal rule adaptive editing spans width without changing source") {
        for (count, fontSize) in [3, 60, 300].flatMap({ count in [CGFloat(12), 18, 28].map { (count, $0) } }) {
            let source = String(repeating: "-", count: count) + "\n\n正文"
            let document = MarkdownDocument(text: source)
            let controller = NoteWindowController(document: document,
                preferences: NoteWindowPreferences(frame: CGRect(x: 150, y: 150, width: 300, height: 250), appearance: .clear, opacity: 1, isPinned: false),
                fontSize: fontSize, onCloseRequest: { _ in }, onRename: { _, _ in }, onPreferencesChange: { _, _ in }, onActivate: { _ in })
            defer { controller.closeImmediately() }
            controller.showWindow(nil)
            try await Task.sleep(for: .milliseconds(180))
            let editor = try require(ruleEditor(try require(controller.window?.contentView)))
            let rect = editor.firstRect(forCharacterRange: NSRange(location: 1, length: 0), actualRange: nil)
            let point = try require(controller.window).convertPoint(fromScreen: CGPoint(x: rect.midX, y: rect.midY))
            _ = controller.markdownFocusCoordinator.handleMouseDown(windowPoint: point)
            editor.setSelectedRange(NSRange(location: 1, length: 0))
            for width: CGFloat in [300, 560, 300] {
                controller.window?.setContentSize(NSSize(width: width, height: 250))
                try await Task.sleep(for: .milliseconds(180))
                let container = try require(editor.textContainer)
                let available = container.size.width - 2 * container.lineFragmentPadding
                let first = editor.firstRect(forCharacterRange: NSRange(location: 0, length: 0), actualRange: nil)
                let end = editor.firstRect(forCharacterRange: NSRange(location: count, length: 0), actualRange: nil)
                let span = end.minX - first.minX
                try expect(span > available - 35 && span < available,
                    "Adaptive caret span must fit row: source=\(count), width=\(width), span=\(span), available=\(available)")
                let middle = editor.firstRect(forCharacterRange: NSRange(location: count / 2, length: 0), actualRange: nil)
                try expect(middle.minX > first.minX && middle.minX < end.minX)
                let window = try require(controller.window)
                for fraction: CGFloat in [0, 0.5, 1] {
                    let screenPoint = CGPoint(x: first.minX + span * fraction, y: first.midY)
                    let local = editor.convert(window.convertPoint(fromScreen: screenPoint), from: nil)
                    let index = editor.characterIndexForInsertion(at: local)
                    try expect(abs(CGFloat(index) - CGFloat(count) * fraction) <= max(1, CGFloat(count) * 0.06),
                        "Hit testing must match source: count=\(count), fraction=\(fraction), index=\(index)")
                }
                try expect(editor.string == source && document.text == source)
                try expect(editor.undoManager?.canUndo != true, "Resizing must not create undo edits")
                let content = try require(window.contentView)
                let bitmap = try require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
                content.cacheDisplay(in: content.bounds, to: bitmap)
                let scale = CGFloat(bitmap.pixelsWide) / content.bounds.width
                var rightmost = 0
                let lineRect = content.convert(window.convertFromScreen(first), from: nil)
                for y in max(0, Int(lineRect.minY * scale))..<min(bitmap.pixelsHigh, Int(lineRect.maxY * scale)) {
                    for x in 0..<bitmap.pixelsWide {
                        if let pixel = bitmap.colorAt(x: x, y: y), pixel.redComponent < 0.8 { rightmost = max(rightmost, x) }
                    }
                }
                let dashFont = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
                let advance = ("-" as NSString).size(withAttributes: [.font: dashFont]).width
                let expectedWidth = max(0, floor(available / advance) - 1) * advance
                let textOrigin = content.convert(editor.textContainerOrigin, from: editor).x + container.lineFragmentPadding
                try expect(abs(CGFloat(rightmost) / scale - textOrigin - expectedWidth) < 4,
                    "Rendered hyphens must end one dash short of content edge")
                let output = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                    .appendingPathComponent(".build/verification/hr-adaptive-\(count)-\(Int(width))-\(Int(fontSize)).png")
                try require(bitmap.representation(using: .png, properties: [:])).write(to: output)
            }
            editor.setSelectedRange(NSRange(location: 0, length: count))
            let pasteboard = NSPasteboard.withUniqueName()
            defer { pasteboard.releaseGlobally() }
            let plainType = try require(editor.writablePasteboardTypes.first { $0 == .string || $0.rawValue == "NSStringPboardType" })
            try expect(editor.writeSelection(to: pasteboard, types: [plainType]), "Native selection copy must succeed")
            try expect(pasteboard.string(forType: plainType) == String(repeating: "-", count: count), "Copy must use original Markdown")
            editor.insertText("正文替换", replacementRange: editor.selectedRange())
            try await Task.sleep(for: .milliseconds(100))
            try expect(document.text == "正文替换\n\n正文", "Selection replacement must affect only the rule: \(document.text)")
            try require(editor.undoManager).undo()
            try await Task.sleep(for: .milliseconds(100))
            try expect(document.text == source, "Undo must restore source, not display hyphens")
        }
    },
    Check("horizontal rule repeated editing preserves source and restores normal paragraph wrapping") {
        let source = String(repeating: "-", count: 300) + "\n\n正文"
        let document = MarkdownDocument(text: source)
        let controller = NoteWindowController(document: document,
            preferences: NoteWindowPreferences(frame: CGRect(x: 150, y: 150, width: 300, height: 250), appearance: .clear, opacity: 1, isPinned: false),
            fontSize: 28, onCloseRequest: { _ in }, onRename: { _, _ in }, onPreferencesChange: { _, _ in }, onActivate: { _ in })
        defer { controller.closeImmediately() }
        controller.showWindow(nil)
        try await Task.sleep(for: .milliseconds(180))
        let editor = try require(ruleEditor(try require(controller.window?.contentView)))
        let storage = try require(editor.textStorage)
        let key = NSAttributedString.Key("HorizontalRuleColor")
        let rect = editor.firstRect(forCharacterRange: NSRange(location: 0, length: 0), actualRange: nil)
        let point = try require(controller.window).convertPoint(fromScreen: CGPoint(x: rect.midX, y: rect.midY))
        _ = controller.markdownFocusCoordinator.handleMouseDown(windowPoint: point)
        for _ in 0..<3 {
            editor.setSelectedRange(NSRange(location: 1, length: 0))
            try await Task.sleep(for: .milliseconds(100))
            let paragraph = try require(storage.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)
            try expect(paragraph.lineBreakMode == .byClipping, "Active long rule must not wrap into many rows")
            try expect(storage.attribute(key, at: 0, effectiveRange: nil) == nil)
            editor.setSelectedRange(NSRange(location: 302, length: 0))
            try await Task.sleep(for: .milliseconds(100))
            try expect(storage.attribute(key, at: 0, effectiveRange: nil) != nil)
            try expect(editor.string == source && document.text == source)
        }
        editor.insertText("普通正文", replacementRange: NSRange(location: 0, length: 300))
        try await Task.sleep(for: .milliseconds(150))
        let paragraph = try require(storage.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)
        try expect(paragraph.lineBreakMode == .byWordWrapping, "Replacing a rule must restore normal wrapping")
        try expect(storage.attribute(key, at: 0, effectiveRange: nil) == nil)
        try require(editor.undoManager).undo()
        try await Task.sleep(for: .milliseconds(150))
        try expect(document.text == source, "Undo must restore the entire original rule")
    },
    Check("horizontal rule long source stays within two editing rows") {
        let source = String(repeating: "-", count: 300) + "\n\n正文"
        let document = MarkdownDocument(text: source)
        let controller = NoteWindowController(document: document,
            preferences: NoteWindowPreferences(frame: CGRect(x: 150, y: 150, width: 300, height: 250), appearance: .clear, opacity: 1, isPinned: false),
            fontSize: 18, onCloseRequest: { _ in }, onRename: { _, _ in }, onPreferencesChange: { _, _ in }, onActivate: { _ in })
        defer { controller.closeImmediately() }
        controller.showWindow(nil)
        try await Task.sleep(for: .milliseconds(180))
        let editor = try require(ruleEditor(try require(controller.window?.contentView)))
        let rect = editor.firstRect(forCharacterRange: NSRange(location: 1, length: 0), actualRange: nil)
        let point = try require(controller.window).convertPoint(fromScreen: CGPoint(x: rect.midX, y: rect.midY))
        _ = controller.markdownFocusCoordinator.handleMouseDown(windowPoint: point)
        for width: CGFloat in [300, 560] {
            controller.window?.setContentSize(NSSize(width: width, height: 250))
            editor.setSelectedRange(NSRange(location: 1, length: 0))
            try await Task.sleep(for: .milliseconds(180))
            let storage = try require(editor.textStorage)
            try expect(storage.attribute(NSAttributedString.Key("HorizontalRuleColor"), at: 0, effectiveRange: nil) == nil)
            let first = editor.firstRect(forCharacterRange: NSRange(location: 0, length: 1), actualRange: nil)
            let body = editor.firstRect(forCharacterRange: NSRange(location: 302, length: 1), actualRange: nil)
            try expect(abs(first.midY - body.midY) < 100, "Editing long rule expanded beyond two rows")
            try expect(editor.string == source && document.text == source, "Editing must preserve original Markdown")
        }
        editor.insertText("-", replacementRange: NSRange(location: 299, length: 0))
        try await Task.sleep(for: .milliseconds(100))
        try expect(document.text == String(repeating: "-", count: 301) + "\n\n正文")
        try require(editor.undoManager).undo()
        try await Task.sleep(for: .milliseconds(100))
        try expect(document.text == source)
        editor.setSelectedRange(NSRange(location: 302, length: 0))
        try await Task.sleep(for: .milliseconds(180))
        let restoredStorage = try require(editor.textStorage)
        try expect(restoredStorage.attribute(NSAttributedString.Key("HorizontalRuleColor"), at: 0, effectiveRange: nil) != nil)
    },
    Check("horizontal rule reveals editable source and leaves fenced code unchanged") {
        let source = "---\n\n正文\n\n```\n---\n```"
        let document = MarkdownDocument(text: source)
        let controller = NoteWindowController(document: document,
            preferences: NoteWindowCoordinator.fallbackPreferences, fontSize: 18,
            onCloseRequest: { _ in }, onRename: { _, _ in }, onPreferencesChange: { _, _ in }, onActivate: { _ in })
        defer { controller.closeImmediately() }
        controller.showWindow(nil)
        try await Task.sleep(for: .milliseconds(180))
        let editor = try require(ruleEditor(try require(controller.window?.contentView)))
        let storage = try require(editor.textStorage)
        let key = NSAttributedString.Key("HorizontalRuleColor")
        let codeRange = (source as NSString).range(of: "---", options: .backwards)
        try expect(storage.attribute(key, at: codeRange.location, effectiveRange: nil) == nil)
        try expect(storage.attribute(.strikethroughStyle, at: codeRange.location, effectiveRange: nil) == nil)
        let rect = editor.firstRect(forCharacterRange: NSRange(location: 1, length: 0), actualRange: nil)
        let point = try require(controller.window).convertPoint(fromScreen: CGPoint(x: rect.midX, y: rect.midY))
        _ = controller.markdownFocusCoordinator.handleMouseDown(windowPoint: point)
        editor.setSelectedRange(NSRange(location: 1, length: 0))
        try await Task.sleep(for: .milliseconds(180))
        try expect(storage.attribute(key, at: 0, effectiveRange: nil) == nil, "Editing must reveal source instead of drawing a rule")
        let font = try require(storage.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
        try expect(font.pointSize > 10)
        editor.insertText("-", replacementRange: NSRange(location: 1, length: 0))
        try await Task.sleep(for: .milliseconds(100))
        let undo = try require(editor.undoManager)
        try expect(undo.canUndo)
        undo.undo()
        try await Task.sleep(for: .milliseconds(100))
        try expect(document.text == source)
        editor.setSelectedRange(NSRange(location: 5, length: 0))
        try await Task.sleep(for: .milliseconds(180))
        try expect(storage.attribute(key, at: 0, effectiveRange: nil) != nil, "Leaving the rule must restore preview")
    },
    Check("horizontal rule preview is one thin full-width line at narrow and wide sizes") {
        for count in [3, 300] {
            let source = String(repeating: "-", count: count) + "\n\n正文"
            let document = MarkdownDocument(text: source)
            let controller = NoteWindowController(document: document,
                preferences: NoteWindowPreferences(frame: CGRect(x: 150, y: 150, width: 300, height: 250), appearance: .clear, opacity: 1, isPinned: false),
                fontSize: 18, onCloseRequest: { _ in }, onRename: { _, _ in }, onPreferencesChange: { _, _ in }, onActivate: { _ in })
            defer { controller.closeImmediately() }
            controller.showWindow(nil)
            for width: CGFloat in [300, 560] {
                controller.window?.setContentSize(NSSize(width: width, height: 250))
                try await Task.sleep(for: .milliseconds(180))
                let content = try require(controller.window?.contentView)
                let editor = try require(ruleEditor(content))
                let storage = try require(editor.textStorage)
                try expect(storage.attribute(.strikethroughStyle, at: 0, effectiveRange: nil) == nil, "Rule is still a text strikethrough")
                let first = editor.firstRect(forCharacterRange: NSRange(location: 0, length: 1), actualRange: nil)
                let body = editor.firstRect(forCharacterRange: NSRange(location: count + 2, length: 1), actualRange: nil)
                try expect(abs(first.midY - body.midY) < 100, "Long rule wrapped onto additional lines")
                let bitmap = try require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
                content.cacheDisplay(in: content.bounds, to: bitmap)
                let scale = CGFloat(bitmap.pixelsWide) / content.bounds.width
                var rows: [Int] = []
                for y in 15..<min(bitmap.pixelsHigh, Int(65 * scale)) {
                    let x = bitmap.pixelsWide / 2
                    if let color = bitmap.colorAt(x: x, y: y), color.redComponent < 0.8 { rows.append(y) }
                }
                try expect(!rows.isEmpty && rows.count <= Int(ceil(scale)) + 1, "Rule must be a single 1-point stroke")
                let y = try require(rows.first)
                for fraction in [0.15, 0.5, 0.85] {
                    let pixel = try require(bitmap.colorAt(x: Int(CGFloat(bitmap.pixelsWide) * fraction), y: y))
                    try expect(pixel.redComponent < 0.8, "Rule did not span content width")
                }
                let output = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(".build/verification/hr-\(count)-\(Int(width)).png")
                try require(bitmap.representation(using: .png, properties: [:])).write(to: output)
                try expect(document.text == source)
            }
        }
    },
]
