import SwiftUI

/// Shared building blocks: the panel container, page header, button styles,
/// ring meter and quota hero. Pages compose these; the colour and type tokens
/// they use live in `Theme.swift`.

/// The one container. A panel surface with material depth — derived
/// gradient, highlight edge, two soft shadows (Batch I) — over the
/// unchanged base ladder. Pages compose panels rather than nesting cards
/// inside cards.
struct Panel<Content: View>: View {
    /// Standard panel padding is 20. The hero keeps 24 (documented at its
    /// call site); 0 is only for full-bleed row cards whose dividers run
    /// edge to edge.
    var padding: CGFloat = 20
    /// Override the panel fill. Nil keeps the material treatment; a
    /// custom fill (the hero's gradient family) paints flat with just the
    /// border, so glass and gradient surfaces never stack panel shadows.
    var background: AnyShapeStyle? = nil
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
            .modifier(PanelSurface(background: background))
    }
}

/// The panel material: gradient fill, border, top highlight edge and the
/// two-layer shadow. The shadow rides on the background shape only, so
/// panel content never casts its own.
private struct PanelSurface: ViewModifier {
    var background: AnyShapeStyle?
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
        if let background {
            content
                .background(background, in: shape)
                .overlay(shape.strokeBorder(Theme.border, lineWidth: 1))
        } else {
            content
                .background {
                    shape.fill(Theme.panelGradient)
                        .shadow(color: Theme.panelShadowContact, radius: 2, y: 1)
                        .shadow(
                            color: Theme.panelShadowAmbient,
                            radius: colorScheme == .dark ? 24 : 20,
                            y: colorScheme == .dark ? 10 : 8
                        )
                }
                .overlay(shape.strokeBorder(Theme.border, lineWidth: 1))
                .overlay(shape.strokeBorder(Theme.panelHighlight, lineWidth: 1))
        }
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
/// An S-tier text action (Batch I): 28pt tall, hover lays the row wash
/// behind it and nudges the chevron — the pointer has to confirm this is
/// clickable, and bare text never did.
struct PanelLink: View {
    var title: String
    var action: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .offset(x: hovered ? 1.5 : 0)
            }
            .animation(.easeOut(duration: 0.12), value: hovered)
        }
        .buttonStyle(TextActionButtonStyle())
        .onHover { hovered = $0 }
    }
}

/// Wash behind a plain row button — settings section headers, sort
/// headers. Hover lays the inset fill, pressing deepens it. The label
/// pads out by the insets and the button pads back by the same amount,
/// so the wash extends past the text without moving anything (Batch H).
struct HoverWashButtonStyle: ButtonStyle {
    var horizontalInset: CGFloat
    var verticalInset: CGFloat
    /// Grouped rows pass 0: the wash is the full row rectangle and the
    /// group surface clips its outer corners.
    var cornerRadius: CGFloat = 8

    func makeBody(configuration: Configuration) -> some View {
        HoverWashBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            horizontalInset: horizontalInset,
            verticalInset: verticalInset,
            cornerRadius: cornerRadius
        )
    }

    private struct HoverWashBody<Label: View>: View {
        let label: Label
        let isPressed: Bool
        var horizontalInset: CGFloat
        var verticalInset: CGFloat
        var cornerRadius: CGFloat
        @State private var hovered = false

        var body: some View {
            label
                .padding(.horizontal, horizontalInset)
                .padding(.vertical, verticalInset)
                .background(
                    wash,
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
                .contentShape(Rectangle())
                .padding(.horizontal, -horizontalInset)
                .padding(.vertical, -verticalInset)
                .animation(.easeOut(duration: 0.12), value: hovered)
                .animation(.easeOut(duration: 0.08), value: isPressed)
                .onHover { hovered = $0 }
        }

        private var wash: Color {
            if isPressed { return Theme.rowPressed }
            return hovered ? Theme.rowHover : Color.clear
        }
    }
}

