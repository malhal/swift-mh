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
                wrappedValue = newValue
            }
        )
        .transaction(transaction)
    }
}

// allows for:
//    .navigationDestination(for: Person.ID.self) { personID in
//        if let $person = $people[id: personID] {
extension Binding where Value: MutableCollection & RangeReplaceableCollection, Value.Element: Identifiable {
    /// Returns a direct index binding projection for an item matching `id`.
    /// Access is O(1) once resolved, avoiding closure overhead inside model classes.
    subscript(id id: Value.Element.ID) -> Binding<Value.Element>? {
        guard let index = self.wrappedValue.firstIndex(where: { $0.id == id }) else {
            return nil
        }
        return self[index] // Leverages Apple's native O(1) array index binding!
    }
}

