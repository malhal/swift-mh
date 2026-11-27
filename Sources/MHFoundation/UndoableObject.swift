//
//  UndoableObject.swift
//  swift-mh
//
//  Created by Malcolm Hall on 21/11/2026.
//
import Foundation

//@MainActor
//public protocol UndoableObject: AnyObject {
//    var _undoManager: UndoManager? { get set }
//}

@MainActor
open class UndoableObject {
    
    public let undoManager: UndoManager
    
    public init(undoManager: UndoManager) {
        self.undoManager = undoManager
    }
    
    isolated deinit {
        undoManager.removeAllActions(withTarget: self)
    }
    
    //    private var _undoManager: UndoManager?
    //    public var undoManager: UndoManager! {
    //        get {
    //            _undoManager
    //        }
    //        set {
    //            if _undoManager != newValue {
    //                if let _undoManager {
    //                    _undoManager.removeAllActions(withTarget: self)
    //                }
    //                _undoManager = newValue
    //            }
    //        }
    //    }
    
}

/// Lets `undoablySet` take key paths rooted at `Self`, so it works with the properties of any
/// `UndoCoordinator` subclass. A class method can't use `Self` in a parameter type, but a protocol
/// extension can.
@MainActor
public protocol UndoablySettable: AnyObject {
    var undoManager: UndoManager { get }
}

extension UndoablySettable {
    public func undoablySet<Value: Equatable>(
        _ keyPath: ReferenceWritableKeyPath<Self, Value>,
        to newValue: Value,
        actionName: String
    ) {
        let oldValue = self[keyPath: keyPath]
        guard oldValue != newValue else { return }

        undoManager.registerUndo(withTarget: self) { target in
            target.undoablySet(keyPath, to: oldValue, actionName: actionName)
        }
        undoManager.setActionName(actionName)

        self[keyPath: keyPath] = newValue
    }
}

extension UndoableObject: UndoablySettable {}
