//
//  File.swift
//  swift-mh
//
//  Created by Malcolm Hall on 28/09/2026.
//

import Foundation

extension Set {
    /// Generic subscript that maps element presence to a Bool
    public subscript(contains element: Element) -> Bool {
        get {
            self.contains(element)
        }
        set {
            if newValue {
                self.insert(element)
            } else {
                self.remove(element)
            }
        }
    }
}
