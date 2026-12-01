////
////  FocusModifier.swift
////  swift-mh
////
////  Inspired by https://livsycode.com/swift/simplifying-focus-management-in-swiftui-with-a-custom-viewmodifier/
////
////
//import SwiftUI
//
//extension View {
//    /// Like `focused(_:equals:)`, but the focus can be kept outside the view, e.g. in an object,
//    /// since `@FocusState` only works as a view property.
//    ///
//    /// Each use has its own Boolean `@FocusState`, and Boolean focus is true when the view *or any
//    /// view inside it* has focus (see "Nest focusable views" in the `FocusState` documentation). So
//    /// don't use it on a view that contains other views using it with the same binding: e.g. a
//    /// `.focusable()` Form containing a text field. Clicking the field sets the binding to the
//    /// field's value, then the Form's Boolean turns true too, as it contains focus, and sets the
//    /// binding to the Form's value, which takes focus away from the field. Give the container its
//    /// own `@FocusState` instead. (`focused(_:equals:)` with one shared `@FocusState` doesn't have
//    /// this problem: it can tell the container having focus from something in it having focus.)
//    ///
//    /// Use it on the focusable view itself, not a view wrapping it: on a wrapper, setting the
//    /// binding may not move focus into the view inside.
//    public func isFocused2<T: Hashable>(
//        _ binding: Binding<T?>,
//        equals value: T
//    ) -> some View {
//        
//        modifier(
//            FocusModifier(
//                binding: binding,
//                value: value
//            )
//        )
//    }
//}
//
//private struct FocusModifier<T: Hashable>: ViewModifier {
//    @Binding var binding: T?
//    let value: T
//    @FocusState private var focused: Bool
//
//    func body(content: Content) -> some View {
//        content
//            .focused($focused)
//            .onAppear {
//                // The binding may already be this value before the view appears.
//                if binding == value {
//                    focused = true
//                }
//            }
//            .onChange(of: binding) { _, newValue in
//                focused = (newValue == value)
//            }
//            .onChange(of: focused) { _, newValue in
//                if newValue {
//                    binding = value
//                } else if binding == value {
//                    binding = nil
//                }
//            }
//    }
//}
