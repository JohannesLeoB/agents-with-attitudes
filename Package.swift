// swift-tools-version: 6.2
import PackageDescription

let strict: [SwiftSetting] = [
    .treatAllWarnings(as: .error),
    .swiftLanguageMode(.v6),
]

let package = Package(
    name: "ALFA",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [
        .library(name: "Core", targets: ["Core"]),
        .library(name: "Design", targets: ["Design"]),
        .library(name: "Shell", targets: ["Shell"]),
        .library(name: "Storage", targets: ["Storage"]),
        .library(name: "Estimate", targets: ["Estimate"]),
        .library(name: "Hub", targets: ["Hub"]),
        .library(name: "Assistant", targets: ["Assistant"]),
        .library(name: "Mail", targets: ["Mail"]),
        .library(name: "Google", targets: ["Google"]),
        .library(name: "Microsoft", targets: ["Microsoft"]),
        .library(name: "Airtable", targets: ["Airtable"]),
        .library(name: "ClickUp", targets: ["ClickUp"]),
        .library(name: "Sevdesk", targets: ["Sevdesk"]),
        .library(name: "Clockodo", targets: ["Clockodo"]),
        .library(name: "Shipping", targets: ["Shipping"]),
        .library(name: "Chrome", targets: ["Chrome"]),
        .library(name: "Stash", targets: ["Stash"]),
        .library(name: "Project", targets: ["Project"]),
        .library(name: "Draws", targets: ["Draws"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift", exact: "6.29.3"),
    ],
    targets: [
        .target(name: "Core", path: "Sources/Core", swiftSettings: strict),
        .target(name: "Design", path: "Sources/Design", swiftSettings: strict),
        .target(name: "Shell", dependencies: ["Design"], path: "Sources/Shell", swiftSettings: strict),
        .target(
            name: "Storage",
            dependencies: ["Core", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Sources/Storage",
            swiftSettings: strict
        ),
        .target(
            name: "Hub",
            dependencies: ["Core", "Design", "Storage", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Sources/Hub",
            swiftSettings: strict
        ),
        .target(
            name: "Mail",
            dependencies: ["Core", "Design", "Shell", "Storage", "Hub", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Sources/Mail",
            swiftSettings: strict
        ),
        .target(
            name: "Estimate",
            dependencies: ["Core", "Storage", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Sources/Estimate",
            swiftSettings: strict
        ),
        .target(
            name: "Assistant",
            dependencies: ["Core", "Design", "Storage", "Hub", "Estimate", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Sources/Assistant",
            swiftSettings: strict
        ),
        .target(
            name: "Google",
            dependencies: ["Core", "Hub", "Mail", "Assistant"],
            path: "Sources/Connectors/Google",
            swiftSettings: strict
        ),
        .target(
            name: "Microsoft",
            dependencies: ["Core", "Hub", "Mail", "Assistant"],
            path: "Sources/Connectors/Microsoft",
            swiftSettings: strict
        ),
        .target(
            name: "Airtable",
            dependencies: ["Core", "Hub", "Assistant", "Estimate"],
            path: "Sources/Connectors/Airtable",
            swiftSettings: strict
        ),
        .target(
            name: "ClickUp",
            dependencies: ["Hub", "Assistant"],
            path: "Sources/Connectors/ClickUp",
            swiftSettings: strict
        ),
        .target(
            name: "Sevdesk",
            dependencies: ["Hub", "Assistant", "Storage", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Sources/Connectors/Sevdesk",
            swiftSettings: strict
        ),
        .target(
            name: "Clockodo",
            dependencies: ["Core", "Hub", "Assistant", "Storage", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Sources/Connectors/Clockodo",
            swiftSettings: strict
        ),
        .target(
            name: "Shipping",
            dependencies: ["Core", "Hub", "Assistant"],
            path: "Sources/Connectors/Shipping",
            swiftSettings: strict
        ),
        .target(
            name: "Chrome",
            dependencies: ["Core", "Design", "Shell"],
            path: "Sources/Chrome",
            swiftSettings: strict
        ),
        .target(
            name: "Stash",
            dependencies: ["Core", "Design", "Shell", "Chrome"],
            path: "Sources/Stash",
            swiftSettings: strict
        ),
        .target(
            name: "Project",
            dependencies: ["Core", "Hub"],
            path: "Sources/Project",
            swiftSettings: strict
        ),
        .target(
            name: "Draws",
            dependencies: ["Core", "Project"],
            path: "Sources/Draws",
            swiftSettings: strict
        ),
        .testTarget(name: "DrawsProbe", dependencies: ["Draws"], path: "Tests/DrawsProbe"),
        .testTarget(name: "CoreTests", dependencies: ["Core"], path: "Tests/CoreTests", swiftSettings: strict),
        .testTarget(name: "StashTests", dependencies: ["Stash", "Core"], path: "Tests/StashTests", swiftSettings: strict),
        .testTarget(name: "DesignTests", dependencies: ["Design"], path: "Tests/DesignTests", swiftSettings: strict),
        .testTarget(name: "ShellTests", dependencies: ["Shell", "Core"], path: "Tests/ShellTests", swiftSettings: strict),
        .testTarget(
            name: "StorageTests",
            dependencies: ["Storage", "Core", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Tests/StorageTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "HubTests",
            dependencies: ["Hub", "Core", "Design", "Storage", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Tests/HubTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "MailTests",
            dependencies: ["Mail", "Core", "Design", "Shell", "Storage", "Hub", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Tests/MailTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "EstimateTests",
            dependencies: ["Estimate", "Core", "Storage", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Tests/EstimateTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "AssistantTests",
            dependencies: ["Assistant", "Core", "Hub", "Estimate", "Storage", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Tests/AssistantTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "GoogleTests",
            dependencies: ["Google", "Core", "Hub", "Mail", "Assistant", "Storage"],
            path: "Tests/GoogleTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "MicrosoftTests",
            dependencies: ["Microsoft", "Core", "Hub", "Mail", "Assistant"],
            path: "Tests/MicrosoftTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "AirtableTests",
            dependencies: ["Airtable", "Core", "Hub", "Assistant", "Estimate", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Tests/AirtableTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "ClickUpTests",
            dependencies: ["ClickUp", "Core", "Hub", "Assistant", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Tests/ClickUpTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "SevdeskTests",
            dependencies: ["Sevdesk", "Core", "Hub", "Assistant", "Storage"],
            path: "Tests/SevdeskTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "ClockodoTests",
            dependencies: ["Clockodo", "Core", "Hub", "Assistant", "Storage", .product(name: "GRDB", package: "GRDB.swift")],
            path: "Tests/ClockodoTests",
            swiftSettings: strict
        ),
        .testTarget(
            name: "ShippingTests",
            dependencies: ["Shipping", "Core", "Hub", "Assistant"],
            path: "Tests/ShippingTests",
            swiftSettings: strict
        ),
    ]
)
