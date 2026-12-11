import SwiftUI

/// Presentation rules for model types. These live in the view layer on purpose: the
/// models stay free of `SwiftUI`, and every page reads one definition instead of
/// re-deriving what "healthy" or "needs attention" looks like.
///
/// Status is never carried by colour alone — each tint has a text counterpart.

/// How a failed service request should be presented. Overview, VPS, and Clients each
/// used to carry their own copy of these four decisions, which is exactly how three
/// pages end up wording the same failure differently.
struct ServiceFailure {
    let title: String
    let message: String
    let icon: String
    let actionTitle: String
    /// True when retrying cannot help and the user has to fix the credentials first.
    let goesToSettings: Bool

    init(service: String, error: String, needsSettings: Bool) {
        goesToSettings = needsSettings
        if needsSettings {
            title = "\(service) 登录信息未通过"
            message = "当前保存的账号或密码已被面板拒绝。请重新输入网页登录使用的完整信息；不要连续重试。"
            icon = "lock.trianglebadge.exclamationmark"
            actionTitle = "前往设置"
        } else {
            title = "\(service) 连接失败"
            message = error
            icon = "wifi.exclamationmark"
            actionTitle = "重试"
        }
    }

    /// Same failure, worded for a banner that sits above data which is still on screen.
    var staleTitle: String { "\(title) · 数据可能已过期" }

    /// Runs the recovery this failure actually calls for, so no page has to re-decide
    /// whether a retry could possibly help.
    @MainActor
    func resolve(goToSettings: () -> Void, retry: @escaping () async -> Void) {
        if goesToSettings {
            goToSettings()
        } else {
            Task { await retry() }
        }
    }
}

extension BWHOverview {
    /// Health tint derived from the panel status string. Overview and VPS both read
    /// this so the two pages can never disagree about whether the server is healthy.
    var healthTint: Color {
        let status = (self.status ?? "").lowercased()
        if status.contains("run") { return ClientState.online.swiftColor }
        if status.contains("stop") || status.contains("suspend") { return ClientState.off.swiftColor }
        if status.isEmpty { return ClientState.online.swiftColor }
        return ClientState.warn.swiftColor
    }

    /// Text counterpart to `healthTint`: status must never be carried by colour alone.
    var healthLabel: String {
        let status = (self.status ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if status.isEmpty { return "运行中" }
        let lowered = status.lowercased()
        if lowered == "running" { return "运行中" }
        if lowered == "stopped" { return "已停止" }
        return status
    }

    /// Pill tone matching `healthTint`, so the pill's word uses the darker
    /// text colour while the dot and wash keep the base colour (F1).
    var healthTone: PillTone {
        let status = (self.status ?? "").lowercased()
        if status.contains("run") { return .success }
        if status.contains("stop") || status.contains("suspend") { return .danger }
        if status.isEmpty { return .success }
        return .warning
    }
}

extension TrafficForecast.Verdict {
    var tint: Color {
        switch self {
        case .safe: return ClientState.online.swiftColor
        case .tight: return ClientState.warn.swiftColor
        case .over: return ClientState.off.swiftColor
        }
    }

    /// Text/icon counterpart to `tint` for small glyphs on a panel: the
    /// base colours read 3.1–3.5:1 in light mode (Batch F).
    var textTint: Color {
        switch self {
        case .safe: return ClientState.online.textColor
        case .tight: return ClientState.warn.textColor
        case .over: return ClientState.off.textColor
        }
    }

    var icon: String {
        switch self {
        case .safe: return "checkmark.circle.fill"
        case .tight: return "exclamationmark.circle.fill"
        case .over: return "exclamationmark.triangle.fill"
        }
    }
}

extension ClientState {
    var swiftColor: Color {
        switch self {
        case .online: Theme.success
        case .warn: Theme.warning
        case .off: Theme.danger
        case .idle: .secondary
        }
    }

    /// Pill tone matching `swiftColor`, so the pill's word uses the darker
    /// text colour while the dot and wash keep the base colour (F1).
    var pillTone: PillTone {
        switch self {
        case .online: .success
        case .warn: .warning
        case .off: .danger
        case .idle: .neutral
        }
    }

    /// The state colour as small text: the pill text variants, which
    /// hold ≥4.5:1 in light mode where the base colours read 3.1–3.5:1
    /// (Batch F). Dots, bars and washes keep `swiftColor`.
    var textColor: Color {
        switch self {
        case .online: Theme.pillSuccessText
        case .warn: Theme.pillWarningText
        case .off: Theme.pillDangerText
        case .idle: Theme.tertiaryText
        }
    }
}
