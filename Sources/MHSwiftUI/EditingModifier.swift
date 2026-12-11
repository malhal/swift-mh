//
//  EditingModifier.swift
//  swift-mh
//
//  Created by Malcolm Hall on 11/12/2026.
//

import SwiftUI

extension View {
    /// Ends a form's editing: on macOS when focus leaves its fields, on iOS when edit mode is
    /// turned off, and on both when Return is pressed in any field (on macOS the field keeps focus,
    /// with its text selected). See `EditingModifier`.
    public func editing<FocusValue: Hashable>(
        focusedField: FocusState<FocusValue?>.Binding,
        endEditing: @escaping () -> Void
    ) -> some View {
        modifier(EditingModifier(focusedField: focusedField, endEditing: endEditing))
    }
}


/// Decides when a form's editing begins and ends.
///
/// On macOS, editing is while a field is focused: it begins when one is, and ends when focus
/// leaves the fields. On iOS, it's while in edit mode, turned on by the Edit button this adds to
/// the toolbar (so put the form in a `NavigationStack`) or by double tapping a row with
/// `beginsEditingOnDoubleTap(focusing:in:)`.
/// Return in any field ends editing. On macOS the field keeps focus, with its text selected, as
/// AppKit does: focusing nothing would make the window first responder, outside any undo scope
/// around the form, so Undo would no longer reach the form's history. On iOS it turns edit mode off.
struct EditingModifier<FocusValue: Hashable>: ViewModifier {
    var focusedField: FocusState<FocusValue?>.Binding
  //  let beginEditing: () -> Void
    let endEditing: () -> Void

    #if os(iOS)
    @State private var editMode: EditMode = .inactive
    #endif

    func body(content: Content) -> some View {
        content
            .onSubmit {
                // Return in any field ends editing. Here, not in onChange: on macOS the focus
                // state doesn't change, as the field stays focused.
                endEditing()
                #if os(iOS)
                focusedField.wrappedValue = nil
                editMode = .inactive
                #endif
            }
            #if os(macOS)
            // No onAppear beginning editing for a field already focused: a field focused when the
            // window opens still changes the focus state from nil, which onChange sees, while one
            // the focus state reads again when a tab reappears is stale, so onAppear began editing
            // with a new draft that an undo then left out of date.
            .onChange(of: focusedField.wrappedValue) { oldValue, newValue in
                print("focus \(String(describing: oldValue)) -> \(String(describing: newValue))")    // debug
                if newValue == nil {
                    endEditing()    // focus left the fields, e.g. a click elsewhere
                } //else if oldValue == nil {
             ///       beginEditing()    // a field was focused; Tab between fields keeps editing
             //   }
            }
            #else
            .onChange(of: editMode) {
                // Edit begins editing and Done ends it, even while no field is focused, e.g.
                // after the keyboard is dismissed.
                if editMode.isEditing {
                   // beginEditing()
                } else {
                    endEditing()
                }
            }
            .toolbar {
                EditButton()    // iOS only: macOS has no edit mode
            }
            // After the Edit button and the rows, and inside the caller's NavigationStack, which
            // gives its content its own edit mode, so they use this one.
            .environment(\.editMode, $editMode)
            #endif
    }
}
