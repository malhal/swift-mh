//
//  LocalizedStringResource+SwiftUI.swift
//  swift-mh
//
//  Created by Malcolm Hall on 19/02/2026.
//
import SwiftUI
import MHFoundation

public extension Bundle {
    /// SwiftUI's framework bundle. This module links SwiftUI, so it's always loaded.
    static let swiftUI = Bundle(identifier: "com.apple.SwiftUI")!
}

public extension LocalizedStringResource.BundleDescription {
    
    /// Strings from SwiftUI's own tables, e.g. the standard menu titles.
    struct SwiftUI {
        static var bundle: LocalizedStringResource.BundleDescription {
            .atURL(Bundle.swiftUI.bundleURL)
        }
        
        public var mainMenu: MainMenu { .init() }
        
        public struct MainMenu {
            
            static let table = "MainMenu"
            
            // Static key
            public func edit() -> LocalizedStringResource { self("Edit") }
            
            // Dynamic call
            public func callAsFunction(_ value: String.LocalizationValue) -> LocalizedStringResource {
                bundle.localizedStringResource(value, table: Self.table)
            }
            
            /// "About <name>", where the name is `name` if given, else the app's display name, else its
            /// bundle name.
            public func about(name: LocalizedStringResource? = nil) -> LocalizedStringResource {
                let infoPlist = LocalizedStringResource.infoPlist()
                let resolvedName = name
                    ?? infoPlist.bundleDisplayName
                    ?? infoPlist.bundleName
                    ?? self("App")
                
                // Interpolated, so it looks up SwiftUI's "About %@".
                return self("About \(resolvedName)")
            }
        }
    }
}

public extension LocalizedStringResource {
    // Lets Text(.swiftUI.mainMenu.edit()) work, because the compiler sees 'swiftUI' as a static
    // property returning a specific type.
    static var swiftUI: BundleDescription.SwiftUI {
        .init()
    }
}
