import Foundation

/// Locks the DESIGN.md accessibility baseline to numbers.
///
/// The small-text tokens must hold their contrast on both surfaces in both
/// modes: secondaryText >= 4.5:1, tertiaryText >= 4.3:1 (the values measured
/// in Theme.swift's own comment). The hex pairs are parsed out of Theme.swift
/// so the test tracks the code, and pinned as golden values so a deliberate
/// token change has to update this test on purpose.
///
/// Deliberately NOT asserted here: white text on the primary button in dark
/// mode (Theme.accent 0x5B8DF6) is 3.19:1, below the 4.5:1 baseline. That gap
/// is a known finding (see the text audit); it is fixed by the accentFill
/// token on the UI batch-2 branch, not on main.
@main
struct ContrastRegression {
    struct HexPair: Equatable {
        var light: UInt32
        var dark: UInt32
        var lightContrast: UInt32? = nil
        var darkContrast: UInt32? = nil
    }

    struct AlphaPair: Equatable {
        var light: Double
        var dark: Double
        var lightContrast: Double? = nil
        var darkContrast: Double? = nil
    }

    static func main() throws {
        let theme = try source("Sources/Bandwagon/Views/DesignSystem/Theme.swift")
        let secondary = try pair(theme, "secondaryText")
        let tertiary = try pair(theme, "tertiaryText")
        let canvas = try pair(theme, "canvas")
        let surface = try pair(theme, "surface")
        let elevated = try pair(theme, "elevated")

        require(
            secondary == HexPair(light: 0x595959, dark: 0xC6C6C6, lightContrast: 0x4A4A4A, darkContrast: 0xDEDEDE),
            "secondaryText hex drifted; update this test's golden values on purpose"
        )
        require(
            tertiary == HexPair(light: 0x686868, dark: 0x9F9F9F, lightContrast: 0x525252, darkContrast: 0xBDBDBD),
            "tertiaryText hex drifted; update this test's golden values on purpose"
        )
        require(
            canvas == HexPair(light: 0xECEEF2, dark: 0x0B0C0E, lightContrast: 0xE2E5EB, darkContrast: 0x0B0C0E),
            "canvas hex drifted; update this test's golden values on purpose"
        )
        require(
            surface == HexPair(light: 0xFFFFFF, dark: 0x1E2025),
            "surface hex drifted; update this test's golden values on purpose"
        )
        require(
            elevated == HexPair(light: 0xFFFFFF, dark: 0x282A30),
            "elevated hex drifted; update this test's golden values on purpose"
        )

        for (name, token, floor) in [
            ("secondaryText", secondary, 4.5),
            ("tertiaryText", tertiary, 4.3),
        ] as [(String, HexPair, Double)] {
            for (mode, fg, bg) in [
                ("light/surface", token.light, surface.light),
                ("light/canvas", token.light, canvas.light),
                ("dark/surface", token.dark, surface.dark),
                ("dark/canvas", token.dark, canvas.dark),
                ("dark/elevated", token.dark, elevated.dark),
            ] as [(String, UInt32, UInt32)] {
                let ratio = contrast(fg, bg)
                require(
                    ratio >= floor,
                    "\(name) on \(mode) is \(String(format: "%.2f", ratio)):1, below the \(floor):1 floor"
                )
            }
        }

        // Dark surface ladder (decheapening): the old canvas #131416 and
        // surface #1B1C1F sat 4.0 L* apart, so cards never lifted off the
        // window — measured on the user's screenshots. Each rung must be
        // visibly lighter than the one below it: canvas → surface ≥ 7 L*,
        // surface → elevated ≥ 4 L*.
        let ladder = lightness(surface.dark) - lightness(canvas.dark)
        require(
            ladder >= 7,
            "dark surface must sit at least 7 L* above dark canvas, got \(String(format: "%.1f", ladder))"
        )
        let rise = lightness(elevated.dark) - lightness(surface.dark)
        require(
            rise >= 4,
            "dark elevated must sit at least 4 L* above dark surface, got \(String(format: "%.1f", rise))"
        )

        // Batch I (texture foundation): surfaces gain thickness from a
        // derived gradient/highlight/shadow layer over the unchanged base
        // colours. The gradient ends are the worst case for text, so the
        // small-text floors must hold there too, in both modes.
        let panelTop = try pair(theme, "panelGradientTop")
        let panelBottom = try pair(theme, "panelGradientBottom")
        require(
            panelTop == HexPair(light: 0xFFFFFF, dark: 0x26282D) &&
            panelBottom == HexPair(light: 0xFAFAFC, dark: 0x1C1E23),
            "panel gradient stops drifted; update this test's golden values on purpose"
        )
        for (name, token, floor) in [
            ("secondaryText", secondary, 4.5),
            ("tertiaryText", tertiary, 4.3),
        ] as [(String, HexPair, Double)] {
            for (mode, fg, bg) in [
                ("light/panelTop", token.light, panelTop.light),
                ("light/panelBottom", token.light, panelBottom.light),
                ("dark/panelTop", token.dark, panelTop.dark),
                ("dark/panelBottom", token.dark, panelBottom.dark),
            ] as [(String, UInt32, UInt32)] {
                let ratio = contrast(fg, bg)
                require(
                    ratio >= floor,
                    "\(name) on \(mode) is \(String(format: "%.2f", ratio)):1, below the \(floor):1 floor"
                )
            }
        }
        // The gradient must not invent a new ladder rung: its bright end
        // stays below elevated, its dark end stays above canvas.
        require(
            lightness(panelTop.dark) < lightness(elevated.dark) &&
            lightness(panelBottom.dark) > lightness(canvas.dark),
            "dark panel gradient must stay between canvas and elevated"
        )

        // Primary button gradient: white label at the brightest stop.
        let primaryTop = try pair(theme, "primaryGradientTop")
        let primaryBottom = try pair(theme, "primaryGradientBottom")
        require(
            primaryTop == HexPair(light: 0x356FEC, dark: 0x3C68DA) &&
            primaryBottom == HexPair(light: 0x2B62D8, dark: 0x2752C2),
            "primary gradient stops drifted; update this test's golden values on purpose"
        )
        for (mode, bg) in [
            ("light/primaryTop", primaryTop.light),
            ("light/primaryBottom", primaryBottom.light),
            ("dark/primaryTop", primaryTop.dark),
            ("dark/primaryBottom", primaryBottom.dark),
        ] as [(String, UInt32)] {
            let ratio = contrast(0xFFFFFF, bg)
            require(
                ratio >= 4.5,
                "white label on \(mode) is \(String(format: "%.2f", ratio)):1, below the 4.5:1 floor"
            )
        }

        // Icon chips: white glyph on the family colour, and the chip
        // boundary against the dark panel it sits on.
        let iconGoldens: [(String, UInt32)] = [
            ("connection", 0x2F6BEB),
            ("clients", 0x0E7F78),
            ("automation", 0x685DD0),
            ("appearance", 0x7162AD),
            ("menuBar", 0x24779B),
            ("advanced", 0xB45F06),
            ("sync", 0x0E7C86),
            ("update", 0x157A46),
        ]
        for (tone, golden) in iconGoldens {
            let base = try iconBase(theme, tone)
            require(
                base == golden,
                "icon tone \(tone) hex drifted; update this test's golden values on purpose"
            )
            let glyph = contrast(0xFFFFFF, base)
            require(
                glyph >= 4.5,
                "white glyph on icon tone \(tone) is \(String(format: "%.2f", glyph)):1, below the 4.5:1 floor"
            )
            let boundary = contrast(base, surface.dark)
            require(
                boundary >= 3.0,
                "icon tone \(tone) against dark surface is \(String(format: "%.2f", boundary)):1, below the 3:1 floor"
            )
        }

        // Control surface carries primary text (secondary buttons, fields).
        let controlSurface = try pair(theme, "controlSurface")
        require(
            controlSurface == HexPair(light: 0xEFF0F2, dark: 0x2E3034, lightContrast: 0xE6E7EA, darkContrast: 0x36383E),
            "controlSurface hex drifted; update this test's golden values on purpose"
        )
        let controlLight = contrast(0x000000, controlSurface.light)
        require(
            controlLight >= 7,
            "primary text on light controlSurface is \(String(format: "%.2f", controlLight)):1, below the 7:1 floor"
        )
        let controlDark = contrast(0xFFFFFF, controlSurface.dark)
        require(
            controlDark >= 7,
            "primary text on dark controlSurface is \(String(format: "%.2f", controlDark)):1, below the 7:1 floor"
        )

        // Batch F (light-mode parity): 5.1.7 built the dark ladder and
        // left light at canvas → surface ΔL* 3.1, with the panel's bottom
        // edge only 1.5 L* off the canvas. Light gets the same measurable
        // steps: canvas → surface ≥ 5.5 L*, panel bottom → canvas ≥ 4 L*,
        // and the alpha steps (fill / hover / pressed / hairline / border)
        // composited on the light surface must separate like their dark
        // counterparts do (dark fill 8.5, hover 6.3, pressed 9.4 L*).
        let lightLadder = lightness(surface.light) - lightness(canvas.light)
        require(
            lightLadder >= 5.5,
            "light surface must sit at least 5.5 L* above light canvas, got \(String(format: "%.1f", lightLadder))"
        )
        let lightPanelFoot = lightness(panelBottom.light) - lightness(canvas.light)
        require(
            lightPanelFoot >= 4,
            "light panel bottom must sit at least 4 L* above light canvas, got \(String(format: "%.1f", lightPanelFoot))"
        )
        for (name, floor) in [
            ("fill", 6.5), ("rowHover", 4.2), ("rowPressed", 6.0),
            ("hairline", 6.5), ("border", 8.0),
        ] as [(String, Double)] {
            let alpha = try alphaPair(theme, name)
            let step = lightness(surface.light) - lightness(composite(0x000000, alpha.light, surface.light))
            require(
                step >= floor,
                "light \(name) step on surface is \(String(format: "%.1f", step)) L*, below the \(floor) L* floor"
            )
        }
        // Inset surface inside a light panel: expanded forms and the
        // skeleton blocks must read as recessed, not as panel-coloured.
        let inset = try pair(theme, "insetSurface")
        let insetStep = lightness(panelBottom.light) - lightness(inset.light)
        require(
            insetStep >= 4.5,
            "light insetSurface must sit at least 4.5 L* below the panel bottom, got \(String(format: "%.1f", insetStep))"
        )
        // Status bar underlay: the light band was ΔL* 1.7 (dark 7.1) —
        // only the top hairline drew the edge. The underlay composite
        // over the canvas must separate in both modes.
        let underlay = try alphaColorPair(theme, "statusBarUnderlay")
        let underlayLight = abs(lightness(composite(underlay.light, underlay.lightAlpha, canvas.light)) - lightness(canvas.light))
        require(
            underlayLight >= 4.5,
            "light status bar underlay separates from canvas by \(String(format: "%.1f", underlayLight)) L*, below the 4.5 L* floor"
        )
        let underlayDark = abs(lightness(composite(underlay.dark, underlay.darkAlpha, canvas.dark)) - lightness(canvas.dark))
        require(
            underlayDark >= 6.5,
            "dark status bar underlay separates from canvas by \(String(format: "%.1f", underlayDark)) L*, below the 6.5 L* floor"
        )

        // Semantic colours as small text: the base success/warning read
        // 3.1–3.5:1 in light mode, so words use the pill text variants.
        // Pin the variants themselves at ≥4.5:1 on every surface a word
        // can land on, both modes, so a call site cannot drift back.
        for name in ["pillSuccessText", "pillWarningText", "pillDangerText", "pillAccentText"] {
            let token = try pair(theme, name)
            for (mode, fg, bg) in [
                ("light/surface", token.light, surface.light),
                ("light/canvas", token.light, canvas.light),
                ("light/panelBottom", token.light, panelBottom.light),
                ("dark/surface", token.dark, surface.dark),
                ("dark/canvas", token.dark, canvas.dark),
                ("dark/panelBottom", token.dark, panelBottom.dark),
            ] as [(String, UInt32, UInt32)] {
                let ratio = contrast(fg, bg)
                require(
                    ratio >= 4.5,
                    "\(name) on \(mode) is \(String(format: "%.2f", ratio)):1, below the 4.5:1 floor"
                )
            }
        }
        // Light small-text greys clear the full 4.5:1 bar on the deeper
        // light canvas too (tertiary was 4.38:1 on the old canvas).
        for (name, token) in [("secondaryText", secondary), ("tertiaryText", tertiary)] {
            for (bgName, bg) in [
                ("canvas", canvas.light), ("surface", surface.light),
                ("panelBottom", panelBottom.light), ("insetSurface", inset.light),
            ] as [(String, UInt32)] {
                let ratio = contrast(token.light, bg)
                require(
                    ratio >= 4.5,
                    "light \(name) on \(bgName) is \(String(format: "%.2f", ratio)):1, below the 4.5:1 floor"
                )
            }
        }

        // Increased contrast: the palette answers the system setting.
        // Text greys declare deeper variants that clear 7:1 (secondary)
        // and 6:1 (tertiary); edges and fills declare stronger alphas
        // than their base in both modes; the light canvas deepens.
        for (name, token, floor) in [
            ("secondaryText", secondary, 7.0),
            ("tertiaryText", tertiary, 6.0),
        ] as [(String, HexPair, Double)] {
            guard let lightIC = token.lightContrast, let darkIC = token.darkContrast else {
                print("FAIL \(name) declares no increased-contrast variants")
                exit(1)
            }
            for (mode, fg, bg) in [
                ("lightIC/canvas", lightIC, canvas.light),
                ("lightIC/surface", lightIC, surface.light),
                ("darkIC/canvas", darkIC, canvas.dark),
                ("darkIC/surface", darkIC, surface.dark),
            ] as [(String, UInt32, UInt32)] {
                let ratio = contrast(fg, bg)
                require(
                    ratio >= floor,
                    "\(name) \(mode) is \(String(format: "%.2f", ratio)):1, below the \(floor):1 floor"
                )
            }
        }
        for name in ["border", "hairline", "fill"] {
            let alpha = try alphaPair(theme, name)
            guard let lightIC = alpha.lightContrast, let darkIC = alpha.darkContrast else {
                print("FAIL \(name) declares no increased-contrast alphas")
                exit(1)
            }
            require(
                lightIC > alpha.light && darkIC > alpha.dark,
                "\(name) increased-contrast alphas must exceed the base alphas in both modes"
            )
        }
        guard let canvasLightIC = canvas.lightContrast else {
            print("FAIL canvas declares no increased-contrast light variant")
            exit(1)
        }
        require(
            lightness(canvasLightIC) < lightness(canvas.light),
            "increased-contrast light canvas must deepen below the base light canvas"
        )

        print("PASS text-token contrast ratios")
    }

