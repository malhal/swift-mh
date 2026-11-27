//
//  BaseEditor.swift
//  swift-mh
//
//  Created by Malcolm Hall on 09/06/2026.
//


import Foundation
import SwiftData
import Observation

extension ModelContext  {
    /// Creates an isolated scratchpad context and fetches a local sandbox copy of the given item, or
    /// returns nil if there's no `T` with that identifier.
    public func makeSandbox<T: PersistentModel>(for persistentModelID: T.ID) -> ModelSandbox<T>? where T.ID == PersistentIdentifier {
        let sandboxContext = ModelContext(self.container)
        sandboxContext.autosaveEnabled = false
        
        guard let model = sandboxContext.model(for: persistentModelID) as? T else {
            return nil
        }
        
        return ModelSandbox(context: sandboxContext, model: model)
    }
    
    
}

public struct ModelSandbox<T: PersistentModel>: Identifiable {
    public var id: PersistentIdentifier {
        model.persistentModelID
    }
    public let context: ModelContext
    public let model: T
}
