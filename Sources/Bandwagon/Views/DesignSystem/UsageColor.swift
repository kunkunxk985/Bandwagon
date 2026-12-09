import SwiftUI

/// Usage fraction to colour: the bar tint and the ring tint. Thresholds come
/// from `UsageThreshold`, so these can never drift from `Client.state`.

/// Utilization color by fraction: healthy / warning / critical. Thresholds come
/// from `UsageThreshold` so this can never drift from `Client.state`.
enum UsageTint {
    static func color(for fraction: Double) -> Color {
        if fraction >= UsageThreshold.critical { return ClientState.off.swiftColor }
        if fraction >= UsageThreshold.warn { return ClientState.warn.swiftColor }
        return ClientState.online.swiftColor
    }
}

/// Ring colour. Unlike the bars this keeps the accent while the quota is
/// comfortable, so the hero stays on-brand and only turns semantic when the
/// number actually needs attention.
///
/// The forecast counts as much as the used share: a ring at 28% that stays calm
/// blue beside "will run out in 18 days" contradicts the sentence under it.
enum UsageRing {
    static func color(for fraction: Double, forecast: TrafficForecast.Verdict? = nil) -> Color {
        if fraction >= UsageThreshold.critical || forecast == .over { return ClientState.off.swiftColor }
        if fraction >= UsageThreshold.warn || forecast == .tight { return ClientState.warn.swiftColor }
        return Theme.accent
    }
}
