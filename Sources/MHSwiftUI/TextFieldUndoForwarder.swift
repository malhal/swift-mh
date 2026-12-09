//
//  TextFieldUndoForwarder.swift
//  swift-mh
//
//  Created by Malcolm Hall on 09/12/2026.
//

#if os(iOS)
import UIKit

/// A text field's undo manager that registers nothing and undoes and redoes `target`, e.g. the
/// window's, for an app that registers its own steps for the field's typing in `target`. ⌘Z and
/// shake to undo use the first responder's undo manager, which for a text field being edited is
/// its own (a private `_UITextUndoManager`), never going on to the window's.
///
/// Install it each time the field is focused, once the field is first responder:
///
/// ```swift
/// TextFieldUndoForwarder.install(in: textField, forwardingTo: undoManager)
/// ```
public final class TextFieldUndoForwarder: UndoManager {
    public weak var target: UndoManager?

    public override init() {
        super.init()
        disableUndoRegistration()    // the field's typing, registered here, goes nowhere
    }

    // UIKit turns registration back on when editing begins.
    public override func enableUndoRegistration() {}

    public override var canUndo: Bool { target?.canUndo ?? false }
    public override var canRedo: Bool { target?.canRedo ?? false }
    public override func undo() { target?.undo() }
    public override func redo() { target?.redo() }
    public override var undoActionName: String { target?.undoActionName ?? "" }
    public override var redoActionName: String { target?.redoActionName ?? "" }
    public override var undoMenuItemTitle: String { target?.undoMenuItemTitle ?? super.undoMenuItemTitle }
    public override var redoMenuItemTitle: String { target?.redoMenuItemTitle ?? super.redoMenuItemTitle }
    // Not removeAllActions: the field calls it on its own undo manager, which mustn't clear the target's.

    /// Makes the text field's undo manager one forwarding to `target`, if it isn't already. The
    /// field keeps it, across focus changes, in its private input controller's `_undoManager`,
    /// replaced through KVC: this may stop working in a future iOS.
    public static func install(in textField: UITextField, forwardingTo target: UndoManager) {
        if let forwarder = textField.undoManager as? TextFieldUndoForwarder {
            forwarder.target = target
            return
        }
        guard let inputController = textField.value(forKey: "_inputController") as? NSObject else { return }
        let forwarder = TextFieldUndoForwarder()
        forwarder.target = target
        inputController.setValue(forwarder, forKey: "undoManager")
    }
}

#endif
