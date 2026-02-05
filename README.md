# Hybrid Agent

A two-tier on-device AI system for iPad that combines Apple Foundation Models (~3B) with Qwen3-8B via MLX.

## Architecture

```
┌─────────────────────────────────────────────┐
│              Your iPad App                  │
│                                             │
│  ┌──────────────────────────────────────┐   │
│  │      HybridAgent Coordinator         │   │
│  └──────────┬───────────────┬───────────┘   │
│             │               │               │
│  ┌──────────▼─────┐ ┌──────▼──────────┐    │
│  │  LightAgent    │ │  ModelManager    │    │
│  │  (Apple FMF)   │ │  (Qwen3-8B MLX)  │    │
│  │  ~3B built-in  │ │  ~5GB download   │    │
│  │                │ │                  │    │
│  │  • Routing     │ │  • Deep reason   │    │
│  │  • Quick Q&A   │ │  • Multi-step    │    │
│  │  • Extraction  │ │  • Tool calling  │    │
│  │  • Shortcuts   │ │  • Thinking mode │    │
│  └────────────────┘ └──────────────────┘    │
└─────────────────────────────────────────────┘
```

## Requirements

### Hardware
| iPad Model | RAM | Qwen3-8B Support | Notes |
|------------|-----|------------------|-------|
| iPad Pro M5 (1TB/2TB) | 16GB | ✅ Full | Best option |
| iPad Pro M5 (256GB/512GB) | 12GB | ✅ Yes | Enable Increased Memory entitlement |
| iPad Pro M4 (1TB/2TB) | 16GB | ✅ Yes | Slightly slower |
| iPad Pro M4 (256GB/512GB) | 8GB | ⚠️ Tight | Use Qwen3-4B instead |
| iPad Air M3 | 8GB | ⚠️ Tight | Use Qwen3-4B instead |

### Software
- **Xcode 26** (macOS Tahoe)
- **iPadOS 26+** (for Apple Foundation Models)
- **Swift 6.1**

## Setup

### Option 1: Using XcodeGen (Recommended)

1. Install XcodeGen:
   ```bash
   brew install xcodegen
   ```

2. Generate the Xcode project:
   ```bash
   cd ~/Developer/HybridAgent
   xcodegen generate
   ```

3. Open in Xcode:
   ```bash
   open HybridAgent.xcodeproj
   ```

### Option 2: Manual Xcode Setup

1. Create a new Xcode project (SwiftUI App, iPadOS 26+)
2. Add the package dependencies:
   - `https://github.com/ml-explore/mlx-swift` (0.21.0+)
   - `https://github.com/ml-explore/mlx-swift-examples` (main branch)
3. Copy the source files from `HybridAgent/Sources/`
4. Add the entitlements file and configure code signing
5. Set deployment target to iPadOS 26.0

### Critical: Enable Increased Memory Limit

Without this entitlement, iPadOS will kill your app when loading the 8B model.

In Xcode:
1. Select your target → Signing & Capabilities
2. Click "+ Capability"
3. Add "Increased Memory Limit"

Or manually add to your `.entitlements`:
```xml
<key>com.apple.developer.kernel.increased-memory-limit</key>
<true/>
```

## Project Structure

```
HybridAgent/
├── Package.swift              # SPM dependencies
├── project.yml                # XcodeGen configuration
├── README.md
└── HybridAgent/
    ├── Sources/
    │   ├── HybridAgentApp.swift    # App entry point
    │   ├── Models/
    │   │   └── ModelManager.swift  # Qwen3-8B via MLX
    │   ├── Agents/
    │   │   ├── LightAgent.swift    # Apple Foundation Models
    │   │   └── HybridAgent.swift   # Coordinator
    │   ├── Views/
    │   │   └── ContentView.swift   # SwiftUI interface
    │   └── Utilities/
    │       └── Extensions.swift    # Helpers
    └── Resources/
        ├── HybridAgent.entitlements
        └── Info.plist
```

## How It Works

### Tier 1: Apple Foundation Models (LightAgent)
- Built into iPadOS 26, zero download
- Handles routing decisions, quick queries, structured extraction
- Uses `@Generable` for type-safe structured outputs
- Can trigger Shortcuts for device automation

### Tier 2: Qwen3-8B via MLX (ModelManager)
- Downloaded from HuggingFace (~5GB) on first use
- Lazy-loaded to save memory
- Supports thinking mode (`<think>...</think>` blocks)
- Native tool calling via structured JSON

### Routing Logic
1. User sends message
2. LightAgent (Apple FMF) analyzes: simple or complex?
3. Simple → LightAgent responds directly
4. Complex → Loads Qwen3-8B, passes refined prompt
5. Low battery? Forces light mode to save power

## Configuration

```swift
var config = HybridAgentConfig()
config.lowBatteryThreshold = 0.2    // Force light mode below 20%
config.showThinking = true           // Display Qwen3's thinking blocks
config.preloadHeavyModel = false     // Load Qwen3 at launch?
config.heavyModelTemperature = 0.7   // Creativity vs determinism
```

## Memory Management

The app monitors available memory and battery:
- Auto-selects Qwen3-4B if memory is tight
- Provides manual "Unload Qwen3" option
- Shows memory/battery in status bar
- Respects Low Power Mode

## Models

| Model | Size | Use Case |
|-------|------|----------|
| `mlx-community/Qwen3-8B-4bit` | ~5GB | Primary heavy reasoning |
| `mlx-community/Qwen3-4B-4bit` | ~2.5GB | Fallback for 8GB devices |
| `mlx-community/Qwen2.5-VL-3B-Instruct-4bit` | ~2GB | Vision tasks (future) |

## Key Resources

- [AnyLanguageModel](https://github.com/mattt/AnyLanguageModel) - Unified API
- [mlx-swift-examples](https://github.com/ml-explore/mlx-swift-examples) - Apple's MLX examples
- [Apple Foundation Models](https://developer.apple.com/documentation/FoundationModels)
- [WWDC25 - Meet Foundation Models](https://developer.apple.com/videos/play/wwdc2025/286/)
- [Qwen3-8B-4bit on HuggingFace](https://hf.co/mlx-community/Qwen3-8B-4bit)

## Tips

### Thinking Mode (Qwen3)
- Enabled by default via `/think` prefix
- Model outputs `<think>...</think>` blocks
- Toggle visibility in Settings

### Battery Optimization
- Heavy inference drains battery fast
- Auto-routes to light model below 20%
- Shows indicator when in low power mode

### Offline Usage
- Apple FMF works fully offline (built-in)
- Qwen3 needs one-time download, then offline

## License

MIT
