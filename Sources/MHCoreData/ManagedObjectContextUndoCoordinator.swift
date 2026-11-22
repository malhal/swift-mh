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

    public let managedObjectContext: NSManagedObjectContext
    
    public init(undoManager: UndoManager, managedObjectContext: NSManagedObjectContext) {
        self.managedObjectContext = managedObjectContext
        
        super.init(undoManager: undoManager)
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
    
    // Internal Delete Logic
    public func undoablyDelete<T: NSManagedObject>(_ item: T, actionName: String) {
        undoManager.registerUndo(withTarget: self) { controller in
            controller.undoablyInsert(item, actionName: actionName)
        }
        
        undoManager.setActionName(actionName)
        
      //  (item as? UndoableEntity)?.willDelete()
        
        managedObjectContext.delete(item)
    }
    
//    isolated deinit {
//        undoManager = nil
//    }
}
