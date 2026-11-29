// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "libgit2-xcframework",
    platforms: [
        .macOS(.v12),
        .iOS(.v15),
        .macCatalyst(.v15),
    ],
    products: [
        .library(name: "Clibgit2", targets: ["Clibgit2"]),
        .library(name: "Clibgit2Dynamic", type: .dynamic, targets: ["Clibgit2"]),
    ],
    targets: [
        .binaryTarget(
            name: "libgit2",
            url: "https://github.com/Zach677/libgit2-xcframework/releases/download/upstream.49e408b3208b.1/libgit2.xcframework.zip",
            checksum: "eded446bfba28a3f942016a7f6774d32b55bcb9716ae20204ba83cdcafb8db81"
        ),
        .target(
            name: "Clibgit2",
            dependencies: ["libgit2"],
            linkerSettings: [
                .linkedLibrary("z"),
                .linkedLibrary("iconv"),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("Security"),
            ]
        ),
        .testTarget(
            name: "Clibgit2Tests",
            dependencies: ["Clibgit2"]
        ),
    ]
)
