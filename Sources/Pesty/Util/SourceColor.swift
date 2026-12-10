import AppKit
import SwiftUI

@MainActor
enum SourceColor {
    private static let palette: [Color] = [
        Color(red: 0.85, green: 0.66, blue: 0.22),
        Color(red: 0.34, green: 0.56, blue: 0.82),
        Color(red: 0.72, green: 0.38, blue: 0.58),
        Color(red: 0.27, green: 0.62, blue: 0.55),
        Color(red: 0.80, green: 0.40, blue: 0.34),
        Color(red: 0.45, green: 0.40, blue: 0.74),
        Color(red: 0.49, green: 0.62, blue: 0.30),
        Color(red: 0.84, green: 0.52, blue: 0.27),
        Color(red: 0.30, green: 0.49, blue: 0.74),
        Color(red: 0.62, green: 0.42, blue: 0.30),
        Color(red: 0.74, green: 0.36, blue: 0.42),
        Color(red: 0.40, green: 0.55, blue: 0.62)
    ]

    private static let key = "appColorMap"
    private static var map: [String: Int] = {
        UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:]
    }()

    // Ten deterministic variants of a single user-picked accent color, used
    // by the "Accent shades" theme so every source app keeps a stable,
    // recognizable shade without drifting far from the chosen color.
    private static let accentVariants: [AccentVariant] = [
        AccentVariant(hueOffset: -0.055, saturationOffset:  0.08, brightnessOffset: -0.34),
        AccentVariant(hueOffset:  0.040, saturationOffset: -0.08, brightnessOffset: -0.27),
        AccentVariant(hueOffset: -0.025, saturationOffset:  0.10, brightnessOffset: -0.19),
        AccentVariant(hueOffset:  0.020, saturationOffset: -0.10, brightnessOffset: -0.11),
        AccentVariant(hueOffset: -0.010, saturationOffset:  0.06, brightnessOffset: -0.03),
        AccentVariant(hueOffset:  0.010, saturationOffset: -0.05, brightnessOffset:  0.05),
        AccentVariant(hueOffset: -0.020, saturationOffset:  0.10, brightnessOffset:  0.13),
        AccentVariant(hueOffset:  0.025, saturationOffset: -0.10, brightnessOffset:  0.21),
        AccentVariant(hueOffset: -0.040, saturationOffset:  0.04, brightnessOffset:  0.29),
        AccentVariant(hueOffset:  0.055, saturationOffset: -0.14, brightnessOffset:  0.35)
    ]

    static func color(for bundleID: String?) -> Color {
        switch Settings.shared.clipColorTheme {
        case .default:
            return palette[paletteIndex(for: bundleID)]
        case .vibrant:
            return vibrantPalette[paletteIndex(for: bundleID)]
        case .accentShades:
            return accentShade(
                for: bundleID?.isEmpty == false ? bundleID! : "unknown",
                accentHex: Settings.shared.clipColorAccentHex
            )
        case .appIcon:
            return iconColor(for: bundleID)
        }
    }

    private static var iconColors: [String: Color] = [:]

    /// The dominant color of the source app's icon, the way Paste tints its
    /// card headers: Mail is blue, Photos red, Notes yellow. Icons with no
    /// clear hue (a black terminal, a grey utility) get a neutral dark grey.
    static func iconColor(for bundleID: String?) -> Color {
        let key = bundleID ?? ""
        if let cached = iconColors[key] { return cached }
        let color = dominantColor(of: AppIconProvider.icon(forBundleID: bundleID))
            ?? Color(red: 0.36, green: 0.38, blue: 0.42)
        iconColors[key] = color
        return color
    }

    private static func dominantColor(of image: NSImage) -> Color? {
        let side = 32
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: side * 4, bitsPerPixel: 32)
        else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()
        guard let data = rep.bitmapData else { return nil }

        // Weight each pixel by how colorful it is, bucket by hue, and average
        // the strongest bucket: the hue a person would name for the icon.
        let bins = 24
        var weight = [Double](repeating: 0, count: bins)
        var sumR = [Double](repeating: 0, count: bins)
        var sumG = [Double](repeating: 0, count: bins)
        var sumB = [Double](repeating: 0, count: bins)
        var total = 0.0
        for i in 0..<(side * side) {
            let a = Double(data[i * 4 + 3]) / 255
            guard a > 0.6 else { continue }
            let r = Double(data[i * 4]) / 255 / a
            let g = Double(data[i * 4 + 1]) / 255 / a
            let b = Double(data[i * 4 + 2]) / 255 / a
            let maxC = max(r, g, b), minC = min(r, g, b)
            let sat = maxC > 0 ? (maxC - minC) / maxC : 0
            guard sat > 0.28, maxC > 0.25 else { continue }
            let d = maxC - minC
            var hue: Double
            if maxC == r { hue = (g - b) / d }
            else if maxC == g { hue = (b - r) / d + 2 }
            else { hue = (r - g) / d + 4 }
            hue = ((hue / 6).truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1)
            let bin = min(bins - 1, Int(hue * Double(bins)))
            let w = sat * maxC
            weight[bin] += w
            sumR[bin] += r * w; sumG[bin] += g * w; sumB[bin] += b * w
            total += w
        }
        guard total > 6, let best = weight.indices.max(by: { weight[$0] < weight[$1] }) else { return nil }
        // Merge the neighbouring bins so a gradient icon keeps one color.
        var r = 0.0, g = 0.0, b = 0.0, w = 0.0
        for offset in -1...1 {
            let bin = (best + offset + bins) % bins
            r += sumR[bin]; g += sumG[bin]; b += sumB[bin]; w += weight[bin]
        }
        let ns = NSColor(srgbRed: r / w, green: g / w, blue: b / w, alpha: 1)
        var hue: CGFloat = 0, sat: CGFloat = 0, bri: CGFloat = 0
        ns.getHue(&hue, saturation: &sat, brightness: &bri, alpha: nil)
        // Keep white header text readable on yellow and light icons.
        return Color(hue: Double(hue),
                     saturation: Double(min(1, max(0.55, sat * 1.05))),
                     brightness: Double(min(0.92, max(0.55, bri))))
    }

    /// The ten deterministic shades for a given accent color, used by
    /// Settings to preview the "Accent shades" theme.
    static func accentShades(for accentHex: String) -> [Color] {
        accentVariants.map { accentShade(variant: $0, accentHex: accentHex) }
    }

    /// A stable palette slot assigned on first sight and persisted, so a given
    /// app keeps its color across launches.
    private static func paletteIndex(for bundleID: String?) -> Int {
        guard let id = bundleID, !id.isEmpty else { return 0 }
        if let i = map[id] { return i % palette.count }
        let i = map.count % palette.count
        map[id] = i
        UserDefaults.standard.set(map, forKey: key)
        return i
    }

    private static let vibrantPalette: [Color] = palette.map { vibrantColor(from: $0) }

    private static func vibrantColor(from color: Color) -> Color {
        guard let nsColor = NSColor(color).usingColorSpace(.sRGB) else { return color }
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        nsColor.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: nil)

        // Make the vibrant option visibly distinct while keeping headers dark
        // enough for their white labels to remain readable.
        return Color(
            hue: Double(hue),
            saturation: min(0.99, max(0.92, Double(saturation) * 1.08)),
            brightness: min(0.90, max(0.68, Double(brightness) * 0.90))
        )
    }

    private static func accentShade(for bundleID: String, accentHex: String) -> Color {
        let index = stableIndex(for: bundleID, count: accentVariants.count)
        return accentShade(variant: accentVariants[index], accentHex: accentHex)
    }

    private static var accentBase: (hex: String, hue: Double, saturation: Double, brightness: Double)?

    private static func accentBaseHSB(for accentHex: String) -> (hue: Double, saturation: Double, brightness: Double) {
        if let base = accentBase, base.hex == accentHex {
            return (base.hue, base.saturation, base.brightness)
        }
        let nsColor = NSColor(hex: accentHex)?.usingColorSpace(.sRGB)
            ?? NSColor.systemPink.usingColorSpace(.sRGB)!
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        nsColor.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: nil)
        accentBase = (accentHex, Double(hue), Double(saturation), Double(brightness))
        return (Double(hue), Double(saturation), Double(brightness))
    }

    private static func accentShade(variant: AccentVariant, accentHex: String) -> Color {
        let base = accentBaseHSB(for: accentHex)

        // Normalizing the middle brightness prevents very light or very dark
        // user selections from collapsing several variants into the same color.
        let middleBrightness = min(0.76, max(0.66, base.brightness))
        let adjustedHue = (base.hue + variant.hueOffset + 1).truncatingRemainder(dividingBy: 1)

        return Color(
            hue: adjustedHue,
            saturation: min(0.98, max(0.60, base.saturation + variant.saturationOffset)),
            brightness: min(0.98, max(0.32, middleBrightness + variant.brightnessOffset))
        )
    }

    private static func stableIndex(for bundleID: String, count: Int) -> Int {
        var hash: UInt64 = 1_469_598_103_934_665_603
        for byte in bundleID.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return Int(hash % UInt64(count))
    }

    private struct AccentVariant {
        let hueOffset: Double
        let saturationOffset: Double
        let brightnessOffset: Double
    }
}
