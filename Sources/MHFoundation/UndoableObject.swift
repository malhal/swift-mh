//
//  UndoableObject.swift
//  swift-mh
//
//  Created by Malcolm Hall on 21/11/2026.
//
import Foundation

/// An object that holds an undo manager and registers its steps with itself as the target.
///
/// The undo manager's reference to a target is unowned, so a conforming class must remove its
/// steps when it goes, in its `isolated deinit` (a protocol can't provide one):
///
/// ```swift
/// isolated deinit {
///     undoManager.removeAllActions(withTarget: self)
/// }
/// ```
@MainActor
public protocol UndoableObject: AnyObject {
    var undoManager: UndoManager { get }
}

extension UndoableObject {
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
