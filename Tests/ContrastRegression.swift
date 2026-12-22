import Foundation

/// Locks the DESIGN.md accessibility baseline and the three-tier Dark/Light
/// surface hierarchy to measured numbers.
///
/// - Dark three-tier graphite ladder (zero dead `#000000` black):
///   Sidebar `#131417` → Main Canvas `#18191D` → Card Surface `#202227` (`1px` `white.opacity(0.06)`).
/// - Light three-tier cool-neutral ladder:
///   Sidebar `#F3F4F6` → Main Canvas `#F8F9FB` → Pure White Card `#FFFFFF` (`1px` `black.opacity(0.06)`).
/// - Small-text tokens hold WCAG contrast on all surfaces in both modes:
///   `secondaryText >= 4.5:1`, `tertiaryText >= 4.3:1`.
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
        let sidebar = try alphaColorPair(theme, "sidebarBackdrop")

        require(
            secondary == HexPair(light: 0x595959, dark: 0xC6C6C6, lightContrast: 0x4A4A4A, darkContrast: 0xDEDEDE),
            "secondaryText hex drifted; update this test's golden values on purpose"
        )
        require(
            tertiary == HexPair(light: 0x686868, dark: 0x9F9F9F, lightContrast: 0x525252, darkContrast: 0xBDBDBD),
            "tertiaryText hex drifted; update this test's golden values on purpose"
        )
        require(
            sidebar.light == 0xF3F4F6 && sidebar.dark == 0x131417,
            "sidebarBackdrop three-tier base hex drifted (#F3F4F6 light / #131417 dark)"
        )
        require(
            canvas == HexPair(light: 0xF8F9FB, dark: 0x18191D, lightContrast: 0xECEEF2, darkContrast: 0x121316),
            "canvas hex drifted; update this test's golden values on purpose"
        )
        require(
            surface == HexPair(light: 0xFFFFFF, dark: 0x202227),
            "surface hex drifted; update this test's golden values on purpose"
        )
        require(
            elevated == HexPair(light: 0xFFFFFF, dark: 0x282B31),
            "elevated hex drifted; update this test's golden values on purpose"
        )

        for (name, token, floor) in [
            ("secondaryText", secondary, 4.5),
            ("tertiaryText", tertiary, 4.3),
        ] as [(String, HexPair, Double)] {
            for (mode, fg, bg) in [
                ("light/surface", token.light, surface.light),
                ("light/canvas", token.light, canvas.light),
                ("light/sidebar", token.light, sidebar.light),
                ("dark/surface", token.dark, surface.dark),
                ("dark/canvas", token.dark, canvas.dark),
                ("dark/sidebar", token.dark, sidebar.dark),
                ("dark/elevated", token.dark, elevated.dark),
            ] as [(String, UInt32, UInt32)] {
                let ratio = contrast(fg, bg)
                require(
                    ratio >= floor,
                    "\(name) on \(mode) is \(String(format: "%.2f", ratio)):1, below the \(floor):1 floor"
                )
            }
        }

        // Dark three-tier graphite ladder (#131417 sidebar → #18191D canvas → #202227 surface → #282B31 elevated).
        let darkSidebarStep = lightness(canvas.dark) - lightness(sidebar.dark)
        require(
            darkSidebarStep >= 2.0,
            "dark canvas (#18191D) must sit at least 2.0 L* above dark sidebar (#131417), got \(String(format: "%.1f", darkSidebarStep))"
        )
        let ladder = lightness(surface.dark) - lightness(canvas.dark)
        require(
            ladder >= 4.0,
            "dark surface (#202227) must sit at least 4.0 L* above dark canvas (#18191D), got \(String(format: "%.1f", ladder))"
        )
        let rise = lightness(elevated.dark) - lightness(surface.dark)
        require(
            rise >= 3.8,
            "dark elevated (#282B31) must sit at least 3.8 L* above dark surface (#202227), got \(String(format: "%.1f", rise))"
        )

        // Panel gradient stops stay bounded between canvas and elevated.
        let panelTop = try pair(theme, "panelGradientTop")
        let panelBottom = try pair(theme, "panelGradientBottom")
        require(
            panelTop == HexPair(light: 0xFFFFFF, dark: 0x23252B) &&
            panelBottom == HexPair(light: 0xFCFCFE, dark: 0x1E2025),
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

        // Icon chips: white glyph on the family colour, and the chip boundary against dark surface.
        let iconGoldens: [(String, UInt32)] = [
            ("connection", 0x2F6BEB),
            ("clients", 0x0E7F78),
            ("automation", 0x685DD0),
            ("appearance", 0x7162AD),
            ("menuBar", 0x24779B),
            ("advanced", 0xB45F06),
            ("update", 0x168049),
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
            controlSurface == HexPair(light: 0xF0F1F5, dark: 0x2E3036, lightContrast: 0xE5E7ED, darkContrast: 0x363940),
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

        // Symmetrical Light three-tier cool-neutral hierarchy (#F3F4F6 sidebar → #F8F9FB canvas → #FFFFFF cards).
        let lightSidebarStep = lightness(canvas.light) - lightness(sidebar.light)
        require(
            lightSidebarStep >= 1.5,
            "light canvas (#F8F9FB) must sit at least 1.5 L* above light sidebar (#F3F4F6), got \(String(format: "%.1f", lightSidebarStep))"
        )
        let lightLadder = lightness(surface.light) - lightness(canvas.light)
        require(
            lightLadder >= 1.8,
            "light surface (#FFFFFF) must sit at least 1.8 L* above cool light canvas (#F8F9FB), got \(String(format: "%.1f", lightLadder))"
        )
        let lightPanelFoot = lightness(panelBottom.light) - lightness(canvas.light)
        require(
            lightPanelFoot >= 1.0,
            "light panel bottom must sit at least 1.0 L* above cool light canvas, got \(String(format: "%.1f", lightPanelFoot))"
        )
        for (name, floor) in [
            ("fill", 4.8), ("rowHover", 2.8), ("rowPressed", 5.5), ("hairline", 4.5),
        ] as [(String, Double)] {
            let alpha = try alphaPair(theme, name)
            let step = lightness(surface.light) - lightness(composite(0x000000, alpha.light, surface.light))
            require(
                step >= floor,
                "light \(name) step on surface is \(String(format: "%.1f", step)) L*, below the \(floor) L* floor"
            )
        }

        // Exact 0.06 micro-border and 0.06 sidebar divider in both modes, plus 0.08/0.13 micro-fill buttons.
        for edgeName in ["border", "sidebarDivider"] {
            let edge = try alphaColorPair(theme, edgeName)
            require(
                edge.light == 0x000000 && edge.lightAlpha == 0.06 &&
                edge.dark == 0xFFFFFF && edge.darkAlpha == 0.06,
                "\(edgeName) must be black.opacity(0.06) in Light and white.opacity(0.06) in Dark"
            )
            guard let lightIC = edge.lightContrastAlpha, let darkIC = edge.darkContrastAlpha else {
                print("FAIL \(edgeName) declares no increased-contrast alphas")
                exit(1)
            }
            require(
                lightIC > edge.lightAlpha && darkIC > edge.darkAlpha,
                "\(edgeName) increased-contrast alphas must exceed base 0.06 alphas"
            )
        }
        let btnFill = try alphaColorPair(theme, "subtleButtonFill")
        let btnHover = try alphaColorPair(theme, "subtleButtonHover")
        require(
            btnFill.dark == 0xFFFFFF && btnFill.darkAlpha == 0.08 &&
            btnHover.dark == 0xFFFFFF && btnHover.darkAlpha == 0.13 &&
            btnHover.lightAlpha > btnFill.lightAlpha,
            "subtleButtonFill/subtleButtonHover must match white.opacity(0.08) / hover 0.13 in Dark mode"
        )

        let inset = try pair(theme, "insetSurface")
        let insetStep = lightness(panelBottom.light) - lightness(inset.light)
        require(
            insetStep >= 3.4,
            "light insetSurface must sit at least 3.4 L* below the panel bottom, got \(String(format: "%.1f", insetStep))"
        )

        let underlay = try alphaColorPair(theme, "statusBarUnderlay")
        let underlayLight = abs(lightness(composite(underlay.light, underlay.lightAlpha, canvas.light)) - lightness(canvas.light))
        require(
            underlayLight >= 4.5,
            "light status bar underlay separates from canvas by \(String(format: "%.1f", underlayLight)) L*, below the 4.5 L* floor"
        )
        let underlayDark = abs(lightness(composite(underlay.dark, underlay.darkAlpha, canvas.dark)) - lightness(canvas.dark))
        require(
            underlayDark >= 5.5,
            "dark status bar underlay separates from canvas by \(String(format: "%.1f", underlayDark)) L*, below the 5.5 L* floor"
        )

        // Semantic pill text colours ≥ 4.5:1 across all surfaces in both modes.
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

        // Increased contrast guarantees.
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
        for name in ["hairline", "fill"] {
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

        print("PASS text-token contrast ratios and three-tier graphite/cool-neutral ladders")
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
        var lightContrastAlpha: Double? = nil
        var darkContrastAlpha: Double? = nil
    }

    private static func alphaColorPair(_ source: String, _ name: String) throws -> AlphaColorPair {
        let pattern = "static let \(name) = dynamicAlpha\\(\\s*light: 0x([0-9A-Fa-f]{6}), lightAlpha: ([0-9.]+),\\s*dark: 0x([0-9A-Fa-f]{6}), darkAlpha: ([0-9.]+)(?:,\\s*lightContrast: 0x[0-9A-Fa-f]{6}, lightContrastAlpha: ([0-9.]+),\\s*darkContrast: 0x[0-9A-Fa-f]{6}, darkContrastAlpha: ([0-9.]+))?\\s*\\)"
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
        var out = AlphaColorPair(light: light, lightAlpha: lightAlpha, dark: dark, darkAlpha: darkAlpha)
        if let lcRange = Range(match.range(at: 5), in: source),
           let dcRange = Range(match.range(at: 6), in: source) {
            out.lightContrastAlpha = Double(source[lcRange])
            out.darkContrastAlpha = Double(source[dcRange])
        }
        return out
    }

    private static func composite(_ fg: UInt32, _ alpha: Double, _ bg: UInt32) -> UInt32 {
        var out: UInt32 = 0
        for shift in [16, 8, 0] as [UInt32] {
            let f = Double((fg >> shift) & 0xFF)
            let b = Double((bg >> shift) & 0xFF)
            out |= UInt32((f * alpha + b * (1 - alpha)).rounded()) << shift
        }
        return out
    }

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
