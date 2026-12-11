import Foundation

/// Locks two DESIGN.md interaction rules that had no test.
///
/// - ⌘S saves settings from the File menu (Batch H moved it out of a
///   hidden button in SettingsView; ⌘R refresh is already locked by
///   UICompositionRegression).
/// - The copy button's tap area stays at least 22pt: the copy column's
///   minimum width (runtime value, currently 24) and the button's frame
///   height in ClientsView (parsed out of the source, currently 24).
///   The height is asserted as >= 22, not == 24, so a deliberate resize to
///   e.g. 28 still passes.
@main
struct InteractionRegression {
    static func main() throws {
        let app = try source("Sources/Bandwagon/BandwagonApp.swift")
        let settingsView = try source("Sources/Bandwagon/Views/Pages/SettingsView.swift")
        require(
            app.contains("Button(\"保存设置\")") &&
            app.contains("keyboardShortcut(\"s\", modifiers: .command)") &&
            settingsView.contains("SettingsSaveCommand(isEnabled: isDirty && !saving, save: performSave)"),
            "⌘S must save settings, from the File menu, enabled only with unsaved changes"
        )

        require(
            ClientColumnShare.copy.minimum >= 22 && ClientColumnShare.copy.floor >= 22,
            "the copy column must stay at least 22pt wide to tap"
        )

        let clients = try source("Sources/Bandwagon/Views/Pages/ClientsView.swift")
        let pattern = "ClientColumnShare\\.copy\\.minimum\\), height: ([0-9]+)"
        let regex = try NSRegularExpression(pattern: pattern)
        let range = NSRange(clients.startIndex..., in: clients)
        guard let match = regex.firstMatch(in: clients, range: range),
              let heightRange = Range(match.range(at: 1), in: clients),
              let height = Int(clients[heightRange]) else {
            print("FAIL cannot find the copy button frame height in ClientsView.swift")
            exit(1)
        }
        require(
            height >= 22,
            "the copy button frame height is \(height)pt, below the 22pt minimum tap area"
        )

        print("PASS keyboard shortcut and copy tap area")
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
