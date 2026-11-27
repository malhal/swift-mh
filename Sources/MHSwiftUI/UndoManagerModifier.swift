//
//  UndoManagerModifier.swift
//  CoreDataUndoDeleteTest
//
//  Created by Malcolm Hall on 22/11/2026.
//

import SwiftUI
#if os(macOS)

extension View {
    public func undoManager(undoManager: UndoManager) -> some View {
        modifier(UndoManagerModifier(undoManager: undoManager))
    }
}

private struct UndoManagerModifier: ViewModifier {
    let undoManager: UndoManager
    
    func body(content: Content) -> some View {
        UndoManagerView(undoManager: undoManager) {
            content
        }
    }
}

/// Gives its content its own undo manager, used by the Edit menu's Undo and Redo when the content
/// has focus, and by text fields in it once their typing is undone.
///
/// `-[NSResponder undoManager]` asks the next responder (the superview) until one returns an undo
/// manager, which is normally the window. So the content is put in its own hosting view, which
/// returns this undo manager. The content's `\.undoManager` gets it too, but SwiftUI doesn't pick up
/// a change to a different undo manager, so pass the undo manager down rather than reading it there.
public struct UndoManagerView<Content: View>: NSViewRepresentable {
    let undoManager: UndoManager
    let content: Content
    
    public init(undoManager: UndoManager, @ViewBuilder content: () -> Content) {
        self.undoManager = undoManager
        self.content = content()
    }
    
    public func makeNSView(context: Context) -> UndoManagerHostingView<Content> {
        let us = UndoManagerHostingView(rootView: content)
        us.scopedUndoManager = undoManager
        
        return us
    }
    
    public func updateNSView(_ nsView: UndoManagerHostingView<Content>, context: Context) {
        nsView.scopedUndoManager = undoManager
        nsView.rootView = content
    }
}


/// Hosts content with its own undo manager, used by the Edit menu's Undo and Redo while the content
/// has focus. Like Contacts, while a text field in the content is being edited, Undo and Redo go
/// through its typing and then on to this undo manager.
public final class UndoManagerHostingView<Content: View>: NSHostingView<Content>, NSMenuItemValidation {
    var scopedUndoManager: UndoManager! {
        didSet {
            guard scopedUndoManager !== oldValue else { return }
            observeUndoAndRedo()
        }
    }
    
    private var undoObservers: [NSObjectProtocol] = []
    
    /// A text field's field editor keeps its typing in its own undo manager (AppKit's
    /// NSCellUndoManager), which passes on to this one, from the responder chain, once the typing
    /// runs out.
    public override var undoManager: UndoManager? {
        scopedUndoManager
    }
    
    // Undoing past the typing changes the model under the field being edited, and SwiftUI replacing
    // the field's text while it's being edited records an extra, unnamed Undo in the field editor's
    // undo manager. So just before an undo or redo of scopedUndoManager (from here, or another window
    // showing it), end editing. It has to be now, through AppKit: SwiftUI's focus changes later.
    // The content can then focus the field again, once it has its new text.
    private func observeUndoAndRedo() {
        undoObservers.forEach(NotificationCenter.default.removeObserver)
        undoObservers = [NSNotification.Name.NSUndoManagerWillUndoChange, .NSUndoManagerWillRedoChange].map { name in
            NotificationCenter.default.addObserver(forName: name, object: scopedUndoManager, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.endEditing()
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
    @objc func undo(_ sender: Any?) { activeUndoManager.undo() }
    @objc func redo(_ sender: Any?) { activeUndoManager.redo() }
    
    /// The field editor's undo manager while a text field in here is being edited, else scopedUndoManager.
    private var activeUndoManager: UndoManager {
        if let fieldEditor = window?.firstResponder as? NSTextView, fieldEditor.isFieldEditor,
           let undoManager = fieldEditor.undoManager {
            return undoManager
        }
        return scopedUndoManager
    }
    
    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        // Validated here, not by the first responder: a field editor says yes to Undo and Redo
        // whether or not there's anything to undo, and doesn't set their titles.
        let undoManager = activeUndoManager
        if menuItem.action == #selector(undo(_:)) {
            menuItem.title = undoManager.undoMenuItemTitle
            return undoManager.canUndo
        }
        if menuItem.action == #selector(redo(_:)) {
            menuItem.title = undoManager.redoMenuItemTitle
            return undoManager.canRedo
        }
        return true
    }
    
    // So when clicking the form when activing the window makes it first responder otherwise would need to click twice.
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

#endif
