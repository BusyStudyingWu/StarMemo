//
//  NativeTextView+TaskCheckbox.swift
//  MarkdownEngine
//
//  Created by Luca Chen on 16.03.26.
//
//  Hit-test for `[ ]` / `[x]` checkbox glyphs and toggle the underlying text
//  + `.taskCheckbox` attribute, then nudge the coordinator to restyle the
//  enclosing paragraph.
//

import AppKit

extension NativeTextView {
    func toggleTaskCheckboxIfHit(event: NSEvent) -> Bool? {
        guard let bridge = layoutBridge,
              let storage = textStorage else { return nil }
        let localPoint = convert(event.locationInWindow, from: nil)
        let containerPoint = CGPoint(
            x: localPoint.x - textContainerOrigin.x,
            y: localPoint.y - textContainerOrigin.y
        )
        // Test the painted controls, not the nearest insertion position: near
        // the right edge TextKit may return the space AFTER the marker.
        var hit: (range: NSRange, checked: Bool)?
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        storage.enumerateAttribute(.taskCheckbox, in: NSRange(location: 0, length: storage.length)) { value, range, stop in
            guard let checked = value as? Bool,
                  !selectedRanges.contains(where: { NSIntersectionRange($0.rangeValue, range).length > 0 }) else { return }
            let markerFont = (storage.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont)
                ?? font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
            guard let box = bridge.taskCheckboxRect(at: range.location, font: markerFont,
                    style: configuration.checkbox, scale: scale), box.contains(containerPoint) else { return }
            hit = (range, checked)
            stop.pointee = true
        }
        guard let hit else { return nil }
        let effectiveRange = hit.range
        let isChecked = hit.checked

        let nsText = storage.string as NSString
        let checkboxText = nsText.substring(with: effectiveRange)
        guard checkboxText.range(of: #"\[[ xX]\]"#, options: .regularExpression) != nil else { return nil }

        let replacement = isChecked ? "[ ]" : "[x]"
        if shouldChangeText(in: effectiveRange, replacementString: replacement) {
            storage.replaceCharacters(in: effectiveRange, with: replacement)
            storage.addAttribute(.taskCheckbox, value: !isChecked, range: effectiveRange)
            storage.addAttribute(.foregroundColor, value: NSColor.clear, range: effectiveRange)
            didChangeText()
            bridge.invalidateDisplay(forCharacterRange: effectiveRange)
            if let coord = delegate as? NativeTextViewCoordinator {
                let paragraph = (storage.string as NSString).paragraphRange(for: effectiveRange)
                coord.restyleParagraphs([paragraph], in: self)
            }
        }
        return true
    }
}
