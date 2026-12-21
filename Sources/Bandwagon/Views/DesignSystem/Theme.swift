import AppKit
import SwiftUI

/// Design tokens. Aligns with Gemini macOS native dark minimalist visual
/// language while preserving the contrast-verified surface ladder pinned by
/// `ContrastRegression`.
enum Theme {
    // MARK: Colour

    /// The one action colour. Links, active meters, primary modal actions.
    static let accent = dynamic(light: 0x2F6BEB, dark: 0x5B8DF6)
    /// Second data series (download).
    static let series2 = dynamic(light: 0x14A39A, dark: 0x3CC7BC)

    static let success = dynamic(light: 0x1E9E5A, dark: 0x3DC47E)
    static let warning = dynamic(light: 0xC97A0A, dark: 0xF0A73A)
    static let danger = dynamic(light: 0xD93B3B, dark: 0xF26B6B)

    static let accentFill = dynamic(light: 0x2F6BEB, dark: 0x2B5BD7)

    static let pillSuccessText = dynamic(light: 0x157347, dark: 0x3DC47E)
    static let pillWarningText = dynamic(light: 0x8A5A00, dark: 0xF0A73A)
    static let pillDangerText = dynamic(light: 0xB3261E, dark: 0xF26B6B)
    static let pillAccentText = dynamic(light: 0x1F56C9, dark: 0x7FA8F8)

