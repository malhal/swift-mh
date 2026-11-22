//
//  Memo.swift
//  swift-mh
//
//  Created by Malcolm Hall on 13/11/2026.
//

// e.g.
//@State private var memo = Memo<URL?, Item?>()
//
//private var item: Item? {
//    memo.value(for: itemURL) { url in
//        guard let itemURL,
//              let objectID = viewContext.persistentStoreCoordinator?.managedObjectID(forURIRepresentation: itemURL) else {
//            return nil
//        }
//        return try? viewContext.existingObject(with: objectID) as? Item
//    }
//}

/// Caches a value derived from `input`, recreating it only when `input` changes.
/// Hold it in `@State` and call `value(for:make:)` from `body`.
public final class Memo<Input: Equatable, Value> {
    private var cached: (input: Input, value: Value)?

    public func value(for input: Input, make: (Input) -> Value) -> Value {
        if let cached, cached.input == input {
            return cached.value
        }
        let value = make(input)
        cached = (input, value)
        return value
    }
    
    public init() { }
}
