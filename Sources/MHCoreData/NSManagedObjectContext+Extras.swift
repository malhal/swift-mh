//
//  NSManagedObjectContext.swift
//  swift-mh
//
//  Created by Malcolm Hall on 19/02/2026.
//

import CoreData

extension NSManagedObjectContext {

    /// Initializes a new child context and if conncurency type nil it uses the same concurrency type as its parent.
    public convenience init(childOf parent: NSManagedObjectContext, concurrencyType: NSManagedObjectContextConcurrencyType? = nil) {
        
        let resolvedConcurrencyType = concurrencyType ?? parent.concurrencyType
        
        // 1. Call the designated initializer
        self.init(concurrencyType: resolvedConcurrencyType)
        
        // 2. Set the parent
        self.parent = parent
        
        // 3. Optional: Set a name for debugging
        self.name = "Child of \(parent.name ?? "unnamed context")"
        
        self.automaticallyMergesChangesFromParent = true
    }
 
    
    /// Evaluates all inserted, updated, and deleted objects in the context to determine
    /// if there are genuine persistent changes that differ from the store baseline.
    ///
    /// Unlike `hasChanges` or the object-level `hasPersistentChangedValues`, this ignores
    /// transient focus/touch edits where properties were mutated back to their original values.
    public var hasPersistentChanges: Bool {
        // 1. Insertions or deletions are always structural database changes
        if !insertedObjects.isEmpty || !deletedObjects.isEmpty {
            return true
        }
        
        // 2. Inspect registered updated objects for true net value diffs
        for object in updatedObjects {
            if object.hasPersistentChangedValues {
                return true
            }
        }
        
        return false
    }
}