    /// Window canvas behind the panels.
    static let canvas = dynamic(light: 0xF1EDE3, dark: 0x0B0C0E, lightContrast: 0xE4DDD2, darkContrast: 0x0B0C0E)
    /// Panel fill.
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x1E2025)
    /// Floating fill (inspector, status popover, modal sheet surface).
    static let elevated = dynamic(light: 0xF3EEE6, dark: 0x282A30)
    /// Panel border and table rules.
    static let border = adaptiveOpacity(light: 0.10, dark: 0.12, lightContrast: 0.20, darkContrast: 0.24)
    /// Separators inside a panel and full-height sidebar divider.
    static let hairline = adaptiveOpacity(light: 0.08, dark: 0.10, lightContrast: 0.16, darkContrast: 0.20)
    /// Track behind bars and meters; also hover and inset fills.
    static let fill = adaptiveOpacity(light: 0.08, dark: 0.08, lightContrast: 0.14, darkContrast: 0.14)

    // MARK: Material layer

    static let panelGradientTop = dynamic(light: 0xFFFFFF, dark: 0x26282D)
    static let panelGradientBottom = dynamic(light: 0xFAFAFC, dark: 0x1C1E23)
    static let panelGradient = LinearGradient(
        stops: [
            .init(color: panelGradientTop, location: 0),
            .init(color: panelGradientBottom, location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    static let panelHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.70, dark: 0xFFFFFF, darkAlpha: 0.10), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0.02), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    static let panelShadowContact = dynamicAlpha(light: 0x000000, lightAlpha: 0.05, dark: 0x000000, darkAlpha: 0.28)
    static let panelShadowAmbient = dynamicAlpha(light: 0x000000, lightAlpha: 0.06, dark: 0x000000, darkAlpha: 0.16)
    static let insetSurface = dynamic(light: 0xE9EBF0, dark: 0x24262B, lightContrast: 0xDFE2E9, darkContrast: 0x2C2E34)
    static let rowHover = adaptiveOpacity(light: 0.05, dark: 0.06, lightContrast: 0.10, darkContrast: 0.11)
    static let rowPressed = adaptiveOpacity(light: 0.075, dark: 0.09, lightContrast: 0.14, darkContrast: 0.16)
    static let statusBarUnderlay = dynamicAlpha(
        light: 0xD9DEE6, lightAlpha: 1, dark: 0x282A30, darkAlpha: 0.55,
        lightContrast: 0xCBD2DE, lightContrastAlpha: 1,
        darkContrast: 0x282A30, darkContrastAlpha: 0.55
    )

    // MARK: Control material

    static let controlSurface = dynamic(light: 0xEFF0F2, dark: 0x2E3034, lightContrast: 0xE6E7EA, darkContrast: 0x36383E)
    static let controlSurfaceHover = dynamic(light: 0xE6E7EA, dark: 0x34363B)
    static let controlSurfacePressed = dynamic(light: 0xDEDFE3, dark: 0x2A2C30)
    static let controlBorder = adaptiveOpacity(light: 0.10, dark: 0.14, lightContrast: 0.20, darkContrast: 0.26)
    static let controlHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.80, dark: 0xFFFFFF, darkAlpha: 0.12), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0.02), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    static let controlShadow = dynamicAlpha(light: 0x000000, lightAlpha: 0.07, dark: 0x000000, darkAlpha: 0.22)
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
    static let segmentedTrack = adaptiveOpacity(light: 0.075, dark: 0.07, lightContrast: 0.13, darkContrast: 0.13)
    static let segmentedSelected = dynamic(light: 0xFFFFFF, dark: 0x34363D)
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
            case .update: 0x157A46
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

    // MARK: Gemini Minimalist Sidebar & Modal Sheet Tokens

    /// Full-height seamless sidebar surface: sits subtly above the main canvas
    /// without needing any horizontal titlebar or footer line.
    static let sidebarBackdrop = dynamic(light: 0xEAE5DB, dark: 0x131417, lightContrast: 0xDDD6C9, darkContrast: 0x131417)
    /// Soft neutral grey rounded capsule fill for active sidebar rows (replaces
    /// the old blue outline & blue wash on sidebar navigation items).
    static let sidebarNeutralSelection = adaptiveOpacity(light: 0.08, dark: 0.10, lightContrast: 0.14, darkContrast: 0.16)
    /// Subtle neutral hover wash on unselected sidebar rows.
    static let sidebarNeutralHover = adaptiveOpacity(light: 0.045, dark: 0.055, lightContrast: 0.09, darkContrast: 0.10)
    /// Flat recessed input field fill inside centered Modal Sheets (no nested container borders).
    static let sheetFieldFill = dynamic(light: 0xEFEFF3, dark: 0x17191E, lightContrast: 0xE5E6EC, darkContrast: 0x14161B)

    /// Accent wash kept for non-sidebar selections (client table selected row wash, quick switcher).
    static let sidebarSelection = dynamicAlpha(light: 0x2F6BEB, lightAlpha: 0.12, dark: 0x5B8DF6, darkAlpha: 0.16)
    static let sidebarHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.50, dark: 0xFFFFFF, darkAlpha: 0.08), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    static let sidebarPressed = adaptiveOpacity(light: 0.11, dark: 0.12, lightContrast: 0.17, darkContrast: 0.18)

    static let secondaryText = dynamic(light: 0x595959, dark: 0xC6C6C6, lightContrast: 0x4A4A4A, darkContrast: 0xDEDEDE)
    static let tertiaryText = dynamic(light: 0x686868, dark: 0x9F9F9F, lightContrast: 0x525252, darkContrast: 0xBDBDBD)

    // MARK: Altitude gradients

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

    static let downloadArea = areaGradient(light: 0x14A39A, dark: 0x3CC7BC, lightOpacity: 0.18, darkOpacity: 0.35)
    static let uploadArea = areaGradient(light: 0x2F6BEB, dark: 0x5B8DF6, lightOpacity: 0.18, darkOpacity: 0.35)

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
    /// Top clearance on full-bleed canvases under `.hiddenTitleBar`, keeping page
    /// titles clear of the top-left traffic lights / expand toggle and top-right status capsule.
    static let topChromeClearance: CGFloat = 46
    static let sidebarWidth: CGFloat = 216
    static let groupedRowHeight: CGFloat = 50
    static let groupedSubtitleRowHeight: CGFloat = 62
    static let groupedRowHorizontalPadding: CGFloat = 16
    static let groupedDividerLeading: CGFloat = 44
    static let groupedSectionSpacing: CGFloat = 22
    static let groupedHeadingSpacing: CGFloat = 8
    static let insetRadius: CGFloat = 10
    static let settingsColumnWidth: CGFloat = 640
    static let connectionSheetWidth: CGFloat = 440
    static let onboardingColumnWidth: CGFloat = 560
    static let detailSheetWidth: CGFloat = 560
    static let inspectorWidth: CGFloat = 392
    static let inspectorSplitThreshold: CGFloat = 960
    static let quickSwitcherWidth: CGFloat = 520
    static let clientTableHeaderHeight: CGFloat = 38
    static let clientTableRowHeight: CGFloat = 54
    static let overviewClientRowHeight: CGFloat = 52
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
