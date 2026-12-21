import SwiftUI

/// Flat, borderless-container input field for centered connection Modal Sheets.
///
/// Avoids nested Russian-doll boxes: renders a quiet label directly above a
/// single recessed field surface with Roman IME protection and a clean single
/// focus stroke.
struct FlatSheetField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var isSecure: Bool = false

    @State private var focused = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 7) {
            Text(label)
                .font(Theme.ui(12.5, weight: .medium))
                .foregroundStyle(Theme.secondaryText)

            ZStack(alignment: .leading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(Theme.ui(13))
                        .foregroundStyle(Theme.tertiaryText)
                        .allowsHitTesting(false)
                }

                RomanCredentialField(
                    label,
                    text: $text,
                    isSecure: isSecure,
                    isFocused: $focused
                )
            }
            .padding(.horizontal, 12)
            .frame(height: Theme.sheetFieldHeight)
            .background(Theme.sheetFieldFill, in: shape)
            .overlay(
                shape.strokeBorder(
                    focused ? Theme.focusRing : Theme.border,
                    lineWidth: focused ? 1.5 : 1
                )
            )
        }
    }
}

/// Top bar shared by connection Modal Sheets: title on the left, circular `✕`
/// close button on the right.
struct ModalSheetHeader: View {
    let title: String
    let disabled: Bool
    let onClose: () -> Void

    @State private var closeHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(Theme.ui(18, weight: .semibold))
                .foregroundStyle(.primary)

            Spacer(minLength: 12)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(closeHovered ? Color.primary : Theme.secondaryText)
                    .frame(width: 28, height: 28)
                    .background(
                        closeHovered ? Theme.rowPressed : Theme.fill,
                        in: Circle()
                    )
                    .overlay(Circle().strokeBorder(Theme.border, lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .disabled(disabled)
            .onHover { closeHovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: closeHovered)
            .help("关闭 (Esc)")
            .accessibilityLabel("关闭")
        }
    }
}

/// Inline connectivity test readout inside connection Modal Sheets.
enum SheetVerificationFeedback: Equatable {
    case idle
    case running(String)
    case passed(milliseconds: Int)
    case failed(String)
}

struct SheetInlineFeedbackView: View {
    let feedback: SheetVerificationFeedback

    var body: some View {
        switch feedback {
        case .idle:
            EmptyView()
        case .running(let step):
            HStack(spacing: 7) {
                ProgressView()
                    .controlSize(.small)
                Text(step)
                    .font(Theme.ui(12, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
            }
        case .passed(let ms):
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Theme.pillSuccessText)
                Text("验证通过 · \(ms) ms")
                    .font(Theme.figure(12, weight: .medium))
                    .foregroundStyle(Theme.pillSuccessText)
            }
        case .failed(let message):
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Theme.pillDangerText)
                    .padding(.top, 1)
                Text(message)
                    .font(Theme.ui(12))
                    .foregroundStyle(Theme.pillDangerText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
