//
//  EquatableFetchDescriptor.swift
//  swift-mh
//
//  Created by Malcolm Hall on 08/11/2026.
//

import Foundation
import SwiftData

/// A `FetchDescriptor` that can be compared, so a view only fetches again when it changes.
///
/// A `Predicate` isn't `Equatable`, so the predicates are compared by their descriptions, which include
/// the values they capture, e.g. `capture1 (Swift.Int): 5`. A captured value whose description doesn't
/// tell two values apart makes them compare equal: a `Date` prints to the second, so two dates less than
/// a second apart do.
///
/// The other properties are compared one by one, because `FetchDescriptor` is only `Equatable` from
/// iOS 26 and macOS 26.
public struct EquatableFetchDescriptor<T: PersistentModel>: Equatable {
    public let fetchDescriptor: FetchDescriptor<T>
    private let predicateDescription: String?

    public init(_ fetchDescriptor: FetchDescriptor<T>) {
        self.fetchDescriptor = fetchDescriptor
        predicateDescription = fetchDescriptor.predicate.map { String(describing: $0) }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        let l = lhs.fetchDescriptor
        let r = rhs.fetchDescriptor
        return lhs.predicateDescription == rhs.predicateDescription
            && l.sortBy == r.sortBy
            && l.fetchLimit == r.fetchLimit
            && l.fetchOffset == r.fetchOffset
            && l.includePendingChanges == r.includePendingChanges
            && l.propertiesToFetch == r.propertiesToFetch
            && l.relationshipKeyPathsForPrefetching == r.relationshipKeyPathsForPrefetching
    }
}
