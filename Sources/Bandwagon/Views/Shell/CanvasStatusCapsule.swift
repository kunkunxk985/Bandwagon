import SwiftUI

/// Lightweight floating status & refresh capsule in the top-right corner of the
/// main canvas (e.g. `● 正常 · 刚刚 ↻`).
///
/// Replaces both the old AppKit window toolbar capsule and the full-width bottom
/// status bar. Hovering or clicking the status label reveals a compact per-service
/// health popover; clicking `↻` triggers an immediate manual refresh.
struct CanvasStatusCapsule: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onSelectTab: (ContentView.Tab) -> Void

    @State private var detailPinned = false
    @State private var capsuleHovered = false
    @State private var cardHovered = false
    @State private var refreshHovered = false

    private var showsDetailCard: Bool {
        detailPinned || capsuleHovered || cardHovered
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            capsuleBar
            if showsDetailCard {
                detailCard
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .opacity.combined(with: .scale(scale: 0.97, anchor: .topTrailing))
                    )
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: showsDetailCard)
    }

    private var capsuleBar: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let summary = statusSummary(now: context.date)
            HStack(spacing: 0) {
                Button {
                    detailPinned.toggle()
                } label: {
                    HStack(spacing: 7) {
                        if model.loading {
                            ProgressView()
                                .controlSize(.mini)
                                .frame(width: 10, height: 10)
                        } else {
                            Circle()
                                .fill(summary.dot)
                                .frame(width: 6.5, height: 6.5)
                        }
                        Text(summary.label)
                            .font(Theme.ui(12, weight: .medium))
                            .foregroundStyle(Theme.secondaryText)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                    .padding(.leading, 11)
                    .padding(.trailing, 7)
                    .frame(height: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .onHover { capsuleHovered = $0 }
                .help("查看服务状态详情")

                Button {
                    Task { await model.load() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(refreshHovered ? Color.primary : Theme.secondaryText)
                        .frame(width: 26, height: 28)
                        .background(
                            refreshHovered ? Theme.rowHover : Color.clear,
                            in: Circle()
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .disabled(model.loading)
                .onHover { refreshHovered = $0 }
                .help("刷新 (⌘R)")
                .accessibilityLabel("刷新")
                .padding(.trailing, 4)
            }
            .background(Theme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 1))
            .shadow(color: Theme.panelShadowContact, radius: 3, y: 1)
        }
    }

    private var detailCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            serviceDetailRow(
                name: "Bandwagon",
                configured: model.settings.bwhReady,
                error: model.overview.bwh?.error,
                detail: bwhDetailText,
                target: model.settings.bwhReady ? .vps : .settings
            )

            CardDivider()

            serviceDetailRow(
                name: "3X-UI",
                configured: model.settings.xuiReady,
                error: model.overview.xui?.error,
                detail: xuiDetailText,
                target: model.settings.xuiReady ? .clients : .settings
            )

            CardDivider()

            HStack(spacing: 8) {
                Button("连接设置") {
                    detailPinned = false
                    onSelectTab(.settings)
                }
                .buttonStyle(TextActionButtonStyle(color: Theme.secondaryText))
                .focusEffectDisabled()

                Spacer(minLength: 4)

                Button("立即刷新") {
                    detailPinned = false
                    Task { await model.load() }
                }
                .buttonStyle(TextActionButtonStyle())
                .focusEffectDisabled()
                .disabled(model.loading)
            }
        }
        .padding(12)
        .frame(width: 244)
        .panelSurface()
        .onHover { cardHovered = $0 }
    }

    private func serviceDetailRow(
        name: String,
        configured: Bool,
        error: String?,
        detail: String,
        target: ContentView.Tab
    ) -> some View {
        let dotColor: Color = {
            if !configured { return Theme.tertiaryText }
            if error != nil { return Theme.danger }
            return Theme.success
        }()

        return Button {
            detailPinned = false
            onSelectTab(target)
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 6.5, height: 6.5)
                    .padding(.top, 5)
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(name)
                            .font(Theme.ui(12.5, weight: .semibold))
                            .foregroundStyle(.primary)
                        Spacer(minLength: 6)
                        Text(configured ? (error == nil ? "正常" : "异常") : "未连接")
                            .font(Theme.ui(11.5, weight: .medium))
                            .foregroundStyle(
                                !configured
                                    ? Theme.tertiaryText
                                    : (error == nil ? Theme.pillSuccessText : Theme.pillDangerText)
                            )
                    }
                    Text(error ?? detail)
                        .font(Theme.ui(11.5))
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private var bwhDetailText: String {
        guard model.settings.bwhReady else { return "点击前往设置登录" }
        if let used = model.overview.bwh?.usedBytes,
           let quota = model.overview.bwh?.quotaBytes,
           quota > 0 {
            return "剩余 \(ByteFormat.string(max(0, quota - used)))"
        }
        return "已配置，等待数据同步"
    }

    private var xuiDetailText: String {
        guard model.settings.xuiReady else { return "点击前往设置连接" }
        if let online = model.overview.xui?.onlineCount,
           let total = model.overview.xui?.clientCount {
            return "在线 \(online) / \(total)"
        }
        return "已配置，等待数据同步"
    }

    private func statusSummary(now: Date) -> (dot: Color, label: String) {
        if model.loading {
            return (Theme.secondaryText, "同步中")
        }
        let errors = [model.overview.bwh?.error, model.overview.xui?.error].compactMap { $0 }
        let age = model.overview.fetchedAt.map { ContentView.shortAgeLabel($0, now: now) }
        if !errors.isEmpty {
            let suffix = age.map { " · \($0)" } ?? ""
            return (Theme.danger, "异常\(suffix)")
        }
        if model.settings.bwhReady || model.settings.xuiReady {
            let dot = model.isStale ? Theme.warning : Theme.success
            let suffix = age.map { " · \($0)" } ?? ""
            return (dot, "正常\(suffix)")
        }
        return (Theme.tertiaryText, "未连接")
    }
}
