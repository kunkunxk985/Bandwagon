import SwiftUI

/// Forecast verdict UI: the sentence under the quota numbers, and the
/// today-to-reset timeline drawn beneath it. Only the quota heroes use these.

/// Verdict on whether this cycle's quota will hold: the sentence first, then the
/// same answer drawn as a timeline from today to the reset. It is the conclusion,
/// so it sits directly under the quota numbers.
struct ForecastStrip: View {
    var forecast: TrafficForecast
    var showsTimeline = true
    /// True when the strip sits on the hero's altitude gradient: text uses
    /// the gradient foreground, and the strip carries a wash band — the
    /// band-less version was invisible against the hero fill, so the wash,
    /// not the hairline above it, does the separating.
    var onGradient = false

    @Environment(\.colorScheme) private var colorScheme

    /// The band behind the strip. On the dark gradient the verdict tint
    /// at 10% steps 3.5–5.4 L* and carries the meaning; on the light
    /// gradient the same tint cannot separate at any opacity (safe green
    /// sits 0.4 L* off the gradient's foot), so the light band lightens
    /// with `altitudeHeroWash` instead (Batch F, measured). Off the
    /// gradient, light needs 11% for the step dark gets from 7%.
    private var wash: Color {
        if onGradient {
            return colorScheme == .light
                ? Theme.altitudeHeroWash
                : forecast.verdict.tint.opacity(0.10)
        }
        return forecast.verdict.tint.opacity(colorScheme == .light ? 0.11 : 0.07)
    }

    /// Verdict glyph colour. On the light gradient no verdict colour
    /// clears even 3:1 (best is pill danger at 2.3:1 on the wash), so
    /// the glyph takes the hero ink and the words carry the verdict;
    /// on a panel the pill text variants clear 4.5:1 where the base
    /// colours read 3.1–3.5:1 in light mode.
    private var iconColor: Color {
        if onGradient {
            return colorScheme == .light ? Theme.altitudeHeroText : forecast.verdict.tint
        }
        return forecast.verdict.textTint
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: forecast.verdict.icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(iconColor)

                Text(forecast.headline)
                    .font(Theme.ui(13, weight: .medium))
                    .foregroundStyle(onGradient ? Theme.altitudeHeroText : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer(minLength: 10)
            }
            if showsTimeline {
                ForecastTimeline(forecast: forecast, onGradient: onGradient)
            }
        }
        // The strip always carries its wash band and inset, so it reads
        // as a real band against the hero fill or the panel. The old
        // band-less strip was invisible: measured on the user's
        // screenshots the hero fill and the strip were the same colour,
        // and the hairline above it never separated them.
        .padding(.horizontal, 14)
        .padding(.vertical, showsTimeline ? 12 : 10)
        .background(
            wash,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(forecast.headline)
    }
}

/// Today → reset on a hairline. Three dots mark today, the projected run-out and
/// the reset; the stretch with nothing left before the reset is drawn dashed in
/// red. When the quota outlasts the cycle there is no run-out dot, and the far end
/// says roughly how much will be left over.
struct ForecastTimeline: View {
    var forecast: TrafficForecast
    var now: Date = Date()
    /// True on the hero gradient: all text uses the gradient foreground.
    /// The verdict colour survives in the line and icon, and the words
    /// themselves still say "用尽", so the meaning is not colour-only.
    var onGradient = false

    @Environment(\.colorScheme) private var colorScheme

    private var runsOut: Bool { forecast.daysUntilExhausted < forecast.daysLeft }
    private var exhaustFraction: Double {
        guard forecast.daysLeft > 0 else { return 1 }
        return min(1, max(0, forecast.daysUntilExhausted / forecast.daysLeft))
    }
    private var resetDate: Date { now.addingTimeInterval(forecast.daysLeft * 86_400) }
    private var exhaustDate: Date { now.addingTimeInterval(forecast.daysUntilExhausted * 86_400) }
    /// Line and today-dot colour. A tight verdict is warning-orange on
    /// both pages — the overview used to override it to hero ink, so
    /// the same forecast read black on one page and orange on the
    /// other (seen on the user's Mac, 2026-12-16). Only the safe
    /// accent needs the ink substitution: accent on the light hero
    /// gradient is the gradient's own hue at the same luminance —
    /// invisible — so the light-gradient safe line takes the hero
    /// ink (Batch F); the dark gradient and the panels keep accent.
    private var lineColor: Color {
        if forecast.verdict == .tight { return Theme.warning }
        if onGradient && colorScheme == .light { return Theme.altitudeHeroText }
        return Theme.accent
    }

