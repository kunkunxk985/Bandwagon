import AppKit
import CoreImage.CIFilterBuiltins
import SwiftUI

/// One client in full: usage, the subscription link with its QR code, and the
/// actions that change the client on the panel. Every write is confirmed first and
/// followed by a refresh, so the sheet always shows what the panel now holds.
struct ClientDetailSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let clientID: String

    @State private var link: LinkState = .loading
    @State private var linkFormat: SubscriptionLink.Format = .standard
    @State private var linkCopied = false
    @State private var qrCopied = false
    @State private var working = false
    @State private var errorMessage: String?
    @State private var notice: String?
    @State private var pending: PendingAction?
    @State private var pendingEnable: Bool?
    @State private var closeHovered = false

    @State private var editing = false
    @FocusState private var quotaFocused: Bool
    @State private var form = LimitsForm()
    @State private var formStart = LimitsForm()

    private enum LinkState: Equatable {
        case loading
        case ready([SubscriptionLink])
        case unavailable(String)
    }

    private struct PendingAction: Identifiable {
        enum Kind { case enable(Bool), reset, save(ClientChanges) }
        let id = UUID()
        let kind: Kind
        let title: String
        let message: String
        let confirm: String
        let destructive: Bool
    }

    var body: some View {
        Group {
            if let client = model.overview.xui?.clients?.first(where: { $0.id == clientID }) {
                content(client)
            } else {
                missing
            }
        }
        .frame(maxWidth: Theme.detailSheetWidth)
        // Esc dismisses, like every macOS sheet: Done is the only visible
        // button (changes apply immediately, nothing to cancel), so the
        // cancel shortcut rides on a hidden button (Batch H).
        .background {
            Button("关闭") { close() }
                .keyboardShortcut(.cancelAction)
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
        // The inspector column supplies the surface. This view paints no
        // fill of its own, and no glass on top of the column.
    }

    /// Esc cancels a pending confirm first, then closes the inspector.
    private func close() {
        if pending != nil {
            pending = nil
            pendingEnable = nil
            return
        }
        model.inspectedClientID = nil
    }

    private var allClients: [Client] {
        model.overview.xui?.clients ?? []
    }

    private var currentClientIndex: Int? {
        allClients.firstIndex { $0.id == clientID }
    }

    private func stepClient(_ delta: Int) {
        let list = allClients
        guard let idx = currentClientIndex else { return }
        let next = idx + delta
        guard next >= 0, next < list.count else { return }
        pending = nil
        pendingEnable = nil
        errorMessage = nil
        notice = nil
        editing = false
        model.inspectedClientID = list[next].id
    }

    // MARK: - Layout

    private func content(_ client: Client) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(client)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            CardDivider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    stats(client)
                    subscription(client)
                    management(client)
                    if let errorMessage {
                        StatusBanner(
                            title: "操作没有完成",
                            message: errorMessage,
                            icon: "exclamationmark.triangle.fill",
                            tint: Theme.pillWarningText
                        )
                    } else if let notice {
                        StatusBanner(
                            title: "操作已完成",
                            message: notice,
                            icon: "checkmark.circle.fill",
                            tint: Theme.pillSuccessText
                        )
                    }
                    if let pending {
                        inlineConfirm(pending)
                    }
                }
                .padding(20)
            }

            CardDivider()
            footerBar
                .padding(.horizontal, 20)
                .padding(.vertical, 11)
        }
        .task(id: "\(client.id)|\(client.subId ?? "")") {
            resetForm(client)
            linkCopied = false
            qrCopied = false
            errorMessage = nil
            notice = nil
            await loadLink(client)
        }
        .onAppear {
            resetForm(client)
            // Snapshot runs show the editor too, so its layout gets checked.
            if DevSnapshot.directory != nil { editing = true }
        }
        .onChange(of: quotaFocused) { _, focused in
            model.quotaFieldFocused = focused
        }
        .onChange(of: model.subscriptionCopyCount) { _, _ in
            linkCopied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { linkCopied = false }
        }
    }

    private var footerBar: some View {
        HStack(spacing: 8) {
            if working {
                ProgressView()
                    .controlSize(.small)
                Text("正在提交到面板…")
                    .font(Theme.ui(12))
                    .foregroundStyle(Theme.secondaryText)
            } else if let idx = currentClientIndex, allClients.count > 1 {
                HStack(spacing: 4) {
                    Button {
                        stepClient(-1)
                    } label: {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(HoverWashButtonStyle(horizontalInset: 2, verticalInset: 2, cornerRadius: 6))
                    .disabled(idx == 0)
                    .opacity(idx == 0 ? 0.35 : 1)
                    .help("上一个客户端")
                    .accessibilityLabel("上一个客户端")

                    Button {
                        stepClient(1)
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(HoverWashButtonStyle(horizontalInset: 2, verticalInset: 2, cornerRadius: 6))
                    .disabled(idx >= allClients.count - 1)
                    .opacity(idx >= allClients.count - 1 ? 0.35 : 1)
                    .help("下一个客户端")
                    .accessibilityLabel("下一个客户端")

                    Text("\(idx + 1) / \(allClients.count)")
                        .font(Theme.figure(11.5, weight: .medium))
                        .foregroundStyle(Theme.tertiaryText)
                        .padding(.leading, 4)
                }
            }
            Spacer()
            Button("完成") { close() }
                .buttonStyle(SecondaryButtonStyle())
                .keyboardShortcut(.defaultAction)
        }
    }

    /// Confirm in place. Reset and disable stay destructive; enabling does not.
    private func inlineConfirm(_ action: PendingAction) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(action.title)
                .font(Theme.ui(13, weight: .semibold))
            Text(action.message)
                .font(Theme.ui(12))
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Spacer()
                Button("取消") {
                    pending = nil
                    pendingEnable = nil
                }
                .buttonStyle(SecondaryButtonStyle(size: .small))
                if action.destructive {
                    Button(action.confirm) { run(action) }
                        .buttonStyle(DestructiveButtonStyle(size: .small))
                } else {
                    Button(action.confirm) { run(action) }
                        .buttonStyle(PrimaryButtonStyle(size: .small))
                }
            }
        }
        .padding(12)
        .insetSurface()
    }

    private func header(_ client: Client) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(client.name)
                    .font(Theme.ui(17, weight: .semibold))
                    .lineLimit(1)
                let sub = subtitle(client)
                if !sub.isEmpty {
                    Text(sub)
                        .font(Theme.ui(12))
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                        .textSelection(.enabled)
                }
            }
            Spacer(minLength: 8)
            StatusPill(title: client.state.title, tone: client.state.pillTone)
            Button {
                close()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(width: 26, height: 26)
                    .background(
                        closeHovered ? Theme.rowPressed : Theme.fill,
                        in: Circle()
                    )
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .onHover { closeHovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: closeHovered)
            .help("关闭详情 (Esc)")
            .accessibilityLabel("关闭详情")
        }
    }

    private func stats(_ client: Client) -> some View {
        HStack(alignment: .top, spacing: 14) {
            detailStat(
                title: "已用",
                value: ByteFormat.string(client.used),
                detail: Text("\(Image(systemName: "arrow.up")) \(ByteFormat.string(client.up))  \(Image(systemName: "arrow.down")) \(ByteFormat.string(client.down))")
            )
            StatDivider(height: 44)
            detailStat(
                title: "配额",
                value: (client.total ?? 0) > 0 ? ByteFormat.string(client.total) : "不限",
                detail: client.percent.map { Text("已用 \(Int($0.rounded()))%") }
            )
            StatDivider(height: 44)
            detailStat(title: "到期", value: expiryText(client), detail: client.expiryWarning.map { Text($0) })
        }
    }

    private func detailStat(title: String, value: String, detail: Text?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(Theme.label)
                .foregroundStyle(Theme.secondaryText)
            Text(value)
                .font(Theme.number(20))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            // No detail, no line: an empty placeholder row held the quota
            // cell open for a percent that can never exist on an unlimited
            // client. The stats stay top-aligned, so only the dead air goes.
            // Detail is a Text, not a String, so the up/down arrows can be
            // inline SF Symbols instead of Unicode arrows in the figure.
            if let detail {
                detail
                    .font(Theme.label)
                    .foregroundStyle(Theme.secondaryText)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 订阅

    private func subscription(_ client: Client) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                sectionTitle("订阅")
                Spacer()
                if case .ready = link {
                    Text("⌘C 快速复制")
                        .font(Theme.label)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }
            switch link {
            case .loading:
                SubscriptionLinkSkeleton()
            case .unavailable(let reason):
                Text(reason)
                    .font(Theme.ui(12.5))
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            case .ready(let links):
                let current = links.first { $0.format == linkFormat } ?? links[0]
                let url = current.url
                if links.count > 1 {
                    Picker("订阅格式", selection: $linkFormat) {
                        ForEach(links) { item in
                            Text(item.format.title).tag(item.format)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 208, height: Theme.controlHeight)
                }
                HStack(alignment: .top, spacing: 14) {
                    QRCodeView(text: url)
                        .frame(width: 112, height: 112)
                    VStack(alignment: .leading, spacing: 9) {
                        Text(current.format.hint)
                            .font(Theme.ui(11.5))
                            .foregroundStyle(Theme.secondaryText)
                        Text(url)
                            .font(.system(size: 11.5, design: .monospaced))
                            .textSelection(.enabled)
                            .lineLimit(3)
                            .truncationMode(.middle)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(url, forType: .string)
                                linkCopied = true
                                model.showToast("已复制「\(client.name)」的订阅链接")
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { linkCopied = false }
                            } label: {
                                Label(linkCopied ? "已复制" : "复制链接", systemImage: linkCopied ? "checkmark" : "doc.on.doc")
                            }
                            .buttonStyle(SecondaryButtonStyle(size: .small))

                            Button {
                                if let qrImage = QRCodeView.exportImage(for: url) {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.writeObjects([qrImage])
                                    qrCopied = true
                                    model.showToast("已复制二维码图片，可直接粘贴发送")
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { qrCopied = false }
                                }
                            } label: {
                                Label(qrCopied ? "已复制图" : "复制二维码", systemImage: qrCopied ? "checkmark" : "qrcode")
                            }
                            .buttonStyle(SecondaryButtonStyle(size: .small))
                            .help("复制高清二维码图片到剪贴板，可直接粘贴到聊天软件")
                        }
                    }
                }
                .padding(12)
                .insetSurface()
                .onChange(of: linkFormat) {
                    linkCopied = false
                    qrCopied = false
                }
            }
        }
    }

    private func loadLink(_ client: Client) async {
        guard client.subId?.isEmpty == false else {
            link = .unavailable("这个客户端没有订阅 ID，面板里为它生成一个后才会有订阅链接。")
            return
        }
        do {
            let links = try await model.subscriptionLinks(for: client)
            if !links.isEmpty {
                if !links.contains(where: { $0.format == linkFormat }) { linkFormat = links[0].format }
                link = .ready(links)
            } else {
                link = .unavailable("面板没有开启订阅服务。在 3X-UI 的「面板设置 → 订阅」里启用后即可在这里取得链接。")
            }
        } catch {
            link = .unavailable("读取订阅设置失败：\(XUIError.safeMessage(error))")
        }
    }

    // MARK: - 管理

    private func management(_ client: Client) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("管理")
                .padding(.bottom, 8)

            actionRow(title: "启用", detail: "停用后该客户端立即无法连接，数据与配额保留。") {
                Toggle("启用", isOn: Binding(
                    get: { pendingEnable ?? (client.enable != false) },
                    set: { newValue in
                        pendingEnable = client.enable != false
                        askToggle(client, enable: newValue)
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.regular)
                .disabled(working)
            }

            CardDivider()

            actionRow(title: "配额与到期", detail: editing ? nil : limitsSummary(client)) {
                if !editing {
                    Button("编辑") {
                        resetForm(client)
                        editing = true
                    }
                    .buttonStyle(TextActionButtonStyle())
                    .disabled(working)
                }
            }
            if editing {
                limitsEditor(client)
                    .padding(.bottom, 12)
            }

            CardDivider()

            actionRow(title: "重置流量", detail: "把已用的上传与下载清零，配额和到期日不变；已停用的客户端会被面板自动重新启用。") {
                Button("重置…", role: .destructive) { askReset(client) }
                    .buttonStyle(DestructiveButtonStyle(size: .small))
                    .disabled(working)
            }
        }
    }

    private func actionRow<Trailing: View>(
        title: String,
        detail: String?,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.ui(14, weight: .medium))
                if let detail {
                    Text(detail)
                        .font(Theme.ui(12))
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            trailing()
        }
        .frame(
            minHeight: detail == nil
                ? Theme.groupedRowHeight
                : Theme.groupedSubtitleRowHeight
        )
    }

    private func limitsEditor(_ client: Client) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    Text("配额")
                        .font(Theme.label)
                        .foregroundStyle(Theme.secondaryText)
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 8) {
                            TextField("配额", value: $form.quotaGB, format: .number.precision(.fractionLength(0...2)), prompt: Text(""))
                                .textFieldStyle(.plain)
                                .font(Theme.figure(13, weight: .medium))
                                .focused($quotaFocused)
                                .padding(.horizontal, 11)
                                .frame(width: 96, height: Theme.controlHeight)
                                .background(
                                    Theme.controlSurface,
                                    in: RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous)
                                        .strokeBorder(
                                            quotaFocused ? Theme.accent.opacity(0.55) : Theme.controlBorder,
                                            lineWidth: 1
                                        )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous)
                                        .strokeBorder(Theme.controlHighlight, lineWidth: 1)
                                )
                                .overlay {
                                    if quotaFocused {
                                        RoundedRectangle(
                                            cornerRadius: Theme.fieldRadius + 2,
                                            style: .continuous
                                        )
                                        .strokeBorder(Theme.focusRing, lineWidth: 2)
                                        .padding(-3)
                                    }
                                }
                                .shadow(color: Theme.controlShadow, radius: 2, y: 1)
                                .opacity(form.unlimited ? 0.55 : 1)
                                .disabled(form.unlimited)
                                .multilineTextAlignment(.trailing)
                            Text("GB")
                                .font(Theme.ui(12.5))
                                .foregroundStyle(Theme.secondaryText)
                            Toggle("不限", isOn: $form.unlimited)
                                .toggleStyle(.checkbox)
                                .controlSize(.regular)
                                .font(Theme.ui(12.5))
                                .padding(.leading, 4)
                        }
                        HStack(spacing: 5) {
                            ForEach([50.0, 100.0, 200.0, 500.0], id: \.self) { gb in
                                presetChip(
                                    "\(Int(gb))G",
                                    active: !form.unlimited && abs(form.quotaGB - gb) < 0.01
                                ) {
                                    form.unlimited = false
                                    form.quotaGB = gb
                                }
                            }
                            presetChip("不限", active: form.unlimited) {
                                form.unlimited = true
                            }
                        }
                    }
                }
                GridRow {
                    Text("到期")
                        .font(Theme.label)
                        .foregroundStyle(Theme.secondaryText)
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 8) {
                            DatePicker("到期日", selection: $form.expiry, displayedComponents: .date)
                                .labelsHidden()
                                .datePickerStyle(.field)
                                .frame(height: Theme.controlHeight)
                                .disabled(form.neverExpires)
                            Toggle("永不过期", isOn: $form.neverExpires)
                                .toggleStyle(.checkbox)
                                .controlSize(.regular)
                                .font(Theme.ui(12.5))
                                .padding(.leading, 4)
                        }
                        HStack(spacing: 5) {
                            presetChip("+7天", active: false) { extendExpiry(days: 7, from: client) }
                            presetChip("+30天", active: false) { extendExpiry(days: 30, from: client) }
                            presetChip("+90天", active: false) { extendExpiry(days: 90, from: client) }
                            presetChip("+1年", active: false) { extendExpiry(days: 365, from: client) }
                            presetChip("永不", active: form.neverExpires) { form.neverExpires = true }
                        }
                    }
                }
            }
            if let days = client.delayedStartDays {
                Text("当前设置为「首次使用后 \(days) 天到期」。只改配额不会影响它；改到期日会替换它。")
                    .font(Theme.ui(11.5))
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                Spacer()
                Button("取消") {
                    editing = false
                    resetForm(client)
                }
                .buttonStyle(SecondaryButtonStyle())
                Button("保存…") { askSave(client) }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(working || changes(for: client).isEmpty || (!form.unlimited && form.quotaGB <= 0))
            }
        }
        .padding(14)
        .insetSurface()
    }

    private func presetChip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.figure(11.5, weight: active ? .semibold : .medium))
                .foregroundStyle(active ? Theme.accent : Theme.secondaryText)
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(
                    active ? Theme.sidebarSelection : Theme.controlSurface,
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(active ? Theme.accent.opacity(0.45) : Theme.controlBorder, lineWidth: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Renews from the client's existing future expiry date when valid, or from today otherwise.
    private func extendExpiry(days: Int, from client: Client) {
        let now = Date()
        let anchor: Date
        if let existing = client.expiryDate, existing > now {
            anchor = existing
        } else {
            anchor = now
        }
        form.neverExpires = false
        form.expiry = Calendar.current.date(byAdding: .day, value: days, to: anchor) ?? anchor
    }

    // MARK: - Confirmation

    private func askToggle(_ client: Client, enable: Bool) {
        pending = PendingAction(
            kind: .enable(enable),
            title: enable ? "启用「\(client.name)」？" : "停用「\(client.name)」？",
            message: enable
                ? "该客户端将恢复连接。"
                : "该客户端会立即断开且无法再连接，直到重新启用。已用流量和配额不受影响。",
            confirm: enable ? "启用" : "停用",
            destructive: !enable
        )
    }

    private func askReset(_ client: Client) {
        pending = PendingAction(
            kind: .reset,
            title: "重置「\(client.name)」的流量？",
            message: client.enable == false
                ? "已用的 \(ByteFormat.string(client.used)) 会清零，此操作无法撤销。面板会同时重新启用这个客户端。"
                : "已用的 \(ByteFormat.string(client.used)) 会清零，此操作无法撤销。",
            confirm: "重置流量",
            destructive: true
        )
    }

    private func askSave(_ client: Client) {
        let changes = changes(for: client)
        var lines: [String] = []
        if let total = changes.totalBytes {
            lines.append("配额：\(quotaText(client.total ?? 0)) → \(quotaText(total))")
        }
        if let expiry = changes.expiryTime {
            lines.append("到期：\(expiryText(client)) → \(expiry == 0 ? "永不过期" : DateFormats.string("yyyy年M月d日", Date(timeIntervalSince1970: Double(expiry) / 1000)))")
        }
        pending = PendingAction(
            kind: .save(changes),
            title: "修改「\(client.name)」？",
            message: lines.joined(separator: "\n"),
            confirm: "保存到面板",
            destructive: false
        )
    }

    private func run(_ action: PendingAction) {
        guard let client = model.overview.xui?.clients?.first(where: { $0.id == clientID }) else { return }
        working = true
        errorMessage = nil
        notice = nil
        pending = nil
        Task {
            do {
                switch action.kind {
                case .enable(let enable):
                    try await model.updateClient(client, changes: ClientChanges(enable: enable))
                    notice = enable ? "已启用" : "已停用"
                case .reset:
                    try await model.resetTraffic(client)
                    notice = "流量已重置"
                case .save(let changes):
                    try await model.updateClient(client, changes: changes)
                    editing = false
                    notice = "已保存到面板"
                }
                if let updated = model.overview.xui?.clients?.first(where: { $0.id == clientID }) {
                    resetForm(updated)
                }
            } catch {
                errorMessage = XUIError.safeMessage(error)
            }
            working = false
            pendingEnable = nil
        }
    }

    // MARK: - Form

    private struct LimitsForm: Equatable {
        var quotaGB: Double = 0
        var unlimited = true
        var expiry = Date()
        var neverExpires = true
    }

    private static let gib = 1_073_741_824.0

    private func resetForm(_ client: Client) {
        var next = LimitsForm()
        let total = client.total ?? 0
        next.unlimited = total <= 0
        next.quotaGB = total > 0 ? (Double(total) / Self.gib * 100).rounded() / 100 : 100
        if let date = client.expiryDate {
            next.expiry = date
            next.neverExpires = false
        } else {
            next.expiry = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
            next.neverExpires = client.delayedStartDays == nil
        }
        form = next
        formStart = next
    }

    /// Only the fields the user actually touched, so saving a new quota never
    /// rewrites an expiry it only displayed.
    private func changes(for client: Client) -> ClientChanges {
        var changes = ClientChanges()
        if form.unlimited != formStart.unlimited || (!form.unlimited && form.quotaGB != formStart.quotaGB) {
            changes.totalBytes = form.unlimited ? 0 : Int((form.quotaGB * Self.gib).rounded())
        }
        let sameDay = Calendar.current.isDate(form.expiry, inSameDayAs: formStart.expiry)
        if form.neverExpires != formStart.neverExpires || (!form.neverExpires && !sameDay) {
            if form.neverExpires {
                changes.expiryTime = 0
            } else {
                // The end of the chosen day: "到期 11月30日" should still work on the 30th.
                let start = Calendar.current.startOfDay(for: form.expiry)
                let end = Calendar.current.date(byAdding: DateComponents(day: 1, second: -1), to: start) ?? form.expiry
                changes.expiryTime = Int(end.timeIntervalSince1970 * 1000)
            }
        }
        return changes
    }

    // MARK: - Text

    private func subtitle(_ client: Client) -> String {
        var parts: [String] = []
        if let email = client.email, !email.isEmpty, email != client.name { parts.append(email) }
        if let inbound = client.inbound, !inbound.isEmpty { parts.append(inbound) }
        if let proto = client.protocol, !proto.isEmpty { parts.append(proto.uppercased()) }
        return parts.joined(separator: " · ")
    }

    private func quotaText(_ bytes: Int) -> String {
        bytes > 0 ? ByteFormat.string(bytes) : "不限"
    }

    private func expiryText(_ client: Client) -> String {
        if let date = client.expiryDate { return DateFormats.string("yyyy年M月d日", date) }
        if let days = client.delayedStartDays { return "首次使用后 \(days) 天" }
        return "永不过期"
    }

    private func limitsSummary(_ client: Client) -> String {
        "配额 \(quotaText(client.total ?? 0)) · 到期 \(expiryText(client))"
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(Theme.heading)
    }

    private var missing: some View {
        StatusCard(
            title: "这个客户端已不在面板的列表中。",
            message: "它可能已被删除。",
            icon: "person.2.slash",
            tint: .secondary,
            action: { close() },
            actionTitle: "完成"
        )
        // The old bare button answered Return; keep Enter dismissing the
        // sheet now that the action lives inside the status card.
        .onKeyPress(.return) {
            close()
            return .handled
        }
    }
}

/// QR code for a link, drawn crisp at any size and always dark-on-white so a phone
/// camera reads it in dark mode too.
struct QRCodeView: View {
    let text: String

    private static let context = CIContext(options: [.useSoftwareRenderer: false])
    private static let cache = NSCache<NSString, NSImage>()

    var body: some View {
        Group {
            if let image = Self.image(for: text) {
                Image(nsImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .padding(8)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                            .strokeBorder(Theme.border, lineWidth: 1)
                    )
                    .accessibilityLabel("订阅链接二维码")
            } else {
                Theme.fill
            }
        }
    }

    static func image(for text: String) -> NSImage? {
        let key = text as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let cgImage = context.createCGImage(output, from: output.extent) else { return nil }
        let image = NSImage(cgImage: cgImage, size: NSSize(width: output.extent.width, height: output.extent.height))
        cache.setObject(image, forKey: key)
        return image
    }

    /// High-resolution nearest-neighbour QR image with a clean white quiet zone,
    /// ready to paste directly into chat apps without blurring or dark-mode inversion.
    static func exportImage(for text: String, canvasSize: CGFloat = 480) -> NSImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let raw = filter.outputImage else { return nil }
        let inset: CGFloat = 36
        let inner = canvasSize - inset * 2
        let scale = min(inner / raw.extent.width, inner / raw.extent.height)
        let scaled = raw.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }

        let rendered = NSImage(size: NSSize(width: canvasSize, height: canvasSize))
        rendered.lockFocus()
        NSColor.white.setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: canvasSize, height: canvasSize)).fill()
        NSGraphicsContext.current?.imageInterpolation = .none
        let drawWidth = scaled.extent.width
        let drawHeight = scaled.extent.height
        let originX = (canvasSize - drawWidth) / 2
        let originY = (canvasSize - drawHeight) / 2
        NSImage(cgImage: cgImage, size: NSSize(width: drawWidth, height: drawHeight))
            .draw(in: NSRect(x: originX, y: originY, width: drawWidth, height: drawHeight))
        rendered.unlockFocus()
        return rendered
    }
}

private extension SubscriptionLink.Format {
    var title: String {
        switch self {
        case .standard: "通用"
        case .clash: "Clash"
        }
    }

    var hint: String {
        switch self {
        case .standard: "小火箭、v2rayN 等直接导入"
        case .clash: "Clash Verge、Mihomo 等 Clash 系客户端"
        }
    }
}
