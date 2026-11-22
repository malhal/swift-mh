// swift-tools-version: 6.0
import PackageDescription

let sharedSwiftSettings: [SwiftSetting] = [
    
]

let package = Package(
    name: "swift-mh",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        // Individual modular products
        .library(name: "MH", targets: ["MH"]),
        .library(name: "MHFoundation", targets: ["MHFoundation"]),
        .library(name: "MHSwiftUI", targets: ["MHSwiftUI"]),
        .library(name: "MHSwiftData", targets: ["MHSwiftData"]),
        .library(name: "MHCoreData", targets: ["MHCoreData"]),
    ],
    
    dependencies: [
        // Add external SPM dependencies here if needed
    ],
    
    targets: [
        // Umbrella target aggregating sub-modules
        .target(
            name: "MH",
            dependencies: [
                "MHFoundation",
                "MHSwiftUI",
                "MHSwiftData",
                "MHCoreData"
            ],
            swiftSettings: sharedSwiftSettings
        ),
        .target(name: "MHFoundation",
                swiftSettings: sharedSwiftSettings),
        .target(name: "MHSwiftData",
                dependencies: ["MHFoundation", "MHSwiftUI"],
                swiftSettings: sharedSwiftSettings
               ),
        .target(name: "MHCoreData",
                dependencies: ["MHFoundation"],
                swiftSettings: sharedSwiftSettings),
        .target(
            name: "MHSwiftUI",
            dependencies: ["MHFoundation"],
            swiftSettings: sharedSwiftSettings
        )
    ],
    swiftLanguageModes: [.v6],
)
