//
//  EditableTextRow.swift
//  swift-mh
//
//  Created by Malcolm Hall on 06/12/2026.
//


//
//  EditableTextRow.swift
//  MHSwiftUI
//
//  Created by Malcolm Hall on 06/12/2026.
//

import SwiftUI

/// A labeled text field in a form. On iOS it can only be edited in edit mode, which a double tap
/// on the row turns on, focusing its field. On macOS it can always be edited.
public struct EditableTextRow<FocusValue: Hashable>: View {
    let title: LocalizedStringKey
    @Binding var value: String
    /// This row's value in `focusedField`.
    let field: FocusValue
    var focusedField: FocusState<FocusValue?>.Binding
    #if os(iOS)
    @Environment(\.editMode) private var editMode
    /// Whether a double tap turned edit mode on, so the field is focused once it's editable.
    @State private var focusesWhenEditable = false
    #endif

    /// Whether the field can be edited, which greys the title rather than the value: on iOS,
    /// only in edit mode, and on macOS, always.
    private var isEditable: Bool {
        #if os(iOS)
        editMode?.wrappedValue.isEditing == true
        #else
        true
        #endif
    }
    
    public init(title: LocalizedStringKey, value: Binding<String>, field: FocusValue, focusedField: FocusState<FocusValue?>.Binding) {
        self.title = title
        self._value = value
        self.field = field
        self.focusedField = focusedField
    }
    
    public var body: some View {
        LabeledContent {
            TextField(title, text: $value, prompt: Text(title))
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .focused(focusedField, equals: field)
                .foregroundStyle(isEditable ? .primary : .secondary)
                .disabled(!isEditable)    // only the field, so the row can still be double tapped
        } label: {
            Text(title)
                .foregroundStyle(isEditable ? .secondary : .primary)
        }
        #if os(iOS)
        .contentShape(.rect)    // the whole row, including the gap between the title and the value
        .gesture(TapGesture(count: 2).onEnded { beginEditing() }, isEnabled: !isEditable)
        .onChange(of: isEditable) {
            // The field is enabled now, so it can take the focus it couldn't while disabled.
            if isEditable, focusesWhenEditable {
                focusedField.wrappedValue = field
            }
            focusesWhenEditable = false
        }
        #endif
    }

    #if os(iOS)
    /// Turns edit mode on, with this row's field focused once it's enabled: focusing it here,
    /// while it's still disabled, does nothing.
    private func beginEditing() {
        focusesWhenEditable = true
        editMode?.wrappedValue = .active
    }
    #endif
}
