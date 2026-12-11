// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CapacitorWebdavHttp",
    platforms: [.iOS(.v15)],
    products: [
        .library(
            name: "CapacitorWebdavHttp",
            targets: ["WebDavHttpPlugin"])
    ],
    dependencies: [
        .package(url: "https://github.com/ionic-team/capacitor-swift-pm.git", from: "8.0.0")
    ],
    targets: [
        .target(
            name: "WebDavHttpPlugin",
            dependencies: [
                .product(name: "Capacitor", package: "capacitor-swift-pm"),
                .product(name: "Cordova", package: "capacitor-swift-pm")
            ],
            path: "ios/Sources/WebDavHttpPlugin"),
        .testTarget(
            name: "WebDavHttpPluginTests",
            dependencies: ["WebDavHttpPlugin"],
            path: "ios/Tests/WebDavHttpPluginTests")
    ]
)
