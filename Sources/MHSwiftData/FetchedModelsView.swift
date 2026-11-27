//
//  FetchedModelsView.swift
//  swift-mh
//
//  Created by Malcolm Hall on 12/02/2026.
//
import SwiftData
#if canImport(SwiftUI)
import SwiftUI

/// Fetches the models in the environment's `modelContext` with `MHFetchedModelsController` and passes
/// them to `content`, keeping them up to date as the context changes, before it's saved. `QueryView`,
/// which wraps `@Query` instead, takes the same `content`.
///
/// It fetches again only when the context or the fetch descriptor changes (see
/// `EquatableFetchDescriptor` for how predicates are compared). If a fetch fails, `content` gets the
/// error along with the previous results.
///
/// ```swift
/// FetchedModelsView(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.timestamp)])) { items, error in
///     List(items) { item in
///         Text(item.timestamp, format: .dateTime)
///     }
///     .animation(.default, value: items.map(\.persistentModelID))
/// }
/// ```
///
/// - Warning: It observes `ModelContext.mh_didChange`, SwiftData's private notification. If Apple
///   renames or removes it, the results stop updating without any error.
public struct FetchedModelsView<T: PersistentModel, Content: View>: View {

    private let fetchDescriptor: EquatableFetchDescriptor<T>
    private let content: ([T], (any Error)?) -> Content

    @Environment(\.modelContext) private var modelContext

    // Separate states, because a failed fetch updates the error but keeps the old controller, so the
    // content still shows its results.
    @State private var controller: MHFetchedModelsController<T>?
    @State private var fetchError: (any Error)?

    public init(_ fetchDescriptor: FetchDescriptor<T> = FetchDescriptor(), @ViewBuilder content: @escaping ([T], (any Error)?) -> Content) {
        self.fetchDescriptor = EquatableFetchDescriptor(fetchDescriptor)
        self.content = content
    }

    /// Every input the controller is made from.
    private struct Trigger: Equatable {
        let modelContext: ModelContext
        let fetchDescriptor: EquatableFetchDescriptor<T>
    }

    private var trigger: Trigger {
        Trigger(modelContext: modelContext, fetchDescriptor: fetchDescriptor)
    }

    public var body: some View {
        // Empty until the first fetch in onAppear, which happens before the first frame.
        content(controller?.fetchedModels ?? [], fetchError)
            .onAppear {
                // Not onChange(initial: true), which fetches again every time the view appears.
                if controller == nil {
                    makeController(trigger)
                }
            }
            .onChange(of: trigger) {
                makeController(trigger)
            }
    }

    /// Fetches with a new controller. If the fetch fails, keeps the previous controller and its results,
    /// or empty results if there isn't one.
    private func makeController(_ trigger: Trigger) {
        let newController = MHFetchedModelsController(modelContext: trigger.modelContext, fetchDescriptor: trigger.fetchDescriptor.fetchDescriptor)
        do {
            try newController.performFetch()
            controller = newController
            fetchError = nil
        } catch {
            fetchError = error
        }
    }
}
#endif
