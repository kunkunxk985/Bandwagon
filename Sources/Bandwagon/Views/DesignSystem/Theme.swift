import AppKit
import SwiftUI

/// Design tokens. The look is a quiet data dashboard: hierarchy comes from
/// type — large tabular numbers over small secondary labels — and from a
/// four-rung dark surface ladder (canvas → surface → elevated) with a
/// hairline border on every panel. Batch I adds a derived material layer
/// over the unchanged base colours — a whisper of vertical gradient, a
/// top highlight edge and two soft shadows — so panels have thickness
/// without inventing a new ladder rung. Glass stays on the floating
/// layer only (hero, status bar). Every colour has a light and a dark
/// value; the dark ladder and the material contrasts are pinned by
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
    /// the dark surface. Light is a warm grey so white cards lift off it;
    /// increased contrast deepens that warm grey one more step. Dark values
    /// stay on the measured ladder.
    static let canvas = dynamic(light: 0xF1EDE3, dark: 0x0B0C0E, lightContrast: 0xE4DDD2, darkContrast: 0x0B0C0E)
    /// Panel fill. Dark #1E2025, 4.8 L* below the elevated rung.
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x1E2025)
    /// Floating fill. Dark is the rung above a panel. Light is warm paper,
    /// used by the inspector so it separates from the white cards without
    /// pretending to be lighter than white.
    static let elevated = dynamic(light: 0xF3EEE6, dark: 0x282A30)
    /// Panel border and table rules. Dark needs a stronger white edge
    /// (12%) than light's black edge (10%) to read at all.
    static let border = adaptiveOpacity(light: 0.10, dark: 0.12, lightContrast: 0.20, darkContrast: 0.24)
    /// Separators inside a panel.
    static let hairline = adaptiveOpacity(light: 0.08, dark: 0.10, lightContrast: 0.16, darkContrast: 0.20)
    /// Track behind bars and meters; also hover and inset fills. Light
    /// matches dark at 8%: at the old 5.5% the light track stepped only
    /// 4.9 L* off the surface against dark's 8.5 (Batch F, measured).
    static let fill = adaptiveOpacity(light: 0.08, dark: 0.08, lightContrast: 0.14, darkContrast: 0.14)

    // MARK: Material layer (Batch I)
    //
    // Thickness without a new ladder rung: every value below is derived
    // from the base surfaces (alpha overlays composited to solid hex), so
    // the 5.1.7 L* ladder and its ContrastRegression goldens stand. The
    // gradient's bright end stays below `elevated`; text floors are
    // asserted at both gradient ends.

    /// Panel gradient stops: surface lifted 3.5% toward white at the top,
    /// sunk 6% toward black at the bottom (dark). Light is white falling
    /// to a barely-cool grey; separation there is shadow and border.
    static let panelGradientTop = dynamic(light: 0xFFFFFF, dark: 0x26282D)
    static let panelGradientBottom = dynamic(light: 0xFAFAFC, dark: 0x1C1E23)
    static let panelGradient = LinearGradient(
        stops: [
            .init(color: panelGradientTop, location: 0),
            .init(color: panelGradientBottom, location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    /// Top inner highlight edge, drawn as a gradient stroke over the panel
    /// border: light from above, fading down the sides.
    static let panelHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.70, dark: 0xFFFFFF, darkAlpha: 0.10), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0.02), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    /// Two-layer panel shadow: contact (y 1, blur 2) plus ambient
    /// (dark y 10 blur 24 / light y 8 blur 20; radius and offset live at
    /// the use site, which reads the colour scheme).
    static let panelShadowContact = dynamicAlpha(light: 0x000000, lightAlpha: 0.05, dark: 0x000000, darkAlpha: 0.28)
    static let panelShadowAmbient = dynamicAlpha(light: 0x000000, lightAlpha: 0.06, dark: 0x000000, darkAlpha: 0.16)
    /// Recessed surface inside a panel: expanded forms, editors, link
    /// blocks. Dark is elevated at 55% over surface, composited solid.
    /// Light #E9EBF0 sits 5.3 L* below the panel bottom (Batch F; the
    /// old #F2F3F6 managed 2.5 and read as panel-coloured).
    static let insetSurface = dynamic(light: 0xE9EBF0, dark: 0x24262B, lightContrast: 0xDFE2E9, darkContrast: 0x2C2E34)
    /// Wash on a grouped/disclosure row under the pointer, and pressed.
    /// Light steps 4.5 / 6.6 L* off the surface (dark 6.3 / 9.4); the
    /// old 3.5% hover stepped 3.1 and barely registered.
    static let rowHover = adaptiveOpacity(light: 0.05, dark: 0.06, lightContrast: 0.10, darkContrast: 0.11)
    static let rowPressed = adaptiveOpacity(light: 0.075, dark: 0.09, lightContrast: 0.14, darkContrast: 0.16)
    /// Fill under the status bar's glass. Dark keeps the elevated-at-55%
    /// trick (7.1 L* off the canvas); light needs a solid deeper grey —
    /// elevated is white there, and white at 55% over the canvas
    /// separated by 1.7 L*, so only the top hairline drew the band.
    /// #D9DEE6 separates by 5.7 L* and still carries secondary text
    /// at 5.2:1 (Batch F, measured).
    static let statusBarUnderlay = dynamicAlpha(
        light: 0xD9DEE6, lightAlpha: 1, dark: 0x282A30, darkAlpha: 0.55,
        lightContrast: 0xCBD2DE, lightContrastAlpha: 1,
        darkContrast: 0x282A30, darkContrastAlpha: 0.55
    )

    // MARK: Control material (Batch I)
    //
    // Secondary buttons, popup buttons and fields share one control
    // surface instead of each inventing a grey. Composites of white/black
    // overlays on `surface`, pinned solid so contrast is assertable.

    static let controlSurface = dynamic(light: 0xEFF0F2, dark: 0x2E3034, lightContrast: 0xE6E7EA, darkContrast: 0x36383E)
    static let controlSurfaceHover = dynamic(light: 0xE6E7EA, dark: 0x34363B)
    static let controlSurfacePressed = dynamic(light: 0xDEDFE3, dark: 0x2A2C30)
    /// Control outline: firmer than the panel border, a control has to
    /// read as one.
    static let controlBorder = adaptiveOpacity(light: 0.10, dark: 0.14, lightContrast: 0.20, darkContrast: 0.26)
    /// Top inner highlight for controls, same light-from-above idea as
    /// `panelHighlight`, one step stronger.
    static let controlHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.80, dark: 0xFFFFFF, darkAlpha: 0.12), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0.02), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    static let controlShadow = dynamicAlpha(light: 0x000000, lightAlpha: 0.07, dark: 0x000000, darkAlpha: 0.22)
    /// Primary button gradient over `accentFill`. The light top only
    /// lifts 3% toward white: at 6% the white label falls to 4.29:1,
    /// under the 4.5:1 floor (measured; asserted in ContrastRegression).
    static let primaryGradientTop = dynamic(light: 0x356FEC, dark: 0x3C68DA)
    static let primaryGradientBottom = dynamic(light: 0x2B62D8, dark: 0x2752C2)
    static let primaryGradient = LinearGradient(
        stops: [
            .init(color: primaryGradientTop, location: 0),
            .init(color: primaryGradientBottom, location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    /// Inner edge light on the primary button: white 18% along the top,
    /// black 12% along the foot, one gradient stroke.
    static let primaryHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.18, dark: 0xFFFFFF, darkAlpha: 0.18), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0), location: 0.5),
            .init(color: dynamicAlpha(light: 0x000000, lightAlpha: 0.12, dark: 0x000000, darkAlpha: 0.12), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    /// Primary button drop shadow (y 1, blur 3 at the use site).
    static let primaryShadow = dynamicAlpha(light: 0x000000, lightAlpha: 0.10, dark: 0x000000, darkAlpha: 0.24)
    /// Segmented control track and its selected block. The selected block
    /// is a lifted neutral surface with an accent glyph, not a saturated
    /// system-blue slab.
    static let segmentedTrack = adaptiveOpacity(light: 0.075, dark: 0.07, lightContrast: 0.13, darkContrast: 0.13)
    static let segmentedSelected = dynamic(light: 0xFFFFFF, dark: 0x34363D)
    /// Keyboard focus ring colour; 2pt wide, offset 1pt at the use site.
    static let focusRing = accent.opacity(0.85)

    // MARK: Icon chips (Batch I)

    /// Function families for `IconChip`. Colour says what kind of thing a
    /// row is, never its state — state stays with `StatusPill`. One base
    /// for both modes: darkening it for dark mode drops the chip boundary
    /// against the dark panel under 3:1 (measured). Depth comes from the
    /// gradient's darkened foot, highlight and shadow instead.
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

        /// Base at the top, sunk toward black at the foot — deeper in
        /// dark mode, where the panel behind it is darker.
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

    /// Icon chip drop shadow (y 1, blur 2 at the use site).
    static let iconShadow = dynamicAlpha(light: 0x000000, lightAlpha: 0.10, dark: 0x000000, darkAlpha: 0.18)
    /// Icon chip inner edge: white 22% highlight along the top, black
    /// 16% shade along the foot, one gradient stroke.
    static let iconEdgeHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.22, dark: 0xFFFFFF, darkAlpha: 0.22), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0), location: 0.5),
            .init(color: dynamicAlpha(light: 0x000000, lightAlpha: 0.16, dark: 0x000000, darkAlpha: 0.16), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )

    // MARK: Sidebar (Batch I)

    /// Selected sidebar row fill. Hex pairs mirror `accent`; keep them in
    /// step. Dark needs the stronger wash — at 12% the selected row
    /// vanished into the sidebar material (user screenshot).
    static let sidebarSelection = dynamicAlpha(light: 0x2F6BEB, lightAlpha: 0.12, dark: 0x5B8DF6, darkAlpha: 0.16)
    /// Top inner highlight on the selected sidebar row.
    static let sidebarHighlight = LinearGradient(
        stops: [
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.50, dark: 0xFFFFFF, darkAlpha: 0.08), location: 0),
            .init(color: dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0, dark: 0xFFFFFF, darkAlpha: 0), location: 1),
        ],
        startPoint: .top, endPoint: .bottom
    )
    /// Pressed wash on an unselected sidebar row: the hover fill deepened
    /// by four points.
    static let sidebarPressed = adaptiveOpacity(light: 0.11, dark: 0.12, lightContrast: 0.17, darkContrast: 0.18)

    /// Small-text greys with real contrast in both modes. System `.secondary`
    /// / `.tertiary` fall to ≈3.9:1 / ≈2.4:1 in light mode and ≈3.8:1 for
    /// tertiary in dark mode — too dim for 11–12pt text. These hold ≥4.5:1
    /// on the light canvas, surface, panel gradient and inset surface
    /// (Batch F deepened the light pair when the canvas deepened;
    /// tertiary was 4.38:1 on the old canvas), ≥4.5/4.3:1 in dark, and
    /// the increased-contrast variants clear 7:1 / 6:1. Measured, not guessed.
    static let secondaryText = dynamic(light: 0x595959, dark: 0xC6C6C6, lightContrast: 0x4A4A4A, darkContrast: 0xDEDEDE)
    static let tertiaryText = dynamic(light: 0x686868, dark: 0x9F9F9F, lightContrast: 0x525252, darkContrast: 0xBDBDBD)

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

    /// Ring track on the hero gradient. The normal `fill` is too faint
    /// on a saturated blue; 14% reads in both modes.
    static let altitudeHeroTrack = Color.primary.opacity(0.14)

    /// Forecast strip wash on the light hero gradient. The verdict tint
    /// cannot separate there — safe green sits 0.4 L* off the gradient's
    /// foot at any opacity, same luminance, neighbouring hue — so the
    /// light strip lightens with white instead (18% steps 7.6 L* at the
    /// foot and lifts the ink headline to 6.6:1). Dark keeps the tint
    /// wash, which steps 3.5–5.4 L* there. Only read in light mode.
    static let altitudeHeroWash = dynamicAlpha(light: 0xFFFFFF, lightAlpha: 0.18, dark: 0xFFFFFF, darkAlpha: 0)

    // MARK: Shape and spacing

    static let panelRadius: CGFloat = 12
    /// Small-radius controls: hover washes, text actions, skeleton blocks.
    static let controlRadius: CGFloat = 7
    /// Fields, popup buttons, segmented tracks, search box (Batch I).
    /// Action buttons are capsules; everything you type or pick from is
    /// this 9pt rounded rectangle.
    static let fieldRadius: CGFloat = 9
    /// Icon chip corner (Batch I).
    static let chipRadius: CGFloat = 9
    /// The M control height: row pickers, switches, segmented controls
    /// and panel buttons sit in this one row height (Batch H/I).
    static let controlHeight: CGFloat = 32

    /// The three button sizes (Batch I). Every tappable control is one of
    /// these; call sites pick a size, never a bare height. Named to stay
    /// clear of SwiftUI's own `ControlSize`, which still governs native
    /// pickers, segmented controls and switches.
    enum ButtonSize {
        /// The one main action on a page: onboarding, empty states,
        /// full-width form save.
        case large
        /// Default panel action; also the row-control height.
        case medium
        /// Inline actions in tables, banners and detail rows.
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
            case .small: 10
            }
        }

        var minWidth: CGFloat {
            switch self {
            case .large: 120
            case .medium: 88
            case .small: 64
            }
        }

        /// Capsule at L/M (radius is half the height); a quieter 8pt
        /// corner at S, where a capsule reads as a pill label.
        var cornerRadius: CGFloat {
            switch self {
            case .large: 19
            case .medium: 16
            case .small: 8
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
    /// Inset-grouped rhythm (Batch I-2): settings and detail rows share
    /// one row height, text edge and divider inset, so a group reads as
    /// one surface instead of a stack of single-row cards.
    static let groupedRowHeight: CGFloat = 52
    static let groupedSubtitleRowHeight: CGFloat = 62
    static let groupedRowHorizontalPadding: CGFloat = 16
    static let groupedDividerLeading: CGFloat = 60
    static let groupedSectionSpacing: CGFloat = 22
    static let groupedHeadingSpacing: CGFloat = 8
    /// Recessed form/editor surface inside a panel or group.
    static let insetRadius: CGFloat = 10
    /// Settings column: capped at a System Settings-like reading width
    /// and centred in the detail area; wider rows only stretch the gap
    /// between a label and its control.
    static let settingsColumnWidth: CGFloat = 640
    /// Focused-task column for onboarding; centred on purpose.
    static let onboardingColumnWidth: CGFloat = 560
    static let detailSheetWidth: CGFloat = 560
    /// Trailing inspector column width: compact enough to keep all six
    /// client columns readable side-by-side at default window width.
    static let inspectorWidth: CGFloat = 392
    /// Detail pane width above which the inspector docks side-by-side;
    /// narrower windows float it as a slide-over drawer instead of crushing the table.
    static let inspectorSplitThreshold: CGFloat = 960
    /// Spotlight-style ⌘K quick switcher card width.
    static let quickSwitcherWidth: CGFloat = 520
    /// Clients table rhythm: a quiet header over slightly tighter rows.
    static let clientTableHeaderHeight: CGFloat = 38
    static let clientTableRowHeight: CGFloat = 54
    /// Overview top-client rows match the grouped row height.
    static let overviewClientRowHeight: CGFloat = 52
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

    /// Whether the system Increase Contrast setting is on. Read inside
    /// the colour providers at draw time: the app pins a concrete
    /// aqua/darkAqua appearance (see WindowChrome), so the appearance
    /// handed to a provider never carries the high-contrast variant —
    /// the workspace flag is the only signal. AppearanceBridge watches
    /// the accessibility-options notification and forces a redraw when
    /// it flips.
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

    /// Opacity that differs by appearance: `Color.primary.opacity()` is
    /// one value for both modes, but dark panels need a stronger white
    /// edge and a stronger track to read at all.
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

    /// A hex colour at a per-appearance alpha: highlights and shadows,
    /// where the colour is white or black in both modes and only the
    /// strength changes.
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

    /// A hex colour sunk toward black by a fraction, for gradient feet.
    private static func darkened(_ hex: UInt32, by fraction: Double) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            UInt32((Double((hex >> shift) & 0xFF) * (1 - fraction)).rounded())
        }
        return (channel(16) << 16) | (channel(8) << 8) | channel(0)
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
