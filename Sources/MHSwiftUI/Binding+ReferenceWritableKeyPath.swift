//
//  Binding+ReferenceWritableKeypath.swift
//  swift-mh
//
//  Created by Malcolm Hall on 16/10/2026.
//
import SwiftUI

@MainActor
public extension Binding where Value: Equatable {
    init<T: AnyObject>(for keyPath: ReferenceWritableKeyPath<T, Value>, on object: T) {
        self.init(
            get: { object[keyPath: keyPath] },
            set: { newValue, transaction in
                if object[keyPath: keyPath] != newValue {
                    // Automatically preserve the transaction/animation context!
                    withTransaction(transaction) {
                        object[keyPath: keyPath] = newValue
                    }
                }
            }
        )
    }
}
