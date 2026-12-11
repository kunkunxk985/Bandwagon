import SwiftUI

/// Full-width hairline separator used inside panels.
struct CardDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }
}

/// One figure in a stat strip: small label over a large tabular number. Strips are
/// a single panel divided by rules, not a row of separate tiles.
struct SummaryTile: View {
    var dotColor: Color? = nil
    var title: String
    var value: String
    var valueColor: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let dotColor {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 6, height: 6)
                }
                Text(title)
                    .font(Theme.label)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
            }
            Text(value)
                .font(Theme.number(22))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Inline utilization bar (0...1) on a subtle track. 6pt, one weight
/// everywhere: the 4pt default vanished beside figures (L2).
struct UsageBar: View {
    var value: Double
    var tint: Color = Theme.accent
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.fill)
                Capsule()
                    .fill(tint)
                    .frame(width: max(height, proxy.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: height)
    }
}

/// Semantic tone of a `StatusPill`. The dot and wash use the base colour;
/// the word uses the matching darker text colour from `Theme`, because the
/// base colours read at 2.9–4.0:1 as 12pt text on their own pale wash in
/// light mode (F1). Callers pass the tone, never a raw colour, so the word
/// can never drift from its background again.
enum PillTone {
    case success, warning, danger, accent, neutral

    var color: Color {
        switch self {
        case .success: Theme.success
        case .warning: Theme.warning
        case .danger: Theme.danger
        case .accent: Theme.accent
        case .neutral: .secondary
        }
    }

    var textColor: Color {
        switch self {
        case .success: Theme.pillSuccessText
        case .warning: Theme.pillWarningText
        case .danger: Theme.pillDangerText
        case .accent: Theme.pillAccentText
        case .neutral: Theme.secondaryText
        }
    }
}

/// State label: a coloured dot and the state in words, so status is never colour
/// alone. Quiet by design — a filled capsule on every row was the loudest thing
/// on the page.
struct StatusPill: View {
    var title: String
    var tone: PillTone
    /// Point size of the word. The clients table passes the shared row size;
    /// other screens keep this quieter default.
    var size: CGFloat = 12

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(tone.color)
                .frame(width: 6, height: 6)
            Text(title)
                .font(Theme.ui(size, weight: .medium))
                .foregroundStyle(tone.textColor)
                .lineLimit(1)
        }
        .fixedSize()
        // One pill height everywhere (Batch I): 24pt, so the pill and
        // the disclosure chevron beside it stop competing in weight.
        .padding(.horizontal, 9)
        .frame(height: 24)
        .background(tone.color.opacity(0.13), in: Capsule())
    }
}

/// One spec row: icon, label, value, and an optional utilization fraction.
struct SpecRow: Identifiable {
    var id: String { title }
    var icon: String
    var title: String
    var value: String
    var fraction: Double? = nil
}

/// Appends a spec row when the value is meaningful.
func appendSpecRow(_ items: inout [SpecRow], icon: String, title: String, value: String?) {
    guard let value, !value.isEmpty, value != "—" else { return }
    items.append(SpecRow(icon: icon, title: title, value: value))
}

/// Formats a capacity as "used / total" when a used value is known, and as just the
/// total otherwise. Used by the memory and disk cells, which read the same shape.
func usageLabel(total: Int?, used: Int?) -> String? {
    guard let total, total > 0 else { return nil }
    let totalText = ByteFormat.string(total)
    if let used, used > 0 {
        return "\(ByteFormat.string(used)) / \(totalText)"
    }
    return totalText
}

/// Used/total as a 0...1 fraction for a spec cell's bar, or nil when either side is
/// missing or nonsensical — a cell with no bar is better than a bar at a wrong length.
func usageFraction(total: Int?, used: Int?) -> Double? {
    guard let total, total > 0, let used, used > 0 else { return nil }
    return min(1, Double(used) / Double(total))
}

/// Label over value, with an optional utilization bar. The icon is a small
/// monochrome glyph beside the label, not a tinted tile: eight blue tiles in one
/// panel gave the eye nowhere to land.
struct InfoCell: View {
    var icon: String
    var title: String
    var value: String
    var barFraction: Double? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .medium))
                    .frame(width: 14)
            }
            .font(Theme.label)
            .foregroundStyle(Theme.secondaryText)
            .labelStyle(.titleAndIcon)

            Text(value)
                .font(Theme.figure(13, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .textSelection(.enabled)
            if let barFraction {
                UsageBar(value: barFraction, tint: UsageTint.color(for: barFraction))
                    .frame(maxWidth: 200)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Inline fact for panel footers: an optional glyph or dot, a value, and a quiet
/// label. Text, not a capsule — the footer reads as one line of facts.
struct HeroChip: View {
    var icon: String? = nil
    var dotColor: Color? = nil
    var value: String
    var valueColor: Color = .primary
    var label: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let dotColor {
                Circle()
                    .fill(dotColor)
                    .frame(width: 6, height: 6)
            } else if let icon {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(Theme.ui(12.5, weight: .medium))
                .foregroundStyle(valueColor)
                .monospacedDigit()
                .lineLimit(1)
            if let label {
                Text(label)
                    .font(Theme.ui(12.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
    }
}
