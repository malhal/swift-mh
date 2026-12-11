//
//  UndoManagerModifier.swift
//  CoreDataUndoDeleteTest
//
//  Created by Malcolm Hall on 22/11/2026.
//
// Posted about this design here https://developer.apple.com/forums/thread/83248?login=true&page=1#920084022

import SwiftUI
#if os(macOS)

extension View {
    /// Gives the content its own undo manager, used by the Edit menu's Undo and Redo while the
    /// content has focus. Nil gives it none, so it uses the one outside it, e.g. the window's, while
    /// keeping the same view, so the content's state and focus stay when it changes.
    ///
    /// While a text field in the content is being edited, Undo and Redo use its typing, then
    /// `undoManager`. They never go on to the undo managers outside it, e.g. the window's. For
    /// histories that mustn't be undone out of order, e.g. an item's edits and the library's Add
    /// Item, which would delete the item with edits not undone.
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
/// being edited, Undo and Redo use its history (the typing), then this undo manager, never the
/// window's.
///
/// NSWindow is the only AppKit class that handles undo: and redo:, so this view handles them for
/// the first responder inside. NSWindow would use its own undo manager when no field is being
/// edited, ignoring views' undoManager. While one is, it would use the field editor's, which goes on
/// to its next undo manager once the typing runs out, without ending editing first.
public final class UndoManagerHostingView<Content: View>: NSHostingView<Content>, NSMenuItemValidation {
    var scopedUndoManager: UndoManager?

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

    /// The child's own history while it has focus and can undo (e.g. a field's typing), otherwise
    /// this view's, if it can undo.
    private var undoingUndoManager: UndoManager? {
        if let childUndoManager, childUndoManager.canUndoOwnActions {
            return childUndoManager
        }
        return undoManager?.canUndo == true ? undoManager : nil
    }

    /// In the same order as Undo: the child's own history, then this view's, e.g. redoing a change
    /// an undo just made, after focusing the field it changed.
    private var redoingUndoManager: UndoManager? {
        if let childUndoManager, childUndoManager.canRedoOwnActions {
            return childUndoManager
        }
        return undoManager?.canRedo == true ? undoManager : nil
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

    private func callUndoManagerImplementation(of selector: Selector) -> Bool {
        typealias Implementation = @convention(c) (UndoManager, Selector) -> ObjCBool
        guard let implementation = class_getMethodImplementation(UndoManager.self, selector) else { return false }
        return unsafeBitCast(implementation, to: Implementation.self)(self, selector).boolValue
    }
}

#endif
