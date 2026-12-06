import Foundation

/// Locks the first-launch onboarding rules that Docs/SETTINGS_ONBOARDING.md
/// used to spell out, so the doc file itself can go away.
///
/// The wizard shows only on a genuinely fresh install: the launch flag must be
/// unset, the Bandwagon connection must not be ready, and no persisted
/// connection hints may exist. Upgraders who already configured the app are
/// marked complete without ever seeing the wizard.
@main
struct OnboardingRegression {
    static func main() throws {
        let onboarding = try source("Sources/Bandwagon/Services/LaunchOnboarding.swift")

        require(
            onboarding.contains("static let userDefaultsKey = \"BandwagonHasLaunchedBefore\""),
            "the launch flag key must stay stable across upgrades"
        )
        require(
            onboarding.contains("guard !hasLaunchedBefore else { return false }"),
            "shouldShowWizard must not show the wizard twice"
        )
        require(
            onboarding.contains("if settings.bwhReady { return false }"),
            "shouldShowWizard must skip the wizard when Bandwagon is already connected"
        )
        require(
            onboarding.contains("if SettingsStore.hasPersistedConnectionHints() { return false }"),
            "shouldShowWizard must skip the wizard when settings.json already has connection hints"
        )
        require(
            onboarding.contains("func completeForExistingInstallIfNeeded") &&
            onboarding.contains("if settings.bwhReady || SettingsStore.hasPersistedConnectionHints()") &&
            onboarding.contains("markCompleted()"),
            "upgraders must be marked complete without seeing the wizard"
        )

        print("PASS onboarding guards")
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
