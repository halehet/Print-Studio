// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PrintStudio",
    platforms: [.macOS(.v13)],
    targets: [
        .target(
            name: "CLcms2",
            path: "Sources/CLcms2",
            exclude: ["LICENSE-lcms2.txt"],
            cSettings: [.define("CMS_NO_REGISTER_KEYWORD")]
        ),
        .executableTarget(
            name: "PrintStudio",
            dependencies: ["CLcms2"],
            path: "Sources/PrintStudio"
        ),
        .testTarget(name: "PrintStudioTests", dependencies: ["PrintStudio"]),
    ]
)
