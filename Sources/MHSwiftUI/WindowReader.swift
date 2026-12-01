//
//  WindowReader.swift
//  swift-mh
//
//  Created by Malcolm Hall on 14/11/2026.
//

#if os(macOS)
import SwiftUI
import AppKit

extension View {
    /// Calls `action` with the `NSWindow` this view is in, which SwiftUI doesn't otherwise expose:
    /// when the view moves into a window, and with nil when it leaves.
    ///
    /// ```swift
    /// content
    ///     .onWindowChange { window in
    ///         coordinator.window = window
    ///     }
    /// ```
    public func onWindowChange(_ action: @escaping @MainActor (NSWindow?) -> Void) -> some View {
        background {
            WindowReader(action: action)
        }
    }
}

/// An invisible view in the background that reports the window it moves into.
private struct WindowReader: NSViewRepresentable {
    let action: @MainActor (NSWindow?) -> Void
    
    func makeNSView(context: Context) -> WindowReaderView {
        let view = WindowReaderView()
        view.action = action
        return view
    }
    
    func updateNSView(_ view: WindowReaderView, context: Context) {
        view.action = action
    }
    
    final class WindowReaderView: NSView {
        var action: (@MainActor (NSWindow?) -> Void)?
        
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            action?(window)
        }
        
        // Let clicks through to whatever is behind, since it only sits in the background to watch.
        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }
    }
}

#endif
