//
//  UndoManager+EditedKeyPath.swift
//  MHFoundation
//
//  Created by Malcolm Hall on 11/12/2026.
//

import Foundation

@available(iOS 18.0, macOS 15.0, *)
extension UndoManager.UserInfoKey {
    /// A field step's key path, set with `setActionUserInfoValue(_:forKey:)`, for the view to
    /// focus the field an undo or redo of the step changes.
    public static let editedKeyPath = UndoManager.UserInfoKey(rawValue: "MH.editedKeyPath")
}
