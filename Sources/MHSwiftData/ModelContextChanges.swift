//
//  ModelContextChanges.swift
//  swift-mh
//
//  Created by Malcolm Hall on 12/11/2026.
//

import Foundation
import SwiftData

/// The inserted, updated and deleted models in a `ModelContext.mh_didChange` notification.
///
/// Unlike the context's own `deletedModelsArray`, the notification includes deleted models that were
/// never saved, which the context no longer tracks.
///
/// - Warning: The notification and the layout of its `userInfo` are private to SwiftData. The models
///   are read by reflection, so a change to either in any OS release could leave these lists empty.
public struct ModelContextChanges {
    public let inserted: [any PersistentModel]
    public let updated: [any PersistentModel]
    public let deleted: [any PersistentModel]

    /// Returns nil if the notification has no `userInfo`.
    /// - Parameter modelContext: Resolves models when the payload only contains identifiers.
    public init?(notification: Notification, modelContext: ModelContext) {
        guard let userInfo = notification.userInfo else { return nil }

        // The keys have differed between OS releases.
        let insertedPayload = userInfo["inserted"] ?? userInfo["inserted_objectIDs"] ?? userInfo["insertedObjects"]
        let updatedPayload = userInfo["updated"] ?? userInfo["updated_objectIDs"] ?? userInfo["updatedObjects"]
        let deletedPayload = userInfo["deleted"] ?? userInfo["deleted_objectIDs"] ?? userInfo["deletedObjects"]

        inserted = Self.models(from: insertedPayload, modelContext: modelContext)
        updated = Self.models(from: updatedPayload, modelContext: modelContext)
        deleted = Self.models(from: deletedPayload, modelContext: modelContext)
    }

    public func inserted<T: PersistentModel>(_ type: T.Type = T.self) -> [T] {
        inserted.compactMap { $0 as? T }
    }

    public func updated<T: PersistentModel>(_ type: T.Type = T.self) -> [T] {
        updated.compactMap { $0 as? T }
    }

    public func deleted<T: PersistentModel>(_ type: T.Type = T.self) -> [T] {
        deleted.compactMap { $0 as? T }
    }

    /// Whether any inserted, updated or deleted model is a `T`.
    public func contains<T: PersistentModel>(_ type: T.Type) -> Bool {
        inserted.contains { $0 is T } || updated.contains { $0 is T } || deleted.contains { $0 is T }
    }

    private static func models(from payload: Any?, modelContext: ModelContext) -> [any PersistentModel] {
        let models = extractModels(from: payload)
        if !models.isEmpty {
            return models
        }
        if let ids = extractIdentifiers(from: payload) {
            return ids.map { modelContext.model(for: $0) }
        }
        return []
    }

    private static func extractModels(from value: Any?) -> [any PersistentModel] {
        // Unwrap an optional collection.
        var collection: Any = value ?? []
        let mirror = Mirror(reflecting: value as Any)
        if mirror.displayStyle == .optional, let first = mirror.children.first {
            collection = first.value
        }

        guard let sequence = collection as? any Sequence else { return [] }
        var models: [any PersistentModel] = []
        for element in sequence {
            if let model = element as? (any PersistentModel) {
                models.append(model)
            } else {
                // A wrapper, e.g. AnyPersistentObject, holding the model in `boxed`.
                for child in Mirror(reflecting: element).children {
                    if child.label == "boxed", let model = child.value as? (any PersistentModel) {
                        models.append(model)
                    }
                }
            }
        }
        return models
    }

    private static func extractIdentifiers(from value: Any?) -> [PersistentIdentifier]? {
        if let set = value as? Set<PersistentIdentifier> {
            return Array(set)
        }
        return value as? [PersistentIdentifier]
    }
}
