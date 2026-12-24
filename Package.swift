// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MarginVoice",
    platforms: [
        .macOS(.v14),
        .iOS("27.0")
    ],
    products: [
        .library(
            name: "MarginVoiceCore",
            targets: ["MarginVoiceCore"]
        ),
        .library(name: "MarginVoiceUI", targets: ["MarginVoiceUI"]),
        .executable(
            name: "MarginVoice",
            targets: ["MarginVoice"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift.git", from: "1.0.0"),
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0")
    ],
    targets: [
        .target(
            name: "MarginVoiceCore",
            dependencies: [
                .product(name: "WhisperKit", package: "argmax-oss-swift"),
                .product(name: "GRDB", package: "GRDB.swift")
            ],
            path: "Sources/MarginVoiceCore",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .target(
            name: "MarginVoiceUI",
            dependencies: ["MarginVoiceCore"],
            resources: [.process("Art")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "MarginVoice",
            dependencies: [
                "MarginVoiceCore", "MarginVoiceUI"
            ],
            path: "Sources/MarginVoice",
            resources: [
                .process("Resources")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "MarginVoiceCoreTests",
            dependencies: [
                "MarginVoiceCore"
            ],
            path: "Tests/MarginVoiceCoreTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
