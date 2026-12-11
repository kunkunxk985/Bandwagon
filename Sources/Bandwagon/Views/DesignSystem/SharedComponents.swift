import SwiftUI

/// Shared building blocks: the panel container, page header, button styles,
/// ring meter and quota hero. Pages compose these; the colour and type tokens
/// they use live in `Theme.swift`.

/// The one container. A flat surface with a hairline border; nothing glows, nothing
/// floats. Pages compose panels rather than nesting cards inside cards.
struct Panel<Content: View>: View {
    /// Standard panel padding is 20. The hero keeps 24 (documented at its
    /// call site); 0 is only for full-bleed row cards whose dividers run
    /// edge to edge.
    var padding: CGFloat = 20
    /// Override the panel fill — the overview hero uses the altitude
    /// gradient. Everything else keeps the flat surface.
    var background: AnyShapeStyle = AnyShapeStyle(Theme.surface)
    /// Stretch the surface itself to the row height. The frame has to sit inside,
    /// before the background: applied from outside it would only grow transparent
    /// space. Only worth setting when the content can absorb the extra height.
    var fillsHeight: Bool = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(maxHeight: fillsHeight ? .infinity : nil, alignment: .top)
            .background(background, in: RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
                    .strokeBorder(Theme.border, lineWidth: 1)
            )
    }
}

/// Panel heading row: title, optional quiet subtitle, and an optional trailing
/// accessory such as a "查看全部" link.
struct PanelHeader<Trailing: View>: View {
    var title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title)
                .font(Theme.heading)
            if let subtitle {
                Text(subtitle)
                    .font(Theme.label)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            trailing
        }
    }
}

extension PanelHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// Accent text link with a chevron, for jumping from a summary to its detail page.
/// Hover underlines the word and nudges the chevron; pressing dims it — the
/// pointer has to confirm this is clickable (Batch H; only the sidebar and
/// table rows answered the pointer before).
struct PanelLink: View {
    var title: String
    var action: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Text(title)
                    .underline(hovered)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .offset(x: hovered ? 1.5 : 0)
            }
            .font(Theme.ui(12, weight: .medium))
            .foregroundStyle(Theme.accent)
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.12), value: hovered)
        }
        .buttonStyle(PanelLinkButtonStyle())
        .onHover { hovered = $0 }
    }

    private struct PanelLinkButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .opacity(configuration.isPressed ? 0.55 : 1)
        }
    }
}

/// Wash behind a plain row button — settings section headers, sort
/// headers. Hover lays the inset fill, pressing deepens it. The label
/// pads out by the insets and the button pads back by the same amount,
/// so the wash extends past the text without moving anything (Batch H).
struct HoverWashButtonStyle: ButtonStyle {
    var horizontalInset: CGFloat
    var verticalInset: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        HoverWashBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            horizontalInset: horizontalInset,
            verticalInset: verticalInset
        )
    }

    private struct HoverWashBody<Label: View>: View {
        let label: Label
        let isPressed: Bool
        var horizontalInset: CGFloat
        var verticalInset: CGFloat
        @State private var hovered = false

        var body: some View {
            label
                .padding(.horizontal, horizontalInset)
                .padding(.vertical, verticalInset)
                .background(
                    wash,
                    in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                )
                .contentShape(Rectangle())
                .padding(.horizontal, -horizontalInset)
                .padding(.vertical, -verticalInset)
                .animation(.easeOut(duration: 0.12), value: hovered)
                .animation(.easeOut(duration: 0.08), value: isPressed)
                .onHover { hovered = $0 }
        }

        private var wash: Color {
            if isPressed { return Theme.fill }
            return hovered ? Theme.fill.opacity(0.6) : Color.clear
        }
    }
}

