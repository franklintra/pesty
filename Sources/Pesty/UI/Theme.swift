import SwiftUI

enum Theme {
    // Paste's cards are square, with a short colored header and small corners.
    static let cardWidth: CGFloat = 226
    static let cardHeight: CGFloat = 226
    static let cardSpacing: CGFloat = 22
    static let cornerRadius: CGFloat = 16
    static let cardCorner: CGFloat = 12
    static let headerHeight: CGFloat = 54
    static let fileIconSize: CGFloat = 64

    static let panelTint = Color.white.opacity(0.10)
    static let cardBody = Color.white
    static let cardBorder = Color.black.opacity(0.06)
    static let selection = Color(red: 0.0, green: 0.478, blue: 1.0)
    static let selectedCardRing: CGFloat = 4
    // Leave 43 pt beyond the selected-card ring at either strip edge while
    // preserving the ScrollView's normal clipping behavior.
    static let cardStripHorizontalPadding: CGFloat = selectedCardRing + 22

    // Adaptive, like Paste: dark labels on the light glass, light ones in Dark Mode.
    static let chromeTextPrimary = Color.primary.opacity(0.88)
    static let chromeTextSecondary = Color.primary.opacity(0.62)
    static let chromeTextTertiary = Color.primary.opacity(0.38)

    static let cardTextPrimary = Color.black.opacity(0.82)
    static let cardTextSecondary = Color.black.opacity(0.64)
    static let cardTextTertiary = Color.black.opacity(0.58)

    // Card headers keep Paste's white text; upstream's contrast color is used elsewhere.
    static let headerText = Color.white
    static let headerSubText = Color.white.opacity(0.78)

    static func textColor(on background: Color) -> Color {
        guard let rgb = NSColor(background).usingColorSpace(.sRGB) else { return .white }
        func linear(_ component: CGFloat) -> CGFloat {
            component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear(rgb.redComponent)
            + 0.7152 * linear(rgb.greenComponent) + 0.0722 * linear(rgb.blueComponent)
        return luminance > 0.179 ? .black : .white
    }

    static let fieldBG = Color.primary.opacity(0.07)
    static let pillBG = Color.clear
    static let pillSelected = Color.primary.opacity(0.09)
}

extension Date {
    var clipRelative: String {
        let secs = -timeIntervalSinceNow
        switch secs {
        case ..<5:        return String(localized: "Now")
        case ..<60:       return String(localized: "\(Int(secs))s")
        case ..<3600:     return String(localized: "\(Int(secs / 60))m")
        case ..<86_400:   return String(localized: "\(Int(secs / 3600))h")
        case ..<604_800:  return String(localized: "\(Int(secs / 86_400))d")
        default:
            let f = DateFormatter()
            f.dateFormat = "MMM d"
            return f.string(from: self)
        }
    }

    var clipRelativeLong: String {
        let secs = -timeIntervalSinceNow
        if secs < 8 { return String(localized: "Just now") }
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f.localizedString(for: self, relativeTo: Date())
    }
}
