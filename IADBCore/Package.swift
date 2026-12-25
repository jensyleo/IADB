// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IADBCore",
    platforms: [.macOS(.v15)],
    products: [.library(name: "IADBCore", targets: ["IADBCore"])],
    targets: [
        .target(name: "IADBCore"),
        .testTarget(name: "IADBCoreTests", dependencies: ["IADBCore"]),
    ]
)
