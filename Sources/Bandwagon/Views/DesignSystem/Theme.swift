import AppKit
import SwiftUI

/// Design tokens. The look is a quiet data dashboard: hierarchy comes from
/// type — large tabular numbers over small secondary labels — and from a
/// four-rung dark surface ladder (canvas → surface → elevated) with a
/// hairline border on every panel, not from decoration. No glass in the
/// content layer, no gradients on panels, no shadows. Every colour has a
/// light and a dark value; the dark ladder is pinned in L* by
/// ContrastRegression so cards visibly lift off the window.
///
/// Window plumbing lives in `WindowChrome.swift`, full-page and inline status
/// surfaces in `StatusViews.swift`, and the presentation rules for model types in
/// `ModelPresentation.swift`.
enum Theme {
    // MARK: Colour

    /// The one action colour. Links, selection, the comfortable state of the meter.
    static let accent = dynamic(light: 0x2F6BEB, dark: 0x5B8DF6)
    /// Second data series (download). Distinct from the accent in hue and value
    /// so the two survive greyscale and colour-blind reading.
    static let series2 = dynamic(light: 0x14A39A, dark: 0x3CC7BC)

    static let success = dynamic(light: 0x1E9E5A, dark: 0x3DC47E)
    static let warning = dynamic(light: 0xC97A0A, dark: 0xF0A73A)
    static let danger = dynamic(light: 0xD93B3B, dark: 0xF26B6B)

    /// Button fill for `PrimaryButtonStyle`. The accent is too light in dark
    /// mode for white text (3.19:1); this deeper blue holds 5.87:1 there,
    /// and the light value keeps the 4.75:1 the accent already has. The
    /// accent itself is unchanged — as text it passes in both modes.
    static let accentFill = dynamic(light: 0x2F6BEB, dark: 0x2B5BD7)

    /// Darker text variants of the status colours, for the word in
    /// `StatusPill`. The base colours read at 2.9–4.0:1 as 12pt text on
    /// their own pale wash in light mode, so the pill's word uses these
    /// (≥5:1 on the wash, measured). In dark mode the base colours already
    /// pass (≥4.8:1) except accent (4.45:1), lightened slightly here.
    /// The dot and wash keep the base colour.
    static let pillSuccessText = dynamic(light: 0x157347, dark: 0x3DC47E)
    static let pillWarningText = dynamic(light: 0x8A5A00, dark: 0xF0A73A)
    static let pillDangerText = dynamic(light: 0xB3261E, dark: 0xF26B6B)
    static let pillAccentText = dynamic(light: 0x1F56C9, dark: 0x7FA8F8)

