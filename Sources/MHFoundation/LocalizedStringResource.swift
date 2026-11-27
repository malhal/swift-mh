//
//  LocalizedStringResource.swift
//  swift-mh
//
//  Created by Malcolm Hall on 19/02/2026.
//
import Foundation

public extension LocalizedStringResource.BundleDescription {
    
    func localizedStringResource(_ keyAndValue: String.LocalizationValue, table: String) -> LocalizedStringResource {
        LocalizedStringResource(keyAndValue, table: table, bundle: self)
    }
    
    /// Strings from a bundle's InfoPlist table, e.g. its localized name.
    struct InfoPlist {
        let bundle: Bundle
        static let table = "InfoPlist"
        
        /// The bundle's `CFBundleName`, localized, or nil if its Info.plist doesn't have one.
        public var bundleName: LocalizedStringResource? {
            // Falls back to the Info.plist value, rather than the key, when the InfoPlist table
            // doesn't localize it.
            guard let name = bundle.name else { return nil }
            return LocalizedStringResource("CFBundleName", defaultValue: "\(name)", table: Self.table, bundle: bundle)
        }
        
        /// The bundle's `CFBundleDisplayName`, localized, or nil if its Info.plist doesn't have one.
        public var bundleDisplayName: LocalizedStringResource? {
            guard let displayName = bundle.displayName else { return nil }
            return LocalizedStringResource("CFBundleDisplayName", defaultValue: "\(displayName)", table: Self.table, bundle: bundle)
        }
        
        public func callAsFunction(_ keyAndValue: CFString) -> LocalizedStringResource {
            self(String.LocalizationValue(keyAndValue as String))
        }
        
        public func callAsFunction(_ keyAndValue: String.LocalizationValue) -> LocalizedStringResource {
            LocalizedStringResource(keyAndValue, table: Self.table, bundle: bundle)
        }
    }
}

public extension LocalizedStringResource {
    static func infoPlist(for bundle: Bundle = .main) -> BundleDescription.InfoPlist {
        .init(bundle: bundle)
    }
}
