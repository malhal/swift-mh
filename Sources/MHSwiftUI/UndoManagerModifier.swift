//
//  UndoManagerModifier.swift
//  CoreDataUndoDeleteTest
//
//  Created by Malcolm Hall on 22/11/2026.
//
// Posted about this design here https://developer.apple.com/forums/thread/83248?login=true&page=1#920084022

import SwiftUI
import MHFoundation
#if os(macOS)

extension View {
    /// Gives the content its own undo manager, used by the Edit menu's Undo and Redo while the
    /// content has focus. Nil gives it none, so it uses the one outside it, e.g. the window's, while
    /// keeping the same view, so the content's state and focus stay when it changes.
    ///
    /// While a text field in the content is being edited, Undo uses its typing first, then
    /// `undoManager`, then the undo manager outside the content, e.g. the window's. Otherwise it
    /// uses whichever of the two has the more recent step to undo, when both are stamped by an
    /// `UndoStepOrderStamper`: e.g. a library's Delete Item, made after an item's edits, is undone
    /// before them from the list, but not while the item's name is being edited. Redo goes back in
    /// the order things were undone. Without stamps, `undoManager` first, then the one outside.
    public func undoManager(undoManager: UndoManager?) -> some View {
        UndoManagerView(undoManager: undoManager) {
            self
        }
    }
}

/// Gives its content its own undo manager.
///
/// `-[NSResponder undoManager]` asks the next responder (the superview) until one returns an undo
/// manager, which is normally the window. So the content is put in its own hosting view, which
/// returns this undo manager. The content's `\.undoManager` gets it too, but SwiftUI doesn't pick up
/// a change to a different undo manager, so pass the undo manager down rather than reading it there.
public struct UndoManagerView<Content: View>: NSViewRepresentable {
    let undoManager: UndoManager?
    let content: Content

    init(undoManager: UndoManager?, @ViewBuilder content: () -> Content) {
        self.undoManager = undoManager
        self.content = content()
    }

    public func makeNSView(context: Context) -> UndoManagerHostingView<Content> {
        let view = UndoManagerHostingView(rootView: content)
        view.scopedUndoManager = undoManager
        return view
    }

    public func updateNSView(_ nsView: UndoManagerHostingView<Content>, context: Context) {
        nsView.scopedUndoManager = undoManager
        nsView.rootView = content
    }
}

/// Hosts content with its own undo manager, used by the Edit menu's Undo and Redo while the content
/// has focus. While a view in the content with its own undo manager has focus, e.g. a text field
/// being edited, Undo and Redo use its history (the typing), then whichever of this undo manager and
/// the one outside this view (`fallbackUndoManager`, e.g. the window's) is next by step order.
///
/// NSWindow is the only AppKit class that handles undo: and redo:, so this view handles them for
/// the first responder inside. NSWindow would use its own undo manager when no field is being
/// edited, ignoring views' undoManager. While one is, it would use the field editor's, which goes on
/// to its next undo manager once the typing runs out, without ending editing first.
public final class UndoManagerHostingView<Content: View>: NSHostingView<Content>, NSMenuItemValidation {
    var scopedUndoManager: UndoManager?

    /// The undo manager outside this view, which `NSResponder` finds by asking the next responders,
    /// e.g. the window's or an enclosing scope's. Nil where that's the scoped one itself, e.g. a
    /// window whose undo manager is the same history, or where there's no scoped one (this view then
    /// just uses the outside one).
    private var fallbackUndoManager: UndoManager? {
        guard let scopedUndoManager, let outside = super.undoManager, outside !== scopedUndoManager else { return nil }
        return outside
    }

    /// For the first responder inside: its undoManager asks the responder chain, which reaches here.
    public override var undoManager: UndoManager? {
        scopedUndoManager ?? super.undoManager
    }

    /// The undo manager of the first responder in here, when it keeps its own history, e.g. a text
    /// field's field editor, which keeps the typing while the field is being edited. Nil for a first
    /// responder using this view's: this view itself, or a view in here that asks the responder
    /// chain (e.g. a list's table view, or a date picker). Nil too for one with none, e.g. SwiftUI's
    /// focus proxy for `.focusable()` content (`KeyViewProxy`). Never an undo manager from outside
    /// this view, e.g. the window's, so Undo in here never undoes its steps.
    private var childUndoManager: UndoManager? {
        guard let undoManager = window?.firstResponder?.undoManager,
              undoManager !== self.undoManager,
              undoManager !== super.undoManager,
              undoManager !== window?.undoManager else { return nil }
        return undoManager
    }

