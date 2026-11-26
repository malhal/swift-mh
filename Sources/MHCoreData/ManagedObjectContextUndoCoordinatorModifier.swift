//
//  ManagedObjectContextModifier.swift
//  swift-mh
//
import CoreData
import MHFoundation
#if canImport(SwiftUI)
import SwiftUI

//
public extension View {
    func managedObjectContextUndoCoordinator(managedObjectContext: NSManagedObjectContext) -> some View {
        modifier(ManagedObjectContextUndoCoordinatorModifier(managedObjectContext: managedObjectContext))
    }
}

private struct ManagedObjectContextUndoCoordinatorModifier: ViewModifier {
    @Environment(\.undoManager) private var undoManager
    let managedObjectContext: NSManagedObjectContext
    
    @State private var coordinator: ManagedObjectContextUndoCoordinator?
    
    struct Value: Equatable {
        let undoManager: UndoManager?
        let viewContext: NSManagedObjectContext
    }
    
    func body(content: Content) -> some View {
        
        content
            .environment(\.managedObjectContext, managedObjectContext)
            .environment(\.managedObjectContextUndoCoordinator, coordinator)
            .onAppear {
                if coordinator == nil {
                    guard let undoManager else { return }
                    coordinator = ManagedObjectContextUndoCoordinator(undoManager: undoManager, managedObjectContext: managedObjectContext)
                }
            }
            .onChange(of: Value(undoManager: undoManager, viewContext: managedObjectContext)) {
                guard let undoManager else {
                    coordinator = nil
                    return
                }
                coordinator = ManagedObjectContextUndoCoordinator(undoManager: undoManager, managedObjectContext: managedObjectContext)
            }
    }
}
#endif
