//
//  UndoManagerModifier.swift
//  CoreDataUndoDeleteTest
//
//  Created by Malcolm Hall on 22/11/2026.
//

import SwiftUI
#if os(macOS)

extension View {
    /// Gives the content its own undo manager, falling back to the `\.undoManager` outside it.
    public func undoManager(undoManager: UndoManager) -> some View {
        modifier(UndoManagerModifier(undoManager: undoManager, fallback: .environment))
    }

    /// Gives the content its own undo manager, falling back to `fallbackUndoManager` rather than the
    /// `\.undoManager` outside it. E.g. a library list using the window's undo manager first, then the
    /// selected item's, like Notes' main window (see `UndoManagerView`).
    public func undoManager(undoManager: UndoManager?, fallbackUndoManager: UndoManager?) -> some View {
        modifier(UndoManagerModifier(undoManager: undoManager, fallback: .undoManager(fallbackUndoManager)))
    }
}

private struct UndoManagerModifier: ViewModifier {
    let undoManager: UndoManager?
    let fallback: UndoManagerFallback

    func body(content: Content) -> some View {
        UndoManagerView(undoManager: undoManager, fallback: fallback) {
            content
        }
    }
}

/// Where Undo goes once the content's own undo manager has nothing to undo.
enum UndoManagerFallback {
    /// The `\.undoManager` outside the content, e.g. the window's.
    case environment
    /// This one, or none.
    case undoManager(UndoManager?)
}

/// Gives its content its own undo manager, used by the Edit menu's Undo and Redo when the content
/// has focus, and by text fields in it once their typing is undone.
///
/// `-[NSResponder undoManager]` asks the next responder (the superview) until one returns an undo
/// manager, which is normally the window. So the content is put in its own hosting view, which
/// returns this undo manager. The content's `\.undoManager` gets it too, but SwiftUI doesn't pick up
/// a change to a different undo manager, so pass the undo manager down rather than reading it there.
///
/// Once this undo manager has nothing to undo, the Edit menu's Undo goes on to the `\.undoManager`
/// outside the content, e.g. the window's, like Notes' note editor falls back to the app's undo
/// manager. Redo goes back through them in reverse.
///
/// The fallback can be given instead, e.g. for macOS Notes' main window, which uses the app's undo
/// manager while it can undo or redo, and otherwise the selected note's text undo manager
/// (`-[ICMMainWindowController windowWillReturnUndoManager:]`, macOS 27.2.1). So with the list
/// focused, the selected note's typing can still be undone once the app has nothing to undo.
public struct UndoManagerView<Content: View>: NSViewRepresentable {
    let undoManager: UndoManager?
    let fallback: UndoManagerFallback
    let content: Content

    public init(undoManager: UndoManager, @ViewBuilder content: () -> Content) {
        self.init(undoManager: undoManager, fallback: .environment, content: content)
    }

    public init(undoManager: UndoManager?, fallbackUndoManager: UndoManager?, @ViewBuilder content: () -> Content) {
        self.init(undoManager: undoManager, fallback: .undoManager(fallbackUndoManager), content: content)
    }

    init(undoManager: UndoManager?, fallback: UndoManagerFallback, @ViewBuilder content: () -> Content) {
        self.undoManager = undoManager
        self.fallback = fallback
        self.content = content()
    }

    public func makeNSView(context: Context) -> UndoManagerHostingView<Content> {
        let us = UndoManagerHostingView(rootView: content)
        us.scopedUndoManager = undoManager
        us.fallbackUndoManager = fallbackUndoManager(context)

        return us
    }

    public func updateNSView(_ nsView: UndoManagerHostingView<Content>, context: Context) {
        nsView.scopedUndoManager = undoManager
        nsView.fallbackUndoManager = fallbackUndoManager(context)
        nsView.rootView = content
    }

    private func fallbackUndoManager(_ context: Context) -> UndoManager? {
        switch fallback {
        case .environment:
            context.environment.undoManager    // outside the content, e.g. the window's
        case .undoManager(let undoManager):
            undoManager
        }
    }
}


/// Hosts content with its own undo manager, used by the Edit menu's Undo and Redo while the content
/// has focus. Like Contacts, while a text field in the content is being edited, Undo and Redo go
/// through its typing and then on to this undo manager. Once neither has anything to undo, Undo goes
/// on to the fallback undo manager.
public final class UndoManagerHostingView<Content: View>: NSHostingView<Content>, NSMenuItemValidation {
    var scopedUndoManager: UndoManager? {
        didSet {
            guard scopedUndoManager !== oldValue else { return }
            observeUndoAndRedo()
        }
    }

