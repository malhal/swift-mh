//
//  OnWindowClose.swift
//  swift-mh
//
//  Created by Malcolm Hall on 14/11/2026.
//

import SwiftUI
#if os(macOS)
import AppKit
#endif

extension View {
    /// Performs `action` when the view's window is about to close.
    ///
    /// On macOS, SwiftUI doesn't run scene phase actions, such as `onChange(of: scenePhase)`, when a
    /// window closes, so this observes the window's `NSWindow.willCloseNotification` instead. On other
    /// platforms it does nothing, because closing a window there goes through `.background` first.
    public func onWindowClose(perform action: @escaping () -> Void) -> some View {
        #if os(macOS)
        modifier(OnWindowCloseModifier(action: action))
        #else
        self
        #endif
    }
}

#if os(macOS)
private struct OnWindowCloseModifier: ViewModifier {
    let action: () -> Void

    // Lasts as long as the window's views, observing that window's closing.
    @State private var observer = WindowCloseObserver()

    func body(content: Content) -> some View {
        // Kept current, so the action captures the latest values when the window closes.
        let _ = observer.action = action
        content
            .background {
                WindowReader { window in
                    observer.window = window
                }
            }
    }
}

/// Calls `action` when `window` is about to close.
@MainActor
private final class WindowCloseObserver {
    var action: (() -> Void)?

    /// Weak, because the window owns the views holding this.
    weak var window: NSWindow? {
        didSet {
            if oldValue !== window {
                observeClose()
            }
        }
    }

    private var closeObserver: (any NSObjectProtocol)?

    private func observeClose() {
        if let closeObserver {
            NotificationCenter.default.removeObserver(closeObserver)
            self.closeObserver = nil
        }
        guard let window else { return }
        closeObserver = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.action?()
            }
        }
    }

    isolated deinit {
        if let closeObserver {
            NotificationCenter.default.removeObserver(closeObserver)
        }
    }
}
#endif