    private static func pair(_ source: String, _ name: String) throws -> HexPair {
        let pattern = "static let \(name) = dynamic\\(light: 0x([0-9A-Fa-f]{6}), dark: 0x([0-9A-Fa-f]{6})(?:, lightContrast: 0x([0-9A-Fa-f]{6}), darkContrast: 0x([0-9A-Fa-f]{6}))?\\)"
        let regex = try NSRegularExpression(pattern: pattern)
        let range = NSRange(source.startIndex..., in: source)
        guard let match = regex.firstMatch(in: source, range: range),
              let lightRange = Range(match.range(at: 1), in: source),
              let darkRange = Range(match.range(at: 2), in: source),
              let light = UInt32(source[lightRange], radix: 16),
              let dark = UInt32(source[darkRange], radix: 16) else {
            print("FAIL cannot parse \(name) from Theme.swift")
            exit(1)
        }
        var pair = HexPair(light: light, dark: dark)
        if let lightRange = Range(match.range(at: 3), in: source),
           let darkRange = Range(match.range(at: 4), in: source) {
            pair.lightContrast = UInt32(source[lightRange], radix: 16)
            pair.darkContrast = UInt32(source[darkRange], radix: 16)
        }
        return pair
    }

    /// `adaptiveOpacity(light:dark:)` tokens, with optional
    /// increased-contrast alphas.
    private static func alphaPair(_ source: String, _ name: String) throws -> AlphaPair {
        let pattern = "static let \(name) = adaptiveOpacity\\(light: ([0-9.]+), dark: ([0-9.]+)(?:, lightContrast: ([0-9.]+), darkContrast: ([0-9.]+))?\\)"
        let regex = try NSRegularExpression(pattern: pattern)
        let range = NSRange(source.startIndex..., in: source)
        guard let match = regex.firstMatch(in: source, range: range),
              let lightRange = Range(match.range(at: 1), in: source),
              let darkRange = Range(match.range(at: 2), in: source),
              let light = Double(source[lightRange]),
              let dark = Double(source[darkRange]) else {
            print("FAIL cannot parse \(name) from Theme.swift")
            exit(1)
        }
        var pair = AlphaPair(light: light, dark: dark)
        if let lightRange = Range(match.range(at: 3), in: source),
           let darkRange = Range(match.range(at: 4), in: source) {
            pair.lightContrast = Double(source[lightRange])
            pair.darkContrast = Double(source[darkRange])
        }
        return pair
    }