/// Primary action: one solid blue pill per screen (CTA.gallery formula).
/// 40pt tall, full pill, white Satoshi label; `compact` is the 32pt row
/// size for trailing controls in settings rows, where a 40pt pill towered
/// over the switches and popup buttons beside it (Batch H). Hover lifts
/// the fill, pressing darkens it and settles the pill a fraction — the
/// old whole-button opacity dip washed the label out with the fill.
struct PrimaryButtonStyle: ButtonStyle {
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            compact: compact
        )
    }

    private struct PrimaryButtonBody<Label: View>: View {
        let label: Label
        let isPressed: Bool
        var compact: Bool
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovered = false

        var body: some View {
            label
                .font(Theme.ui(compact ? 13 : 14, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, compact ? 16 : 20)
                .frame(height: compact ? Theme.controlHeight : 40)
                .background(Theme.accentFill, in: Capsule())
                .overlay {
                    if isEnabled && isPressed {
                        Capsule().fill(Color.black.opacity(0.14))
                    } else if isEnabled && hovered {
                        Capsule().fill(Color.white.opacity(0.10))
                    }
                }
                .contentShape(Capsule())
                .scaleEffect(isPressed && isEnabled && !reduceMotion ? 0.98 : 1)
                .opacity(isEnabled ? 1 : 0.45)
                .animation(.easeOut(duration: 0.12), value: hovered)
                .animation(.easeOut(duration: 0.08), value: isPressed)
                .onHover { hovered = $0 }
        }
    }
}

/// Secondary action: outline pill, same heights as the primary, so the two
/// sit on one line without fighting. Hover fills it with the full-strength
/// inset fill and firms the outline; pressing deepens the fill (Batch H).
struct SecondaryButtonStyle: ButtonStyle {
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        SecondaryButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            compact: compact
        )
    }

    private struct SecondaryButtonBody<Label: View>: View {
        let label: Label
        let isPressed: Bool
        var compact: Bool
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovered = false

        var body: some View {
            label
                .font(Theme.ui(compact ? 13 : 14, weight: .medium))
                .foregroundStyle(.primary)
                .padding(.horizontal, compact ? 16 : 20)
                .frame(height: compact ? Theme.controlHeight : 40)
                .background(hovered || isPressed ? Theme.fill : Theme.surface, in: Capsule())
                .overlay {
                    if isEnabled && isPressed {
                        Capsule().fill(Color.primary.opacity(0.06))
                    }
                }
                // Stronger than the panel hairline: an outline button has to read as one.
                .overlay(
                    Capsule().strokeBorder(
                        Color.primary.opacity(hovered && isEnabled ? 0.30 : 0.18),
                        lineWidth: 1
                    )
                )
                .contentShape(Capsule())
                .scaleEffect(isPressed && isEnabled && !reduceMotion ? 0.98 : 1)
                .opacity(isEnabled ? 1 : 0.45)
                .animation(.easeOut(duration: 0.12), value: hovered)
                .animation(.easeOut(duration: 0.08), value: isPressed)
                .onHover { hovered = $0 }
        }
    }
}

/// In-page title. The window toolbar carries only the refresh controls, so the
/// page name sits here at a size that anchors the layout.
struct PageHeader<Trailing: View>: View {
    var title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(Theme.ui(24, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 12)
            trailing
        }
    }
}

extension View {
    /// The `Panel` look for views that build their own layout.
    func panelSurface() -> some View {
        background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
                    .strokeBorder(Theme.border, lineWidth: 1)
            )
    }

    /// Insets for a `PageHeader` sitting above a page's scroll view.
    func pageHeaderInsets() -> some View {
        padding(.horizontal, Theme.pagePadding)
            .padding(.top, 4)
            .padding(.bottom, 18)
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}

struct RingMeter: View {
    var progress: Double
    var label: String
    /// Keeps the accent while the quota is comfortable, then adopts the warning and
    /// critical colours so the hero answers "am I near the limit?" at a glance.
    var tint: Color = Theme.accent
    /// Track behind the arc. The hero passes the stronger gradient track;
    /// everywhere else the quiet fill is right.
    var track: Color = Theme.fill
    var size: CGFloat = 112
    var lineWidth: CGFloat = 9
    var labelSize: CGFloat = 24

    var body: some View {
        ZStack {
            Circle()
                .stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(1, max(0, progress)))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            // The ring is shared by the 24pt hero and the 13pt menu-bar
            // panel: Clash Display above the hero floor, tabular Satoshi
            // below it. `number(_:)` alone would put the display face on a
            // 13pt label.
            Text(label)
                .font(labelSize >= 20 ? Theme.number(labelSize) : Theme.figure(labelSize))
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("套餐已用 \(label)")
    }
}

