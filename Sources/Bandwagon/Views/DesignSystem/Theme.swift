import AppKit
import SwiftUI

/// Design tokens.
/// - Dark mode: Refined three-tier graphite grey hierarchy (no dead `#000000` black):
///   Sidebar `#131417` → Main Canvas `#18191D` → Card Surface `#202227` + `1px` `white.opacity(0.06)` micro-border.
/// - Light mode: Symmetrical three-tier cool-neutral hierarchy:
///   Sidebar `#F3F4F6` → Main Canvas `#F8F9FB` → Pure White Card `#FFFFFF` + `1px` `black.opacity(0.06)` fine border.
enum Theme {
    // MARK: Colour

    static let accent = dynamic(light: 0x2F6BEB, dark: 0x5B8DF6)
    static let series2 = dynamic(light: 0x14A39A, dark: 0x3CC7BC)

    static let success = dynamic(light: 0x1E9E5A, dark: 0x3DC47E)
    static let warning = dynamic(light: 0xC97A0A, dark: 0xF0A73A)
    static let danger = dynamic(light: 0xD93B3B, dark: 0xF26B6B)

    static let accentFill = dynamic(light: 0x2F6BEB, dark: 0x2B5BD7)

    static let pillSuccessText = dynamic(light: 0x157347, dark: 0x3DC47E)
    static let pillWarningText = dynamic(light: 0x8A5A00, dark: 0xF0A73A)
    static let pillDangerText = dynamic(light: 0xB3261E, dark: 0xF26B6B)
    static let pillAccentText = dynamic(light: 0x1F56C9, dark: 0x7FA8F8)

