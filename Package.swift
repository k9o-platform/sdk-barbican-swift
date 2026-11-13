// swift-tools-version: 5.9
import Foundation
import PackageDescription

// K9OBarbican — the free, embeddable L2 guardrail (Barbican) for iOS and macOS.
//
// A thin wrapper over the uniffi-generated Swift binding of the Rust engine
// (`k9o-keep-core`, crate `ffi-uniffi`). The engine verifies every signed
// ruleset itself; this package does no crypto and holds no key.
//
// BUILD ARTIFACTS (gitignored, produced by scripts/build-native.sh or CI):
//   - Sources/K9OBarbican/Generated/k9o_keep_core_ffi_uniffi.swift
//   - Frameworks/k9o_keep_core_ffi_uniffiFFI.xcframework
//
// When the xcframework is ABSENT (or K9O_BARBICAN_NO_NATIVE=1) the native
// target and the generated sources are left out and the `K9O_NATIVE` flag is
// not set: the package still builds, and `Barbican()` throws
// `BarbicanError.engineMissing` instead of the build failing.
let packageDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path
let forceNoNative = ProcessInfo.processInfo.environment["K9O_BARBICAN_NO_NATIVE"] == "1"
let hasNative = !forceNoNative && FileManager.default.fileExists(
    atPath: packageDir + "/Frameworks/k9o_keep_core_ffi_uniffiFFI.xcframework")

var barbicanDeps: [Target.Dependency] = []
var barbicanExclude: [String] = []
var barbicanSettings: [SwiftSetting] = []
var extraTargets: [Target] = []
if hasNative {
    extraTargets.append(.binaryTarget(
        name: "k9o_keep_core_ffi_uniffiFFI",
        path: "Frameworks/k9o_keep_core_ffi_uniffiFFI.xcframework"
    ))
    barbicanDeps.append("k9o_keep_core_ffi_uniffiFFI")
    barbicanSettings.append(.define("K9O_NATIVE"))
} else {
    barbicanExclude.append("Generated")
}

let package = Package(
    name: "K9OBarbican",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
    ],
    products: [
        .library(name: "K9OBarbican", targets: ["K9OBarbican"]),
    ],
    targets: extraTargets + [
        .target(
            name: "K9OBarbican",
            dependencies: barbicanDeps,
            path: "Sources/K9OBarbican",
            exclude: barbicanExclude,
            swiftSettings: barbicanSettings
        ),
    ]
)
