import SwiftUI

/// Connection fields shared 1:1 between Settings「连接」and the first-launch wizard.
@MainActor
enum ConnectionFields {
    @ViewBuilder
    static func bandwagon(
        draft: Binding<AppSettings>,
        showApiKeyHint: Bool,
        inlineSave: (() -> Void)? = nil,
        saving: Bool = false,
        saveButtonTitle: String = "保存并连接",
        inlineSaveEnabled: Bool = true
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            labeledField("VEID", text: draft.bwhVeid)
            labeledSecret("API Key", text: draft.bwhApiKey)
            labeledField("API 地址", text: draft.bwhApiBase)
            if showApiKeyHint, !draft.wrappedValue.bwhVeid.isEmpty, draft.wrappedValue.bwhApiKey.isEmpty {
                Text("填写 API Key 后点保存")
                    .font(Theme.ui(12))
                    .foregroundStyle(Theme.secondaryText)
            }
            if let inlineSave {
                inlineSaveButton(
                    action: inlineSave,
                    saving: saving,
                    title: saveButtonTitle,
                    enabled: inlineSaveEnabled
                )
            }
        }
    }

    @ViewBuilder
    static func xui(
        draft: Binding<AppSettings>,
        showCredentialHint: Bool,
        inlineSave: (() -> Void)? = nil,
        saving: Bool = false,
        saveButtonTitle: String = "保存并连接",
        inlineSaveEnabled: Bool = true
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            labeledField("面板地址", text: draft.xuiBaseUrl)

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())],
                spacing: 12
            ) {
                labeledCredential("用户名", text: draft.xuiUsername)
                labeledSecret("密码", text: draft.xuiPassword)
            }

            if showCredentialHint,
               !draft.wrappedValue.xuiBaseUrl.isEmpty,
               draft.wrappedValue.xuiUsername.isEmpty || draft.wrappedValue.xuiPassword.isEmpty {
                Text("填写用户名与密码后点保存")
                    .font(Theme.ui(12))
                    .foregroundStyle(Theme.secondaryText)
            }
            if let inlineSave {
                inlineSaveButton(
                    action: inlineSave,
                    saving: saving,
                    title: saveButtonTitle,
                    enabled: inlineSaveEnabled
                )
            }
        }
    }

    private static func labeledField(_ title: String, text: Binding<String>) -> some View {
        LabeledConnectionField(title: title, text: text)
    }

    private static func labeledCredential(_ title: String, text: Binding<String>) -> some View {
        LabeledCredentialField(title: title, text: text, isSecure: false)
    }

    private static func labeledSecret(_ title: String, text: Binding<String>) -> some View {
        LabeledCredentialField(title: title, text: text, isSecure: true)
    }

    private static func inlineSaveButton(
        action: @escaping () -> Void,
        saving: Bool,
        title: String,
        enabled: Bool
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if saving {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                }
                Text(saving ? "连接中…" : title)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PrimaryButtonStyle(size: .large))
        .disabled(saving || !enabled)
        .padding(.top, 4)
    }
}

private struct LabeledConnectionField: View {
    let title: String
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(Theme.label)
                .foregroundStyle(Theme.secondaryText)
            TextField(title, text: $text, prompt: Text(""))
                .textFieldStyle(.plain)
                .font(Theme.ui(13, weight: .medium))
                .focused($focused)
                .connectionFieldChrome(focused: focused)
        }
    }
}

private struct LabeledCredentialField: View {
    let title: String
    @Binding var text: String
    let isSecure: Bool
    @State private var focused = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(Theme.label)
                .foregroundStyle(Theme.secondaryText)
            RomanCredentialField(
                title,
                text: $text,
                isSecure: isSecure,
                isFocused: $focused
            )
            .connectionFieldChrome(focused: focused)
        }
    }
}

private extension View {
    /// One M-tier field surface for SwiftUI and AppKit fields alike:
    /// 32pt tall, 11pt text inset, 9pt corner, control material and an
    /// accent focus ring. The label above carries the name, so the
    /// placeholder stays empty instead of repeating it.
    func connectionFieldChrome(focused: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous)
        return padding(.horizontal, 11)
            .frame(height: Theme.controlHeight)
            .background(Theme.controlSurface, in: shape)
            .overlay(
                shape.strokeBorder(
                    focused ? Theme.accent.opacity(0.55) : Theme.controlBorder,
                    lineWidth: 1
                )
            )
            .overlay(shape.strokeBorder(Theme.controlHighlight, lineWidth: 1))
            .overlay {
                if focused {
                    RoundedRectangle(
                        cornerRadius: Theme.fieldRadius + 2,
                        style: .continuous
                    )
                    .strokeBorder(Theme.focusRing, lineWidth: 2)
                    .padding(-3)
                }
            }
            .shadow(color: Theme.controlShadow, radius: 2, y: 1)
    }
}
