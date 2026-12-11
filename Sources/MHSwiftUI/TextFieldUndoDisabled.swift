//
//  TextFieldUndoDisabled.swift
//  MHSwiftUI
//
//  Created by Malcolm Hall on 09/12/2026.
//

import SwiftUI

extension View {
    /// Turns off the own undo of the text fields in this view, so the app can register their
    /// typing as its own steps in `undoManager`, e.g. the window's, and every step is in one
    /// history. On iOS, also gives `undoManager` Undo and Redo buttons in the toolbar, so put this
    /// inside a `NavigationStack`.
    public func textFieldUndoDisabled(_ undoManager: UndoManager? = nil) -> some View {
        modifier(TextFieldUndoDisabledModifier(undoManager: undoManager))
    }
}

/// Turns off the text fields' own undo in its content, only for the fields in its scope.
private struct TextFieldUndoDisabledModifier: ViewModifier {
    let undoManager: UndoManager?
    @Namespace private var editingScope

    func body(content: Content) -> some View {
        content
            #if os(macOS)
            .onReceive(NotificationCenter.default.publisher(for: NSText.didBeginEditingNotification)) { notification in
                // The field editor posts it on the first change, before registering its undo. It
                // would register the typing in the window's undo manager and remove it when editing
                // ends, so Redo couldn't go back into it.
                guard let fieldEditor = notification.object as? NSTextView, fieldEditor.isFieldEditor,
                      fieldEditor.isInResponderScope(editingScope) else { return }
                fieldEditor.allowsUndo = false
            }
            .onReceive(NotificationCenter.default.publisher(for: NSText.didEndEditingNotification)) { notification in
                // The window's text fields share the field editor, and it doesn't take allowsUndo from
                // the next field, so give it back.
                guard let fieldEditor = notification.object as? NSTextView, fieldEditor.isFieldEditor,
                      fieldEditor.isInResponderScope(editingScope) else { return }
                fieldEditor.allowsUndo = true
            }
            #else
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { notification in
                // Posted when the field is focused. Its own undo manager, which ⌘Z and shake to undo
                // use, never goes on to the window's: replace it with one that registers nothing and
                // undoes and redoes the window's.
                guard let undoManager, let textField = notification.object as? UITextField,
                      textField.isInResponderScope(editingScope) else { return }
                TextFieldUndoForwarder.install(in: textField, forwardingTo: undoManager)
            }
            #endif
            .responderScope(editingScope)
            #if os(iOS)
            .toolbar {
                // While a field is being edited, the system's undo (shake, the keyboard's) uses the
                // field's own undo manager, which never reaches the window's, so undo from here.
                if let undoManager {
                    UndoRedoButtons(undoManager: undoManager)
                }
            }
            #endif
    }
}

#if os(iOS)
/// Undo and Redo buttons for `undoManager`, with their keyboard shortcuts, enabled when it can
/// undo or redo.
private struct UndoRedoButtons: View {
    let undoManager: UndoManager
    @State private var canUndo = false
    @State private var canRedo = false

    var body: some View {
        Button("Undo", systemImage: "arrow.uturn.backward") {
            undoManager.undo()
        }
        .keyboardShortcut("z")
        .disabled(!canUndo)
        Button("Redo", systemImage: "arrow.uturn.forward") {
            undoManager.redo()
        }
        .keyboardShortcut("z", modifiers: [.command, .shift])
        .disabled(!canRedo)
        .onAppear(perform: update)
        .task(id: ObjectIdentifier(undoManager)) {
            // Posted when a group closes, including after a step is registered, and by undo and redo.
            for await _ in NotificationCenter.default.notifications(named: .NSUndoManagerCheckpoint, object: undoManager) {
                update()
            }
        }
    }

    private func update() {
        canUndo = undoManager.canUndo
        canRedo = undoManager.canRedo
    }
}
#endif
