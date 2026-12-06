//
//  EditSandbox.swift
//  swift-mh
//
//  Created by Malcolm Hall on 23/02/2026.
//
import CoreData

/// A draft of a managed object, in a child context of the object's, so editing the draft doesn't
/// change the original until it's committed. Keep it while editing, and let it go when editing
/// ends: anything not committed goes with it.
@MainActor
public final class EditSandbox<T: NSManagedObject> {
    /// The object being edited, in its own context.
    public let original: T
    /// The child context the draft is in.
    public let context: NSManagedObjectContext
    /// The draft: `original` in `context`, which is what to edit.
    public let object: T

    /// Returns nil if `original` isn't in a context, e.g. it was deleted.
    public init?(editing original: T) {
        guard let parent = original.managedObjectContext else { return nil }
        let context = NSManagedObjectContext(childOf: parent)
        guard let object = context.object(with: original.objectID) as? T else { return nil }
        // Editing the draft isn't undoable on its own: the parent's undo manager records the commit.
        context.undoManager = nil
        self.original = original
        self.context = context
        self.object = object
    }

    /// Whether the draft has changes that differ from the original.
    public var hasChanges: Bool {
        context.hasPersistentChanges
    }

    /// Saves the draft into the original's context, whose undo manager, if it has one, records the
    /// change as a step named `actionName`. Doesn't save that context: its owner does, e.g. with an
    /// autosave. Rolls back the draft if the save fails. Does nothing if the draft doesn't differ
    /// from the original, so there's no empty step.
    public func commit(actionName: String) throws {
        guard let parent = original.managedObjectContext, !original.isDeleted else {
            throw EditSandboxError.originalDeleted
        }
        guard hasChanges else {
            discard()    // e.g. a change made and then changed back
            return
        }
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        parent.undoManager?.setActionName(actionName)
    }

    /// Throws away the draft's changes, e.g. to cancel editing.
    public func discard() {
        context.rollback()
    }
}

public enum EditSandboxError: Error {
    /// The object being edited was deleted, e.g. in another window, so the draft can't be committed.
    case originalDeleted
}
