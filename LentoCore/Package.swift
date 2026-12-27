// swift-tools-version: 6.2
import PackageDescription

// LentoCore is deliberately free of SwiftUI, HealthKit, EventKit and UIKit.
// Everything in here is the specification an Android implementation has to match.
let package = Package(
    name: "LentoCore",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [.library(name: "LentoCore", targets: ["LentoCore"])],
    targets: [
        .target(name: "LentoCore"),
        .testTarget(name: "LentoCoreTests", dependencies: ["LentoCore"]),
    ]
)
