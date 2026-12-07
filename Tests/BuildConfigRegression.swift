import Foundation

/// Locks the build configuration that Docs/DECISIONS.md used to describe.
///
/// - The macOS 26 SDK pin: Package.swift must keep the `-platform_version`
///   linker flags (`minos 26.0 / sdk 27.0`). Without them SwiftPM records
///   `LC_BUILD_VERSION.sdk` as 26.0 and macOS 26 draws window controls in
///   the old design language. When the Xcode major version moves, the `27.0`
///   here moves with it — this test only locks that the pin exists.
/// - The project is self-contained: no external package dependencies.
/// - The manifest declares exactly the two executable targets on disk
///   (Bandwagon + BandwagonCredentialBridge).
@main
struct BuildConfigRegression {
    static func main() throws {
        let package = try source("Package.swift")

        require(
            package.contains("-platform_version") && package.contains("\"26.0\"") && package.contains("\"27.0\""),
            "Package.swift must keep the macOS 26 SDK pin (-platform_version macos 26.0 27.0)"
        )
        require(
            package.contains(".macOS(.v26)"),
            "Package.swift must keep the macOS 26 deployment floor the SDK pin assumes"
        )
        require(
            !package.contains(".package("),
            "the project is self-contained: Package.swift must not declare external dependencies"
        )
        require(
            package.components(separatedBy: ".executableTarget(").count - 1 == 2,
            "Package.swift must declare exactly two executable targets (Bandwagon + BandwagonCredentialBridge)"
        )

        print("PASS build configuration pins")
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