    /// The child's own history while it has focus and can undo (e.g. a field's typing). Then, while
    /// a child with its own history has focus (a field being edited), this view's undo manager and
    /// then the fallback: editing in here undoes what was done in here first, e.g. a name before a
    /// library's newer Delete Item. Otherwise, of the two, the one whose next undo was put on its
    /// stack most recently, made or redone (`undoStepPosition`), so e.g. after editing an item and
    /// deleting another from the list, Undo in the list undoes the delete first. A step without a
    /// stamp counts as the oldest, and with neither stamped, this view's comes first.
    private var undoingUndoManager: UndoManager? {
        if let childUndoManager, childUndoManager.canUndoOwnActions {
            return childUndoManager
        }
        let undoManagers = [undoManager, fallbackUndoManager].compactMap { $0 }.filter(\.canUndo)
        if childUndoManager != nil {
            return undoManagers.first
        }
        // max(by:) keeps the first of equal elements, so this view's undo manager wins a tie.
        return undoManagers.max { ($0.scopeUndoStepPosition ?? .min) < ($1.scopeUndoStepPosition ?? .min) }
    }

    /// The child's own history first, as for Undo, e.g. redoing a change an undo just made, after
    /// focusing the field it changed. Otherwise, of this view's undo manager and the fallback, the
    /// one whose next redo was undone most recently (`redoStepPosition`), whichever order Undo took
    /// them in. A redo undone before a step the other has made since (its next undo's
    /// `undoStepOrder`) is out of date, as in a single history the new step would have cleared it,
    /// so it's left out. A step without a stamp counts as the oldest and is never out of date.
    private var redoingUndoManager: UndoManager? {
        if let childUndoManager, childUndoManager.canRedoOwnActions {
            return childUndoManager
        }
        let undoManagers = [undoManager, fallbackUndoManager].compactMap { $0 }
        return undoManagers
            .filter { undoManager in
                guard undoManager.canRedo else { return false }
                guard let undonePosition = undoManager.scopeRedoStepPosition else { return true }
                return !undoManagers.contains { other in
                    other !== undoManager && (other.scopeUndoStepOrder ?? .min) > undonePosition
                }
            }
            .max { ($0.scopeRedoStepPosition ?? .min) < ($1.scopeRedoStepPosition ?? .min) }
    }

    @objc func undo(_ sender: Any?) {
        undoOrRedo(with: undoingUndoManager, UndoManager.undo)
    }

    @objc func redo(_ sender: Any?) {
        undoOrRedo(with: redoingUndoManager, UndoManager.redo)
    }

    /// Takes focus from the child first if it's this view's undo manager while a child with its own
    /// has focus, e.g. ending a field's editing: its step can change the field's text, and replacing
    /// the text of a field being edited records an extra, unnamed Undo in its field editor. Through
    /// AppKit, as SwiftUI's focus changes later.
    private func undoOrRedo(with undoManager: UndoManager?, _ action: (UndoManager) -> () -> Void) {
        guard let undoManager else { return }
        if let childUndoManager, undoManager !== childUndoManager {
            window?.makeFirstResponder(self)
        }
        action(undoManager)()
    }
    
    

    // With nothing to undo or redo, the plain title, not the one from the last validation.
    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(undo(_:)) {
            menuItem.title = (undoingUndoManager ?? emptyUndoManager).undoMenuItemTitle
            return undoingUndoManager != nil
        }
        if menuItem.action == #selector(redo(_:)) {
            menuItem.title = (redoingUndoManager ?? emptyUndoManager).redoMenuItemTitle
            return redoingUndoManager != nil
        }
        return true
    }

    // So clicking the content when activating the window also clicks it, rather than needing a
    // second click.
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    // So `.focused(_:)` on the UndoManagerView makes this view first responder, for Undo to use
    // scopedUndoManager with nothing inside focused.
    public override var acceptsFirstResponder: Bool {
        true
    }
}

/// For the Edit menu's plain Undo and Redo titles, with nothing to undo or redo.
@MainActor private let emptyUndoManager = UndoManager()

private extension UndoManager {
    /// Whether its own actions can be undone. A field editor's undo manager (`NSCellUndoManager`)
    /// overrides `canUndo` to go on to the next undo manager once its typing runs out, so this calls
    /// UndoManager's own implementation, which only checks its own actions.
    var canUndoOwnActions: Bool {
        callUndoManagerImplementation(of: #selector(getter: canUndo))
    }

    /// Whether its own actions can be redone, as for `canUndoOwnActions`.
    var canRedoOwnActions: Bool {
        callUndoManagerImplementation(of: #selector(getter: canRedo))
    }

    /// `undoStepOrder`, where step order user info is available.
    var scopeUndoStepOrder: Int? {
        guard #available(macOS 15.0, *) else { return nil }
        return undoStepOrder
    }

    /// `undoStepPosition`, where step order user info is available.
    @MainActor var scopeUndoStepPosition: Int? {
        guard #available(macOS 15.0, *) else { return nil }
        return undoStepPosition
    }

    /// `redoStepPosition`, where step order user info is available.
    @MainActor var scopeRedoStepPosition: Int? {
        guard #available(macOS 15.0, *) else { return nil }
        return redoStepPosition
    }

    private func callUndoManagerImplementation(of selector: Selector) -> Bool {
        typealias Implementation = @convention(c) (UndoManager, Selector) -> ObjCBool
        guard let implementation = class_getMethodImplementation(UndoManager.self, selector) else { return false }
        return unsafeBitCast(implementation, to: Implementation.self)(self, selector).boolValue
    }
}

#endif
