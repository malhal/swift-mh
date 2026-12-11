//
//  ManagedObjectTextField.swift
//  MHCoreData
//
//  Created by Malcolm Hall on 11/12/2026.
//

import CoreData
#if canImport(SwiftUI)
import SwiftUI
import MHFoundation

@available(iOS 18.0, macOS 15.0, *)
extension UndoManager.UserInfoKey {
    /// The object a `ManagedObjectTextField` step changed, so only the field showing that object
    /// takes it as its own: windows showing different objects share the context's undo manager.
    /// The object rather than its ID, which changes from temporary to permanent when it's saved.
    public static let editedObject = UndoManager.UserInfoKey(rawValue: "MH.editedObject")
}

/// A text field bound straight to a managed object's attribute, with undo like `NSTextView`'s, in
/// the undo manager of the object's context, as Core Data's own steps.
///
/// - Every keystroke sets the attribute, so the field never falls behind the object, and there's no
///   draft to commit.
/// - Each stretch of typing is one step, named `actionName`: an edit that carries on from where the
///   last one left the insertion point is made with undo registration off. A new step starts when
///   the field's focus changes, after any undo or redo, and when an edit doesn't carry on from the
///   insertion point (e.g. after clicking elsewhere in the field and typing there).
/// - Undo and Redo of its step, in the key window, focus the field with the insertion point at the
///   end of what changed.
///
/// Requirements:
/// - The context has an undo manager, e.g. the window's. Without one, edits aren't undoable.
/// - The text field's own undo is off, so all of it is in the context's history: apply
///   `.textFieldUndoDisabled(_:)` (MHSwiftUI) once to the form containing the fields.
@available(iOS 18.0, macOS 15.0, *)
public struct ManagedObjectTextField<Object: NSManagedObject>: View {
    private let title: String
    @ObservedObject private var object: Object
    /// The attribute. It's also this field's value in the form's focus state, and tells this
    /// field's steps apart in their user info.
    private let keyPath: PartialKeyPath<Object>
    private let getValue: (Object) -> String
    private let setValue: (Object, String) -> Void
    private let actionName: String
    private let prompt: Text?
    /// The form's focus state, the key path of the focused field's attribute, which this field
    /// sets to its own after an undo or redo of its step. Partial, so a form's `String` and
    /// optional `String` fields can share it.
    private let focus: FocusState<PartialKeyPath<Object>?>.Binding

    /// Whether this view is in the key window, where an undo or redo was chosen.
    @Environment(\.appearsActive) private var appearsActive
    /// Where the last edit of the stretch of typing going on left the insertion point, or nil when
    /// the next edit starts a new step.
    @State private var typingInsertionPoint: Int?
    /// The field's selection, to put the insertion point where an undo or redo changed the text.
    @State private var selection: TextSelection?
    /// The value from just before an undo or redo of this field's step, to find where it changed.
    @State private var valueBeforeStep: String?
    /// The selection an undo or redo set when it moved focus to this field, until focus has
    /// arrived. The field makes its own selection as it becomes first responder, after ours (AppKit
    /// selects all; UIKit puts the insertion point at the end), which this replaces every time.
    @State private var pendingSelection: TextSelection?

    /// A field editing a `String` attribute.
    public init(_ title: String, object: Object, keyPath: ReferenceWritableKeyPath<Object, String>,
                focus: FocusState<PartialKeyPath<Object>?>.Binding, actionName: String? = nil, prompt: Text? = nil) {
        self.title = title
        self.object = object
        self.keyPath = keyPath
        self.getValue = { $0[keyPath: keyPath] }
        self.setValue = { $0[keyPath: keyPath] = $1 }
        self.actionName = actionName ?? title
        self.prompt = prompt
        self.focus = focus
    }

    /// A field editing an optional `String` attribute, nil shown as empty.
    public init(_ title: String, object: Object, keyPath: ReferenceWritableKeyPath<Object, String?>,
                focus: FocusState<PartialKeyPath<Object>?>.Binding, actionName: String? = nil, prompt: Text? = nil) {
        self.title = title
        self.object = object
        self.keyPath = keyPath
        self.getValue = { $0[keyPath: keyPath] ?? "" }
        self.setValue = { $0[keyPath: keyPath] = $1 }
        self.actionName = actionName ?? title
        self.prompt = prompt
        self.focus = focus
    }

    private var isFocused: Bool {
        focus.wrappedValue == keyPath
    }

    /// Read when a notification arrives, not when the body was computed: the context can be given
    /// its undo manager after the field appears.
    private var undoManager: UndoManager? {
        object.managedObjectContext?.undoManager
    }

