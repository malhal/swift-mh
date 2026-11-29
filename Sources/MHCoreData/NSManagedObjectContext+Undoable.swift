//
//  NSManagedObjectContext+Undoable.swift
//  swift-mh
//

import CoreData

@MainActor
extension NSManagedObjectContext {
    /// Makes `change` and saves it straight away, then registers `undo` with `undoManager`, like
    /// `performUndoable` in MHSwiftData. If the save fails, the change is rolled back and the error
    /// thrown, and nothing is registered. Undo and redo are saved the same way, and each registers the
    /// other, so the context never has unsaved changes. Errors from undo and redo go to `onUndoFailure`.
    ///
    /// The context shouldn't have an undo manager of its own: it would record every change a second
    /// time, and undoing one of its steps writes back the whole object as it was.
    public func performUndoable(
        _ actionName: String,
        undoManager: UndoManager?,
        _ change: @escaping (NSManagedObjectContext) -> Void,
        undo: @escaping (NSManagedObjectContext) -> Void,
        onUndoFailure: @escaping (Error) -> Void
    ) throws {
        change(self)
        try saveOrRollback()
        guard let undoManager else { return }
        undoManager.registerUndo(withTarget: self) { context in
            do {
                // While undoing, the undo manager records this as the redo.
                try context.performUndoable(actionName, undoManager: undoManager, undo, undo: change, onUndoFailure: onUndoFailure)
            } catch {
                onUndoFailure(error)
            }
        }
        undoManager.setActionName(actionName)
    }

    /// Inserts `object` undoably. Undo deletes it, and redo inserts the same object again, so it
    /// keeps its object ID (and its row in a SQLite store), with the attribute values it had when it
    /// was undone. Relationships aren't restored.
    public func insertUndoable(
        _ object: NSManagedObject,
        actionName: String,
        undoManager: UndoManager?,
        onUndoFailure: @escaping (Error) -> Void
    ) throws {
        var values: [String: Any] = [:]
        try performUndoable(actionName, undoManager: undoManager) { context in
            Self.insert(object, restoring: values, into: context)
        } undo: { context in
            values = Self.delete(object, from: context)
        } onUndoFailure: { error in
            onUndoFailure(error)
        }
    }

    /// Deletes `object` undoably. Undo inserts the same object again, so it keeps its object ID (and
    /// its row in a SQLite store), with the attribute values it had when it was deleted. Relationships
    /// aren't restored.
    public func deleteUndoable(
        _ object: NSManagedObject,
        actionName: String,
        undoManager: UndoManager?,
        onUndoFailure: @escaping (Error) -> Void
    ) throws {
        var values: [String: Any] = [:]
        try performUndoable(actionName, undoManager: undoManager) { context in
            values = Self.delete(object, from: context)
        } undo: { context in
            Self.insert(object, restoring: values, into: context)
        } onUndoFailure: { error in
            onUndoFailure(error)
        }
    }

    /// `insert(_:)` reuses the object's object ID once it has a permanent one, so a deleted object
    /// comes back as the same row. Its values were cleared when the delete was saved, so they're set
    /// again, after inserting so they replace what `awakeFromInsert` sets.
    private static func insert(_ object: NSManagedObject, restoring values: [String: Any], into context: NSManagedObjectContext) {
        context.insert(object)
        object.setValuesForKeys(values)
    }

    /// Deletes the object and returns its attribute values from before, except derived ones, which the
    /// store computes.
    private static func delete(_ object: NSManagedObject, from context: NSManagedObjectContext) -> [String: Any] {
        let keys = object.entity.attributesByName.filter { !($0.value is NSDerivedAttributeDescription) }.map(\.key)
        let values = object.dictionaryWithValues(forKeys: keys)
        context.delete(object)
        return values
    }

    private func saveOrRollback() throws {
        guard hasChanges else { return }
        // Objects, not IDs: inserted objects get permanent IDs when saved.
        let saved = insertedObjects.union(updatedObjects).filter { object in
            object.entity.properties.contains { $0 is NSDerivedAttributeDescription }
        }
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
        // The store computes derived attributes when it saves, without telling the objects, so e.g.
        // a list showing them isn't recomputed. Refreshing does.
        for object in saved {
            refresh(object, mergeChanges: true)
        }
    }
}
