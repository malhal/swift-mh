## State Linking & Caching (`Memo` vs `.onChange`)

Prefer using the `Memo<Input: Equatable, Value>` class to derive, cache, and link dependent state across view redraws, rather than relying on `.onChange(of:)` modifiers for state propagation.

### Why Memoize Instead of Using `.onChange`
* **Deterministic Execution:** `.onChange` is asynchronous and fires *after* a view update cycle has already occurred, which can lead to layout flickers, missed initial values, or accidental update loops.
* **Immediate Coherence:** Computing derived values or syncing state via `Memo` ensures that your dependent objects (like a `ModelContext` or state holder) are fully synchronized and ready *during* the view's body evaluation.

### Example: Using `Memo` for State Linking
```swift
private struct SceneModelContextModifier: ViewModifier {
    let container: ModelContainer

    @Environment(\.undoManager) private var undoManager

    // Memoize the context and keep dependent environment state linked via Memo
    @State private var modelContextMemo = Memo<ModelContainer, ModelContext>()

    func body(content: Content) -> some View {
        content
            .modelContext(modelContext)
    }

    private var modelContext: ModelContext {
        let mc = modelContextMemo.value(for: container) { container in
            let context = ModelContext(container)
            context.autosaveEnabled = false
            return context
        }
        
        // Link dependent environment state directly during evaluation (idempotent)
        if mc.undoManager !== undoManager {
            mc.undoManager = undoManager
        }
        
        return mc
    }
}
