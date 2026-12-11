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
    }

    static func main() throws {
        let theme = try source("Sources/Bandwagon/Views/DesignSystem/Theme.swift")
        let secondary = try pair(theme, "secondaryText")
        let tertiary = try pair(theme, "tertiaryText")
        let canvas = try pair(theme, "canvas")
        let surface = try pair(theme, "surface")
        let elevated = try pair(theme, "elevated")

        require(
            secondary == HexPair(light: 0x616161, dark: 0xC6C6C6),
            "secondaryText hex drifted; update this test's golden values on purpose"
        )
        require(
            tertiary == HexPair(light: 0x737373, dark: 0x9F9F9F),
            "tertiaryText hex drifted; update this test's golden values on purpose"
        )
        require(
            canvas == HexPair(light: 0xF5F6F8, dark: 0x0B0C0E),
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
            controlSurface == HexPair(light: 0xF4F4F4, dark: 0x2E3034),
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

        print("PASS text-token contrast ratios")
    }

    private static func pair(_ source: String, _ name: String) throws -> HexPair {
        let pattern = "static let \(name) = dynamic\\(light: 0x([0-9A-Fa-f]{6}), dark: 0x([0-9A-Fa-f]{6})\\)"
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
        return HexPair(light: light, dark: dark)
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
