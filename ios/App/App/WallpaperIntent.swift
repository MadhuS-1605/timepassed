import UIKit
import AppIntents
import UniformTypeIdentifiers

// Shortcuts action "Get Year Progress Wallpaper": draws today's year-dots
// wallpaper natively (no web view needed), so a daily Personal Automation
// can pipe it into Shortcuts' "Set Wallpaper". Mirrors renderYearDots in
// src/lib/wallpaperRenderers.js. Accent/theme come from the Wallpaper page
// via the App Group (keys widget_year_accent, wallpaper_theme).

enum WallpaperKind { case dots, percent, days }

@available(iOS 16.0, *)
enum WallpaperStyle: String, AppEnum {
    case dots, percent, days
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Wallpaper Style"
    static var caseDisplayRepresentations: [WallpaperStyle: DisplayRepresentation] = [
        .dots: "Dots (365-day grid)",
        .percent: "Percent done",
        .days: "Days completed",
    ]
    var kind: WallpaperKind { self == .percent ? .percent : self == .days ? .days : .dots }
}

@available(iOS 16.0, *)
struct YearWallpaperIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Year Progress Wallpaper"
    static var description = IntentDescription("Today's TimePassed year-progress wallpaper, sized to fit your screen.")

    @Parameter(title: "Style", default: .dots)
    var style: WallpaperStyle

    static var parameterSummary: some ParameterSummary {
        Summary("Get \(\.$style) year wallpaper")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let kind = style.kind
        let data = await MainActor.run { YearWallpaper.png(kind: kind) }
        return .result(value: IntentFile(data: data, filename: "TimePassed-Year.png", type: .png))
    }
}

@available(iOS 16.0, *)
struct TimePassedShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: YearWallpaperIntent(),
            phrases: ["Get \(.applicationName) wallpaper"],
            shortTitle: "Year Wallpaper",
            systemImageName: "calendar"
        )
    }
}

enum YearWallpaper {
    private static func defaults() -> UserDefaults? { UserDefaults(suiteName: "group.com.timepassed.app") }

    private static func unquote(_ s: String?) -> String? {
        guard var s = s else { return nil }
        if s.hasPrefix("\""), s.hasSuffix("\""), s.count >= 2 { s = String(s.dropFirst().dropLast()) }
        return s
    }

    private static func color(_ hex: String) -> UIColor {
        var h = hex.trimmingCharacters(in: .whitespaces)
        if h.hasPrefix("#") { h.removeFirst() }
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return UIColor(red: 0.13, green: 0.77, blue: 0.37, alpha: 1) }
        return UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    @MainActor
    static func png(kind: WallpaperKind = .dots, now: Date = Date()) -> Data {
        let accent = color(unquote(defaults()?.string(forKey: "widget_year_accent")) ?? "#22c55e")
        let light = unquote(defaults()?.string(forKey: "wallpaper_theme")) == "light"
        let bg = light ? UIColor(red: 0.973, green: 0.98, blue: 0.988, alpha: 1) : UIColor(white: 0.02, alpha: 1)
        let primary = light ? UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1) : UIColor.white
        let secondary = light ? UIColor(red: 0.28, green: 0.33, blue: 0.41, alpha: 1) : UIColor(white: 0.63, alpha: 1)
        let empty = light ? UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 0.10) : UIColor(white: 1, alpha: 0.08)

        let screen = UIScreen.main.nativeBounds.size // portrait pixels
        let w = screen.width, h = screen.height
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        let s = w / 1080 // layout designed at 1080 wide, like the web renderer

        let cal = Calendar.current
        let year = cal.component(.year, from: now)
        let start = cal.date(from: DateComponents(year: year))!
        let end = cal.date(from: DateComponents(year: year + 1))!
        let total = cal.dateComponents([.day], from: start, to: end).day!
        let dayOfYear = cal.ordinality(of: .day, in: .year, for: now) ?? 1
        let pct = now.timeIntervalSince(start) / end.timeIntervalSince(start) * 100

        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: fmt).pngData { ctx in
            let g = ctx.cgContext
            bg.setFill(); g.fill(CGRect(x: 0, y: 0, width: w, height: h))
            let colors = [accent.withAlphaComponent(0.19).cgColor, bg.withAlphaComponent(0).cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                let c = CGPoint(x: w * 0.85, y: h * 0.1)
                g.drawRadialGradient(grad, startCenter: c, startRadius: 0, endCenter: c, endRadius: w * 0.9, options: [])
            }

            func text(_ str: String, y: CGFloat, size: CGFloat, weight: UIFont.Weight, color: UIColor, kern: CGFloat = 0) {
                let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size * s, weight: weight),
                                                            .foregroundColor: color, .kern: kern * s]
                let a = NSAttributedString(string: str, attributes: attrs)
                let sz = a.size()
                a.draw(at: CGPoint(x: (w - sz.width) / 2, y: y - sz.height))
            }

            if kind != .dots {
                // Big number + bar, below the lock-screen clock (mirrors renderYearStat).
                let cy = h * 0.55
                let daysDone = dayOfYear - 1
                let big = kind == .days ? "\(daysDone)" : String(format: "%.1f%%", pct)
                text(big, y: cy, size: kind == .days ? 340 : 260, weight: .heavy, color: accent)
                text(kind == .days ? "DAYS COMPLETED IN \(year)" : "OF \(year) IS DONE",
                     y: cy + 90 * s, size: 40, weight: .semibold, color: secondary, kern: 10)
                let barW = w - 280 * s, barH = 22 * s, barX = (w - barW) / 2, barY = cy + 150 * s
                empty.setFill()
                UIBezierPath(roundedRect: CGRect(x: barX, y: barY, width: barW, height: barH), cornerRadius: barH / 2).fill()
                accent.setFill()
                UIBezierPath(roundedRect: CGRect(x: barX, y: barY, width: max(barH, barW * CGFloat(pct / 100)), height: barH),
                             cornerRadius: barH / 2).fill()
                text("\(total - daysDone) DAYS LEFT", y: barY + 110 * s, size: 34, weight: .medium, color: secondary, kern: 6)
                return
            }

            // Top ~25% stays clear for the lock-screen clock.
            let top = h * 0.26
            text(String(year), y: top, size: 200, weight: .heavy, color: primary, kern: 6)
            text("YEAR PROGRESS", y: top + 70 * s, size: 36, weight: .semibold, color: secondary, kern: 12)

            let cols = 19, rows = Int(ceil(Double(total) / 19))
            let gridTop = top + 140 * s, gridBottom = h - 420 * s
            let cell = min((w - 240 * s) / CGFloat(cols), (gridBottom - gridTop) / CGFloat(rows))
            let r = cell * 0.34
            let left = (w - CGFloat(cols) * cell) / 2 + cell / 2
            let startY = gridTop + (gridBottom - gridTop - CGFloat(rows) * cell) / 2 + cell / 2
            for i in 0..<total {
                let cx = left + CGFloat(i % cols) * cell, cy = startY + CGFloat(i / cols) * cell
                (i < dayOfYear ? accent : empty).setFill()
                g.fillEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
            }

            text(String(format: "%.1f%%", pct), y: h - 250 * s, size: 140, weight: .heavy, color: accent)
            text("\(total - dayOfYear) DAYS LEFT", y: h - 190 * s, size: 34, weight: .semibold, color: secondary, kern: 8)
        }
    }
}
