// swift-tools-version: 6.0

import Foundation
import PackageDescription

// Script/build.sh leaves a freshly built xcframework in BinaryTarget/ (gitignored).
// Prefer it when present so local builds and pre-release CI jobs test the new archive
// before publishing a release tag.
let localXCFramework = "BinaryTarget/libgit2.xcframework"
let localXCFrameworkExists = FileManager.default.fileExists(
    atPath: URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent(localXCFramework)
        .path
)

let libgit2Target: Target = localXCFrameworkExists
    ? .binaryTarget(name: "libgit2", path: localXCFramework)
    : .binaryTarget(
        name: "libgit2",
        url: "https://github.com/Zach677/libgit2-xcframework/releases/download/upstream.49e408b3208b.1/libgit2.xcframework.zip",
        checksum: "eded446bfba28a3f942016a7f6774d32b55bcb9716ae20204ba83cdcafb8db81"
    )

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
        libgit2Target,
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
