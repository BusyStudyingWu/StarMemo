import AppKit

/// One geometry for drawing and hit testing, in the caller's coordinates.
enum TaskCheckboxGeometry {
    static func rect(x: CGFloat, baselineY: CGFloat, font: NSFont, style: CheckboxStyle, scale: CGFloat) -> CGRect {
        let ascent = max(0, font.ascender)
        let descent = max(0, -font.descender)
        let fontHeight = max(1, ceil(ascent + descent))
        let markerWidth = ("[ ]" as NSString).size(withAttributes: [.font: font]).width
        let size = max(1, min(floor(fontHeight * style.sizeFromFontHeightFactor),
                              floor(markerWidth * style.sizeFromMarkerWidthFactor)))
        let boxX = x + max(0, (markerWidth - size) / 2)
        let boxY = baselineY + (descent - ascent) / 2 - size / 2
        let pixelScale = max(1, scale)
        func align(_ value: CGFloat) -> CGFloat {
            (value * pixelScale).rounded(.toNearestOrAwayFromZero) / pixelScale
        }
        return CGRect(x: align(boxX), y: align(boxY), width: size, height: size)
    }
}
