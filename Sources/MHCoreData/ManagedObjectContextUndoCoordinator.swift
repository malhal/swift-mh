//
//  GenericUndoController.swift
//  swift-mh
//
//  Created by Malcolm Hall on 21/11/2026.
//
import CoreData
import MHFoundation

// using built-in lifecycle
//public protocol UndoableEntity: AnyObject {
//    func willInsert()
//    func willDelete()
//}

@MainActor
open class ManagedObjectContextUndoCoordinator: UndoableObject {

    public let undoManager: UndoManager
    public let managedObjectContext: NSManagedObjectContext
    
    public init(undoManager: UndoManager, managedObjectContext: NSManagedObjectContext) {
        self.undoManager = undoManager
        self.managedObjectContext = managedObjectContext
    }
    
    isolated deinit {
        undoManager.removeAllActions(withTarget: self)
    }
    
    
    // Automatically creates and inserts any NSManagedObject type
    public func add<T: NSManagedObject>(_ type: T.Type) {
        guard let entityName = T.entity().name else { return }
        let item = T(entity: T.entity(), insertInto: nil)
        
        undoablyInsert(item, actionName: "Add \(entityName)")
    }
    
    // Public method to delete any item
    public func delete<T: NSManagedObject>(_ item: T) {
        let entityName = T.entity().name ?? "Item"
        undoablyDelete(item, actionName: "Delete \(entityName)")
    }
    
    // Internal Insert Logic
    public func undoablyInsert<T: NSManagedObject>(_ item: T, actionName: String) {
        undoManager.registerUndo(withTarget: self) { controller in
            controller.undoablyDelete(item, actionName: actionName)
        }
        
        undoManager.setActionName(actionName)
        
       // (item as? UndoableEntity)?.willInsert()
        
        managedObjectContext.insert(item)
    }
    
    /// Deletes `item` undoably. Undo inserts a new object with the item's attribute values, captured
    /// now, because once the delete is saved the deleted object can't be inserted again.
    /// Relationships aren't restored.
    public func undoablyDelete<T: NSManagedObject>(_ item: T, actionName: String) {
        let entity = item.entity
        let values = item.dictionaryWithValues(forKeys: Array(entity.attributesByName.keys))
        undoManager.registerUndo(withTarget: self) { coordinator in
            coordinator.undoablyRestore(T.self, entity: entity, values: values, actionName: actionName)
        }
        
        undoManager.setActionName(actionName)
        
      //  (item as? UndoableEntity)?.willDelete()
        
        managedObjectContext.delete(item)
    }
    
    /// Inserts a new object with `values`, undoing a delete. Its undo deletes this new object, so
    /// later undos and redos act on the latest one.
    private func undoablyRestore<T: NSManagedObject>(_ type: T.Type, entity: NSEntityDescription, values: [String: Any], actionName: String) {
        let item = T(entity: entity, insertInto: managedObjectContext)
        // Set after inserting, so they replace any defaults awakeFromInsert sets.
        item.setValuesForKeys(values)
        
        undoManager.registerUndo(withTarget: self) { coordinator in
            coordinator.undoablyDelete(item, actionName: actionName)
        }
        undoManager.setActionName(actionName)
    }
}
