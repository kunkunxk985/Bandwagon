import SwiftUI

/// Full-page state: nothing to show yet, nothing configured, or a failure with no
/// data to fall back on. For a failure that still has data behind it, use
/// `StatusBanner` instead so the dashboard keeps its numbers.
struct StatusCard: View {
    let title: String
    let message: String
    let icon: String
    let tint: Color
    let action: (() -> Void)?
    let actionTitle: String?

    init(
        title: String,
        message: String,
        icon: String,
        tint: Color,
        action: (() -> Void)? = nil,
        actionTitle: String? = nil
    ) {
        self.title = title
        self.message = message
        self.icon = icon
        self.tint = tint
        self.action = action
        self.actionTitle = actionTitle
    }

    var body: some View {
        VStack(spacing: 12) {
            // Semantic wash tile (Batch I): tint at 14% behind the tint
            // glyph, so a warning or failure never looks like a coloured
            // function entry. Neutral empty states share the treatment;
            // family-coloured chips live on settings rows.
            Image(systemName: icon)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 52, height: 52)
                .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.bottom, 4)
            Text(title)
                .font(Theme.ui(15, weight: .semibold))
            Text(message)
                .font(Theme.body)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)
            if let action, let actionTitle, !actionTitle.isEmpty {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryButtonStyle(size: .large, minWidth: 132))
                    .padding(.top, 6)
            }
        }
        // No Spacers: inside a ScrollView they collapse to zero, so the card used to
        // sit wherever ad-hoc `.padding(.top, …)` left it. Fixed padding reads the
        // same everywhere, and callers centre it when it is the only thing on a page.
        .padding(.vertical, 36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// One-line failure notice for a page that can keep showing its last good data.
/// Used instead of `StatusCard` whenever a transient failure would otherwise blank
/// the dashboard. Every banner in the app goes through this one surface —
/// settings notices and the wizard's save failure included (Batch G) — with
/// one border rule: a tint wash plus a tint stroke, always both. A banner
/// with no `message` renders as a single medium line; `trailingText` carries
/// a quiet accessory such as a keyboard shortcut.
struct StatusBanner: View {
    var title: String
    var message: String = ""
    var icon: String
    var tint: Color
    var actionTitle: String?
    var action: (() -> Void)?
    var trailingText: String?

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(message.isEmpty ? Theme.ui(13, weight: .medium) : Theme.ui(12.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(message.isEmpty ? 3 : 1)
                    .fixedSize(horizontal: false, vertical: true)
                if !message.isEmpty {
                    Text(message)
                        .font(Theme.ui(11.5))
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 10)

            if let trailingText {
                Text(trailingText)
                    .font(Theme.ui(12, weight: .medium).monospacedDigit())
                    .foregroundStyle(Theme.secondaryText)
            }

            if let action, let actionTitle, !actionTitle.isEmpty {
                Button(actionTitle, action: action)
                    .buttonStyle(TextActionButtonStyle())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
                .strokeBorder(tint.opacity(0.28), lineWidth: 1)
        )
    }
}

/// Vertically centres its content when the container is taller than the content,
/// and gets out of the way otherwise. `Spacer()` collapses inside a ScrollView, so
/// a centred empty state has to claim the container's height explicitly.
struct CenterWhenShort: ViewModifier {
    var enabled: Bool
    /// Height already taken above this content in the same scroll view (a page
    /// header), so the centred block does not push the page into scrolling.
    var reserving: CGFloat = 0

    func body(content: Content) -> some View {
        if enabled {
            content.containerRelativeFrame(.vertical, alignment: .center) { length, _ in
                max(0, length - reserving)
            }
        } else {
            content
        }
    }
}
