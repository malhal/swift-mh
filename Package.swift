// swift-tools-version: 6.2
import PackageDescription


let package = Package(
    name: "swift-mh",
    platforms: [
        .iOS("17.4"),      // Predicate's description, which EquatableFetchDescriptor compares
        .macOS("14.4")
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
                dependencies: ["MHFoundation", "MHSwiftUI"]
               ),
        .target(name: "MHCoreData",
                dependencies: ["MHFoundation"]),
        .target(
            name: "MHSwiftUI",
            dependencies: ["MHFoundation"]
        )
    ],
    swiftLanguageModes: [.v6],
)
