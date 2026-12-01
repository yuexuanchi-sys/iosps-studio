import AppKit
import CoreText

/// Check the local catalog before constructing an NSFont, which can request a downloadable system asset.
nonisolated enum InstalledPhotoFonts {
    static let names = Set((CTFontManagerCopyAvailablePostScriptNames() as? [String]) ?? [])
    static let chineseFallbackNames = ["PingFangSC-Regular", "PingFangTC-Regular", "HiraginoSansGB-W3"]

    static func font(named name: String, size: CGFloat) -> NSFont? {
        guard names.contains(name) else { return nil }
        return NSFont(name: name, size: size)
    }

    static func resolvedFont(named name: String, size: CGFloat) -> NSFont {
        if let requested = font(named: name, size: size) { return requested }
        for candidate in chineseFallbackNames {
            if let fallback = font(named: candidate, size: size) { return fallback }
        }
        return NSFont.systemFont(ofSize: size)
    }
}