/// Primary action: one solid blue button per screen, sized by the
/// L/M/S system (Batch I) — L for the page's main action, M inside
/// panels, S inline. Gradient fill, inner edge light, soft shadow;
/// hover lifts, pressing darkens and settles the button a fraction,
/// releasing springs back. The old fixed 40pt pill towered over the
/// native controls beside it.
struct PrimaryButtonStyle: ButtonStyle {
    var size: Theme.ButtonSize = .medium
    /// Wider floor than the size's own, for a lone centred CTA.
    var minWidth: CGFloat? = nil

    func makeBody(configuration: Configuration) -> some View {
        FilledButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            kind: .primary,
            size: size,
            minWidth: minWidth
        )
    }
}

/// Secondary action: a filled control surface, not a transparent
/// outline — the see-through pill read as unfinished next to native
/// controls (Batch I). Same sizes as the primary, so the two sit on
/// one line without fighting.
struct SecondaryButtonStyle: ButtonStyle {
    var size: Theme.ButtonSize = .medium
    var minWidth: CGFloat? = nil

    func makeBody(configuration: Configuration) -> some View {
        FilledButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            kind: .secondary,
            size: size,
            minWidth: minWidth
        )
    }
}

/// Destructive action inside a page (reset, remove): danger wash and
/// word, never a solid red slab. Confirmation dialogs keep the system
/// role styling; this is for the button that opens them.
struct DestructiveButtonStyle: ButtonStyle {
    var size: Theme.ButtonSize = .medium

    func makeBody(configuration: Configuration) -> some View {
        FilledButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            kind: .destructive,
            size: size
        )
    }
}

private enum FilledButtonKind {
    case primary, secondary, destructive
}

/// Shared body for the three filled styles: one size system, one set of
/// hover/pressed/disabled behaviours, three material recipes.
private struct FilledButtonBody<Label: View>: View {
    let label: Label
    let isPressed: Bool
    var kind: FilledButtonKind
    var size: Theme.ButtonSize
    var minWidth: CGFloat? = nil
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size.cornerRadius, style: .continuous)
    }

    private var hovering: Bool { hovered && isEnabled }
    private var pressing: Bool { isPressed && isEnabled }

    var body: some View {
        label
            .font(Theme.ui(size.fontSize, weight: size.fontWeight))
            .foregroundStyle(textColor)
            .padding(.horizontal, size.horizontalPadding)
            .frame(minWidth: minWidth ?? size.minWidth, minHeight: size.height)
            .background(fill, in: shape)
            .overlay { stateOverlay }
            .overlay { edgeOverlay }
            .shadow(color: shadowColor, radius: shadowRadius, y: pressing ? 0 : 1)
            .contentShape(shape)
            .scaleEffect(pressing && !reduceMotion ? 0.985 : 1)
            .opacity(isEnabled ? 1 : 0.42)
            .animation(.easeOut(duration: 0.12), value: hovered)
            .animation(
                reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.9),
                value: isPressed
            )
            .onHover { hovered = $0 }
    }

    private var textColor: Color {
        switch kind {
        case .primary: .white
        case .secondary: .primary
        case .destructive: Theme.pillDangerText
        }
    }

    private var fill: AnyShapeStyle {
        switch kind {
        case .primary:
            AnyShapeStyle(Theme.primaryGradient)
        case .secondary:
            AnyShapeStyle(
                pressing ? Theme.controlSurfacePressed
                    : hovering ? Theme.controlSurfaceHover
                    : Theme.controlSurface
            )
        case .destructive:
            AnyShapeStyle(Theme.danger.opacity(pressing ? 0.20 : hovering ? 0.15 : 0.10))
        }
    }

    /// Primary state wash over the gradient; the other kinds swap their
    /// fill colour instead.
    @ViewBuilder
    private var stateOverlay: some View {
        if kind == .primary && isEnabled {
            if isPressed {
                shape.fill(Color.black.opacity(0.14))
            } else if hovered {
                shape.fill(Color.white.opacity(0.10))
            }
        }
    }

    @ViewBuilder
    private var edgeOverlay: some View {
        switch kind {
        case .primary:
            if isEnabled {
                shape.strokeBorder(Theme.primaryHighlight, lineWidth: 1)
            }
        case .secondary:
            shape.strokeBorder(Theme.controlBorder, lineWidth: 1)
            if isEnabled {
                shape.strokeBorder(Theme.controlHighlight, lineWidth: 1)
            }
        case .destructive:
            shape.strokeBorder(Theme.danger.opacity(0.22), lineWidth: 1)
        }
    }

    private var shadowColor: Color {
        guard isEnabled else { return .clear }
        return kind == .primary ? Theme.primaryShadow : Theme.controlShadow
    }

    private var shadowRadius: CGFloat {
        let base: CGFloat = kind == .primary ? 3 : 2
        return pressing ? base / 2 : base
    }
}

