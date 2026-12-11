//
//  TextChange.swift
//  MHFoundation
//
//  Created by Malcolm Hall on 11/12/2026.
//

/// Where an edit changed a text, in characters: what the old and new text share at the start and
/// at the end is unchanged, and the rest was replaced.
///
/// Used to group typing into steps like `NSTextView` does: an edit that carries on from where the
/// last one left the insertion point is in the same stretch of typing. Known gap: an edit next to
/// the same character (typing "a" between two a's) can't be placed from the text alone.
public struct TextChange: Equatable, Sendable {
    /// The characters the old and new text share at the start, where the change begins.
    public let start: Int
    /// The end of the replaced characters in the old text.
    public let oldEnd: Int
    /// The end of the inserted characters in the new text: the insertion point after the edit.
    public let newEnd: Int

    public init(from oldText: String, to newText: String) {
        let old = Array(oldText)
        let new = Array(newText)
        var start = 0
        while start < old.count, start < new.count, old[start] == new[start] {
            start += 1
        }
        var sharedAtEnd = 0    // not overlapping what's shared at the start
        while sharedAtEnd < old.count - start, sharedAtEnd < new.count - start,
              old[old.count - 1 - sharedAtEnd] == new[new.count - 1 - sharedAtEnd] {
            sharedAtEnd += 1
        }
        self.start = start
        oldEnd = old.count - sharedAtEnd
        newEnd = new.count - sharedAtEnd
    }

    /// Whether this edit carries on from an edit that left the insertion point at `insertionPoint`:
    /// typing or deleting forward from it, or deleting back to it.
    public func continues(from insertionPoint: Int) -> Bool {
        start == insertionPoint || oldEnd == insertionPoint
    }
}
