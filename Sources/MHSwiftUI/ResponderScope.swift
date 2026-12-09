//
//  ResponderScope.swift
//  swift-mh
//
//  Created by Malcolm Hall on 09/12/2026.
//

import SwiftUI

#if os(macOS)
public typealias PlatformResponder = NSResponder
#else
public typealias PlatformResponder = UIResponder
#endif

extension View {
    /// Marks the content as a scope named by `namespace`, so AppKit or UIKit code can tell a
    /// responder in it, e.g. a text field being edited (or on macOS its field editor), from the rest
    /// of the window's with `isInResponderScope(_:)`.
    ///
    /// ```swift
    /// @Namespace private var editingScope
    ///
    /// Form { ... }
    ///     .responderScope(editingScope)
    /// ```
    ///
    /// The content is put in its own hosting view (macOS) or hosting controller (iOS), which carries
    /// the namespace's ID and is in the responder chain of everything in it. The content gets this
    /// view's environment.
    public func responderScope(_ namespace: Namespace.ID) -> some View {
        #if os(macOS)
        AppKitResponderScopeView(namespace: namespace, content: self)
        #else
        UIKitResponderScopeView(namespace: namespace, content: self)
        #endif
    }
}

extension PlatformResponder {
    /// Whether this responder is in the scope named by `namespace`: whether its responder chain
    /// reaches a `responderScope(_:)` with it. Scopes inside it don't hide it.
    public func isInResponderScope(_ namespace: Namespace.ID) -> Bool {
        var responder: PlatformResponder? = self
        while let current = responder {
            if let scope = current as? ResponderScopeHosting, scope.responderScope == namespace {
                return true
            }
            responder = current.nextPlatformResponder
        }
        return false
    }

    private var nextPlatformResponder: PlatformResponder? {
        #if os(macOS)
        nextResponder
        #else
        next
        #endif
    }
}

/// A responder carrying a scope's ID, for `isInResponderScope(_:)` to find without knowing its
/// generic type.
@MainActor
private protocol ResponderScopeHosting {
    var responderScope: Namespace.ID? { get }
}

/// The content with the environment outside the scope, which a hosting view or controller doesn't
/// pass on by itself.
private struct ResponderScopeRoot<Content: View>: View {
    let content: Content
    let environment: EnvironmentValues

    var body: some View {
        content
            .environment(\.self, environment)
    }
}

#if os(macOS)
/// Hosts a `responderScope(_:)`'s content in a hosting view carrying its ID.
private struct AppKitResponderScopeView<Content: View>: NSViewRepresentable {
    let namespace: Namespace.ID
    let content: Content

    func makeNSView(context: Context) -> AppKitResponderScopeHostingView<ResponderScopeRoot<Content>> {
        let view = AppKitResponderScopeHostingView(rootView: root(context))
        view.responderScope = namespace
        return view
    }

    func updateNSView(_ nsView: AppKitResponderScopeHostingView<ResponderScopeRoot<Content>>, context: Context) {
        nsView.responderScope = namespace
        nsView.rootView = root(context)
    }

    private func root(_ context: Context) -> ResponderScopeRoot<Content> {
        ResponderScopeRoot(content: content, environment: context.environment)
    }
}

private final class AppKitResponderScopeHostingView<Content: View>: NSHostingView<Content>, ResponderScopeHosting {
    var responderScope: Namespace.ID?
}
#else
/// Hosts a `responderScope(_:)`'s content in a hosting controller carrying its ID: a view's next
/// responder is its view controller, so it's in the responder chain of everything in the content.
private struct UIKitResponderScopeView<Content: View>: UIViewControllerRepresentable {
    let namespace: Namespace.ID
    let content: Content

    func makeUIViewController(context: Context) -> UIKitResponderScopeHostingController<ResponderScopeRoot<Content>> {
        let controller = UIKitResponderScopeHostingController(rootView: root(context))
        controller.responderScope = namespace
        return controller
    }

    func updateUIViewController(_ controller: UIKitResponderScopeHostingController<ResponderScopeRoot<Content>>, context: Context) {
        controller.responderScope = namespace
        controller.rootView = root(context)
    }

    private func root(_ context: Context) -> ResponderScopeRoot<Content> {
        ResponderScopeRoot(content: content, environment: context.environment)
    }
}

private final class UIKitResponderScopeHostingController<Content: View>: UIHostingController<Content>, ResponderScopeHosting {
    var responderScope: Namespace.ID?
}
#endif
