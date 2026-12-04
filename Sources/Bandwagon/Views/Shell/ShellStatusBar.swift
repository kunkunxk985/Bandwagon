import SwiftUI

/// Bottom status bar (footer.design Baseten pattern): a 1px hairline, small
/// grey text, and a single status dot — driven by the real model state, never
/// a hardcoded "all good". Quiet on purpose: it reports, it does not shout.
struct ShellStatusBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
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
            .background(Theme.canvas)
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
            return (Theme.success, "所有服务正常")
        }
        return (.secondary, "尚未配置服务")
    }
}
