import Foundation
import SwiftUI

/// Chat message model
public struct ChatMessage: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let role: Role
    public let content: String
    public let tier: Tier
    public let thinking: String?
    public let timestamp: Date
    
    public enum Role: String, Sendable {
        case user
        case assistant
        case system
    }
    
    public enum Tier: String, Sendable {
        case light = "Apple Intelligence"
        case heavy = "Qwen3-8B"
        case system = "System"
        case error = "Error"
    }
    
    public init(
        id: UUID = UUID(),
        role: Role,
        content: String,
        tier: Tier = .light,
        thinking: String? = nil,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.tier = tier
        self.thinking = thinking
        self.timestamp = timestamp
    }
}

/// Configuration for the hybrid agent
public struct HybridAgentConfig {
    /// Threshold below which we force light model (battery percentage)
    public var lowBatteryThreshold: Float = 0.2
    
    /// Whether to show thinking blocks from Qwen3
    public var showThinking: Bool = false
    
    /// Whether to preload the heavy model at startup
    public var preloadHeavyModel: Bool = false
    
    /// Temperature for heavy model generation
    public var heavyModelTemperature: Float = 0.7
    
    /// Temperature for light model (Apple FMF)
    public var lightModelTemperature: Float = 0.5
    
    public init() {}
}

/// Coordinates between Apple Foundation Models (Tier 1) and Qwen3-8B (Tier 2)
@MainActor
public class HybridAgent: ObservableObject {
    
    // MARK: - Published State
    
    @Published public var messages: [ChatMessage] = []
    @Published public var isProcessing = false
    @Published public var currentTier: String = ""
    @Published public var qwenLoaded = false
    @Published public var config = HybridAgentConfig()
    
    /// Memory statistics
    @Published public var availableMemoryMB: Int = 0
    @Published public var batteryLevel: Float = 1.0
    @Published public var isLowPowerMode = false
    
    // MARK: - Private Properties
    
    private let lightAgent = LightAgent()
    private let modelManager = ModelManager()
    
    // MARK: - Initialization
    
    public init() {}
    
    /// Set up the agent (call on app launch)
    public func setup() async {
        await lightAgent.initialize()
        updateSystemStatus()
        
        if config.preloadHeavyModel {
            do {
                try await modelManager.loadQwen()
                qwenLoaded = true
            } catch {
                addSystemMessage("Failed to preload Qwen3: \(error.localizedDescription)")
            }
        }
    }
    
    // MARK: - System Status
    
    private func updateSystemStatus() {
        // Update memory
        availableMemoryMB = Int(os_proc_available_memory() / (1024 * 1024))
        
        // Update battery (UIDevice on iOS)
        #if os(iOS)
        UIDevice.current.isBatteryMonitoringEnabled = true
        batteryLevel = UIDevice.current.batteryLevel
        isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        #else
        batteryLevel = 1.0
        isLowPowerMode = false
        #endif
    }
    
    private func shouldForceLight() -> Bool {
        updateSystemStatus()
        return batteryLevel < config.lowBatteryThreshold || isLowPowerMode
    }
    
    // MARK: - Message Handling
    
    /// Process user input through the hybrid pipeline
    public func handleUserInput(_ input: String) async {
        guard !isProcessing else { return }
        
        isProcessing = true
        messages.append(ChatMessage(role: .user, content: input))
        
        do {
            // Step 1: Route through light agent (Apple FMF)
            currentTier = "Routing..."
            let routing = try await lightAgent.process(userInput: input)
            
            // Check if we should force light mode
            let forceLightMode = shouldForceLight()
            
            if routing.needsHeavyModel && !forceLightMode {
                // Step 2a: Heavy reasoning needed — use Qwen3-8B
                await handleHeavyRequest(routing: routing, originalInput: input)
            } else {
                // Step 2b: Light response is sufficient (or forced)
                var response = routing.response
                if forceLightMode && routing.needsHeavyModel {
                    response = "⚡ [Low power mode — using fast response]\n\n" + response
                }
                
                messages.append(ChatMessage(
                    role: .assistant,
                    content: response,
                    tier: .light
                ))
            }
            
        } catch {
            messages.append(ChatMessage(
                role: .assistant,
                content: "Error: \(error.localizedDescription)",
                tier: .error
            ))
        }
        
        currentTier = ""
        isProcessing = false
    }
    
