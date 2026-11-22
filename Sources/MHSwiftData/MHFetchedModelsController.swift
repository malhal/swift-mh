//
//  FetchedModelsControllerDelegate.swift
//  swift-mh
//
//  Created by Malcolm Hall on 16/10/2026.
//


import MHFoundation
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

@MainActor
public class MHFetchedModelsController<T: PersistentModel> {

    public let modelContext: ModelContext
    public weak var delegate: FetchedModelsControllerDelegate?
    
    public var fetchedModels: [T] {
        fetchInfo?.models ?? []
    }
    
    struct FetchInfo {
        var fetchDescriptor: FetchDescriptor<T>
        var persistedModels: [T]
        var models: [T] = []
        
        init(modelContext: ModelContext, fetchDescriptor: FetchDescriptor<T>) throws {
            persistedModels = try modelContext.fetch(fetchDescriptor)
            self.fetchDescriptor = fetchDescriptor
            applyChanges(from: modelContext)
        }
        
        mutating func reset() {
            persistedModels = models
        }
        
        mutating func applyChanges(from modelContext: ModelContext) {
            var items = Set(persistedModels)
            
            let deleted = modelContext.deletedModelsArray.compactMap { $0 as? T }
            items.subtract(deleted)
            
            let changes = modelContext.changedModelsArray.compactMap { $0 as? T }
            if !changes.isEmpty {
                if let predicate = fetchDescriptor.predicate {
                    do {
                        items.subtract(changes)
                        let changedMatches = try changes.filter(predicate)
                        items.formUnion(changedMatches)
                    }
                    catch { print(error) }
                }
            }
            
            var inserted = modelContext.insertedModelsArray.compactMap { $0 as? T }
            if let predicate = fetchDescriptor.predicate {
                do {
                    inserted = try inserted.filter(predicate)
                }
                catch { print(error) }
            }
            items.formUnion(inserted)
            
            let sorted = Array(items).sorted(using: fetchDescriptor.sortBy)
            if sorted != models {
                self.models = sorted
            }
        }
      
    }
    
    private var fetchInfo: FetchInfo? = nil
    
    public var predicate: Predicate<T>?
    public var sortBy: [SortDescriptor<T>]
    public var nonSortingPropertiesToFetch: [PartialKeyPath<T>]
    
    // Tokens for precise, safe NotificationCenter cleanup
    private var changeObserverToken: (any NSObjectProtocol)?
    private var saveObserverToken: (any NSObjectProtocol)?
    
    public init(modelContext: ModelContext, predicate: Predicate<T>? = nil, sortBy: [SortDescriptor<T>], nonSortingPropertiesToFetch: [PartialKeyPath<T>] = []) {
        self.modelContext = modelContext
        self.predicate = predicate
        self.sortBy = sortBy
        self.nonSortingPropertiesToFetch = nonSortingPropertiesToFetch
        
        setupObservers()
    }
    
    private func setupObservers() {
        // Observe model changes specifically tied to this context instance
        changeObserverToken = NotificationCenter.default.addObserver(
            forName: ModelContext.mh_didChange, // Replace with your exact notification name constant
            object: modelContext,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            // Extract the Sendable data you need here
            //let userInfo = notification.userInfo
            MainActor.assumeIsolated {
                self.handleContextChanges()
            }
        }
        
        saveObserverToken = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave,
            object: modelContext,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            // Extract the Sendable data you need here
            //let userInfo = notification.userInfo 
            MainActor.assumeIsolated {
                self.handleContextSave()
            }
        }
    }
    
    private func handleContextChanges() {
        delegate?.controllerWillChangeContent(self)
        fetchInfo?.applyChanges(from: modelContext)
        delegate?.controllerDidChangeContent(self)
    }
    
    private func handleContextSave() {
        fetchInfo?.reset()
    }
    
    public func performFetch() throws {
        var fd = FetchDescriptor<T>(predicate: predicate, sortBy: sortBy)
        fd.includePendingChanges = false
        
        if !nonSortingPropertiesToFetch.isEmpty {
            let sortByKeyPaths = sortBy.compactMap(\.keyPath)
            let properties = Set(nonSortingPropertiesToFetch).union(sortByKeyPaths)
            fd.propertiesToFetch = Array(properties)
        }
        self.fetchInfo = try FetchInfo(modelContext: modelContext, fetchDescriptor: fd)
    }
    
    isolated deinit {
        // Clean up only our specific tokens safely
        if let changeObserverToken {
            NotificationCenter.default.removeObserver(changeObserverToken)
        }
        if let saveObserverToken {
            NotificationCenter.default.removeObserver(saveObserverToken)
        }
    }
}
