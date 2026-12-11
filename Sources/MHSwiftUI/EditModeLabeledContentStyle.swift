//
//  EditModeLabeledContentStyle.swift
//  MHSwiftUI
//
//  Created by Malcolm Hall on 10/12/2026.
//

import SwiftUI

/// A style for labeled content that can only be edited in edit mode, e.g. a `TextField`: on iOS
/// the content is disabled outside edit mode, and on macOS it can always be edited. Greys the label
/// while editable and the content while not. To turn edit mode on with a double tap on a row, use
/// `beginsEditingOnDoubleTap(focusing:in:)`.
///
/// Apply it to the section of editable rows, not the whole form, or read-only labeled content
/// greys too.
public struct EditModeLabeledContentStyle: LabeledContentStyle {
    #if os(iOS)
    @Environment(\.editMode) private var editMode
    #endif

    public init() {}

    /// Whether the content can be edited: on iOS, only in edit mode, and on macOS, always.
    private var isEditable: Bool {
        #if os(iOS)
        editMode?.wrappedValue.isEditing == true
        #else
        true
        #endif
    }

    public func makeBody(configuration: Configuration) -> some View {
        LabeledContent {
            configuration.content
                .multilineTextAlignment(.trailing)
                .labelsHidden()
                .foregroundStyle(isEditable ? .primary : .secondary)
                .disabled(!isEditable)    // only the content, so the row can still be tapped
        } label: {
            configuration.label
                .foregroundStyle(isEditable ? .secondary : .primary)
        }
    }
}

extension LabeledContentStyle where Self == EditModeLabeledContentStyle {
    /// Content that can only be edited in edit mode on iOS, and always on macOS.
    public static var editableInEditMode: EditModeLabeledContentStyle {
        EditModeLabeledContentStyle()
    }
}
