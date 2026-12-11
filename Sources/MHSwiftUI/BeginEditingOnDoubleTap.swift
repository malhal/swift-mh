//
//  BeginEditingOnDoubleTap.swift
//  MHSwiftUI
//
//  Created by Malcolm Hall on 10/12/2026.
//

import SwiftUI

extension View {
    /// On iOS, a double tap on this view, while not in edit mode, turns edit mode on and focuses
    /// `field` once it's enabled. Use it on a row whose field can only be edited in edit mode, e.g.
    /// one styled with `.labeledContentStyle(.editableInEditMode)`. On macOS, which has no edit
    /// mode, it does nothing.
    public func beginsEditingOnDoubleTap<FocusValue: Hashable>(focusing field: FocusValue, in focusedField: FocusState<FocusValue?>.Binding) -> some View {
        modifier(BeginEditingOnDoubleTap(field: field, focusedField: focusedField))
    }
}

private struct BeginEditingOnDoubleTap<FocusValue: Hashable>: ViewModifier {
    let field: FocusValue
    var focusedField: FocusState<FocusValue?>.Binding
    #if os(iOS)
    @Environment(\.editMode) private var editMode
    /// Whether a double tap turned edit mode on, so the field is focused once it's editable.
    @State private var focusesWhenEditable = false

    private var isEditing: Bool {
        editMode?.wrappedValue.isEditing == true
    }
    #endif

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .contentShape(.rect)    // the whole row, including the gap between the title and the value
            .gesture(TapGesture(count: 2).onEnded { beginEditing() }, isEnabled: !isEditing)
            .onChange(of: isEditing) {
                // The field is enabled now, so it can take the focus it couldn't while disabled.
                if isEditing, focusesWhenEditable {
                    focusedField.wrappedValue = field
                }
                focusesWhenEditable = false
            }
        #else
        content
        #endif
    }

    #if os(iOS)
    /// Turns edit mode on, with `field` focused once it's enabled: focusing it here, while it's
    /// still disabled, does nothing.
    private func beginEditing() {
        focusesWhenEditable = true
        editMode?.wrappedValue = .active
    }
    #endif
}
