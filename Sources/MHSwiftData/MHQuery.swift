//
//  MHQuery.swift
//  swift-mh
//
//  Created by Malcolm Hall on 16/10/2026.
//


//
//  MHQueryModifier.swift
//  swift-mh
//
import MHFoundation
import SwiftData
#if canImport(SwiftUI)
import SwiftUI

// SendableMetatype, so the modifier can use a query's conformance on the main actor.
public protocol MHQuery<ResultType>: Equatable, SendableMetatype {
    associatedtype ResultType: PersistentModel
    func configure(descriptor: inout FetchDescriptor<ResultType>)
}

public struct MHSortedQuery<ResultType: PersistentModel>: MHQuery {
    public var sortBy: [SortDescriptor<ResultType>]
    
    public init(sortBy: [SortDescriptor<ResultType>] = []) {
        self.sortBy = sortBy
    }
    
    public func configure(descriptor: inout FetchDescriptor<ResultType>) {
        descriptor.sortBy = sortBy
    }
}

@MainActor
public struct MHQueryModifier<Q: MHQuery>: ViewModifier {
    
    public let query: Q
    public let handleResults: (Result<[Q.ResultType], Error>) -> Void
    
    @Environment(\.modelContext) private var context
    @State private var observer = QueryObserver()
    
    private struct Trigger: Equatable {
        let contextID: ObjectIdentifier
        let query: Q
        
//        static func == (lhs: Trigger, rhs: Trigger) -> Bool {
//            lhs.contextID == rhs.contextID && lhs.query == rhs.query
//        }
    }
    
    public func body(content: Content) -> some View {
        content
            .onChange(of: observer.changeCount) {
                handleResults(.success(observer.controller?.fetchedModels ?? []))
            }
            .onAppear {
                // Not onChange(initial: true), which fetches again every time the view appears.
                if observer.controller == nil {
                    update()
                }
            }
            .onChange(of: Trigger(contextID: ObjectIdentifier(context), query: query)) {
                update()
            }
    }
    
    private func update() {
        let controller: MHFetchedModelsController<Q.ResultType>
        
        if let existingController = observer.controller, existingController.modelContext === context {
            controller = existingController
        } else {
            controller = MHFetchedModelsController(modelContext: context, sortBy: [])
            observer.controller = controller
        }
        
        // Build and apply configuration via the query protocol
        var descriptor = FetchDescriptor<Q.ResultType>()
        query.configure(descriptor: &descriptor)
        
        controller.predicate = descriptor.predicate
        controller.sortBy = descriptor.sortBy
        controller.nonSortingPropertiesToFetch = descriptor.propertiesToFetch
        
        let result = Result {
            try controller.performFetch()
            return controller.fetchedModels
        }
        handleResults(result)
    }
    
    @MainActor
    @Observable
    class QueryObserver: NSObject, @preconcurrency FetchedModelsControllerDelegate {
        
        var changeCount = 0
        
        @ObservationIgnored
        var controller: MHFetchedModelsController<Q.ResultType>? {
            didSet {
                oldValue?.delegate = nil
                controller?.delegate = self
            }
        }
        
        public func controllerWillChangeContent<T>(_ controller: MHFetchedModelsController<T>) {}
        
        public func controllerDidChangeContent<T>(_ controller: MHFetchedModelsController<T>) {
            changeCount += 1
        }
        
        deinit {
            print("QueryObserver deinit")
        }
    }
}

public extension View {
    func mhQuery<Q: MHQuery>(
        _ query: Q,
        results: @escaping (Result<[Q.ResultType], Error>) -> Void
    ) -> some View {
        modifier(MHQueryModifier(query: query, handleResults: results))
    }
}

#endif
