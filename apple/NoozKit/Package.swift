// swift-tools-version:5.9
// NoozKit: the rules in native/src, run by JavaScriptCore, over SQLite and URLSession.
// No interface code, so it is tested on macOS without a simulator.
import PackageDescription

let package = Package(
    name: "NoozKit",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "NoozKit", targets: ["NoozKit"]), .library(name: "NoozGlance", targets: ["NoozGlance"])],
    targets: [
        // What the widgets may know. It has no engine in it.
        .target(name: "NoozGlance"),
        // nooz.js is put beside bridge.js by apple/scripts/stage.sh.
        .target(name: "NoozKit", dependencies: ["NoozGlance"], resources: [.copy("Resources/bridge.js"), .copy("Resources/nooz.js")]),
        .testTarget(name: "NoozKitTests", dependencies: ["NoozKit"]),
    ]
)