    public var body: some View {
        TextField(title, text: text, selection: selectionBinding, prompt: prompt)
            .focused(focus, equals: keyPath)
            .onChange(of: isFocused) {
                typingInsertionPoint = nil    // typing after a focus change is a new step
                // The field an undo or redo moved focus to is first responder now, and has made its
                // own selection: put ours back, and stop waiting.
                if isFocused, let pendingSelection {
                    selection = pendingSelection
                    self.pendingSelection = nil
                }
            }
            // onReceive, not a task: the value must be read as they're posted, before the step runs.
            .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerWillUndoChange)) { notification in
                guard let undoManager, notification.object as? UndoManager === undoManager else { return }
                noteValueBeforeStep(keyPath: undoManager.undoActionUserInfoValue(forKey: .editedKeyPath),
                                    object: undoManager.undoActionUserInfoValue(forKey: .editedObject))
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerWillRedoChange)) { notification in
                guard let undoManager, notification.object as? UndoManager === undoManager else { return }
                noteValueBeforeStep(keyPath: undoManager.redoActionUserInfoValue(forKey: .editedKeyPath),
                                    object: undoManager.redoActionUserInfoValue(forKey: .editedObject))
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerDidUndoChange)) { notification in
                guard let undoManager, notification.object as? UndoManager === undoManager else { return }
                didUndoOrRedo()
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerDidRedoChange)) { notification in
                guard let undoManager, notification.object as? UndoManager === undoManager else { return }
                didUndoOrRedo()
            }
    }

    /// The attribute, set on every keystroke. An edit that carries on from where the last one left
    /// the insertion point goes in the last one's step: it's made with registration off. Any other
    /// edit is a new step, with the value from before, so undo puts back the value from before the
    /// stretch, and redo all of it.
    private var text: Binding<String> {
        Binding {
            getValue(object)
        } set: { newValue in
            // A macOS text field sets its text again when its editing ends: not a change.
            let oldValue = getValue(object)
            guard newValue != oldValue else { return }
            let change = TextChange(from: oldValue, to: newValue)
            defer {
                typingInsertionPoint = change.newEnd
                pendingSelection = nil    // typing: the field has the insertion point it should
            }
            guard let context = object.managedObjectContext, let undoManager = context.undoManager else {
                setValue(object, newValue)    // no undo
                return
            }
            // Core Data registers a change's step when it processes pending changes (at the end of
            // the event), not when it's made, so process each change now, with registration on or
            // off as it happens.
            if let typingInsertionPoint, change.continues(from: typingInsertionPoint) {
                undoManager.disableUndoRegistration()
                setValue(object, newValue)
                context.processPendingChanges()    // no step: it's in the stretch's
                undoManager.enableUndoRegistration()
            } else {
                setValue(object, newValue)
                context.processPendingChanges()    // the step, with the value from before
                undoManager.setActionName(actionName)
                undoManager.setActionUserInfoValue(keyPath, forKey: .editedKeyPath)
                undoManager.setActionUserInfoValue(object, forKey: .editedObject)
            }
        }
    }

    /// The field's selection, kept for the insertion point an undo or redo sets.
    private var selectionBinding: Binding<TextSelection?> {
        Binding {
            selection
        } set: { newSelection in
            if let pendingSelection {
                // The field's own selection, as it becomes first responder after the undo or redo
                // set ours: put ours back, each time, until focus has arrived (see onChange).
                selection = pendingSelection
                return
            }
            // Every field's binding gets the focused field's selection, from the shared field
            // editor (macOS): only the focused field's is its own.
            guard isFocused else { return }
            selection = newSelection
        }
    }

    /// Notes this field's value if the step about to be undone or redone is its own, from the
    /// step's user info, so it can find where the step changed it. Every window showing the object
    /// notes it; only the key window shows the step.
    private func noteValueBeforeStep(keyPath stepKeyPath: Any?, object stepObject: Any?) {
        if (stepKeyPath as? AnyKeyPath) == keyPath, (stepObject as AnyObject?) === object {
            valueBeforeStep = getValue(object)
        } else {
            valueBeforeStep = nil
        }
    }

    /// After any undo or redo in the context's undo manager: typing afterwards is a new step, and
    /// if the step was this field's, show it, in the key window.
    private func didUndoOrRedo() {
        typingInsertionPoint = nil
        guard let valueBeforeStep else { return }
        self.valueBeforeStep = nil
        guard appearsActive else { return }
        showStep(changedFrom: valueBeforeStep)
    }

    /// Focuses the field with the insertion point at the end of what the step changed: where the
    /// undone typing began, or the end of the redone typing.
    private func showStep(changedFrom valueBeforeStep: String) {
        let isMovingFocus = !isFocused
        focus.wrappedValue = keyPath
        let value = getValue(object)
        let change = TextChange(from: valueBeforeStep, to: value)
        let newSelection = TextSelection(insertionPoint: value.index(value.startIndex, offsetBy: change.newEnd))
        selection = newSelection
        guard isMovingFocus else {
            pendingSelection = nil    // a field already being edited takes it now
            return
        }
        // The field becomes first responder later, and makes its own selection then, after this:
        // see the selection binding. The focus change ends the wait; if it doesn't come, stop
        // soon, or the user's next cursor move would be undone.
        pendingSelection = newSelection
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            if pendingSelection == newSelection {
                pendingSelection = nil
            }
        }
    }
}
#endif
