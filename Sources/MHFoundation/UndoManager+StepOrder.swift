//
//  UndoManager+StepOrder.swift
//  MHFoundation
//
//  Created by Malcolm Hall on 11/12/2026.
//

import Foundation

@available(iOS 18.0, macOS 15.0, *)
extension UndoManager.UserInfoKey {
    /// When a step was made, relative to every other step stamped by an `UndoStepOrderStamper`, in
    /// any undo manager: a higher number is a newer step. It stays with the step when it's undone and
    /// redone, so it also orders the redo stacks.
    public static let stepOrder = UndoManager.UserInfoKey(rawValue: "MH.stepOrder")
}

@available(iOS 18.0, macOS 15.0, *)
extension UndoManager {
    /// The order of the step Undo would undo, or nil if there's none or it wasn't stamped.
    public var undoStepOrder: Int? {
        undoActionUserInfoValue(forKey: .stepOrder) as? Int
    }

    /// The order of the step Redo would redo, or nil if there's none or it wasn't stamped.
    public var redoStepOrder: Int? {
        redoActionUserInfoValue(forKey: .stepOrder) as? Int
    }

    /// When the step Undo would undo was put on the undo stack: made, or last redone. In the same
    /// sequence as the step orders, so a higher number is more recent, in any stamped undo manager.
    @MainActor public var undoStepPosition: Int? {
        undoStepOrder.map(UndoStepOrderStamper.position(ofStep:))
    }

    /// When the step Redo would redo was last undone, in the same sequence as `undoStepPosition`.
    @MainActor public var redoStepPosition: Int? {
        redoStepOrder.map(UndoStepOrderStamper.position(ofStep:))
    }
}

/// Stamps each new step made in an undo manager with its order (`UndoManager.UserInfoKey.stepOrder`),
/// from one counter shared by every stamper, so steps in different undo managers can be compared,
/// e.g. to undo whichever of two histories has the newer step. Keep one for as long as the undo
/// manager is used.
///
/// It stamps a top-level group as it closes (`NSUndoManagerWillCloseUndoGroup`, where the group is
/// still open, so the user info goes on it), not while undoing or redoing, which make no new steps.
/// With `groupsByEvent`, an event that registers nothing opens no group, so nothing is stamped, and
/// a Core Data context's changes are registered at the checkpoint before it closes, so they're in it.
///
/// It also records when each step last moved between the stacks (`undoStepPosition` and
/// `redoStepPosition`), in the same sequence: when Undo doesn't always go newest first, e.g. a scope
/// taking its own steps first while one of its fields is being edited, Redo still goes back in the
/// order things were undone. After an undo the step is on top of the redo stack, and after a redo on
/// top of the undo stack, with its stamp, so that's where it's read.
@available(iOS 18.0, macOS 15.0, *)
@MainActor
public final class UndoStepOrderStamper {
    /// The last order or position given, by any stamper.
    private static var lastOrder = 0
    /// When each step that's been undone or redone last moved, by its order. A step that hasn't
    /// moved is where it was made, its order.
    private static var positions: [Int: Int] = [:]

    static func position(ofStep order: Int) -> Int {
        positions[order] ?? order
    }

    public let undoManager: UndoManager
    private var observers: [NSObjectProtocol] = []

    public init(undoManager: UndoManager) {
        self.undoManager = undoManager
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .NSUndoManagerWillCloseUndoGroup, object: undoManager, queue: nil) { notification in
            guard let undoManager = notification.object as? UndoManager else { return }
            // Posted where the undo manager is used, which for this one is the main thread.
            MainActor.assumeIsolated {
                guard undoManager.groupingLevel == 1, !undoManager.isUndoing, !undoManager.isRedoing else { return }
                Self.lastOrder += 1
                undoManager.setActionUserInfoValue(Self.lastOrder, forKey: .stepOrder)
            }
        })
        observers.append(center.addObserver(forName: .NSUndoManagerDidUndoChange, object: undoManager, queue: nil) { notification in
            guard let undoManager = notification.object as? UndoManager else { return }
            MainActor.assumeIsolated {
                Self.moved(undoManager.redoStepOrder)    // the step just undone
            }
        })
        observers.append(center.addObserver(forName: .NSUndoManagerDidRedoChange, object: undoManager, queue: nil) { notification in
            guard let undoManager = notification.object as? UndoManager else { return }
            MainActor.assumeIsolated {
                Self.moved(undoManager.undoStepOrder)    // the step just redone
            }
        })
    }

    private static func moved(_ order: Int?) {
        guard let order else { return }
        lastOrder += 1
        positions[order] = lastOrder
    }

    isolated deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}
