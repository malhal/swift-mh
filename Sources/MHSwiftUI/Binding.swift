//
//  File.swift
//  swift-mh
//
//  Created by Malcolm Hall on 08/06/2026.
//

import SwiftUI

public protocol DefaultInitializable: Equatable {
    static var formDefault: Self { get }
}

extension String: DefaultInitializable { public static var formDefault: String { "" } }
extension Date: DefaultInitializable { public static var formDefault: Date { .distantPast } }

extension Binding {
    /// Allows a Binding to an Optional value to fall back to a default value if nil.
//    public static func ?? <T: Equatable>(lhs: Binding<T?>, rhs: T) -> Binding<T> where Value == T? {
//        Binding<T>(
//            get: { lhs.wrappedValue ?? rhs },
//            set: {
//                lhs.wrappedValue = lhs.wrappedValue == nil && $0 == rhs ? nil : $0
//            }
//        )
//    }
//    
//    public init<T: DefaultInitializable>(_ source: Binding<T?>) where Value == T {
//        self.init(
//            get: { source.wrappedValue ?? T.formDefault },
//            set: { newValue in
//                // The Shield: If model is nil and field flushes the default value on exit, ignore it.
//                source.wrappedValue = (source.wrappedValue == nil && newValue == T.formDefault) ? nil : newValue
//            }
//        )
//    }
}


extension Binding where Value: Equatable & Sendable {
    /// Returns a binding that ignores writes if the new value equals the current value.
    public func removeDuplicates() -> Binding<Value> {
        Binding(
            get: { wrappedValue },
            set: { newValue, transaction in
                if wrappedValue == newValue { return }
                // Write with the setter's transaction, so an animation on the write is kept.
                self.transaction(transaction).wrappedValue = newValue
            }
        )
    }
}

// allows for:
//    .navigationDestination(for: Person.ID.self) { personID in
//        if let $person = $people[id: personID] {
extension Binding where Value: MutableCollection & Sendable, Value.Element: Identifiable & Sendable, Value.Element.ID: Sendable {
    /// Returns a binding to the element with `id`, or nil if there isn't one.
    ///
    /// Finding the element is O(n). The binding finds it by `id` again on every get and set, rather
    /// than keeping its index, so it stays on the same element when the collection is reordered.
    /// Once the element is removed, getting returns its last value and setting does nothing.
    public subscript(id id: Value.Element.ID) -> Binding<Value.Element>? {
        guard let element = wrappedValue.first(where: { $0.id == id }) else {
            return nil
        }
        return Binding<Value.Element>(
            get: { wrappedValue.first(where: { $0.id == id }) ?? element },
            set: { newValue, transaction in
                guard let index = wrappedValue.firstIndex(where: { $0.id == id }) else { return }
                self.transaction(transaction).wrappedValue[index] = newValue
            }
        )
    }
}
