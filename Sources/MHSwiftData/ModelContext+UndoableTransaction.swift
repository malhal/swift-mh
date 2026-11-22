//
//  ModelContext+UndoableTransaction.swift
//  swift-mh
//
//  Created by Malcolm Hall on 15/11/2026.
//

// example
//private func finishEditing() {
//    guard let edit else { return }
//    let item = item
//    let oldTimestamp = item.timestamp
//    let newTimestamp = edit.item.timestamp
//    do {
//        try modelContext.performUndoable("Change Time", undoManager: undoManager) { _ in
//            // Edit, and redo.
//            guard item.modelContext != nil else { throw EditError.itemNoLongerExists }
//            item.timestamp = newTimestamp
//        } undo: { _ in
//            guard item.modelContext != nil else { throw EditError.itemNoLongerExists }
//            item.timestamp = oldTimestamp
//        } onUndoFailure: { error in
//            showEditError(error)
//        }
//        self.edit = nil
//    } catch {
//        showEditError(error)
//    }
//}

import Foundation
import SwiftData

extension ModelContext {
    /// Performs `edit` in a transaction, so it's saved straight away, and makes it undoable.
    ///
    /// If the save fails, the context is rolled back and the error is rethrown, so the context is
    /// left with no unsaved changes. Only if it succeeds is `undo` registered with `undoManager`.
    /// Undoing and redoing are transactions too: each registers its opposite only if it succeeds,
    /// so the undo history only ever contains saved edits. A failed undo or redo is rolled back and
    /// passed to `onUndoFailure`, and drops out of the history.
    ///
    /// Use it with a context that has no `undoManager` of its own; otherwise the context also records
    /// the changes, and `rollback()` empties that undo manager's history.
    ///
    /// - Parameters:
    ///   - actionName: The name shown for Undo and Redo, e.g. "Delete Item".
    ///   - undoManager: Usually the window's, from `@Environment(\.undoManager)`. If nil, the edit is
    ///     still performed but isn't undoable.
    ///   - edit: Makes the change, given this context.
    ///   - undo: Reverses the change, given this context. It's also run in reverse to redo.
    ///   - onUndoFailure: Called if undoing or redoing fails to save.
//    public func performUndoable(
//        _ actionName: String,
//        undoManager: UndoManager?,
//        edit: @escaping (ModelContext) throws -> Void,
//        undo: @escaping (ModelContext) throws -> Void,
//        onUndoFailure: @escaping (any Error) -> Void = { _ in }
//    ) throws {
//        try performTransactionOrRollback(edit)
//        registerUndoableTransaction(actionName, undoManager: undoManager, perform: undo, inverse: edit, onFailure: onUndoFailure)
//    }
//
//    /// Performs `block` in a transaction, rolling back if it or its save fails.
//    private func performTransactionOrRollback(_ block: (ModelContext) throws -> Void) throws {
//        do {
//            try transaction {
//                try block(self)
//            }
//        } catch {
//            rollback()
//            throw error
//        }
//    }
//
//    /// Registers `perform` as the undo (or redo) action. When it runs and succeeds, `inverse` is
//    /// registered in turn, which `UndoManager` puts on the opposite stack.
//    private func registerUndoableTransaction(
//        _ actionName: String,
//        undoManager: UndoManager?,
//        perform: @escaping (ModelContext) throws -> Void,
//        inverse: @escaping (ModelContext) throws -> Void,
//        onFailure: @escaping (any Error) -> Void
//    ) {
//        guard let undoManager else { return }
//        undoManager.registerUndo(withTarget: self) { context in
//            do {
//                try context.performTransactionOrRollback(perform)
//            } catch {
//                onFailure(error)
//                return
//            }
//            context.registerUndoableTransaction(actionName, undoManager: undoManager, perform: inverse, inverse: perform, onFailure: onFailure)
//        }
//        undoManager.setActionName(actionName)
//    }
}
