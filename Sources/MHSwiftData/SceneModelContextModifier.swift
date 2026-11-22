//
//  SceneModelContextModifier.swift
//  swift-mh
//
//  Created by Malcolm Hall on 13/11/2026.
//
import SwiftData
#if canImport(SwiftUI)
import SwiftUI
import MHSwiftUI

extension View {
    /// Gives this window its own `ModelContext` on an existing `container`, so unsaved changes, saving
    /// and rollback are scoped to the window, while every window shares the one container. Unlike
    /// `modelContainer(for:isUndoEnabled:)` on a window's view, which creates a whole container per window.
    ///
    /// When `isAutosaveEnabled` is true, the context autosaves. On macOS it's also saved when the
    /// window closes, because SwiftData's autosave doesn't save then and loses the changes. Pass false
    /// to save explicitly instead.
    ///
    /// When `isUndoEnabled` is true, the context uses the window's undo manager, so undo is scoped to
    /// the window too. The context lasts as long as the window's views; if the system disconnects the
    /// window, any unsaved changes are lost.
    public func sceneModelContext(_ container: ModelContainer, isAutosaveEnabled: Bool = true, isUndoEnabled: Bool = false) -> some View {
        modifier(SceneModelContextModifier(container: container, isAutosaveEnabled: isAutosaveEnabled, isUndoEnabled: isUndoEnabled))
    }
}

private struct SceneModelContextModifier: ViewModifier {
    let container: ModelContainer
    let isAutosaveEnabled: Bool
    let isUndoEnabled: Bool

    @Environment(\.undoManager) private var undoManager

    // Keeps the window's context across redraws and, on macOS, saves it when the window closes.
    @State private var coordinator = SceneModelContextCoordinator()

    init(container: ModelContainer, isAutosaveEnabled: Bool, isUndoEnabled: Bool) {
        self.container = container
        self.isAutosaveEnabled = isAutosaveEnabled
        self.isUndoEnabled = isUndoEnabled
    }

    func body(content: Content) -> some View {
        let modelContext = coordinator.modelContext(for: container, isAutosaveEnabled: isAutosaveEnabled, undoManager: isUndoEnabled ? undoManager : nil)
        content
            .modelContext(modelContext)
            // SwiftData's autosave doesn't save when a Mac window closes, so save then instead.
            .onWindowClose {
                coordinator.saveIfAutosaving()
            }
    }
}

/// Holds a window's `ModelContext`, creating a new one only when the container changes, so unsaved
/// changes survive redraws.
@MainActor
final class SceneModelContextCoordinator {
    private var modelContext: ModelContext?

    /// Returns the window's context, creating it if there isn't one for `container` yet.
    func modelContext(for container: ModelContainer, isAutosaveEnabled: Bool, undoManager: UndoManager?) -> ModelContext {
        if let modelContext, modelContext.container == container {
            // Updated in place, because a new context would discard unsaved changes.
            if modelContext.autosaveEnabled != isAutosaveEnabled {
                modelContext.autosaveEnabled = isAutosaveEnabled
            }
            if modelContext.undoManager !== undoManager {
                modelContext.undoManager = undoManager
            }
            return modelContext
        }
        let modelContext = ModelContext(container)
        modelContext.autosaveEnabled = isAutosaveEnabled
        modelContext.undoManager = undoManager
        self.modelContext = modelContext
        return modelContext
    }

    /// Saves unsaved changes if the context autosaves, e.g. when its window closes. Otherwise the app
    /// saves explicitly, so it's left to the app.
    func saveIfAutosaving() {
        guard let modelContext, modelContext.autosaveEnabled, modelContext.hasChanges else { return }
        // The window is closing, so there's nowhere left to show an error.
        try? modelContext.save()
    }
}

#endif
