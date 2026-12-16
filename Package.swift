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
            url: "https://github.com/Zach677/libgit2-xcframework/releases/download/upstream.22ebbe6b0404.1/libgit2.xcframework.zip",
            checksum: "17fc10f8f49f6e815bab1e53c8cade9b7eacdc853a5957e6dfa25c004d2c784d"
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
