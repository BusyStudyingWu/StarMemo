import AppKit
@testable import MarkdownEngine

@main
@MainActor
struct CheckboxHitTests {
    static var failures = 0
    static var assertions = 0
    static func main() async {
        let tests = Self()
        await tests.testWrappedLineIndexIsNotAddedTwice()
        await tests.testWrappedTextCannotToggleAnotherTask()
        await tests.testCheckboxRequiresVisibleBoundsAndStillToggles()
        await tests.testStyledTasksOnlyToggleInsideBox()
        await tests.testEveryInsideEdgeToggles()
        print("Checkbox hit checks: 5 groups, \(assertions) assertions, \(failures) failures")
        exit(failures == 0 ? 0 : 1)
    }

    func XCTAssertEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String = "") {
        Self.assertions += 1
        if actual != expected {
            Self.failures += 1
            print("FAIL: \(message) actual=\(actual), expected=\(expected)")
        }
    }
    func XCTAssertFalse(_ value: Bool) { XCTAssertEqual(value, false, "Click outside checkbox") }
    func XCTAssertTrue(_ value: Bool) { XCTAssertEqual(value, true, "Click inside checkbox") }

    func testEveryInsideEdgeToggles() async {
        for size: CGFloat in [12, 18, 28] {
            let source = "- [ ] 🎬 第一项任务\n- [ ] 第二项任务"
            let (view, bridge) = editor(source, fontSize: size)
            let box = bridge.taskCheckboxRect(at: 2, font: view.font!, style: view.configuration.checkbox, scale: NSScreen.main?.backingScaleFactor ?? 2)!
            for x: CGFloat in [0.05, 0.25, 0.5, 0.75, 0.95] {
                for y: CGFloat in [0.05, 0.5, 0.95] {
                    let point = CGPoint(x: box.minX + box.width * x, y: box.minY + box.height * y)
                    XCTAssertTrue(click(point, in: view))
                    XCTAssertEqual(view.string, source.replacingOccurrences(of: "- [ ] 🎬", with: "- [x] 🎬"), "Inside box font=\(size), x=\(x), y=\(y)")
                    XCTAssertTrue(click(point, in: view))
                    XCTAssertEqual(view.string, source)
                }
            }
        }
    }

    @MainActor
    private func editor(_ source: String, width: CGFloat = 240, fontSize: CGFloat = 15) -> (NativeTextView, LayoutBridge) {
        let view = NativeTextView(usingTextLayoutManager: true)
        view.frame = NSRect(x: 0, y: 0, width: width, height: 900)
        view.textContainer!.widthTracksTextView = false
        view.textContainer!.size = NSSize(width: width, height: 10000)
        view.font = NSFont.systemFont(ofSize: fontSize)
        view.string = source
        let regex = try! NSRegularExpression(pattern: #"\[[ xX]\]"#)
        for match in regex.matches(in: source, range: NSRange(location: 0, length: (source as NSString).length)) {
            view.textStorage!.addAttribute(.taskCheckbox, value: false, range: match.range)
        }
        let bridge = LayoutBridge(view.textLayoutManager!)
        view.layoutBridge = bridge
        view.textLayoutManager!.ensureLayout(for: view.textContentStorage!.documentRange)
        return (view, bridge)
    }

    @MainActor
    private func click(_ point: CGPoint, in view: NativeTextView) -> Bool {
        let local = CGPoint(x: point.x + view.textContainerOrigin.x, y: point.y + view.textContainerOrigin.y)
        let event = NSEvent.mouseEvent(with: .leftMouseDown, location: view.convert(local, to: nil),
            modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        return view.toggleTaskCheckboxIfHit(event: event) == true
    }

    @MainActor
    func testWrappedLineIndexIsNotAddedTwice() async {
        let source = "- [ ] 一条比较长的任务文字，需要换行显示，检查点击位置\n- [ ] 下一条任务\n- [ ] 第三条任务\n"
        for width: CGFloat in [180, 240, 320] {
            for size: CGFloat in [12, 18, 28] {
                let (view, bridge) = editor(source, width: width, fontSize: size)
                let lm = view.textLayoutManager!
                let cs = view.textContentStorage!
                lm.enumerateTextLayoutFragments(from: cs.documentRange.location, options: [.ensuresLayout]) { fragment in
                    let start = cs.offset(from: cs.documentRange.location, to: fragment.rangeInElement.location)
                    for line in fragment.textLineFragments where line.characterRange.length > 0 {
                        let bounds = line.typographicBounds
                        let local = CGPoint(x: bounds.width / 2, y: bounds.height / 2)
                        let point = CGPoint(x: fragment.layoutFragmentFrame.minX + bounds.minX + local.x,
                                            y: fragment.layoutFragmentFrame.minY + bounds.minY + local.y)
                        var fraction: CGFloat = 0
                        let actual = bridge.characterIndex(for: point, in: view.textContainer!, fractionOfDistanceBetweenInsertionPoints: &fraction)
                        XCTAssertEqual(actual, start + line.characterIndex(for: local), "width=\(width), font=\(size), line=\(line.characterRange)")
                    }
                    return true
                }
            }
        }
    }

    @MainActor
    func testWrappedTextCannotToggleAnotherTask() async {
        let source = "- [ ] 一条比较长的任务文字，需要换行显示，检查点击位置\n- [ ] 下一条任务\n- [ ] 第三条任务\n"
        let (view, bridge) = editor(source)
        withExtendedLifetime(bridge) {
            XCTAssertFalse(click(CGPoint(x: 110, y: 27), in: view))
            XCTAssertEqual(view.string, source)
        }
    }

    @MainActor
    func testCheckboxRequiresVisibleBoundsAndStillToggles() async {
        for size: CGFloat in [12, 18, 28] {
            let source = "- [ ] 任务\n- [ ] 另一条任务"
            let (view, bridge) = editor(source, fontSize: size)
            let rect = bridge.boundingRect(forCharacterRange: NSRange(location: 2, length: 3), in: view.textContainer!)
            // Insertion-point hit testing rounds a nearby point into the marker.
            XCTAssertFalse(click(CGPoint(x: rect.minX - 0.1, y: rect.midY), in: view))
            XCTAssertEqual(view.string, source)
            XCTAssertTrue(click(CGPoint(x: rect.midX, y: rect.midY), in: view))
            XCTAssertEqual(view.string, source.replacingOccurrences(of: "- [ ] 任务", with: "- [x] 任务"))
            XCTAssertTrue(click(CGPoint(x: rect.midX, y: rect.midY), in: view))
            XCTAssertEqual(view.string, source)
        }
    }

    @MainActor
    func testStyledTasksOnlyToggleInsideBox() async {
        let source = "## 今日任务\n\n- [ ] 🎬 一条足够长的任务文字，需要换行显示，不能勾选下一条任务\n- [ ] 📝 另一条任务\n\n    - [ ] 缩进任务\n"
        for width: CGFloat in [180, 320] {
            for size: CGFloat in [12, 18, 28] {
                let (view, bridge) = editor(source, width: width, fontSize: size)
                let styles = MarkdownStyler.styleAttributes(text: source, fontName: view.font!.fontName,
                    fontSize: size, layoutBridge: bridge, caretLocation: (source as NSString).length,
                    activeTokenIndices: [])
                for style in styles { view.textStorage!.addAttributes(style.attributes, range: style.range) }
                view.textLayoutManager!.ensureLayout(for: view.textContentStorage!.documentRange)
                let regex = try! NSRegularExpression(pattern: #"\[ \]"#)
                for match in regex.matches(in: source, range: NSRange(location: 0, length: (source as NSString).length)) {
                    let font = view.textStorage!.attribute(.font, at: match.range.location, effectiveRange: nil) as! NSFont
                    let box = bridge.taskCheckboxRect(at: match.range.location, font: font,
                        style: view.configuration.checkbox, scale: NSScreen.main?.backingScaleFactor ?? 2)!
                    for point in [CGPoint(x: box.minX - 1, y: box.midY),
                                  CGPoint(x: box.maxX + 1, y: box.midY),
                                  CGPoint(x: box.midX, y: box.minY - 1),
                                  CGPoint(x: box.midX, y: box.maxY + 1)] {
                        XCTAssertFalse(click(point, in: view))
                        XCTAssertEqual(view.string, source, "Outside painted bounds")
                    }
                    view.setSelectedRange(match.range)
                    XCTAssertFalse(click(CGPoint(x: box.midX, y: box.midY), in: view))
                    XCTAssertEqual(view.string, source, "Selected source hides checkbox")
                    view.setSelectedRange(NSRange(location: 0, length: 0))
                    XCTAssertTrue(click(CGPoint(x: box.midX, y: box.midY), in: view))
                    let expected = (source as NSString).replacingCharacters(in: match.range, with: "[x]")
                    XCTAssertEqual(view.string, expected, "Only intended task changes")
                    XCTAssertTrue(click(CGPoint(x: box.midX, y: box.midY), in: view))
                    XCTAssertEqual(view.string, source)
                }
            }
        }
    }
}
