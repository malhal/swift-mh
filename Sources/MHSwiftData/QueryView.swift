//
//  QueryView.swift
//  swift-mh
//
//  Created by Malcolm Hall on 27/11/2026.
//
import SwiftData
#if canImport(SwiftUI)
import SwiftUI

/// Runs a `@Query` built from parameters known only when the view is created, and passes its results
/// and any fetch error to `content`. `@Query` only takes its parameters in an initializer, so without
/// this view, a query that depends on state needs a subview just to hold the property wrapper.
///
/// `FetchedModelsView`, which uses `MHFetchedModelsController` instead, takes the same `content`.
///
/// It has the same initializers as `@Query` for array results, plus one that takes a `Query`.
///
/// ```swift
/// QueryView(sort: \Item.timestamp, order: order) { items, error in
///     List(items) { item in
///         Text(item.timestamp, format: .dateTime)
///     }
/// }
/// ```
public struct QueryView<T: PersistentModel, Content: View>: View {

    @Query private var results: [T]
    private let content: ([T], (any Error)?) -> Content

    /// Uses `query` as it is.
    public init(_ query: Query<T, [T]>, @ViewBuilder content: @escaping ([T], (any Error)?) -> Content) {
        _results = query
        self.content = content
    }

    // The same convenience initializers as Query's for array results.

    public init<Value: Comparable>(filter: Predicate<T>? = nil, sort keyPath: KeyPath<T, Value>, order: SortOrder = .forward, animation: Animation, @ViewBuilder content: @escaping ([T], (any Error)?) -> Content) {
        self.init(Query(filter: filter, sort: keyPath, order: order, animation: animation), content: content)
    }

    public init<Value: Comparable>(filter: Predicate<T>? = nil, sort keyPath: KeyPath<T, Value?>, order: SortOrder = .forward, animation: Animation, @ViewBuilder content: @escaping ([T], (any Error)?) -> Content) {
        self.init(Query(filter: filter, sort: keyPath, order: order, animation: animation), content: content)
    }

    public init<Value: Comparable>(filter: Predicate<T>? = nil, sort keyPath: KeyPath<T, Value>, order: SortOrder = .forward, transaction: Transaction? = nil, @ViewBuilder content: @escaping ([T], (any Error)?) -> Content) {
        self.init(Query(filter: filter, sort: keyPath, order: order, transaction: transaction), content: content)
    }

    public init<Value: Comparable>(filter: Predicate<T>? = nil, sort keyPath: KeyPath<T, Value?>, order: SortOrder = .forward, transaction: Transaction? = nil, @ViewBuilder content: @escaping ([T], (any Error)?) -> Content) {
        self.init(Query(filter: filter, sort: keyPath, order: order, transaction: transaction), content: content)
    }

    public init(filter: Predicate<T>? = nil, sort descriptors: [SortDescriptor<T>] = [], animation: Animation, @ViewBuilder content: @escaping ([T], (any Error)?) -> Content) {
        self.init(Query(filter: filter, sort: descriptors, animation: animation), content: content)
    }

    public init(filter: Predicate<T>? = nil, sort descriptors: [SortDescriptor<T>] = [], transaction: Transaction? = nil, @ViewBuilder content: @escaping ([T], (any Error)?) -> Content) {
        self.init(Query(filter: filter, sort: descriptors, transaction: transaction), content: content)
    }

    public init(_ descriptor: FetchDescriptor<T>, transaction: Transaction? = nil, @ViewBuilder content: @escaping ([T], (any Error)?) -> Content) {
        self.init(Query(descriptor, transaction: transaction), content: content)
    }

    public init(_ descriptor: FetchDescriptor<T>, animation: Animation, @ViewBuilder content: @escaping ([T], (any Error)?) -> Content) {
        self.init(Query(descriptor, animation: animation), content: content)
    }

    public var body: some View {
        content(results, _results.fetchError)
    }
}
#endif
