// swift-tools-version: 6.2
import Foundation
import PackageDescription

// Specs, their drawings and their measures live next to the code they describe. SwiftPM wants to hear about every file that is not code.
let library = Context.packageDirectory + "/Sources/AppDesignSystem"
let specs = (FileManager.default.enumerator(atPath: library)?.compactMap { $0 as? String } ?? [])
    .filter { $0.contains(".spec.") || $0.hasSuffix(".measures.json") }

let package = Package(
    name: "AppDesignSystem",
    defaultLocalization: "zh-Hant",
    platforms: [.iOS(.v26)],
    products: [
        // The components. An app adds this one.
        .library(name: "AppDesignSystem", targets: ["AppDesignSystem"]),
        // Lets a screen report its real sizes and tokens while it is being recorded for Storybook. Does nothing in release builds.
        .library(name: "SpecRecorder", targets: ["SpecRecorder"]),
        // Takes the pictures for Storybook. Only UI tests add this one: it needs XCTest.
        .library(name: "SpecRecorderTesting", targets: ["SpecRecorderTesting"]),
    ],
    targets: [
        .target(name: "SpecRecorder"),
        .target(name: "SpecRecorderTesting"),
        .target(
            name: "AppDesignSystem",
            dependencies: ["SpecRecorder"],
            exclude: specs,
            resources: [.process("Resources")]
        ),
    ]
)
