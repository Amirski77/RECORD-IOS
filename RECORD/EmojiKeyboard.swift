//
//  EmojiKeyboard.swift
//  RECORD
//
//  Opens the iPhone's emoji keyboard for choosing one emoji.
//
//  SwiftUI has no "emoji keyboard" setting, so this borrows a text field from
//  UIKit, Apple's older toolkit. The field is invisible and always stays empty:
//  it only opens the keyboard and hands over the emoji you tap.
//

import SwiftUI
import UIKit

struct EmojiKeyboard: UIViewRepresentable {
    let onPick: (String) -> Void
    let onClose: () -> Void

    /// False if someone removed the emoji keyboard in the iPhone's Settings.
    static var isAvailable: Bool { EmojiField.emojiMode != nil }

    func makeUIView(context: Context) -> EmojiField {
        let field = EmojiField()
        field.delegate = context.coordinator
        field.alpha = 0.02                       // 0 would stop it from opening the keyboard
        field.tintColor = .clear                 // no blinking cursor
        field.isAccessibilityElement = false
        DispatchQueue.main.async { field.becomeFirstResponder() }     // once it is on screen
        return field
    }

    func updateUIView(_ field: EmojiField, context: Context) {
        context.coordinator.keyboard = self
    }

    static func dismantleUIView(_ field: EmojiField, coordinator: Coordinator) {
        field.resignFirstResponder()
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var keyboard: EmojiKeyboard
        init(_ keyboard: EmojiKeyboard) { self.keyboard = keyboard }

        // Asked before every key press or paste. Always "no", so nothing is ever
        // typed. One real emoji is passed on; letters and longer text are ignored.
        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange,
                       replacementString text: String) -> Bool {
            if isOneEmoji(text) { keyboard.onPick(text) }
            return false
        }

        func textFieldDidEndEditing(_ field: UITextField) {
            keyboard.onClose()
        }
    }
}

final class EmojiField: UITextField {
    static var emojiMode: UITextInputMode? {
        UITextInputMode.activeInputModes.first { $0.primaryLanguage == "emoji" }
    }

    // iOS asks these two before opening a keyboard. The empty name stops it from
    // going back to the keyboard you used last.
    override var textInputContextIdentifier: String? { "" }
    override var textInputMode: UITextInputMode? { Self.emojiMode ?? super.textInputMode }
}
