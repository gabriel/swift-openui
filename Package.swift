// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "swift-openui",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "OpenUI", targets: ["OpenUI"]),
        .executable(name: "OpenUIDemos", targets: ["OpenUIDemos"]),
    ],
    targets: [
        .target(name: "OpenUI"),
        .executableTarget(name: "OpenUIDemos", dependencies: ["OpenUI"]),
        .testTarget(name: "OpenUITests", dependencies: ["OpenUI"]),
    ]
)