    /// Undo uses this once the typing and scopedUndoManager have nothing to undo, like Notes' note
    /// editor falls back to the app's undo manager.
    var fallbackUndoManager: UndoManager? {
        didSet {
            guard fallbackUndoManager !== oldValue else { return }
            observeUndoAndRedo()
        }
    }
    
    private var undoObservers: [NSObjectProtocol] = []
    
    /// A text field's field editor keeps its typing in its own undo manager (AppKit's
    /// NSCellUndoManager), which passes on to this one, from the responder chain, once the typing
    /// runs out.
    public override var undoManager: UndoManager? {
        scopedUndoManager ?? super.undoManager
    }
    
    // Undoing past the typing changes the model under the field being edited, and SwiftUI replacing
    // the field's text while it's being edited records an extra, unnamed Undo in the field editor's
    // undo manager. So just before an undo or redo of scopedUndoManager (from here, or another window
    // showing it), end editing. It has to be now, through AppKit: SwiftUI's focus changes later.
    // The content can then focus the field again, once it has its new text. The same goes for the
    // fallback undo manager, whose undo can change the model under the field too.
    private func observeUndoAndRedo() {
        undoObservers.forEach(NotificationCenter.default.removeObserver)
        let undoManagers = [scopedUndoManager, fallbackUndoManager].compactMap { $0 }
        undoObservers = undoManagers.flatMap { undoManager in
            [NSNotification.Name.NSUndoManagerWillUndoChange, .NSUndoManagerWillRedoChange].map { name in
                NotificationCenter.default.addObserver(forName: name, object: undoManager, queue: nil) { [weak self] _ in
                    MainActor.assumeIsolated {
                        self?.endEditing()
                    }
                }
            }
        }
    }
    
    private func endEditing() {
        guard let window, let fieldEditor = window.firstResponder as? NSTextView, fieldEditor.isFieldEditor,
              fieldEditor.isDescendant(of: self) else { return }
        if !window.makeFirstResponder(self) {
            window.makeFirstResponder(nil)
        }
    }
    
    isolated deinit {
        undoObservers.forEach(NotificationCenter.default.removeObserver)
    }
    
    // NSWindow is the only AppKit class that handles undo: and redo:, and it uses its own undo manager
    // unless a text field is being edited. So handle them here.
    @objc func undo(_ sender: Any?) {
        guard let undoManager = undoingUndoManager else { return }
        undoneUndoManagers.append(undoManager)
        undoManager.undo()
    }

    @objc func redo(_ sender: Any?) {
        guard let undoManager = redoingUndoManager else { return }
        if let index = undoneUndoManagers.lastIndex(where: { $0 === undoManager }) {
            undoneUndoManagers.removeSubrange(index...)
        }
        undoManager.redo()
    }

    /// The undo managers Undo and Redo go through, in order: the field editor's while a text field
    /// in here is being edited (its typing, then scopedUndoManager), else scopedUndoManager, then the
    /// fallback.
    private var undoManagers: [UndoManager] {
        var undoManager = scopedUndoManager
        if let fieldEditor = window?.firstResponder as? NSTextView, fieldEditor.isFieldEditor,
           let fieldUndoManager = fieldEditor.undoManager {
            undoManager = fieldUndoManager
        }
        return [undoManager, fallbackUndoManager].compactMap { $0 }
    }

    /// Each undo manager an Undo from here used, the most recent last, so Redo goes back through them
    /// in reverse. E.g. after undoing the typing and then the fallback's Add Item, Redo is Add Item first.
    private var undoneUndoManagers: [UndoManager] = []

    /// The first undo manager that can undo. Unlike Notes, where it's one or the other, Undo goes on
    /// to the fallback while the typing or scopedUndoManager can still redo.
    /// Nil if there's no undo manager yet, e.g. before the window's arrives.
    private var undoingUndoManager: UndoManager? {
        undoManagers.first(where: \.canUndo) ?? undoManagers.first
    }

    /// The undo manager of the most recent Undo from here that can still redo, else the first that can
    /// redo (e.g. after undoing in another window).
    private var redoingUndoManager: UndoManager? {
        undoneUndoManagers.last(where: \.canRedo) ?? undoManagers.first(where: \.canRedo) ?? undoManagers.first
    }

    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        // Validated here, not by the first responder: a field editor says yes to Undo and Redo
        // whether or not there's anything to undo, and doesn't set their titles.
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
    
    // So when clicking the form when activing the window makes it first responder otherwise would need to click twice.
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
    
    public override var acceptsFirstResponder: Bool {
        let u = super.acceptsFirstResponder
        return true
    }
    
}

#endif
