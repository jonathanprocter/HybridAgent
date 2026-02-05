import Foundation

// MARK: - Structured Output Types

public struct AgentResponse: Sendable {
    public var response: String
    public var needsHeavyModel: Bool
    public var refinedPrompt: String?
    public var confidence: Double
    
    public init(response: String, needsHeavyModel: Bool, refinedPrompt: String? = nil, confidence: Double = 1.0) {
        self.response = response
        self.needsHeavyModel = needsHeavyModel
        self.refinedPrompt = refinedPrompt
        self.confidence = confidence
    }
}

// MARK: - Light Agent

/// Tier 1 agent - rule-based routing to determine if heavy model is needed
/// When Apple Foundation Models become available (iOS 26+), this can be enhanced
@MainActor
public class LightAgent: ObservableObject {
    
    // MARK: - Published State
    
    @Published public var isAvailable = false
    @Published public var lastError: String?
    
    // MARK: - Initialization
    
    public init() {}
    
    /// Initialize the light agent
    public func initialize() async {
        isAvailable = true
    }
    
    // MARK: - Processing Methods
    
    /// Process user input and determine routing
    public func process(userInput: String) async throws -> AgentResponse {
        return processWithRules(userInput: userInput)
    }
    
    /// Rule-based routing to determine if heavy model is needed
    private func processWithRules(userInput: String) -> AgentResponse {
        let input = userInput.lowercased()
        
        // Complex indicators - route to heavy model
        let complexPatterns = [
            "write", "code", "implement", "create a", "build",
            "explain in detail", "analyze", "compare and contrast",
            "step by step", "comprehensive", "elaborate",
            "why does", "how does", "what causes",
            "design", "architect", "plan",
            "debug", "fix this", "optimize",
            "essay", "story", "article",
            "summarize", "translate", "research"
        ]
        
        let needsHeavy = complexPatterns.contains { input.contains($0) } ||
                         input.count > 150 ||
                         input.filter({ $0 == "?" }).count > 1
        
        if needsHeavy {
            return AgentResponse(
                response: "Routing to reasoning model...",
                needsHeavyModel: true,
                refinedPrompt: userInput,
                confidence: 0.8
            )
        } else {
            return AgentResponse(
                response: generateSimpleResponse(for: userInput),
                needsHeavyModel: false,
                confidence: 0.9
            )
        }
    }
    
    private func generateSimpleResponse(for input: String) -> String {
        let lowered = input.lowercased()
        
        if lowered.contains("hello") || lowered.contains("hi") || lowered.contains("hey") {
            return "Hello! How can I help you today?"
        }
        if lowered.contains("thank") {
            return "You're welcome!"
        }
        if lowered.contains("time") && lowered.contains("what") {
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            return "It's \(formatter.string(from: Date()))."
        }
        if lowered.contains("date") && lowered.contains("what") {
            let formatter = DateFormatter()
            formatter.dateStyle = .full
            return "Today is \(formatter.string(from: Date()))."
        }
        
        // For anything else, route to heavy model
        return "Let me think about that..."
    }
    
    /// Quick response without routing logic
    public func quickRespond(to prompt: String) async throws -> String {
        return generateSimpleResponse(for: prompt)
    }
    
    /// Reset conversation context
    public func resetContext() {
        // No state to reset in rule-based mode
    }
}

// MARK: - Errors

public enum LightAgentError: Error, LocalizedError {
    case notInitialized
    case processingFailed(Error)
    
    public var errorDescription: String? {
        switch self {
        case .notInitialized:
            return "Light agent not initialized."
        case .processingFailed(let error):
            return "Processing failed: \(error.localizedDescription)"
        }
    }
}
