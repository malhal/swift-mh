//
//  WindowReader.swift
//  swift-mh
//
//  Created by Malcolm Hall on 14/11/2026.
//

#if os(macOS)
import SwiftUI
import AppKit

/// Reports the `NSWindow` its view is in, which SwiftUI doesn't otherwise expose. Place it in a
/// window's background; `onWindow` is called when the view moves into a window, and with nil when
/// it leaves.
///
/// ```swift
/// content
///     .background {
///         WindowReader { window in
///             coordinator.window = window
///         }
///     }
/// ```
public struct WindowReader: NSViewRepresentable {
    let onWindow: (NSWindow?) -> Void

    public init(onWindow: @escaping (NSWindow?) -> Void) {
        self.onWindow = onWindow
    }

    public func makeNSView(context: Context) -> WindowReaderView {
        let view = WindowReaderView()
        view.onWindow = onWindow
        return view
    }

    public func updateNSView(_ view: WindowReaderView, context: Context) {
        view.onWindow = onWindow
    }

    public final class WindowReaderView: NSView {
        var onWindow: ((NSWindow?) -> Void)?

        public override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            onWindow?(window)
        }
    }
}

#endif
