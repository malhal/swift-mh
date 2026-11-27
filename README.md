# swift-mh

Helpers for Foundation, SwiftUI, SwiftData and Core Data.

This package is currently for my own personal projects. Its API changes whenever those projects need it to, without notice or versioning, and it isn't supported.

## Requirements

- Swift 6.2
- iOS 17 or macOS 14

## Modules

| Module | Contents |
|---|---|
| `MH` | Re-exports all of the modules below. |
| `MHFoundation` | Foundation extensions and `UndoableObject`. |
| `MHSwiftUI` | View and scene modifiers, such as `onDeactivate`, `onWindowClose` and `undoManager(undoManager:)`, plus binding helpers. |
| `MHSwiftData` | `MHFetchedModelsController`, `mhQuery`, `QueryView` and `sceneModelContext`. |
| `MHCoreData` | `FetchRequest3View`, `ManagedObjectContextUndoCoordinator` and `NSManagedObject` helpers. |

## Warning: private SwiftData notification

`MHFetchedModelsController`, and `mhQuery`, which is built on it, observe `ModelContext.mh_didChange`. This is SwiftData's private notification `_SwiftDataModelsChangedInContextNotificationPrivate`, which a `ModelContext` posts when its models change before they're saved. It isn't public API: Apple could rename or remove it in any release, and then the results would stop updating without any error.

## License

MIT. See [LICENSE](LICENSE).
