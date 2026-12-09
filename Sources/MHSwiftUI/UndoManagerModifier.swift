//
//  UndoManagerModifier.swift
//  CoreDataUndoDeleteTest
//
//  Created by Malcolm Hall on 22/11/2026.
//

import SwiftUI
#if os(macOS)

extension View {
    /// Gives the content its own undo manager, used by the Edit menu's Undo and Redo while the
    /// content has focus, and by text fields in it once their typing is undone. Nil gives it none, so
    /// it uses the one outside it, e.g. the window's, while keeping the same view, so the content's
    /// state and focus stay when it changes.
    ///
    /// Once neither the content's focused text field nor `undoManager` can undo or redo, Undo and
    /// Redo use `fallbackUndoManager`, if any, e.g. a library's history (adding items) for an item's
    /// detail, like Notes' note editor falls back to the app's undo manager.
    ///
    /// `forwardUndoManager` is for a history newer than this one, e.g. the selected item's for a
    /// library's list, as the item's edits come after the library's step adding it: Undo uses it
    /// before `undoManager`, and Redo after, so from the list, Undo undoes the item's edits, then its
    /// Add, and Redo redoes the Add, then the edits.
    public func undoManager(undoManager: UndoManager?, fallbackUndoManager: UndoManager? = nil,
                            forwardUndoManager: UndoManager? = nil) -> some View {
        UndoManagerView(undoManager: undoManager, fallbackUndoManager: fallbackUndoManager,
                        forwardUndoManager: forwardUndoManager) {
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
    let fallbackUndoManager: UndoManager?
    let forwardUndoManager: UndoManager?
    let content: Content

    init(undoManager: UndoManager?, fallbackUndoManager: UndoManager? = nil, forwardUndoManager: UndoManager? = nil,
         @ViewBuilder content: () -> Content) {
        self.undoManager = undoManager
        self.fallbackUndoManager = fallbackUndoManager
        self.forwardUndoManager = forwardUndoManager
        self.content = content()
    }

    public func makeNSView(context: Context) -> UndoManagerHostingView<Content> {
        let view = UndoManagerHostingView(rootView: content)
        view.scopedUndoManager = undoManager
        view.fallbackUndoManager = fallbackUndoManager
        view.forwardUndoManager = forwardUndoManager
        return view
    }

    public func updateNSView(_ nsView: UndoManagerHostingView<Content>, context: Context) {
        nsView.scopedUndoManager = undoManager
        nsView.fallbackUndoManager = fallbackUndoManager
        nsView.forwardUndoManager = forwardUndoManager
        nsView.rootView = content
    }
}

/// Hosts content with its own undo manager, used by the Edit menu's Undo and Redo while the content
/// has focus. While a text field in the content is being edited, Undo and Redo go through its
/// typing and then on to this undo manager, like Contacts.
public final class UndoManagerHostingView<Content: View>: NSHostingView<Content>, NSMenuItemValidation {
    var scopedUndoManager: UndoManager?
    /// Used by Undo and Redo once the first responder's undo manager can't.
    var fallbackUndoManager: UndoManager?
    /// A newer history: used by Undo before the first responder's undo manager, and by Redo after.
    var forwardUndoManager: UndoManager?

    /// For the first responder inside: its undoManager asks the responder chain, which reaches here.
    /// A text field's field editor keeps its typing in its own undo manager, which goes on to this
    /// one once the typing runs out.
    public override var undoManager: UndoManager? {
        scopedUndoManager ?? super.undoManager
    }

    /// The first responder's undo manager: this view's when it's first responder itself, or for a
    /// view in here that asks the responder chain (e.g. a list's table view), and a field editor's
    /// while a text field is being edited (its typing, then this view's).
    ///
    /// To give the content focus with no field in it focused, focus this view, with `.focused(_:)`
    /// on the `UndoManagerView`. Don't use `.focusable()` in the content: SwiftUI's focus proxy for
    /// it (`KeyViewProxy`) is then first responder, and its `undoManager` isn't this view's,
    /// although this view is its next responder.
    ///
    /// This view's when the first responder has none: a field editor with `allowsUndo` off (an app
    /// registering the typing as its own steps) returns nil, and Undo and Redo were disabled.
    private var firstResponderUndoManager: UndoManager? {
        guard let firstResponder = window?.firstResponder else { return nil }
        return firstResponder.undoManager ?? undoManager
    }

    private var undoObservers: [NSObjectProtocol] = []

    // An undo or redo of this view's undo manager can change the model under a text field being
    // edited in here (e.g. Redo goes through the field editor, which has no typing, on to this
    // one), and replacing the text of a field being edited records an extra, unnamed Undo in its
    // field editor. So end editing just before, through AppKit, as SwiftUI's focus changes later.
    // Observes every undo manager, as this view's can be the window's, which can be replaced.
    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, undoObservers.isEmpty else { return }
        undoObservers = [NSNotification.Name.NSUndoManagerWillUndoChange, .NSUndoManagerWillRedoChange].map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] notification in
                let undoManager = notification.object.map { ObjectIdentifier($0 as AnyObject) }
                MainActor.assumeIsolated {
                    self?.undoManagerWillChange(undoManager)
                }
            }
        }
    }

    /// Ends editing if the first responder in here has its own undo manager, a field editor's, and
    /// `undoManager` (this view's) is about to undo or redo. Not for a first responder using this
    /// view's, e.g. a list's table view, which keeps its focus.
    private func undoManagerWillChange(_ changingUndoManager: ObjectIdentifier?) {
        guard let undoManager, ObjectIdentifier(undoManager) == changingUndoManager,
              let window, let firstResponder = window.firstResponder as? NSView,
              firstResponder !== self, firstResponder.isDescendant(of: self),
              firstResponder.undoManager !== undoManager else { return }
        window.makeFirstResponder(self)
    }

    isolated deinit {
        undoObservers.forEach(NotificationCenter.default.removeObserver)
    }

    // NSWindow is the only AppKit class that handles undo: and redo:, and it uses its own undo manager
    // unless a text field is being edited, ignoring views' undoManager. So handle them here, for the
    // first responder inside. Not undoManager itself: with a field being edited, that would skip
    // the typing.
    /// The first that can undo: the forward undo manager, the first responder's, then the fallback.
    private var undoingUndoManager: UndoManager? {
        [forwardUndoManager, firstResponderUndoManager, fallbackUndoManager]
            .first { $0?.canUndo == true } ?? firstResponderUndoManager
    }

    /// The first that can redo: the first responder's, the forward undo manager, then the fallback.
    /// The fallback last, so a redo left in it from earlier, e.g. a library's Delete Item, isn't
    /// redone from here before this content's own.
    private var redoingUndoManager: UndoManager? {
        [firstResponderUndoManager, forwardUndoManager, fallbackUndoManager]
            .first { $0?.canRedo == true } ?? firstResponderUndoManager
    }

    @objc func undo(_ sender: Any?) {
        undoOrRedo(with: undoingUndoManager, UndoManager.undo)
    }

    @objc func redo(_ sender: Any?) {
        undoOrRedo(with: redoingUndoManager, UndoManager.redo)
    }

    /// Ends editing first if it's another undo manager than the first responder's, whose change
    /// (e.g. undoing an item's Add, which removes it) could replace or remove a text field being
    /// edited in here. Only for a first responder with its own undo manager, a field editor's: one
    /// using this view's, e.g. a list's table view, keeps its focus.
    private func undoOrRedo(with undoManager: UndoManager?, _ action: (UndoManager) -> () -> Void) {
        guard let undoManager else { return }
        if let firstResponderUndoManager, undoManager !== firstResponderUndoManager,
           firstResponderUndoManager !== self.undoManager {
            window?.makeFirstResponder(self)
        }
        action(undoManager)()
    }

    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(undo(_:)) {
            guard let undoManager = undoingUndoManager else { return false }
            menuItem.title = undoManager.undoMenuItemTitle
            return undoManager.canUndo
        }
        if menuItem.action == #selector(redo(_:)) {
            guard let undoManager = redoingUndoManager else { return false }
            menuItem.title = undoManager.redoMenuItemTitle
            return undoManager.canRedo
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

#endif