/// S-tier text action: panel links, banner actions, inline edit. 28pt
/// tall with a hover wash, so it reads as a control instead of bare
/// coloured text (Batch I).
struct TextActionButtonStyle: ButtonStyle {
    var color: Color = Theme.accent

    func makeBody(configuration: Configuration) -> some View {
        TextActionBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            color: color
        )
    }

    private struct TextActionBody<Label: View>: View {
        let label: Label
        let isPressed: Bool
        var color: Color
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovered = false

        var body: some View {
            label
                .font(Theme.ui(12.5, weight: .medium))
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .frame(minHeight: Theme.ButtonSize.small.height)
                .background(
                    isPressed && isEnabled ? Theme.rowPressed
                        : hovered && isEnabled ? Theme.rowHover
                        : Color.clear,
                    in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                )
                .contentShape(Rectangle())
                .scaleEffect(isPressed && isEnabled && !reduceMotion ? 0.985 : 1)
                .opacity(isEnabled ? 1 : 0.42)
                .animation(.easeOut(duration: 0.12), value: hovered)
                .animation(
                    reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.9),
                    value: isPressed
                )
                .onHover { hovered = $0 }
        }
    }
}

/// Coloured function tile for settings, onboarding and status rows
/// (Batch I): white glyph on the family gradient, inner edge light,
/// soft shadow. Data pages keep monochrome glyphs — chips mark what
/// kind of thing a row is, and a dashboard of coloured tiles would
/// shout over the numbers.
struct IconChip: View {
    var systemName: String
    var tone: Theme.IconTone
    var size: CGFloat = 32
    /// Glyph point size; defaults to the 15pt-on-32 proportion. Wide
    /// glyphs (server.rack, menubar.rectangle) pass 14, or are caught
    /// by the wide set below at the standard size.
    var glyphSize: CGFloat? = nil

    private var effectiveGlyphSize: CGFloat {
        if let glyphSize { return glyphSize }
        let wide: Set<String> = ["server.rack", "menubar.rectangle"]
        if size == 32 && wide.contains(systemName) { return 14 }
        return size * 15 / 32
    }

