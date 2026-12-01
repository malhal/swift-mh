//
//  FetchRequestView.swift
//  swift-mh
//

import CoreData
#if canImport(SwiftUI)
import SwiftUI

/// Fetches with `@FetchRequest` in the environment's `\.managedObjectContext`, and gives the content
/// the results. For a fetch request built from a view's inputs, e.g. a predicate for a selected item.
///
/// ```swift
/// FetchRequestView(FetchRequest(sortDescriptors: [SortDescriptor(\.timestamp)])) { items in
///     List(items) { ... }
/// }
/// ```
public struct FetchRequestView<Result: NSManagedObject, Content: View>: View {
    @FetchRequest private var results: FetchedResults<Result>
    private let content: (FetchedResults<Result>) -> Content

    public init(
        _ fetchRequest: FetchRequest<Result>,
        @ViewBuilder content: @escaping (FetchedResults<Result>) -> Content
    ) {
        _results = fetchRequest
        self.content = content
    }

    public var body: some View {
        content(results)
    }
}

#endif