    /// Window canvas behind the panels. Dark #0B0C0E sits 8.9 L* below
    /// the dark surface — the old #131416 was only 4.0 L* below it, so
    /// cards never lifted off the window.
    static let canvas = dynamic(light: 0xF5F6F8, dark: 0x0B0C0E)
    /// Panel fill. Dark #1E2025, 4.8 L* below the elevated rung.
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x1E2025)
    /// Floating fill: the rung above a panel. The status bar's under-glass
    /// fill and any hover fill that must read on a panel. Light mode needs
    /// no extra rung — white on white is separated by the border.
    static let elevated = dynamic(light: 0xFFFFFF, dark: 0x282A30)
    /// Panel border and table rules. Dark needs a stronger white edge
    /// (12%) than light's black edge (8.5%) to read at all.
    static let border = adaptiveOpacity(light: 0.085, dark: 0.12)
    /// Separators inside a panel.
    static let hairline = adaptiveOpacity(light: 0.065, dark: 0.10)
    /// Track behind bars and meters; also hover and inset fills.
    static let fill = adaptiveOpacity(light: 0.055, dark: 0.08)

    /// Small-text greys with real contrast in both modes. System `.secondary`
    /// / `.tertiary` fall to ≈3.9:1 / ≈2.4:1 in light mode and ≈3.8:1 for
    /// tertiary in dark mode — too dim for 11–12pt text. These hold ≥4.5:1
    /// (secondary) and ≥4.3:1 (tertiary) on both surfaces; measured, not guessed.
    static let secondaryText = dynamic(light: 0x616161, dark: 0xC6C6C6)
    static let tertiaryText = dynamic(light: 0x737373, dark: 0x9F9F9F)

    // MARK: Altitude gradients (5.0)

    /// The four stops of the hero gradient: Cruising in light mode, Low
    /// Orbit in dark mode. 180° vertical, stops at 0/33/67/100% (Yasir
    /// "one climb, ten skies"). Only these two sets are tokenised for 5.0;
    /// the other eight stay in the plan as spares.
    private static let altitudeHeroStops: [(light: UInt32, dark: UInt32)] = [
        (0x64C5FC, 0x1C458E),
        (0x59BEFD, 0x113B7D),
        (0x4B9EF4, 0x102C6A),
        (0x3A86EB, 0x0E235E),
    ]

    /// Full-strength hero gradient for the overview card background.
    static let altitudeHero = LinearGradient(
        stops: altitudeHeroStops.enumerated().map { index, stop in
            .init(color: dynamic(light: stop.light, dark: stop.dark), location: Double(index) / 3)
        },
        startPoint: .top, endPoint: .bottom
    )

    /// Per-series area fills for the traffic chart (H3): each direction gets
    /// its own series colour fading to transparent, so the two areas are
    /// distinguishable without the lines. Opacity starts at 0.18 in light
    /// mode and 0.35 in dark (M5) — the old shared altitude fill at 0.25
    /// was near-invisible on the dark panel.
    /// Hex pairs mirror `series2` / `accent` above; keep them in step.
    static let downloadArea = areaGradient(light: 0x14A39A, dark: 0x3CC7BC, lightOpacity: 0.18, darkOpacity: 0.35)
    static let uploadArea = areaGradient(light: 0x2F6BEB, dark: 0x5B8DF6, lightOpacity: 0.18, darkOpacity: 0.35)

    /// One series colour fading top → transparent, with a per-appearance
    /// starting opacity: a single alpha cannot be both faint on white and
    /// visible on the dark panel.
    private static func areaGradient(light: UInt32, dark: UInt32, lightOpacity: CGFloat, darkOpacity: CGFloat) -> LinearGradient {
        let top = Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light).withAlphaComponent(isDark ? darkOpacity : lightOpacity)
        })
        return LinearGradient(
            stops: [.init(color: top, location: 0), .init(color: .clear, location: 1)],
            startPoint: .top, endPoint: .bottom
        )
    }

    /// Text on the hero gradient: dark ink in light mode (worst stop 5.08:1),
    /// white in dark mode (worst stop 9.17:1). Threshold from the plan:
    /// L ≤ 0.18 white, L ≥ 0.22 ink — no altitude stop falls in between.
    static let altitudeHeroText = dynamic(light: 0x131416, dark: 0xFFFFFF)

    /// Ring track on the hero gradient. The normal `fill` (primary 5.5%) is
    /// too faint on a saturated blue; 14% reads in both modes.
    static let altitudeHeroTrack = Color.primary.opacity(0.14)

    // MARK: Shape and spacing

    static let panelRadius: CGFloat = 12
    static let controlRadius: CGFloat = 7
    /// Height of a trailing row control — the compact pill, and the row
    /// pickers and switches sit in. Full-width CTA pills stay 40; the two
    /// heights are the whole system (Batch H; settings rows mixed 40pt
    /// pills with ~26pt native controls before).
    static let controlHeight: CGFloat = 32
    static let pagePadding: CGFloat = 28
    /// Approximate height of a `PageHeader` with its insets, reserved when a page
    /// centres an empty state below it.
    static let pageHeaderHeight: CGFloat = 92
    static let gap: CGFloat = 16

    // MARK: Type

    /// Small secondary label above a value. Satoshi (Fontshare, see AppFonts).
    static let label: Font = .custom(AppFonts.ui, size: 11.5).weight(.medium)
    /// Panel heading.
    static let heading: Font = .custom(AppFonts.ui, size: 13).weight(.semibold)
    /// Body copy and table cells.
    static let body: Font = .custom(AppFonts.ui, size: 13)
    /// UI text in Satoshi at an explicit size. The text scale is closed —
    /// 11 / 11.5 / 12 / 12.5 / 13 / 14 / 15 / 17 / 18 / 20 / 24, one size one
    /// role; a new size needs a reason, not a quiet inline `.custom`.
    /// The named tokens (`label`, `heading`, `body`) cover the three most
    /// common roles; everything else funnels through here.
    static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .custom(AppFonts.ui, size: size).weight(weight)
    }

    /// Inline figures below the hero scale: Satoshi with tabular figures, so
    /// columns of numbers stay aligned. Satoshi ships a real `tnum` feature —
    /// all ten digits substitute to equal-width `.tf` variants (verified
    /// against the Fontshare file) — so `.monospacedDigit()` genuinely works
    /// here. Default weight matches `number(_:)`.
    static func figure(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .custom(AppFonts.ui, size: size).weight(weight).monospacedDigit()
    }

    /// Hero figures only — Clash Display, 20pt and up. Clash Display has no
    /// `tnum` feature (verified against the Fontshare file), so the
    /// `.monospacedDigit()` this used to carry was a silent no-op and is
    /// gone; a single large figure needs no column alignment anyway.
    /// Anything below 20pt is an inline figure and goes through `figure(_:)`.
    static func number(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .custom(AppFonts.display, size: size).weight(weight)
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        })
    }

    /// Opacity that differs by appearance: `Color.primary.opacity()` is
    /// one value for both modes, but dark panels need a stronger white
    /// edge and a stronger track to read at all.
    private static func adaptiveOpacity(light: CGFloat, dark: CGFloat) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor.labelColor.withAlphaComponent(isDark ? dark : light)
        })
    }
}

private extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