    var body: some View {
        let radius = size * Theme.chipRadius / 32
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        Image(systemName: systemName)
            .font(.system(size: effectiveGlyphSize, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tone.gradient, in: shape)
            .overlay(shape.strokeBorder(Theme.iconEdgeHighlight, lineWidth: 1))
            .shadow(color: Theme.iconShadow, radius: 2, y: 1)
            .accessibilityHidden(true)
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
        modifier(PanelSurface(background: nil))
    }

    /// Recessed form/editor surface inside a panel or grouped section:
    /// one fill, one radius, one hairline everywhere it appears.
    func insetSurface() -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.insetRadius, style: .continuous)
        return background(Theme.insetSurface, in: shape)
            .overlay(shape.strokeBorder(Theme.hairline, lineWidth: 1))
    }

    /// Insets for a `PageHeader` sitting above a full-bleed page scroll view.
    func pageHeaderInsets() -> some View {
        padding(.horizontal, Theme.pagePadding)
            .padding(.top, Theme.topChromeClearance)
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
    var size: CGFloat = 104
    var lineWidth: CGFloat = 8
    var labelSize: CGFloat = 21
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                .contentTransition(reduceMotion ? .identity : .numericText())
                .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: label)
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

            VStack(alignment: .leading, spacing: 5) {
                Text("本期已用")
                    .font(Theme.label)
                    .foregroundStyle(heroLabelColor)
                HeroFigureText(value: used, size: 30, unitColor: heroLabelColor)
                Text("套餐 \(quota)")
                    .font(Theme.ui(12.5, weight: .medium))
                    .foregroundStyle(heroLabelColor)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .layoutPriority(1)

            // One flexible stat row: 今日 and 日均 fill the middle when
            // available. Cells hug their figures and equal spacers sit
            // between divider and next cell, so the visible gaps match
            // even when figure widths differ — equal-width cells left a
            // wider dead band after the narrower figure (seen on the
            // user's Mac, 2026-12-16). With neither stat the row is
            // just the two end cells, spread the same way.
            HStack(spacing: 0) {
                if let today {
                    UsageHeroMetric(title: "今日", value: today, onGradient: onGradient)
                    StatDivider(height: 36)
                    Spacer(minLength: 4)
                }
                if let dailyAverage {
                    UsageHeroMetric(title: "日均", value: dailyAverage, onGradient: onGradient)
                    StatDivider(height: 36)
                    Spacer(minLength: 4)
                }
                UsageHeroMetric(title: "剩余", value: remaining, onGradient: onGradient)
                StatDivider(height: 36)
                Spacer(minLength: 4)
                UsageHeroMetric(title: "距重置", value: reset, detail: resetDate, onGradient: onGradient)
            }
            .frame(maxWidth: .infinity)
        }
    }
}


extension UsageHero {
    /// Labels on the gradient sit one step behind the figures: full-ink
    /// labels beside 30pt figures read as the same voice shouting twice
    /// (Batch J). Off the gradient the secondary token already steps back.
    var heroLabelColor: Color {
        onGradient ? Theme.altitudeHeroText.opacity(0.66) : Theme.secondaryText
    }
}

/// A hero figure with its unit stepped down: "293" carries the size,
/// "GB" rides as a smaller, quieter suffix instead of competing at the
/// same size and weight (Batch J). Values without a recognised unit
/// suffix render whole.
struct HeroFigureText: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: String
    var size: CGFloat = 20
    var unitColor: Color = Theme.secondaryText

    private var parts: (figure: String, unit: String?) {
        for unit in [" GB", " MB", " KB", " 天"] where value.hasSuffix(unit) {
            return (String(value.dropLast(unit.count)), String(unit.dropFirst()))
        }
        return (value, nil)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(parts.figure)
                .font(Theme.number(size, weight: .medium))
                // Refreshes roll the digits instead of hard-cutting
                // (Batch N); reduce-motion keeps the cut.
                .contentTransition(reduceMotion ? .identity : .numericText())
                .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: parts.figure)
            if let unit = parts.unit {
                Text(unit)
                    .font(Theme.ui(size * 0.52, weight: .medium))
                    .foregroundStyle(unitColor)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.85)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(value)
    }
}

private struct UsageHeroMetric: View {
    let title: String
    let value: String
    var detail: String? = nil
    var onGradient = false

    private var labelColor: Color {
        onGradient ? Theme.altitudeHeroText.opacity(0.66) : Theme.secondaryText
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.label)
                .foregroundStyle(labelColor)
            HeroFigureText(value: value, size: 20, unitColor: labelColor)
            Text(detail ?? " ")
                .font(Theme.label)
                .foregroundStyle(onGradient ? Theme.altitudeHeroText.opacity(0.55) : Theme.tertiaryText)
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
