//
//  OnDeactivateScene.swift
//  swift-mh
//
//  Created by Malcolm Hall on 14/11/2026.
//

import SwiftUI

extension Scene {
    /// Performs `action` when the scene deactivates, i.e. changes from `.active` to `.inactive`,
    /// for example when the user leaves the app.
    public func onDeactivate(perform action: @escaping () -> Void) -> some Scene {
        OnDeactivateScene(content: self, action: action)
    }
}

extension View {
    /// Performs `action` when the view's scene deactivates, i.e. changes from `.active` to
    /// `.inactive`, for example when the user leaves the app.
    public func onDeactivate(perform action: @escaping () -> Void) -> some View {
        modifier(OnDeactivateModifier(action: action))
    }

    /// Performs `action` when the view's scene enters the background, i.e. is no longer visible,
    /// for example when the user leaves the app. Unlike `.inactive`, this isn't reached by brief
    /// interruptions such as Control Center, or on iPad by the user focusing another window.
    public func onEnterBackground(perform action: @escaping () -> Void) -> some View {
        modifier(OnEnterBackgroundModifier(action: action))
    }
}

// SwiftUI has no public SceneModifier protocol, so wrap the scene in a custom one instead.
private struct OnDeactivateScene<Content: Scene>: Scene {
    let content: Content
    let action: () -> Void

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        content
            .onChange(of: scenePhase) { old, new in
                // The scene also passes through .inactive when resuming from the background,
                // so only act when deactivating from .active.
                if old == .active && new == .inactive {
                    action()
                }
            }
    }
}

private struct OnEnterBackgroundModifier: ViewModifier {
    let action: () -> Void

    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { _, new in
                if new == .background {
                    action()
                }
            }
    }
}

private struct OnDeactivateModifier: ViewModifier {
    let action: () -> Void

    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { old, new in
                // The scene also passes through .inactive when resuming from the background,
                // so only act when deactivating from .active.
                if old == .active && new == .inactive {
                    action()
                }
            }
    }
}
