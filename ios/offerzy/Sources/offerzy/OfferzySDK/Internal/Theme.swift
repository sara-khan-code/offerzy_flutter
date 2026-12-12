import UIKit

/// The SDK's own colours and words, for the loading and error screens (the wall paints itself).
enum Theme {
    static let background = dynamic(light: 0xF3F4F7, dark: 0x0E1015)
    static let text = dynamic(light: 0x15151C, dark: 0xF1F2F6)
    static let muted = dynamic(light: 0x6B6B78, dark: 0x9A9DAF)
    static let accent = rgb(0xC2410C)

    static let close = "Close"
    static let retry = "Try again"
    static let loading = "Loading offers"
    static let offlineTitle = "No connection"
    static let offlineBody = "Check your internet connection and try again."
    static let failedTitle = "Couldn’t load offers"
    static let failedBody = "Something went wrong. Try again in a moment."

    /// "#rrggbb" as a colour; nil for anything else.
    static func colour(_ hex: String) -> UIColor? {
        guard hex.count == 7, hex.hasPrefix("#"), let value = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        return rgb(value)
    }

    /// Whether dark text and icons read better on it (the same 0.4 the Android SDK uses).
    static func isLight(_ colour: UIColor) -> Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        colour.getRed(&r, green: &g, blue: &b, alpha: &a)
        func linear(_ c: CGFloat) -> CGFloat { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b) > 0.4
    }

    private static func rgb(_ value: UInt32) -> UIColor {
        UIColor(red: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255, blue: CGFloat(value & 0xFF) / 255, alpha: 1)
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) }
    }
}
