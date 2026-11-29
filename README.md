# libgit2-xcframework

Static `libgit2.xcframework` packaged for Swift Package Manager, exposing the C API as module `Clibgit2`.

## Scope (v1)

- **Upstream**: pinned to the `libgit2` 1.9.x series (`Upstream.versions`).
- **Transport**: HTTPS only through Apple `SecureTransport` (TLS), `CommonCrypto` (SHA-256), and `CollisionDetection` (SHA-1). SSH (`libssh2` + OpenSSL) is deferred to v2.
- **Platforms**:
  - iOS (`iphoneos`, 15.0+, `arm64`)
  - iOS Simulator (`iphonesimulator`, 15.0+, `arm64` + `x86_64`)
  - macOS (`macosx`, 12.0+, `arm64` + `x86_64`)
  - Mac Catalyst (`maccatalyst`, 15.0+, `arm64` + `x86_64`)
- **System dependencies**: `libz`, `libiconv`, `CoreFoundation`, `Security` (linked from Apple SDKs; no vendored TLS or zlib).

## Usage

Add the package in SwiftPM and import `Clibgit2`:

```swift
import Clibgit2
```

## Local Build and Test

Requires Xcode, CMake, and Ninja (`brew install cmake ninja`).

```bash
./Script/build.sh
./Script/test.sh
```

`Script/build.sh` places an unzipped copy in `BinaryTarget/libgit2.xcframework` (gitignored). `Script/test.sh` temporarily switches `Package.swift` to that local archive during testing and restores `Package.swift` on exit, keeping the published manifest free of filesystem checks.

## CI

- `.github/workflows/build.yml` checks for new `libgit2` 1.9.x releases daily, builds all four slices, verifies all four Apple destinations plus HTTPS shallow-clone tests, and publishes a release only after verification passes. When upstream has no new release for 45 days, a keepalive commit prevents GitHub Actions from disabling the schedule.
- `.github/workflows/test.yml` builds all four destinations and runs `swift test` on release tags and weekly schedules.

## License

The packaging scripts and SwiftPM manifest are licensed under the MIT License. The compiled archive redistributes `libgit2` (GPLv2 with linking exception) and its compiled dependencies (`xdiff`, `llhttp`, `sha1dc`, `wildmatch`, `xoroshiro256**`). Full license texts are in `LICENSE` and inside `libgit2.xcframework/Licenses/`.
