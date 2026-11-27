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
    /// window closes, because SwiftData's autosave doesn't save then and loses the changes. It's false
    /// by default, so save each edit straight away instead.
    ///
    /// When `isUndoEnabled` is true, the context uses the window's undo manager, so undo is scoped to
    /// the window too. The context lasts as long as the window's views; if the system disconnects the
    /// window, any unsaved changes are lost. Changing the container, `isAutosaveEnabled` or the undo
    /// manager creates a new context, which also loses any unsaved changes.
    public func sceneModelContext(_ container: ModelContainer, isAutosaveEnabled: Bool = false, isUndoEnabled: Bool = false) -> some View {
        modifier(SceneModelContextModifier(container: container, isAutosaveEnabled: isAutosaveEnabled, isUndoEnabled: isUndoEnabled))
    }
}

private struct SceneModelContextModifier: ViewModifier {
    let container: ModelContainer
    let isAutosaveEnabled: Bool
    let isUndoEnabled: Bool

    @Environment(\.undoManager) private var undoManager

    // The window's context, kept across recomputations of body so its unsaved changes survive.
    // Created in onAppear, and again in onChange when any input it's made from changes.
    @State private var modelContext: ModelContext?

    /// Every input the context is made from.
    private struct Trigger: Equatable {
        let container: ModelContainer
        let isAutosaveEnabled: Bool
        let undoManager: UndoManager?
    }

    private var trigger: Trigger {
        Trigger(container: container, isAutosaveEnabled: isAutosaveEnabled, undoManager: isUndoEnabled ? undoManager : nil)
    }

    func body(content: Content) -> some View {
        if let modelContext {
            content
                .modelContext(modelContext)
                .onChange(of: trigger) {
                    self.modelContext = makeModelContext(trigger)
                }
                // SwiftData's autosave doesn't save when a Mac window closes, so save then instead.
                .onWindowClose {
                    saveIfAutosaving()
                }
        } else {
            ContentUnavailableView("Model Context Not Available Yet", systemImage: "cylinder.split.1x2")
                .onAppear {
                    // Only appears while there's no context, so no need to check for one.
                    modelContext = makeModelContext(trigger)
                }
        }
    }


    private func makeModelContext(_ trigger: Trigger) -> ModelContext {
        let modelContext = ModelContext(trigger.container)
        modelContext.autosaveEnabled = trigger.isAutosaveEnabled
        modelContext.undoManager = trigger.undoManager
        return modelContext
    }

    /// Saves unsaved changes if the context autosaves, e.g. when its window closes. Otherwise the app
    /// saves explicitly, so it's left to the app.
    private func saveIfAutosaving() {
        guard let modelContext, modelContext.autosaveEnabled, modelContext.hasChanges else { return }
        // The window is closing, so there's nowhere left to show an error.
        try? modelContext.save()
    }
}

#endif
