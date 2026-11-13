// swift-tools-version: 5.9
import PackageDescription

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
            ]
        ),
        .target(name: "MHFoundation"),
        .target(name: "MHSwiftData",
                dependencies: ["MHFoundation"]
               ),
        .target(name: "MHCoreData"),
        .target(
            name: "MHSwiftUI",
            dependencies: ["MHFoundation"]
        )
    ]
)
