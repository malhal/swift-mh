//
//  FetchRequestView.swift
//  swift-mh
//

import CoreData
#if canImport(SwiftUI)
import SwiftUI

/// Fetches with `@FetchRequest` in the given context rather than the environment's.
///
/// `@FetchRequest` only fetches in `\.managedObjectContext`, so this sets it for a small inner view
/// that has the fetch request, and only for that: the content gets the results, but keeps the
/// environment's context.
///
/// ```swift
/// FetchRequestView(FetchRequest(sortDescriptors: [SortDescriptor(\.timestamp)]), in: session.context) { items in
///     List(items) { ... }
/// }
/// ```
public struct FetchRequestView<Result: NSManagedObject, Content: View>: View {
    private let fetchRequest: FetchRequest<Result>
    private let context: NSManagedObjectContext
    private let content: (FetchedResults<Result>) -> Content
    @Environment(\.managedObjectContext) private var environmentContext

    public init(
        _ fetchRequest: FetchRequest<Result>,
        in context: NSManagedObjectContext,
        @ViewBuilder content: @escaping (FetchedResults<Result>) -> Content
    ) {
        self.fetchRequest = fetchRequest
        self.context = context
        self.content = content
    }

    public var body: some View {
        Results(fetchRequest: fetchRequest, environmentContext: environmentContext, content: content)
            .environment(\.managedObjectContext, context)
    }

    /// Has the fetch request, so it fetches in the context set on it.
    private struct Results: View {
        @FetchRequest private var results: FetchedResults<Result>
        let environmentContext: NSManagedObjectContext
        let content: (FetchedResults<Result>) -> Content

        init(fetchRequest: FetchRequest<Result>, environmentContext: NSManagedObjectContext, content: @escaping (FetchedResults<Result>) -> Content) {
            _results = fetchRequest
            self.environmentContext = environmentContext
            self.content = content
        }

        var body: some View {
            content(results)
                .environment(\.managedObjectContext, environmentContext)
        }
    }
}

#endif
