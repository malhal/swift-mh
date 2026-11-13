//
//  NSPredicate.swift
//  swift-mh
//
//  Created by Malcolm Hall on 31/07/2026.
//
import Foundation

extension NSPredicate {
    static var `false`: NSPredicate {
        NSPredicate(value: false) // under the hood this is also a constant not a new instance
    }
}
