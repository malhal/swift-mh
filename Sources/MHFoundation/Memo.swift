//
//  Memo.swift
//  swift-mh
//
//  Created by Malcolm Hall on 13/11/2026.
//


/// Caches a value derived from `input`, recreating it only when `input` changes.
/// Hold it in `@State` and call `value(for:make:)` from `body`.
final class Memo<Input: Equatable, Value> {
    private var cached: (input: Input, value: Value)?

    func value(for input: Input, make: (Input) -> Value) -> Value {
        if let cached, cached.input == input {
            return cached.value
        }
        let value = make(input)
        cached = (input, value)
        return value
    }
}
