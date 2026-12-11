import SwiftUI

/// Bottom status bar (footer.design Baseten pattern): small grey text and a
/// single status dot on Liquid Glass — driven by the real model state, never
/// a hardcoded "all good". Quiet on purpose: it reports, it does not shout.
struct ShellStatusBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(state.dot)
                .frame(width: 6, height: 6)
            Text(state.text)
                .font(Theme.label)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 14)
        .frame(height: 27)
        // The bar is a floating functional surface, so it wears the same
        // Liquid Glass as the overview hero — .regular, because the status
        // text has to stay legible over whatever sits beneath it. The glass
        // sits on the status-bar underlay (the hero's under-glass trick):
        // without it the glass vanished into the canvas in dark mode —
        // measured on the user's screenshots the bar read #101112 against a
        // #111214 background — and in light mode the white elevated fill
        // separated by only 1.7 L*, so the underlay token carries a solid
        // deeper grey there (Batch F). A 1pt hairline on the top edge
        // keeps the edge clean where the glass meets the content. The dot
        // keeps its semantic colour — a status indicator is the one place
        // colour on glass is allowed.
        .background(Theme.statusBarUnderlay, in: Rectangle())
        .glassEffect(.regular, in: Rectangle())
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(state.text)
    }

    /// Loading first (transient), then any service error, then the healthy
    /// case; nothing configured yet reads as unconfigured, not as broken.
    private var state: (dot: Color, text: String) {
        if model.loading {
            return (.secondary, "正在同步…")
        }
        let errors = [model.overview.bwh?.error, model.overview.xui?.error].compactMap { $0 }
        if !errors.isEmpty {
            return (Theme.danger, "\(errors.count) 个服务异常")
        }
        if model.settings.bwhReady || model.settings.xuiReady {
            // Name what is actually configured: with only one service set
            // up, "所有服务正常" claims coverage that does not exist (M7).
            // Both configured is the only case where "所有" is true.
            let names = [
                model.settings.bwhReady ? "Bandwagon" : nil,
                model.settings.xuiReady ? "3X-UI" : nil,
            ].compactMap { $0 }
            return (Theme.pillSuccessText, names.count > 1 ? "所有服务正常" : "\(names.first ?? "")正常")
        }
        return (.secondary, "尚未配置服务")
    }
}
