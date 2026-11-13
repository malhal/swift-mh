//
//  ObjectObserver.swift
//  swift-mh
//
//  Created by Malcolm Hall on 03/08/2026.
//


import SwiftUI
import Combine

/// A container view that subscribes to an ObservableObject and passes a bindable interface down to its body.
public struct ObjectObserver<Target: ObservableObject, Content: View>: View {
    @ObservedObject private var object: Target
    private let content: (ObservedObject<Target>.Wrapper) -> Content
    
    public init(
        _ object: Target,
        @ViewBuilder content: @escaping (ObservedObject<Target>.Wrapper) -> Content
    ) {
        self.object = object
        self.content = content
    }
    
    public var body: some View {
        content($object)
    }
}
