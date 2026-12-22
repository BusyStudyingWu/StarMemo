//
//  LayoutBridge.swift
//  MarkdownEngine
//
//  Created by Luca Chen on 12.04.26.
//
//  Thin helper around TextKit 2's NSTextLayoutManager for the handful of
//  character-range queries the editor needs.

import AppKit

/// Line height from the bridge, or a font-metric fallback when no bridge is available.
func layoutBridgeDefaultLineHeight(for font: NSFont, using bridge: LayoutBridge? = nil) -> CGFloat {
    bridge?.defaultLineHeight(for: font)
        ?? (font.ascender - font.descender + font.leading)
}

final class LayoutBridge {
    private let textLayoutManager: NSTextLayoutManager

    init(_ textLayoutManager: NSTextLayoutManager) {
        self.textLayoutManager = textLayoutManager
    }

    private var textContentStorage: NSTextContentStorage? {
        textLayoutManager.textContentManager as? NSTextContentStorage
    }

    private func textRange(for range: NSRange) -> NSTextRange? {
        guard let tcs = textContentStorage,
              let start = tcs.location(tcs.documentRange.location, offsetBy: range.location),
              let end = tcs.location(start, offsetBy: range.length) else { return nil }
        return NSTextRange(location: start, end: end)
    }

    func defaultLineHeight(for font: NSFont) -> CGFloat {
        font.ascender - font.descender + font.leading
    }

    func boundingRect(forCharacterRange range: NSRange, in textContainer: NSTextContainer) -> CGRect {
        guard let textRange = textRange(for: range) else { return .zero }
        var result = CGRect.null
        textLayoutManager.enumerateTextSegments(
            in: textRange, type: .standard, options: []
        ) { _, rect, _, _ in
            result = result.isNull ? rect : result.union(rect)
            return true
        }
        return result.isNull ? .zero : result
    }

    func characterIndex(
        for point: CGPoint,
        in textContainer: NSTextContainer,
        fractionOfDistanceBetweenInsertionPoints fraction: inout CGFloat
    ) -> Int {
        guard let tcs = textContentStorage else {
            fraction = 0
            return NSNotFound
        }
        guard let fragment = textLayoutManager.textLayoutFragment(for: point) else {
            fraction = 0
            return NSNotFound
        }
        let fragFrame = fragment.layoutFragmentFrame
        let localPoint = CGPoint(
            x: point.x - fragFrame.origin.x,
            y: point.y - fragFrame.origin.y
        )
        for lineFragment in fragment.textLineFragments {
            let lineBounds = lineFragment.typographicBounds
            if localPoint.y < lineBounds.maxY || lineFragment === fragment.textLineFragments.last {
                let lineLocalPoint = CGPoint(x: localPoint.x - lineBounds.minX,
                                             y: localPoint.y - lineBounds.minY)
                let charIndex = lineFragment.characterIndex(for: lineLocalPoint)
                let fragmentStart = tcs.offset(
                    from: tcs.documentRange.location,
                    to: fragment.rangeInElement.location
                )
                fraction = lineFragment.fractionOfDistanceThroughGlyph(for: lineLocalPoint)
                // TextKit returns an index relative to the text element, not
                // this visual line. Adding characterRange.location again can
                // turn a wrapped-body click into a later task's checkbox.
                guard fragmentStart != NSNotFound else { return NSNotFound }
                return fragmentStart + charIndex
            }
        }
        fraction = 0
        return NSNotFound
    }

    func taskCheckboxRect(at index: Int, font: NSFont, style: CheckboxStyle, scale: CGFloat) -> CGRect? {
        guard let tcs = textContentStorage,
              let location = tcs.location(tcs.documentRange.location, offsetBy: index),
              let fragment = textLayoutManager.textLayoutFragment(for: location) else { return nil }
        let start = tcs.offset(from: tcs.documentRange.location, to: fragment.rangeInElement.location)
        guard start != NSNotFound else { return nil }
        let localIndex = index - start
        guard let line = fragment.textLineFragments.first(where: { NSLocationInRange(localIndex, $0.characterRange) }) else { return nil }
        let position = line.locationForCharacter(at: localIndex)
        return TaskCheckboxGeometry.rect(
            x: fragment.layoutFragmentFrame.minX + line.typographicBounds.minX + position.x,
            baselineY: fragment.layoutFragmentFrame.minY + line.typographicBounds.minY + position.y,
            font: font, style: style, scale: scale)
    }

    func invalidateDisplay(forCharacterRange range: NSRange) {
        // In TextKit 2, invalidating layout also triggers redisplay.
        guard textRange(for: range) != nil else { return }
        textLayoutManager.textViewportLayoutController.layoutViewport()
    }

    func removeTemporaryAttribute(_ attrName: NSAttributedString.Key, forCharacterRange range: NSRange) {
        guard let textRange = textRange(for: range) else { return }
        textLayoutManager.removeRenderingAttribute(attrName, for: textRange)
    }

    var firstTextContainer: NSTextContainer? {
        textLayoutManager.textContainer
    }
}