    struct AlphaColorPair {
        var light: UInt32
        var lightAlpha: Double
        var dark: UInt32
        var darkAlpha: Double
    }

    /// `dynamicAlpha(light:lightAlpha:dark:darkAlpha:)` tokens; trailing
    /// increased-contrast parameters are allowed and ignored here.
    private static func alphaColorPair(_ source: String, _ name: String) throws -> AlphaColorPair {
        let pattern = "static let \(name) = dynamicAlpha\\(\\s*light: 0x([0-9A-Fa-f]{6}), lightAlpha: ([0-9.]+), dark: 0x([0-9A-Fa-f]{6}), darkAlpha: ([0-9.]+)[,)]"
        let regex = try NSRegularExpression(pattern: pattern)
        let range = NSRange(source.startIndex..., in: source)
        guard let match = regex.firstMatch(in: source, range: range),
              let lightRange = Range(match.range(at: 1), in: source),
              let lightAlphaRange = Range(match.range(at: 2), in: source),
              let darkRange = Range(match.range(at: 3), in: source),
              let darkAlphaRange = Range(match.range(at: 4), in: source),
              let light = UInt32(source[lightRange], radix: 16),
              let lightAlpha = Double(source[lightAlphaRange]),
              let dark = UInt32(source[darkRange], radix: 16),
              let darkAlpha = Double(source[darkAlphaRange]) else {
            print("FAIL cannot parse \(name) from Theme.swift")
            exit(1)
        }
        return AlphaColorPair(light: light, lightAlpha: lightAlpha, dark: dark, darkAlpha: darkAlpha)
    }

