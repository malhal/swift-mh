//
//  UndoManager+RemoveRedo.swift
//  swift-mh
//

import Foundation

extension UndoManager {
    /// Removes the actions that can be redone, keeping those that can be undone, e.g. a library's
    /// Redo Add Item once an item's own history registers a new edit, as a new edit would if both
    /// were in one undo manager.
    ///
    /// UndoManager has no API for this, but registering an action outside an undo or redo removes
    /// them, so this registers one in its own group and then removes it, which also removes the group
    /// as it's then empty. Not grouped by event meanwhile, so the group isn't nested in the event's.
    public func removeRedoActions() {
        guard canRedo, !isUndoing, !isRedoing else { return }
        let placeholder = NSObject()
        let groupsByEvent = groupsByEvent
        self.groupsByEvent = false
        beginUndoGrouping()
        registerUndo(withTarget: placeholder) { _ in }
        endUndoGrouping()
        self.groupsByEvent = groupsByEvent
        removeAllActions(withTarget: placeholder)
    }
}
