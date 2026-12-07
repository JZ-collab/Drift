// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Drift",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "Drift", targets: ["Drift"])],
    targets: [.executableTarget(name: "Drift", exclude: ["Resources"])]
)