    /// Alpha-composite a foreground hex over a background hex in sRGB
    /// space, the way AppKit blends the token overlays.
    private static func composite(_ fg: UInt32, _ alpha: Double, _ bg: UInt32) -> UInt32 {
        var out: UInt32 = 0
        for shift in [16, 8, 0] as [UInt32] {
            let f = Double((fg >> shift) & 0xFF)
            let b = Double((bg >> shift) & 0xFF)
            out |= UInt32((f * alpha + b * (1 - alpha)).rounded()) << shift
        }
        return out
    }

    /// Icon chip family colour, parsed from the `IconTone` switch in
    /// Theme.swift (`case .connection: 0x2F6BEB`).
    private static func iconBase(_ source: String, _ tone: String) throws -> UInt32 {
        let pattern = "case \\.\(tone): 0x([0-9A-Fa-f]{6})"
        let regex = try NSRegularExpression(pattern: pattern)
        let range = NSRange(source.startIndex..., in: source)
        guard let match = regex.firstMatch(in: source, range: range),
              let hexRange = Range(match.range(at: 1), in: source),
              let hex = UInt32(source[hexRange], radix: 16) else {
            print("FAIL cannot parse icon tone \(tone) from Theme.swift")
            exit(1)
        }
        return hex
    }

    private static func luminance(_ hex: UInt32) -> Double {
        func linear(_ channel: UInt32) -> Double {
            let v = Double(channel) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear((hex >> 16) & 0xFF)
            + 0.7152 * linear((hex >> 8) & 0xFF)
            + 0.0722 * linear(hex & 0xFF)
    }

    private static func contrast(_ fg: UInt32, _ bg: UInt32) -> Double {
        let a = luminance(fg), b = luminance(bg)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// CIE L* lightness, for the surface ladder: WCAG ratios compress
    /// dark-on-dark steps, so the rungs are pinned in L* instead.
    private static func lightness(_ hex: UInt32) -> Double {
        let l = luminance(hex)
        return l <= 0.008856 ? 903.3 * l : 116 * pow(l, 1.0 / 3.0) - 16
    }

    private static func source(_ path: String) throws -> String {
        try String(contentsOfFile: path, encoding: .utf8)
    }

    private static func require(_ condition: @autoclosure () -> Bool, _ message: String) {
        guard condition() else {
            print("FAIL \(message)")
            exit(1)
        }
    }
}
