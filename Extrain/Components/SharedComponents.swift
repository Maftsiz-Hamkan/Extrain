//
//  SharedComponents.swift
//  Extrain
//
//  Smaller reusable building blocks used across screens.
//

import SwiftUI

/// A pill-shaped filter / selector chip.
struct FilterChip: View {
    var title: String
    var systemImage: String?
    var isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.caption2)
                }
                Text(title)
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(isSelected ? Color.black : ExTrainTheme.textSecondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                Capsule().fill(isSelected ? AnyShapeStyle(ExTrainTheme.accent) : AnyShapeStyle(ExTrainTheme.surfaceElevated))
            )
        }
        .buttonStyle(.plain)
    }
}

/// A labelled section title used inside scroll views.
struct SectionTitle: View {
    var title: String
    var action: (() -> Void)?
    var actionTitle: String?

    init(_ title: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        HStack {
            Text(title)
                .font(.headline)
                .foregroundStyle(ExTrainTheme.textPrimary)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle) {
                    Haptics.tap()
                    action()
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ExTrainTheme.accent)
            }
        }
    }
}

/// A compact numeric text field styled for the dark theme.
struct NumericField: View {
    var placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .decimalPad
    var alignment: TextAlignment = .leading

    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(keyboard)
            .multilineTextAlignment(alignment)
            .textFieldStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(ExTrainTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .foregroundStyle(ExTrainTheme.textPrimary)
    }
}

/// A simple horizontal progress bar.
struct ProgressBar: View {
    var value: Double   // 0...1
    var tint: Color = ExTrainTheme.accent

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(ExTrainTheme.surfaceElevated)
                Capsule()
                    .fill(tint)
                    .frame(width: max(0, min(1, value)) * geo.size.width)
            }
        }
        .frame(height: 10)
    }
}

/// A labelled key/value row used in read-only detail lists.
struct InfoRow: View {
    var label: String
    var value: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundStyle(ExTrainTheme.textSecondary)
            Spacer()
            Text(value)
                .foregroundStyle(ExTrainTheme.textPrimary)
                .fontWeight(.medium)
        }
        .font(.subheadline)
    }
}

// MARK: - Keyboard

enum KeyboardDismiss {
    static func dismiss() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil, from: nil, for: nil
        )
        #endif
    }
}

#if canImport(UIKit)
import UIKit

private final class KeyboardDoneTarget: NSObject {
    static var associationKey: UInt8 = 0
    let onDone: () -> Void

    init(onDone: @escaping () -> Void) {
        self.onDone = onDone
    }

    @objc func tapDone() {
        onDone()
        KeyboardDismiss.dismiss()
    }

    static func install(on field: UITextField, onDone: @escaping () -> Void) {
        let toolbar = UIToolbar()
        toolbar.sizeToFit()
        let flex = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        let target = KeyboardDoneTarget(onDone: onDone)
        objc_setAssociatedObject(field, &associationKey, target, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        let done = UIBarButtonItem(title: "Done", style: .done, target: target, action: #selector(tapDone))
        toolbar.items = [flex, done]
        field.inputAccessoryView = toolbar
    }
}

private struct KeyboardDoneAccessoryModifier: ViewModifier {
    var onDone: () -> Void

    func body(content: Content) -> some View {
        content.onReceive(
            NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)
        ) { notification in
            guard let field = notification.object as? UITextField else { return }
            KeyboardDoneTarget.install(on: field, onDone: onDone)
        }
    }
}
#endif

extension View {
    /// Adds a Done button above decimal/number pads for SwiftUI text fields.
    func keyboardDoneAccessory(onDone: @escaping () -> Void = { KeyboardDismiss.dismiss() }) -> some View {
        #if canImport(UIKit)
        modifier(KeyboardDoneAccessoryModifier(onDone: onDone))
        #else
        self
        #endif
    }

    /// Dismisses the keyboard when the user taps outside text fields.
    func dismissKeyboardOnTap() -> some View {
        simultaneousGesture(
            TapGesture().onEnded { KeyboardDismiss.dismiss() }
        )
    }
}
