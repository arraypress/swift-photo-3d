// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Photo3D",
    platforms: [.macOS(.v15)],
    products: [
        // Photos in, a textured 3D model out: a round object from one
        // photo, anything from many photos or a video.
        .library(name: "Photo3D", targets: ["Photo3D"]),
    ],
    targets: [
        // Seconds of arithmetic behind `async` calls: the nonsending default
        // stays off, or the work would run on a main-actor caller's thread.
        .target(name: "Photo3D"),
        .testTarget(name: "Photo3DTests", dependencies: ["Photo3D"]),
    ]
)

// Swift 7's import rule, today: a file must import every module whose members
// it uses, rather than leaning on another file's imports.
for target in package.targets where target.type != .system && target.type != .binary && target.type != .plugin {
    target.swiftSettings = (target.swiftSettings ?? []) + [.enableUpcomingFeature("MemberImportVisibility")]
}
