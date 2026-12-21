import Foundation

/// Single-line desensitized summaries for Settings connection rows, preventing
/// raw IP addresses, ports, usernames, or API keys from leaking on screen.
enum SettingsMasking {
    static func bandwagonSummary(settings: AppSettings, bwh: BWHOverview?) -> String {
        let veidMask = maskedVeid(settings.bwhVeid)
        if let rawLocation = bwh?.location?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawLocation.isEmpty, rawLocation != "—" {
            return "\(rawLocation) · \(veidMask)"
        }
        return veidMask
    }

    static func xuiSummary(settings: AppSettings) -> String {
        maskedHost(from: settings.xuiBaseUrl)
    }

    static func maskedVeid(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "已连接" }
        if trimmed.count <= 3 {
            return "•••"
        }
        return "•••\(trimmed.suffix(3))"
    }

    static func maskedHost(from rawURL: String) -> String {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "已连接" }
        let host = URLComponents(string: trimmed)?.host ?? trimmed
        let octets = host.split(separator: ".")
        // IPv4 literal: mask middle octets so screenshots never leak public server IPs.
        if octets.count == 4, octets.allSatisfy({ Int($0) != nil }) {
            return "\(octets[0]).•••.•••.\(octets[3])"
        }
        if octets.count >= 3, let lastTwo = octets.suffix(2).joined(separator: ".") as String? {
            let prefix = String(octets[0].prefix(1))
            return "\(prefix)•••.\(lastTwo)"
        }
        if octets.count == 2 {
            let name = String(octets[0])
            let tld = String(octets[1])
            let head = String(name.prefix(min(2, name.count)))
            return "\(head)•••.\(tld)"
        }
        return "已加密连接"
    }
}
