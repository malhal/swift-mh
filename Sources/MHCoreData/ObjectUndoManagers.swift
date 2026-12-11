//
//  ObjectUndoManagers.swift
//  swift-mh
//

import CoreData

/// Keeps an undo manager for each object in `context` that's edited with its own undo history, like
/// Notes keeps a note's history, and shares it between every view checking it out, e.g. windows
/// showing the same item.
///
/// Composed with a context rather than built into a persistent container subclass, so an app can
/// use it with its own container. The app makes one per context and puts it in the environment.
///
/// It owns their lifetime: an undo manager that's checked out is always kept; once the last view
/// checks it back in, it's kept among the `unusedLimit` most recently used, then dropped, with its
/// steps removed so what they hold, e.g. the object, is released. An object's history is cleared
/// when the object is deleted, from anywhere (a delete, an undo of its insert, a merge), as its
/// steps no longer apply. Undoing the delete brings it back with an empty history, as in Notes.
@MainActor
public final class ObjectUndoManagers {
    public let context: NSManagedObjectContext
    /// How many undo managers no view has checked out are kept.
    public let unusedLimit: Int

    private struct Entry {
        let undoManager: UndoManager
        var checkoutCount: Int
    }

    private var entries: [NSManagedObjectID: Entry] = [:]
    /// The IDs of entries no view has checked out, least recently used first.
    private var unusedIDs: [NSManagedObjectID] = []
    private var observer: NSObjectProtocol?

    public init(context: NSManagedObjectContext, unusedLimit: Int = 10) {
        self.context = context
        self.unusedLimit = unusedLimit
        // The context posts on its own queue, the main queue for a view context.
        observer = NotificationCenter.default.addObserver(
            forName: .NSManagedObjectContextObjectsDidChange, object: context, queue: nil
        ) { [weak self] notification in
            let deletedIDs = (notification.userInfo?[NSDeletedObjectsKey] as? Set<NSManagedObject>)?.map(\.objectID) ?? []
            guard !deletedIDs.isEmpty else { return }
            MainActor.assumeIsolated {
                self?.clearHistories(of: deletedIDs)
            }
        }
    }

    isolated deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// The object's undo manager, kept until the checkout goes. The object ID must be permanent, as
    /// a temporary one changes when the object is saved.
    public func checkOut(_ objectID: NSManagedObjectID) -> ObjectUndoManagerCheckout {
        assert(!objectID.isTemporaryID, "Check out undo managers by permanent object IDs.")
        if var entry = entries[objectID] {
            entry.checkoutCount += 1
            entries[objectID] = entry
            unusedIDs.removeAll { $0 == objectID }
            return ObjectUndoManagerCheckout(undoManagers: self, objectID: objectID, undoManager: entry.undoManager)
        }
        let undoManager = UndoManager()
        entries[objectID] = Entry(undoManager: undoManager, checkoutCount: 1)
        return ObjectUndoManagerCheckout(undoManagers: self, objectID: objectID, undoManager: undoManager)
    }

    fileprivate func checkIn(_ objectID: NSManagedObjectID) {
        guard var entry = entries[objectID] else { return }
        entry.checkoutCount -= 1
        entries[objectID] = entry
        guard entry.checkoutCount == 0 else { return }
        unusedIDs.append(objectID)
        while unusedIDs.count > unusedLimit {
            let oldestID = unusedIDs.removeFirst()
            entries.removeValue(forKey: oldestID)?.undoManager.removeAllActions()
        }
    }

    /// Clears deleted objects' histories. One that's checked out is kept, empty, as views still use
    /// it, e.g. a detail showing "Not Found" that shows the object again if the delete is undone.
    private func clearHistories(of objectIDs: [NSManagedObjectID]) {
        for objectID in objectIDs {
            guard let entry = entries[objectID] else { continue }
            entry.undoManager.removeAllActions()
            if entry.checkoutCount == 0 {
                entries.removeValue(forKey: objectID)
                unusedIDs.removeAll { $0 == objectID }
            }
        }
    }
}

/// An object's undo manager checked out from `ObjectUndoManagers`, checked back in when this goes.
/// Keep it in a view's `@State`, so it lasts as long as the view's state.
@MainActor
public final class ObjectUndoManagerCheckout {
    public let undoManager: UndoManager
    private let undoManagers: ObjectUndoManagers
    private let objectID: NSManagedObjectID

    fileprivate init(undoManagers: ObjectUndoManagers, objectID: NSManagedObjectID, undoManager: UndoManager) {
        self.undoManagers = undoManagers
        self.objectID = objectID
        self.undoManager = undoManager
    }

    isolated deinit {
        undoManagers.checkIn(objectID)
    }
}
