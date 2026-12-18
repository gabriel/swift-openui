// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "swift-openui",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "OpenUI", targets: ["OpenUI"]),
        .executable(name: "OpenUIDemos", targets: ["OpenUIDemos"]),
    ],
    dependencies: [
        .package(url: "https://github.com/gabriel/swift-forms-ui.git", from: "0.1.0"),
        .package(url: "https://github.com/gabriel/swiftui-routes.git", from: "0.4.0"),
        .package(url: "https://github.com/gabriel/swift-toast.git", from: "0.1.1"),
    ],
    targets: [
        .target(name: "OpenUI"),
        .executableTarget(name: "OpenUIDemos", dependencies: [
            "OpenUI",
            .product(name: "FormsUI", package: "swift-forms-ui"),
            .product(name: "SwiftUIRoutes", package: "swiftui-routes"),
            .product(name: "ToastUI", package: "swift-toast", condition: .when(platforms: [.macOS])),
        ]),
        .testTarget(name: "OpenUITests", dependencies: ["OpenUI"]),
    ]
)
