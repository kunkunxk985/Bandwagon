import Foundation

/// Locks the executable bit on the scripts humans run directly.
///
/// README documents `./scripts/package-app.sh`, `./scripts/test.sh` and
/// `./scripts/make-icon.sh`; package-dmg.sh, build-credential-bridge.sh and
/// install-credential-bridge.sh are likewise invoked by hand (their own usage
/// lines say so). CI itself calls every script through `bash`, so a lost bit
/// no longer breaks CI — but a direct run would fail with Permission denied.
/// The connector snapshot push path writes files as 100644, which is how the
/// bit was lost twice before; this test catches the next loss before release.
@main
struct ExecBitRegression {
    static func main() {
        let scripts = [
            "scripts/package-app.sh",
            "scripts/test.sh",
            "scripts/make-icon.sh",
            "scripts/package-dmg.sh",
            "scripts/build-credential-bridge.sh",
            "scripts/install-credential-bridge.sh",
        ]
        let fm = FileManager.default
        for path in scripts {
            guard let attrs = try? fm.attributesOfItem(atPath: path),
                  let perms = attrs[.posixPermissions] as? NSNumber else {
                fail("\(path): cannot read permissions")
            }
            let mode = perms.intValue & 0o777
            guard mode == 0o755 else {
                fail("\(path): must stay 0755 for direct execution, found 0\(String(mode, radix: 8))")
            }
        }
        print("PASS script executable bits")
    }

    private static func fail(_ message: String) -> Never {
        print("FAIL \(message)")
        exit(1)
    }
}
