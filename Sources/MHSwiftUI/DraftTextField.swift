//
//  DraftTextField.swift
//  MHSwiftUI
//
//  Created by Malcolm Hall on 10/12/2026.
//

import SwiftUI

/// A text field that edits a draft of its text and only sets the binding when editing ends,
/// rather than on every keystroke. Losing focus or pressing Return commits the draft, and Escape
/// discards it, putting the text back. While there's no draft, e.g. when the typing matches the
/// text again, the field shows the binding's text, so a change from outside shows straight away.
public struct DraftTextField: View {
    private let title: String
    @Binding private var text: String       // the parent owns it
    @State private var draft: String?       // nil means "no pending edit"
    @FocusState private var isFocused: Bool

    public init(_ title: String, text: Binding<String>) {
        self.title = title
        self._text = text
    }

    private var displayedText: Binding<String> {
        Binding(
            get: { draft ?? text },
            set: { newValue in
                draft = (newValue == text) ? nil : newValue   // matching the original clears the draft
            }
        )
    }

    public var body: some View {
        TextField(title, text: displayedText)
            .focused($isFocused)
            .onKeyPress(.escape) {
                draft = nil
                isFocused = false
                return .handled
            }
            .onChange(of: isFocused) { _, focused in
                guard !focused else { return }
                if let draft { text = draft }
                draft = nil
            }
            .onSubmit {
                isFocused = false
            }
    }
}
