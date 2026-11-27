//
//  MHFetchedModelsController.swift
//  swift-mh
//
//  Created by Malcolm Hall on 16/10/2026.
//

import MHFoundation
import Observation
import SwiftData

public enum MHModelChangeType {
    case insert
    case delete
    case update
    case move
}

public protocol FetchedModelsControllerDelegate: AnyObject {
    func controllerWillChangeContent<T>(_ controller: MHFetchedModelsController<T>)
    func controllerDidChangeContent<T>(_ controller: MHFetchedModelsController<T>)
    /// `oldIndex` is the model's index before the change and `newIndex` after it.
    func controller<T>(
        _ controller: MHFetchedModelsController<T>,
        didChange model: T,
        at oldIndex: Int?,
        for type: MHModelChangeType,
        newIndex: Int?
    )
}

extension FetchedModelsControllerDelegate {
    public func controllerWillChangeContent<T>(_ controller: MHFetchedModelsController<T>) {}
    public func controllerDidChangeContent<T>(_ controller: MHFetchedModelsController<T>) {}
    public func controller<T>(
        _ controller: MHFetchedModelsController<T>,
        didChange model: T,
        at oldIndex: Int?,
        for type: MHModelChangeType,
        newIndex: Int?
    ) {}
}

/// Fetches models and keeps them up to date as the context changes, before it's saved, like Core Data's
/// `NSFetchedResultsController`. `fetchedModels` is observable, so a view that reads it is recomputed
/// when the results change.
///
/// Its fetch descriptor can't be changed: when it would, create a new controller.
///
/// - Warning: It observes `ModelContext.mh_didChange`, SwiftData's private notification. If Apple
///   renames or removes it, the results stop updating without any error.
@MainActor
@Observable
public final class MHFetchedModelsController<T: PersistentModel> {

    public let modelContext: ModelContext
    public let fetchDescriptor: FetchDescriptor<T>

    @ObservationIgnored
    public weak var delegate: (any FetchedModelsControllerDelegate)?

    public private(set) var fetchedModels: [T] = []

    @ObservationIgnored
    private var changeObserverToken: (any NSObjectProtocol)?

    @ObservationIgnored
    private var otherContextSaveObserverToken: (any NSObjectProtocol)?

    public init(modelContext: ModelContext, fetchDescriptor: FetchDescriptor<T>) {
        self.modelContext = modelContext
        self.fetchDescriptor = fetchDescriptor
    }

    /// Fetches the models, and starts keeping them up to date.
    public func performFetch() throws {
        fetchedModels = try modelContext.fetch(fetchDescriptor)
        if changeObserverToken == nil {
            changeObserverToken = NotificationCenter.default.addObserver(
                forName: ModelContext.mh_didChange,
                object: modelContext,
                queue: .main
            ) { [weak self] notification in
                // Delivered on the main queue, so it's never used anywhere else.
                nonisolated(unsafe) let notification = notification
                MainActor.assumeIsolated {
                    self?.contextDidChange(notification)
                }
            }
        }
        if otherContextSaveObserverToken == nil {
            // The context doesn't post mh_didChange for changes saved by other contexts on its container,
            // e.g. another window's or a background one's.
            otherContextSaveObserverToken = NotificationCenter.default.addObserver(
                forName: ModelContext.didSave,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                // Delivered on the main queue. Only the saving context's container, which is Sendable, is used.
                nonisolated(unsafe) let notification = notification
                MainActor.assumeIsolated {
                    self?.otherContextDidSave(notification)
                }
            }
        }
    }

    private func contextDidChange(_ notification: Notification) {
        guard let changes = ModelContextChanges(notification: notification, modelContext: modelContext),
              changes.contains(T.self) else { return }

        if fetchDescriptor.fetchLimit != nil || fetchDescriptor.fetchOffset != nil {
            // Which models are in a limited or offset page depends on models outside it, so fetch again.
            refetch(updated: changes.updated(T.self))
        } else {
            update(to: applying(changes, to: fetchedModels), updated: changes.updated(T.self))
        }
    }

    private func otherContextDidSave(_ notification: Notification) {
        guard let savingContext = notification.object as? ModelContext,
              savingContext !== modelContext,
              savingContext.container === modelContext.container else { return }
        // The saved changes aren't listed by type, so fetch again. The fetch includes this context's
        // unsaved changes.
        refetch(updated: [])
    }

    /// If the fetch fails, keeps the previous results: performFetch already reported any problem with
    /// the descriptor.
    private func refetch(updated: [T]) {
        guard let models = try? modelContext.fetch(fetchDescriptor) else { return }
        update(to: models, updated: updated)
    }

    private func update(to newModels: [T], updated: [T]) {
        let oldModels = fetchedModels
        delegate?.controllerWillChangeContent(self)
        reportChanges(from: oldModels, to: newModels, updated: updated)
        // Setting an observed property notifies observers even when it's unchanged.
        if newModels != oldModels {
            fetchedModels = newModels
        }
        delegate?.controllerDidChangeContent(self)
    }

    private func applying(_ changes: ModelContextChanges, to oldModels: [T]) -> [T] {
        var models = oldModels
        let deleted = Set(changes.deleted(T.self))
        let updated = changes.updated(T.self)
        let inserted = changes.inserted(T.self)

        models.removeAll { deleted.contains($0) }

        // Updated models can now match the predicate, or no longer match it.
        let updatedNotMatching = Set(updated.filter { !matchesPredicate($0) })
        models.removeAll { updatedNotMatching.contains($0) }

        var present = Set(models)
        for model in updated + inserted where !present.contains(model) && !deleted.contains(model) && matchesPredicate(model) {
            models.append(model)
            present.insert(model)
        }

        // An update can change a sort property, so sort whenever there are updates too.
        if !updated.isEmpty || !inserted.isEmpty {
            models.sort(using: fetchDescriptor.sortBy)
        }
        return models
    }

    private func reportChanges(from oldModels: [T], to newModels: [T], updated: [T]) {
        guard let delegate else { return }
        let oldIndexes = Dictionary(oldModels.indices.map { (oldModels[$0], $0) }, uniquingKeysWith: { first, _ in first })
        let newIndexes = Dictionary(newModels.indices.map { (newModels[$0], $0) }, uniquingKeysWith: { first, _ in first })

        for model in oldModels where newIndexes[model] == nil {
            delegate.controller(self, didChange: model, at: oldIndexes[model], for: .delete, newIndex: nil)
        }
        for model in newModels where oldIndexes[model] == nil {
            delegate.controller(self, didChange: model, at: nil, for: .insert, newIndex: newIndexes[model])
        }
        for model in updated {
            guard let oldIndex = oldIndexes[model], let newIndex = newIndexes[model] else { continue }
            delegate.controller(self, didChange: model, at: oldIndex, for: oldIndex == newIndex ? .update : .move, newIndex: newIndex)
        }
    }

    private func matchesPredicate(_ model: T) -> Bool {
        guard let predicate = fetchDescriptor.predicate else { return true }
        do {
            return try predicate.evaluate(model)
        } catch {
            // The fetch evaluates it in the store, so it can succeed while evaluating it in memory fails.
            print("MHFetchedModelsController: evaluating the predicate failed: \(error)")
            return false
        }
    }

    isolated deinit {
        if let changeObserverToken {
            NotificationCenter.default.removeObserver(changeObserverToken)
        }
        if let otherContextSaveObserverToken {
            NotificationCenter.default.removeObserver(otherContextSaveObserverToken)
        }
    }
}
