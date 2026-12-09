//
//  WindowUndoManager.swift
//  swift-mh
//
//  Created by Malcolm Hall on 01/12/2026.
//

#if os(macOS)
import SwiftUI
import AppKit

extension View {
    /// Makes `undoManager` the undo manager of the window this view is in, instead of the window's
    /// own, so that the Edit menu and `\.undoManager` use it. Apply it to a `WindowGroup`'s root view
    /// with the same instance to have every window of the group share one undo history.
    ///
    /// ```swift
    /// WindowGroup {
    ///     ContentView()
    ///         .windowUndoManager(sharedUndoManager)
    /// }
    /// ```
    ///
    /// Nil turns it off: the window goes back to making its own undo manager, a new one, as it does
    /// when it's first asked for one. So does the window this view leaves. An undo manager it didn't
    /// set is left alone. Pass the same instance for as long as the window should use it: a different
    /// one replaces it, discarding the window's history. This replaces a private property of
    /// `NSWindow` and may stop working in a future macOS.
    public func windowUndoManager(_ undoManager: UndoManager?) -> some View {
        background {
            WindowUndoManagerSetter(undoManager: undoManager)
        }
    }
}

/// An invisible view in the background that sets the undo manager of the window it's in.
private struct WindowUndoManagerSetter: NSViewRepresentable {
    let undoManager: UndoManager?

    func makeNSView(context: Context) -> WindowUndoManagerSetterView {
        let view = WindowUndoManagerSetterView()
        view.windowUndoManager = undoManager
        return view
    }

    func updateNSView(_ view: WindowUndoManagerSetterView, context: Context) {
        view.windowUndoManager = undoManager
    }

    static func dismantleNSView(_ view: WindowUndoManagerSetterView, coordinator: ()) {
        view.windowUndoManager = nil
    }

    final class WindowUndoManagerSetterView: NSView {
        /// The undo manager to give the window. Not `undoManager`, NSResponder's, which asks the
        /// window.
        var windowUndoManager: UndoManager? {
            didSet {
                guard windowUndoManager !== oldValue else { return }
                apply()
            }
        }

        /// The window whose undo manager this view set, with the one it set, to release it from that
        /// window when it's turned off or this view leaves the window.
        private weak var replacedWindow: NSWindow?
        private weak var replacedUndoManager: UndoManager?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        private func apply() {
            if let replacedWindow, replacedWindow !== window || windowUndoManager == nil {
                replacedWindow.releaseUndoManager(replacedUndoManager)
                self.replacedWindow = nil
                replacedUndoManager = nil
            }
            guard let window, let windowUndoManager else { return }
            window.replaceUndoManager(with: windowUndoManager)
            replacedWindow = window
            replacedUndoManager = windowUndoManager
        }

        // Let clicks through to whatever is behind, since it only sits in the background.
        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }
    }
}

private extension NSWindow {
    /// NSWindow keeps the undo manager it makes lazily in its auxiliary storage.
    var auxiliaryStorage: NSObject? {
        value(forKey: "_auxiliaryStorage") as? NSObject
    }

    func replaceUndoManager(with undoManager: UndoManager) {
        guard let storage = auxiliaryStorage,
              storage.value(forKey: "undoManager") as? UndoManager !== undoManager else { return }
        storage.setValue(undoManager, forKey: "undoManager")
        undoManagerDidChange()
    }

    /// Clears the window's undo manager if it's still `undoManager`, so the window makes a new one
    /// the next time it's asked for one.
    func releaseUndoManager(_ undoManager: UndoManager?) {
        guard let undoManager, let storage = auxiliaryStorage,
              storage.value(forKey: "undoManager") as? UndoManager === undoManager else { return }
        storage.setValue(nil, forKey: "undoManager")
        undoManagerDidChange()
    }

    /// SwiftUI only reads window.undoManager again when the window becomes key, so post that to have
    /// \.undoManager pick up the new one.
    func undoManagerDidChange() {
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: self)
    }
}

#endif

#if os(iOS)
import SwiftUI
import UIKit

extension View {
    /// Makes `undoManager` the undo manager of the window this view is in, instead of the window's
    /// own, so that Undo and Redo with nothing focused (the menu bar, ⌘Z, shake) use it: they go to
    /// the window, whose `undo:` uses its `undoManager`.
    ///
    /// Nil turns it off: the window goes back to making its own undo manager, a new one, as it does
    /// when it's first asked for one. So does the window this view leaves. An undo manager it didn't
    /// set is left alone. This replaces a private instance variable of `UIWindow` (`_undoManager`)
    /// and may stop working in a future iOS.
    public func windowUndoManager(_ undoManager: UndoManager?) -> some View {
        background {
            WindowUndoManagerSetter(undoManager: undoManager)
        }
    }
}

/// An invisible view in the background that sets the undo manager of the window it's in.
private struct WindowUndoManagerSetter: UIViewRepresentable {
    let undoManager: UndoManager?

    func makeUIView(context: Context) -> WindowUndoManagerSetterView {
        let view = WindowUndoManagerSetterView()
        view.isUserInteractionEnabled = false    // only sits in the background
        return view
    }

    func updateUIView(_ view: WindowUndoManagerSetterView, context: Context) {
        view.windowUndoManager = undoManager
    }

    static func dismantleUIView(_ view: WindowUndoManagerSetterView, coordinator: ()) {
        view.windowUndoManager = nil
    }

    final class WindowUndoManagerSetterView: UIView {
        /// The undo manager to give the window. Not `undoManager`, UIResponder's, which asks the
        /// window.
        var windowUndoManager: UndoManager? {
            didSet {
                guard windowUndoManager !== oldValue else { return }
                apply()
            }
        }

        /// The window whose undo manager this view set, with the one it set, to release it from that
        /// window when it's turned off or this view leaves the window.
        private weak var replacedWindow: UIWindow?
        private weak var replacedUndoManager: UndoManager?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }

        private func apply() {
            if let replacedWindow, replacedWindow !== window || windowUndoManager == nil {
                replacedWindow.releaseUndoManager(replacedUndoManager)
                self.replacedWindow = nil
                replacedUndoManager = nil
            }
            guard let window, let windowUndoManager else { return }
            window.replaceUndoManager(with: windowUndoManager)
            replacedWindow = window
            replacedUndoManager = windowUndoManager
        }
    }
}

private extension UIWindow {
    // KVC sets the `_undoManager` instance variable, as UIWindow has no setter. The getter makes a
    // new undo manager when it's nil.

    func replaceUndoManager(with undoManager: UndoManager) {
        guard self.undoManager !== undoManager else { return }
        setValue(undoManager, forKey: "undoManager")
    }

    /// Clears the window's undo manager if it's still `undoManager`, so the window makes a new one
    /// the next time it's asked for one.
    func releaseUndoManager(_ undoManager: UndoManager?) {
        guard let undoManager, self.undoManager === undoManager else { return }
        setValue(nil, forKey: "undoManager")
    }
}
#endif
