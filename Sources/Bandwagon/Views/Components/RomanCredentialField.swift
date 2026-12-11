import AppKit
import SwiftUI

@MainActor
enum RomanInputPolicy {
    static func apply(to field: NSTextField) {
        (field.cell as? NSTextFieldCell)?.allowedInputSourceLocales = [NSAllRomanInputSourcesLocaleIdentifier]
    }
}

/// A native macOS field that keeps credential entry in a Roman input source.
/// This prevents Chinese IME composition from swallowing ASCII characters
/// such as a standalone lowercase "u" in usernames, passwords, and tokens.
///
/// The field itself is chromeless: `ConnectionFields` paints the shared
/// M-tier control surface around it, so credential fields and plain
/// SwiftUI fields are one visual language. Focus is reported back so
/// that surface can draw the same accent ring as a focused text field.
struct RomanCredentialField: NSViewRepresentable {
    @Binding var text: String
    @Binding var isFocused: Bool
    let title: String
    let isSecure: Bool

    init(
        _ title: String,
        text: Binding<String>,
        isSecure: Bool = false,
        isFocused: Binding<Bool> = .constant(false)
    ) {
        self.title = title
        _text = text
        self.isSecure = isSecure
        _isFocused = isFocused
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSTextField {
        let field: NSTextField = isSecure
            ? NSSecureTextField(frame: .zero)
            : NSTextField(frame: .zero)

        field.delegate = context.coordinator
        field.stringValue = text
        // The visible label sits above the field; repeating it as a
        // placeholder only adds noise. VoiceOver still gets the name.
        field.placeholderString = ""
        field.setAccessibilityLabel(title)
        field.isEditable = true
        field.isSelectable = true
        field.isBezeled = false
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = NSFont(name: "Satoshi Variable", size: 13)
            ?? .systemFont(ofSize: 13, weight: .medium)
        field.textColor = .labelColor
        field.usesSingleLineMode = true
        field.cell?.wraps = false
        field.cell?.isScrollable = true
        RomanInputPolicy.apply(to: field)
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text {
            field.stringValue = text
        }
        field.setAccessibilityLabel(title)
        RomanInputPolicy.apply(to: field)
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: RomanCredentialField

        init(_ parent: RomanCredentialField) {
            self.parent = parent
        }

        func controlTextDidBeginEditing(_ notification: Notification) {
            parent.isFocused = true
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            if parent.text != field.stringValue {
                parent.text = field.stringValue
            }
        }

        func controlTextDidEndEditing(_ notification: Notification) {
            parent.isFocused = false
            guard let field = notification.object as? NSTextField else { return }
            if parent.text != field.stringValue {
                parent.text = field.stringValue
            }
        }
    }
}
