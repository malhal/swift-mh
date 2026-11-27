# swift-mh

Helpers for Foundation, SwiftUI, SwiftData and Core Data.

This package is currently for my own personal projects. Its API changes whenever those projects need it to, without notice or versioning, and it isn't supported.

## Requirements

- Swift 6.2
- iOS 17.4 or macOS 14.4

## Modules

| Module | Contents |
|---|---|
| `MH` | Re-exports all of the modules below. |
| `MHFoundation` | Foundation extensions and `UndoableObject`. |
| `MHSwiftUI` | View and scene modifiers, such as `onDeactivate`, `onWindowClose` and `undoManager(undoManager:)`, plus binding helpers. |
| `MHSwiftData` | `FetchedModelsView`, `QueryView`, `MHFetchedModelsController`, `EquatableFetchDescriptor`, `ModelContextChanges` and `sceneModelContext`. |
| `MHCoreData` | `FetchRequest3View`, `ManagedObjectContextUndoCoordinator` and `NSManagedObject` helpers. |

## FetchedModelsView and QueryView

Both run a query from parameters given when the view is created, e.g. a sort order from state, and pass the results and any fetch error to the same content closure, so you can switch between them by changing only the name:

```swift
FetchedModelsView(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.timestamp, order: order)])) { items, error in
    List(items) { item in
        Text(item.timestamp, format: .dateTime)
    }
    .animation(.default, value: items.map(\.persistentModelID))
}
```

- `QueryView` wraps SwiftData's `@Query` and uses no private API. It has the same initializers as `@Query` for array results, e.g. `QueryView(filter: predicate, sort: \Item.timestamp, order: order)`, plus one that takes a `Query`.
- `FetchedModelsView` uses `MHFetchedModelsController`, whose delegate also reports each change with its old and new index. It fetches again only when the context or the `FetchDescriptor` changes.

On macOS 27.3 both update their results as the context changes, before it's saved, including when an unsaved model is deleted and when another context on the same container saves.

`FetchDescriptor` isn't `Equatable` before iOS 26, and a `Predicate` never is, so `EquatableFetchDescriptor` compares predicates by their descriptions, which include their captured values. A captured `Date` prints only to the second, so two dates less than a second apart compare equal.

## Warning: private SwiftData notification

`MHFetchedModelsController`, and `FetchedModelsView`, which is built on it, observe `ModelContext.mh_didChange`. This is SwiftData's private notification `_SwiftDataModelsChangedInContextNotificationPrivate`, which a `ModelContext` posts when its models change before they're saved. `ModelContextChanges` reads the changed models from its `userInfo` by reflection, which includes deleted models that were never saved. None of this is public API: Apple could rename or remove the notification, or change its `userInfo`, in any release, and then the results would stop updating without any error.

## License

MIT. See [LICENSE](LICENSE).