    /// Dashed run-out stretch and its ring: base danger reads 2.3:1 on
    /// the light wash band, the pill variant 3.0:1.
    private var dangerColor: Color {
        onGradient && colorScheme == .light ? Theme.pillDangerText : Theme.danger
    }

    /// Expected surplus at reset when the quota outlasts the cycle.
    private var leftoverAtReset: Int {
        let spent = Double(forecast.dailyAverageBytes) * forecast.daysLeft
        return max(0, forecast.remainingBytes - Int(min(spent, Double(Int.max))))
    }

    private let dot: CGFloat = 11

    /// Track behind the progress segment. The old 2pt hairline read as a
    /// scratch on the light gradient (Batch J); a 4pt rounded track with
    /// the elapsed stretch filled gives the strip a progress-bar body.
    private var trackColor: Color {
        onGradient ? Theme.altitudeHeroText.opacity(0.16) : Theme.fill
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let inset = dot / 2
                let span = max(0, width - dot)
                let split = inset + span * (runsOut ? exhaustFraction : 1)
                let mid = proxy.size.height / 2
                ZStack(alignment: .topLeading) {
                    Capsule()
                        .fill(trackColor)
                        .frame(width: span, height: 4)
                        .position(x: inset + span / 2, y: mid)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [lineColor.opacity(0.75), lineColor],
                                startPoint: .leading, endPoint: .trailing
                            )
                        )
                        .frame(width: max(4, split - inset), height: 4)
                        .position(x: inset + max(4, split - inset) / 2, y: mid)
                    if runsOut {
                        Path { path in
                            path.move(to: CGPoint(x: split, y: mid))
                            path.addLine(to: CGPoint(x: width - inset, y: mid))
                        }
                        .stroke(dangerColor, style: StrokeStyle(lineWidth: 2.5, dash: [4, 3]))
                    }
                    Circle()
                        .fill(lineColor)
                        .overlay(Circle().strokeBorder(Theme.surface.opacity(0.9), lineWidth: 2))
                        .frame(width: dot, height: dot)
                        .position(x: inset, y: mid)
                    if runsOut {
                        ring(dangerColor)
                            .position(x: split, y: mid)
                    }
                    ring(Color.secondary)
                        .position(x: width - inset, y: mid)
                }
            }
            .frame(height: dot + 3)

            HStack(spacing: 6) {
                Text("今天 \(DateFormats.string("M/d", now))")
                Spacer(minLength: 8)
                if runsOut {
                    Text("约 \(DateFormats.string("M/d", exhaustDate)) 用尽 · 空档 \(TrafficForecast.dayText(forecast.daysLeft - forecast.daysUntilExhausted))")
                        .foregroundStyle(onGradient ? Theme.altitudeHeroText : Theme.pillDangerText)
                        .padding(.trailing, 14)
                } else if leftoverAtReset > 0 {
                    Text("重置时约剩 \(TrafficChartData.valueLabel(leftoverAtReset))")
                        .padding(.trailing, 14)
                }
                Text("\(DateFormats.string("M/d", resetDate)) 重置")
            }
            .font(Theme.label)
            .foregroundStyle(onGradient ? Theme.altitudeHeroText : Theme.secondaryText)
            .monospacedDigit()
            .lineLimit(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func ring(_ color: Color) -> some View {
        Circle()
            .fill(Theme.surface)
            .overlay(Circle().strokeBorder(color, lineWidth: 2.5))
            .frame(width: dot, height: dot)
    }

    private var accessibilityText: String {
        let reset = DateFormats.string("M月d日", resetDate)
        if runsOut {
            return "预计 \(DateFormats.string("M月d日", exhaustDate)) 用尽，\(reset) 重置"
        }
        return "\(reset) 重置，届时约剩 \(TrafficChartData.valueLabel(leftoverAtReset))"
    }
}