    /// Main canvas behind cards: cool `#F8F9FB` in Light, graphite `#18191D` in Dark.
    static let canvas = dynamic(light: 0xF8F9FB, dark: 0x18191D, lightContrast: 0xECEEF2, darkContrast: 0x121316)
    /// Card surface: pure white `#FFFFFF` in Light, lifted graphite `#202227` in Dark.
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x202227)
    /// Floating surface (inspector, status popover, modal sheet): `#FFFFFF` / `#282B31`.
    static let elevated = dynamic(light: 0xFFFFFF, dark: 0x282B31)
    /// 1px micro-border separating cards from canvas: `black.opacity(0.06)` in Light, `white.opacity(0.06)` in Dark.
    static let border = dynamicAlpha(
        light: 0x000000, lightAlpha: 0.06,
        dark: 0xFFFFFF, darkAlpha: 0.06,
        lightContrast: 0x000000, lightContrastAlpha: 0.16,
        darkContrast: 0xFFFFFF, darkContrastAlpha: 0.18
    )
    /// Vertical rule between full-height sidebar and main canvas (`0.06` opacity in both modes).
    static let sidebarDivider = dynamicAlpha(
        light: 0x000000, lightAlpha: 0.06,
        dark: 0xFFFFFF, darkAlpha: 0.06,
        lightContrast: 0x000000, lightContrastAlpha: 0.16,
        darkContrast: 0xFFFFFF, darkContrastAlpha: 0.18
    )
    /// Hairline dividers inside grouped cards.
    static let hairline = adaptiveOpacity(light: 0.055, dark: 0.06, lightContrast: 0.14, darkContrast: 0.18)
    /// Track behind bars and meters; also subtle fills.
    static let fill = adaptiveOpacity(light: 0.06, dark: 0.08, lightContrast: 0.13, darkContrast: 0.14)

    // MARK: Material layer

    static let panelGradientTop = dynamic(light: 0xFFFFFF, dark: 0x23252B)
    static let panelGradientBottom = dynamic(light: 0xFCFCFE, dark: 0x1E2025)
    static let panelGradient = LinearGradient(
        stops: [
            .init(color: panelGradientTop, location: 0),
            .init(color: panelGradientBottom, location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    static let panelHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.70, dark: 0xFFFFFF, darkAlpha: 0.08), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0.01), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    static let panelShadowContact = dynamicAlpha(light: 0x000000, lightAlpha: 0.03, dark: 0x000000, darkAlpha: 0.24)
    static let panelShadowAmbient = dynamicAlpha(light: 0x000000, lightAlpha: 0.04, dark: 0x000000, darkAlpha: 0.16)
    static let insetSurface = dynamic(light: 0xF1F2F6, dark: 0x25272D, lightContrast: 0xE4E6EE, darkContrast: 0x2D3037)
    static let rowHover = adaptiveOpacity(light: 0.035, dark: 0.055, lightContrast: 0.08, darkContrast: 0.11)
    static let rowPressed = adaptiveOpacity(light: 0.065, dark: 0.085, lightContrast: 0.12, darkContrast: 0.15)
    static let statusBarUnderlay = dynamicAlpha(
        light: 0xDCE0E8, lightAlpha: 1, dark: 0x282B31, darkAlpha: 0.65,
        lightContrast: 0xCCD1DC, lightContrastAlpha: 1,
        darkContrast: 0x282B31, darkContrastAlpha: 0.75
    )

    // MARK: Control material & 7pt Micro-Fill Buttons

    static let controlSurface = dynamic(light: 0xF0F1F5, dark: 0x2E3036, lightContrast: 0xE5E7ED, darkContrast: 0x363940)
    static let controlSurfaceHover = dynamic(light: 0xE7E9EF, dark: 0x353840)
    static let controlSurfacePressed = dynamic(light: 0xDFE1E8, dark: 0x2A2C32)
    static let controlBorder = adaptiveOpacity(light: 0.08, dark: 0.10, lightContrast: 0.18, darkContrast: 0.22)

    /// Borderless 7pt micro-fill button & dropdown surface (`white.opacity(0.08)` in Dark, hover `0.13`).
    static let subtleButtonFill = dynamicAlpha(
        light: 0x000000, lightAlpha: 0.055,
        dark: 0xFFFFFF, darkAlpha: 0.08,
        lightContrast: 0x000000, lightContrastAlpha: 0.11,
        darkContrast: 0xFFFFFF, darkContrastAlpha: 0.14
    )
    static let subtleButtonHover = dynamicAlpha(
        light: 0x000000, lightAlpha: 0.095,
        dark: 0xFFFFFF, darkAlpha: 0.13,
        lightContrast: 0x000000, lightContrastAlpha: 0.16,
        darkContrast: 0xFFFFFF, darkContrastAlpha: 0.20
    )
    static let subtleButtonPressed = dynamicAlpha(
        light: 0x000000, lightAlpha: 0.13,
        dark: 0xFFFFFF, darkAlpha: 0.17
    )

    static let controlHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.80, dark: 0xFFFFFF, darkAlpha: 0.10), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0.02), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    static let controlShadow = dynamicAlpha(light: 0x000000, lightAlpha: 0.06, dark: 0x000000, darkAlpha: 0.22)
    static let primaryGradientTop = dynamic(light: 0x356FEC, dark: 0x3C68DA)
    static let primaryGradientBottom = dynamic(light: 0x2B62D8, dark: 0x2752C2)
    static let primaryGradient = LinearGradient(
        stops: [
            .init(color: primaryGradientTop, location: 0),
            .init(color: primaryGradientBottom, location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    static let primaryHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.18, dark: 0xFFFFFF, darkAlpha: 0.18), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0), location: 0.5),
            .init(color: dynamicAlpha(light: 0x000000, lightAlpha: 0.12, dark: 0x000000, darkAlpha: 0.12), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    static let primaryShadow = dynamicAlpha(light: 0x000000, lightAlpha: 0.10, dark: 0x000000, darkAlpha: 0.24)
    /// Neutral segmented track & soft white / lifted-graphite thumb.
    static let segmentedTrack = dynamic(light: 0xEFF0F4, dark: 0x2A2C33, lightContrast: 0xE3E5EC, darkContrast: 0x24262C)
    static let segmentedSelected = dynamic(light: 0xFFFFFF, dark: 0x3A3D47)
    static let focusRing = accent.opacity(0.85)

    // MARK: Icon chips

    enum IconTone {
        case connection, clients, automation, appearance, menuBar, advanced, update

        var baseHex: UInt32 {
            switch self {
            case .connection: 0x2F6BEB
            case .clients: 0x0E7F78
            case .automation: 0x685DD0
            case .appearance: 0x7162AD
            case .menuBar: 0x24779B
            case .advanced: 0xB45F06
            case .update: 0x168049
            }
        }

        var base: Color { dynamic(light: baseHex, dark: baseHex) }

        var gradient: LinearGradient {
            LinearGradient(
                stops: [
                    .init(color: base, location: 0),
                    .init(
                        color: dynamic(
                            light: darkened(baseHex, by: 0.14),
                            dark: darkened(baseHex, by: 0.18)
                        ),
                        location: 1
                    ),
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
    }

    static let iconShadow = dynamicAlpha(light: 0x000000, lightAlpha: 0.10, dark: 0x000000, darkAlpha: 0.18)
    static let iconEdgeHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.22, dark: 0xFFFFFF, darkAlpha: 0.22), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0), location: 0.5),
            .init(color: dynamicAlpha(light: 0x000000, lightAlpha: 0.16, dark: 0x000000, darkAlpha: 0.16), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )

    // MARK: Three-Tier Sidebar & Modal Sheet Tokens

    /// Tier-1 sidebar surface: `#F3F4F6` cool light grey in Light mode, `#131417` deep graphite in Dark mode.
    static let sidebarBackdrop = dynamicAlpha(
        light: 0xF3F4F6, lightAlpha: 0.94,
        dark: 0x131417, darkAlpha: 0.96,
        lightContrast: 0xE7E9EE, lightContrastAlpha: 0.97,
        darkContrast: 0x101114, darkContrastAlpha: 0.98
    )
    /// Soft neutral rounded capsule fill for active sidebar rows: cool neutral wash, zero blue border.
    static let sidebarNeutralSelection = adaptiveOpacity(light: 0.065, dark: 0.095, lightContrast: 0.12, darkContrast: 0.16)
    /// Subtle neutral hover wash on unselected sidebar rows.
    static let sidebarNeutralHover = adaptiveOpacity(light: 0.038, dark: 0.055, lightContrast: 0.08, darkContrast: 0.10)
    /// Flat recessed input field fill inside centered Modal Sheets.
    static let sheetFieldFill = dynamic(light: 0xF3F4F7, dark: 0x18191D, lightContrast: 0xE8EAF0, darkContrast: 0x141519)

    static let sidebarSelection = dynamicAlpha(light: 0x2F6BEB, lightAlpha: 0.11, dark: 0x5B8DF6, darkAlpha: 0.16)
    static let sidebarHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.50, dark: 0xFFFFFF, darkAlpha: 0.08), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    static let sidebarPressed = adaptiveOpacity(light: 0.10, dark: 0.12, lightContrast: 0.16, darkContrast: 0.18)

    static let secondaryText = dynamic(light: 0x595959, dark: 0xC6C6C6, lightContrast: 0x4A4A4A, darkContrast: 0xDEDEDE)
    static let tertiaryText = dynamic(light: 0x686868, dark: 0x9F9F9F, lightContrast: 0x525252, darkContrast: 0xBDBDBD)

    // MARK: Cohesive Slate-Blue Chart Series

    static let chartDownload = dynamic(light: 0x2E5077, dark: 0x6B93C0)
    static let chartUpload = dynamic(light: 0xA3B8CC, dark: 0x465A70)

    private static let altitudeHeroStops: [(light: UInt32, dark: UInt32)] = [
        (0x64C5FC, 0x1C458E),
        (0x59BEFD, 0x113B7D),
        (0x4B9EF4, 0x102C6A),
        (0x3A86EB, 0x0E235E),
    ]

    static let altitudeHero = LinearGradient(
        stops: altitudeHeroStops.enumerated().map { index, stop in
            .init(color: dynamic(light: stop.light, dark: stop.dark), location: Double(index) / 3)
        },
        startPoint: .top, endPoint: .bottom
    )

    static let downloadArea = areaGradient(light: 0x2E5077, dark: 0x6B93C0, lightOpacity: 0.16, darkOpacity: 0.28)
    static let uploadArea = areaGradient(light: 0xA3B8CC, dark: 0x465A70, lightOpacity: 0.16, darkOpacity: 0.24)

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

    static let altitudeHeroText = dynamic(light: 0x131416, dark: 0xFFFFFF)
    static let altitudeHeroTrack = Color.primary.opacity(0.14)
    static let altitudeHeroWash = dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.18, dark: 0xFFFFFF, darkAlpha: 0)

    // MARK: Shape and spacing

    static let panelRadius: CGFloat = 12
    static let controlRadius: CGFloat = 7
    static let fieldRadius: CGFloat = 9
    static let chipRadius: CGFloat = 9
    static let controlHeight: CGFloat = 32
    static let sheetFieldHeight: CGFloat = 36

    enum ButtonSize {
        case large
        case medium
        case small

        var height: CGFloat {
            switch self {
            case .large: 38
            case .medium: 32
            case .small: 28
            }
        }

        var horizontalPadding: CGFloat {
            switch self {
            case .large: 20
            case .medium: 16
            case .small: 12
            }
        }

        var minWidth: CGFloat {
            switch self {
            case .large: 120
            case .medium: 84
            case .small: 58
            }
        }

        var cornerRadius: CGFloat {
            switch self {
            case .large: 19
            case .medium: 16
            case .small: 14
            }
        }

        var fontSize: CGFloat {
            switch self {
            case .large: 14
            case .medium: 13
            case .small: 12.5
            }
        }

        var fontWeight: Font.Weight {
            switch self {
            case .large, .medium: .semibold
            case .small: .medium
            }
        }
    }

    static let pagePadding: CGFloat = 28
    /// Top inset aligning 24pt top-bar controls (centerY = 17pt) with the native
    /// hidden-titlebar traffic lights (y = 9..23, centerY = 16pt).
    static let topBarInset: CGFloat = 5
    static let topChromeClearance: CGFloat = 52
    static let sidebarWidth: CGFloat = 216
    static let groupedRowHeight: CGFloat = 58
    static let groupedSubtitleRowHeight: CGFloat = 60
    static let groupedRowHorizontalPadding: CGFloat = 16
    static let groupedDividerLeading: CGFloat = 48
    static let groupedSectionSpacing: CGFloat = 24
    static let groupedHeadingSpacing: CGFloat = 8
    static let insetRadius: CGFloat = 10
    /// Symmetrical centered Settings column width (600pt).
    static let settingsColumnWidth: CGFloat = 600
    static let connectionSheetWidth: CGFloat = 440
    static let onboardingColumnWidth: CGFloat = 560
    static let detailSheetWidth: CGFloat = 560
    static let inspectorWidth: CGFloat = 392
    static let inspectorSplitThreshold: CGFloat = 960
    static let quickSwitcherWidth: CGFloat = 520
    static let clientTableHeaderHeight: CGFloat = 38
    static let clientTableRowHeight: CGFloat = 54
    static let overviewClientRowHeight: CGFloat = 44
    static let pageHeaderHeight: CGFloat = 112
    static let gap: CGFloat = 16

    // MARK: Type

    static let label: Font = .custom(AppFonts.ui, size: 11.5).weight(.medium)
    static let heading: Font = .custom(AppFonts.ui, size: 13).weight(.semibold)
    static let body: Font = .custom(AppFonts.ui, size: 13)

    static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .custom(AppFonts.ui, size: size).weight(weight)
    }

    static func figure(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .custom(AppFonts.ui, size: size).weight(weight).monospacedDigit()
    }

    static func number(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .custom(AppFonts.display, size: size).weight(weight)
    }

    private static var increasedContrast: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    }

    private static func dynamic(
        light: UInt32, dark: UInt32,
        lightContrast: UInt32? = nil, darkContrast: UInt32? = nil
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let hex: UInt32
            switch (isDark, increasedContrast) {
            case (false, true): hex = lightContrast ?? light
            case (true, true): hex = darkContrast ?? dark
            case (false, false): hex = light
            case (true, false): hex = dark
            }
            return NSColor(hex: hex)
        })
    }

    private static func adaptiveOpacity(
        light: CGFloat, dark: CGFloat,
        lightContrast: CGFloat? = nil, darkContrast: CGFloat? = nil
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let alpha: CGFloat
            switch (isDark, increasedContrast) {
            case (false, true): alpha = lightContrast ?? light
            case (true, true): alpha = darkContrast ?? dark
            case (false, false): alpha = light
            case (true, false): alpha = dark
            }
            return NSColor.labelColor.withAlphaComponent(alpha)
        })
    }

    private static func dynamicAlpha(
        light: UInt32, lightAlpha: CGFloat,
        dark: UInt32, darkAlpha: CGFloat,
        lightContrast: UInt32? = nil, lightContrastAlpha: CGFloat? = nil,
        darkContrast: UInt32? = nil, darkContrastAlpha: CGFloat? = nil
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let hex: UInt32
            let alpha: CGFloat
            switch (isDark, increasedContrast) {
            case (false, true):
                hex = lightContrast ?? light
                alpha = lightContrastAlpha ?? lightAlpha
            case (true, true):
                hex = darkContrast ?? dark
                alpha = darkContrastAlpha ?? darkAlpha
            case (false, false):
                hex = light
                alpha = lightAlpha
            case (true, false):
                hex = dark
                alpha = darkAlpha
            }
            return NSColor(hex: hex).withAlphaComponent(alpha)
        })
    }

    private static func darkened(_ hex: UInt32, by fraction: Double) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            UInt32((Double((hex >> shift) & 0xFF) * (1 - fraction)).rounded())
        }
        return (channel(16) << 16) | (channel(8) << 8) | (channel(0))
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