/// Quota headline: the meter, what has been used against the plan, and the two
/// numbers that decide whether to worry — what is left and how long until reset.
struct UsageHero: View {
    var progress: Double
    var percentage: String
    var used: String
    var quota: String
    var remaining: String
    var reset: String
    var resetDate: String? = nil
    var tint: Color = Theme.accent
    /// True on the overview card, which sits on the altitude gradient: labels
    /// use the gradient foreground and the ring gets the stronger track.
    /// False everywhere else (VPS hero), where the flat surface rules apply.
    var onGradient = false
    /// Today's used total, when the history has a sample from today.
    var today: String? = nil
    /// Forecast daily average, when a forecast exists.
    var dailyAverage: String? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 24) {
            RingMeter(progress: progress, label: percentage, tint: tint, track: onGradient ? Theme.altitudeHeroTrack : Theme.fill)

            VStack(alignment: .leading, spacing: 6) {
                Text("本期已用")
                    .font(Theme.label)
                    .foregroundStyle(onGradient ? Theme.altitudeHeroText : Theme.secondaryText)
                Text(used)
                    .font(Theme.number(34))
                    .lineLimit(1)
                Text("套餐 \(quota)")
                    .font(Theme.ui(12.5, weight: .medium))
                    .foregroundStyle(onGradient ? Theme.altitudeHeroText : Theme.secondaryText)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .layoutPriority(1)

            // One flexible stat row: 今日 and 日均 fill the middle when
            // available, and the cells share the width evenly, so the hero
            // has no dead band between the used block and the remaining /
            // reset cells. With neither stat the row is just the two end
            // cells, spread the same way.
            HStack(spacing: 0) {
                if let today {
                    UsageHeroMetric(title: "今日", value: today, onGradient: onGradient)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    StatDivider(height: 40)
                }
                if let dailyAverage {
                    UsageHeroMetric(title: "日均", value: dailyAverage, onGradient: onGradient)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    StatDivider(height: 40)
                }
                UsageHeroMetric(title: "剩余", value: remaining, onGradient: onGradient)
                    .frame(maxWidth: .infinity, alignment: .leading)
                StatDivider(height: 40)
                UsageHeroMetric(title: "距重置", value: reset, detail: resetDate, onGradient: onGradient)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

private struct UsageHeroMetric: View {
    let title: String
    let value: String
    var detail: String? = nil
    var onGradient = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(Theme.label)
                .foregroundStyle(onGradient ? Theme.altitudeHeroText : Theme.secondaryText)
            Text(value)
                .font(Theme.number(22))
                .minimumScaleFactor(0.85)
                .lineLimit(1)
            Text(detail ?? " ")
                .font(Theme.label)
                .foregroundStyle(onGradient ? Theme.altitudeHeroText : Theme.tertiaryText)
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(minWidth: 80, alignment: .leading)
        .padding(.horizontal, 12)
    }
}

/// Vertical rule between items in a stat row.
struct StatDivider: View {
    var height: CGFloat = 30

    var body: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(width: 1, height: height)
    }
}

/// The app's mark: the icon's ring on an accent tile, drawn from the same
/// proportions as packaging/MakeIcon.swift so the sidebar and the Dock
/// show one shape. Vector, so it stays sharp at any size.
struct BrandMark: View {
    var size: CGFloat = 24

    private struct RingArc: Shape {
        var degrees: Double
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: rect.width / 2,
                        startAngle: .degrees(-90), endAngle: .degrees(degrees - 90), clockwise: false)
            return path
        }
    }

    var body: some View {
        // Icon proportions relative to the 824 body: ring 470 across, 78 wide.
        let ring = size * 470 / 824
        let line = max(1.5, size * 78 / 824)
        ZStack {
            RoundedRectangle(cornerRadius: size * 185 / 824, style: .continuous)
                .fill(Theme.accent)
            Circle()
                .stroke(Color.white.opacity(0.28), lineWidth: line)
                .frame(width: ring, height: ring)
            RingArc(degrees: 250)
                .stroke(Color.white, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .frame(width: ring, height: ring)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
