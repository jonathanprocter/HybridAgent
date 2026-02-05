// swift-tools-version:6.1
import PackageDescription

let package = Package(
    name: "HybridAgent",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "HybridAgentCore",
            targets: ["HybridAgentCore"]
        )
    ],
    dependencies: [
        // MLX Swift LM — provides MLXLLM and MLXLMCommon
        .package(url: "https://github.com/ml-explore/mlx-swift-lm", branch: "main"),
    ],
    targets: [
        .target(
            name: "HybridAgentCore",
            dependencies: [
                .product(name: "MLXLLM", package: "mlx-swift-lm"),
                .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
            ],
            path: "HybridAgent/Sources"
        )
    ]
)