    /// Handle requests routed to the heavy model
    private func handleHeavyRequest(routing: AgentResponse, originalInput: String) async {
        currentTier = "🧠 Deep reasoning..."
        
        // Lazy-load model on first heavy request
        if !qwenLoaded {
            currentTier = "📥 Loading Qwen3-8B (first time)..."
            do {
                try await modelManager.loadQwen()
                qwenLoaded = true
            } catch {
                messages.append(ChatMessage(
                    role: .assistant,
                    content: "Failed to load reasoning model: \(error.localizedDescription)\n\nFalling back to quick response.",
                    tier: .error
                ))
                
                // Fall back to light response
                if let fallback = try? await lightAgent.quickRespond(to: originalInput) {
                    messages.append(ChatMessage(
                        role: .assistant,
                        content: fallback,
                        tier: .light
                    ))
                }
                return
            }
        }
        
        currentTier = "🧠 Thinking..."
        
        let heavyPrompt = routing.refinedPrompt ?? originalInput
        let systemPrompt = """
            You are an advanced reasoning agent with deep analytical capabilities.
            Think step by step through complex problems.
            Provide thorough, well-structured responses.
            When appropriate, show your reasoning process.
            """
        
        do {
            let result = try await modelManager.generate(
                prompt: heavyPrompt,
                systemPrompt: systemPrompt,
                enableThinking: true,
                temperature: config.heavyModelTemperature
            )
            
            // Parse thinking blocks
            let (visibleContent, thinking) = parseThinkingBlocks(from: result)
            
            messages.append(ChatMessage(
                role: .assistant,
                content: visibleContent,
                tier: .heavy,
                thinking: config.showThinking ? thinking : nil
            ))
            
        } catch {
            messages.append(ChatMessage(
                role: .assistant,
                content: "Reasoning error: \(error.localizedDescription)",
                tier: .error
            ))
        }
    }
    
    // MARK: - Utility Methods
    
    /// Parse <think>...</think> blocks from Qwen3 output
    private func parseThinkingBlocks(from response: String) -> (visible: String, thinking: String?) {
        var visible = response
        var thinking: String?
        
        if let startRange = response.range(of: "<think>"),
           let endRange = response.range(of: "</think>") {
            thinking = String(response[startRange.upperBound..<endRange.lowerBound])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            visible.removeSubrange(startRange.lowerBound..<endRange.upperBound)
        }
        
        return (visible.trimmingCharacters(in: .whitespacesAndNewlines), thinking)
    }
    
    /// Add a system message
    private func addSystemMessage(_ content: String) {
        messages.append(ChatMessage(
            role: .system,
            content: content,
            tier: .system
        ))
    }
    
    /// Clear conversation history
    public func clearHistory() {
        messages.removeAll()
        lightAgent.resetContext()
    }
    
    /// Unload the heavy model to free memory
    public func unloadHeavyModel() {
        modelManager.unloadModel()
        qwenLoaded = false
        addSystemMessage("Qwen3-8B unloaded to free memory")
    }
    
    /// Force load the heavy model
    public func preloadHeavyModel() async throws {
        try await modelManager.loadQwen()
        qwenLoaded = true
    }
    
    /// Get current model manager for direct access
    public var heavyModelManager: ModelManager {
        modelManager
    }
}

// MARK: - Convenience Extensions

extension ChatMessage {
    /// Emoji indicator for the tier
    public var tierEmoji: String {
        switch tier {
        case .light: return "⚡"
        case .heavy: return "🧠"
        case .system: return "ℹ️"
        case .error: return "⚠️"
        }
    }
    
    /// Display name for the tier
    public var tierDisplayName: String {
        "\(tierEmoji) \(tier.rawValue)"
    }
}
