import CoreText
import Foundation

/// Bundled Fontshare fonts (ITF Free Font License: free for commercial use;
/// the font files themselves must not be resold or redistributed).
///
/// The files are NOT committed to the repo. `scripts/fetch-fonts.sh` downloads
/// the two kits from Fontshare at packaging time and `scripts/package-app.sh`
/// copies them into the app bundle's `Contents/Resources/Fonts/`. This registers
/// them at launch; if a file is missing the app keeps working — `Font.custom`
/// falls back to the system font — but packaging fails loudly first, so a
/// shipped app never silently loses its fonts.
///
/// Family names come from the fonts' own name tables (ID 1): "Satoshi Variable"
/// and "Clash Display Variable". Both are variable fonts, so one file covers
/// every weight; SwiftUI's `.weight()` drives the wght axis.
enum AppFonts {
    /// Satoshi Variable: the UI face — titles, labels, body, tables.
    static let ui = "Satoshi Variable"
    /// Clash Display Variable: big numbers only (overview hero figures).
    static let display = "Clash Display Variable"

    static func register() {
        guard let dir = Bundle.main.url(forResource: "Fonts", withExtension: nil) else { return }
        for file in ["Satoshi-Variable.ttf", "ClashDisplay-Variable.ttf"] {
            CTFontManagerRegisterFontsForURL(dir.appendingPathComponent(file) as CFURL, .process, nil)
        }
    }
}
