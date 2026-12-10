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
/// has focus. While a text field in the content is being edited, Undo and Redo go through its
/// typing and then on to this undo manager, like Contacts.
public final class UndoManagerHostingView<Content: View>: NSHostingView<Content>, NSMenuItemValidation {
    var scopedUndoManager: UndoManager?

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
    /// To give the content focus with no field in it focused, use `.focusable()` and `.focused(_:)`
    /// on a view in the content (e.g. its `Form`), not `.focused(_:)` on the `UndoManagerView`.
    /// Focusing the `UndoManagerView` hands focus to this view through AppKit, and SwiftUI doesn't
    /// tell a field in here that was focused: its focus state stays true, so its `.onChange` of
    /// focus doesn't run, and setting it to true again does nothing. Focusing a view in the content
    /// keeps focus in SwiftUI, which updates the field's focus state.
    ///
    /// This view's when the first responder has none: SwiftUI's focus proxy for a `.focusable()`
    /// view (`KeyViewProxy`) returns nil, although this view is its next responder, and so does a
    /// field editor with `allowsUndo` off (an app registering the typing as its own steps). Without
    /// this, Undo and Redo were disabled.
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
    @objc func undo(_ sender: Any?) {
        firstResponderUndoManager?.undo()
    }

    @objc func redo(_ sender: Any?) {
        firstResponderUndoManager?.redo()
    }

    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(undo(_:)) {
            guard let undoManager = firstResponderUndoManager else { return false }
            menuItem.title = undoManager.undoMenuItemTitle
            return undoManager.canUndo
        }
        if menuItem.action == #selector(redo(_:)) {
            guard let undoManager = firstResponderUndoManager else { return false }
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

    // So this view can be made first responder through AppKit, e.g. to end a field's editing before
    // an undo, for Undo to use scopedUndoManager with nothing inside focused.
    public override var acceptsFirstResponder: Bool {
        true
    }
}

#endif
