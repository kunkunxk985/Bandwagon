import SwiftUI

/// Single-line high-density forecast strip separated from quota metrics by a 1px divider.
///
/// Removes both the inner nested rounded sub-card and the redundant second full-width
/// dashed timeline bar:
/// - Left: verdict icon + projected exhaustion date & gap days (or comfortable pace summary).
/// - Right: tabular reset date (`M/d 重置`).
struct ForecastStrip: View {
    var forecast: TrafficForecast
    var now: Date = Date()

    private var resetDate: Date {
        now.addingTimeInterval(forecast.daysLeft * 86_400)
    }

    private var exhaustDate: Date {
        now.addingTimeInterval(forecast.daysUntilExhausted * 86_400)
    }

    private var gapDays: Double {
        max(0, forecast.daysLeft - forecast.daysUntilExhausted)
    }

    private var leftoverAtReset: Int {
        let spent = Double(forecast.dailyAverageBytes) * forecast.daysLeft
        return max(0, forecast.remainingBytes - Int(min(spent, Double(Int.max))))
    }

    private var summaryText: String {
        switch forecast.verdict {
        case .over:
            guard forecast.daysUntilExhausted > 0.5 else {
                return "套餐流量已用尽 · 空档 \(TrafficForecast.dayText(max(0, forecast.daysLeft)))"
            }
            return "按近 7 天速度，预计 \(DateFormats.string("M/d", exhaustDate)) 用尽 · 空档 \(TrafficForecast.dayText(gapDays))"
        case .tight:
            return "按近 7 天速度，预计贴近重置日用尽"
        case .safe:
            if leftoverAtReset > 0 {
                return "按近 7 天速度重置前不会超额 · 届时约剩 \(TrafficChartData.valueLabel(leftoverAtReset))"
            }
            return forecast.headline
        }
    }

    private var summaryColor: Color {
        switch forecast.verdict {
        case .over: Theme.pillDangerText
        case .tight: Theme.pillWarningText
        case .safe: Theme.secondaryText
        }
    }

    private var resetLabel: String {
        "\(DateFormats.string("M/d", resetDate)) 重置"
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: forecast.verdict.icon)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(forecast.verdict.textTint)

            Text(summaryText)
                .font(Theme.ui(12.5, weight: .medium))
                .foregroundStyle(summaryColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 12)

            Text(resetLabel)
                .font(Theme.ui(12.5, weight: .medium))
                .foregroundStyle(Theme.secondaryText)
                .monospacedDigit()
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(summaryText)，\(resetLabel)")
    }
}
