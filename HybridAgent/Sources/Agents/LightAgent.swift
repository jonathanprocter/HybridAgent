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
@MainActor
public class LightAgent: ObservableObject {
    
    @Published public var isAvailable = false
    @Published public var lastError: String?
    
    public init() {}
    
    public func initialize() async {
        isAvailable = true
    }
    
    /// Process user input and determine routing
    public func process(userInput: String) async throws -> AgentResponse {
        return processWithRules(userInput: userInput)
    }
    
    /// Rule-based routing - SIMPLE patterns only stay local, everything else goes to heavy model
    private func processWithRules(userInput: String) -> AgentResponse {
        let input = userInput.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Very simple patterns that can be handled locally
        if isSimpleGreeting(input) {
            return AgentResponse(
                response: "Hello! How can I help you today?",
                needsHeavyModel: false,
                confidence: 1.0
            )
        }
        
        if isThankYou(input) {
            return AgentResponse(
                response: "You're welcome!",
                needsHeavyModel: false,
                confidence: 1.0
            )
        }
        
        if isTimeQuery(input) {
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            return AgentResponse(
                response: "It's \(formatter.string(from: Date())).",
                needsHeavyModel: false,
                confidence: 1.0
            )
        }
        
        if isDateQuery(input) {
            let formatter = DateFormatter()
            formatter.dateStyle = .full
            return AgentResponse(
                response: "Today is \(formatter.string(from: Date())).",
                needsHeavyModel: false,
                confidence: 1.0
            )
        }
        
        // EVERYTHING ELSE goes to the heavy model
        return AgentResponse(
            response: "Processing with Qwen3...",
            needsHeavyModel: true,
            refinedPrompt: userInput,
            confidence: 0.9
        )
    }
    
    // MARK: - Simple Pattern Matching
    
    private func isSimpleGreeting(_ input: String) -> Bool {
        let greetings = ["hello", "hi", "hey", "good morning", "good afternoon", "good evening"]
        // Only match if the input IS basically just a greeting (short)
        return input.count < 20 && greetings.contains { input.contains($0) }
    }
    
    private func isThankYou(_ input: String) -> Bool {
        return input.count < 30 && (input.contains("thank") || input.contains("thanks"))
    }
    
    private func isTimeQuery(_ input: String) -> Bool {
        return input.count < 30 && input.contains("time") && (input.contains("what") || input.contains("current"))
    }
    
    private func isDateQuery(_ input: String) -> Bool {
        return input.count < 30 && input.contains("date") && (input.contains("what") || input.contains("today"))
    }
    
    public func quickRespond(to prompt: String) async throws -> String {
        return "I need to use the reasoning model for that."
    }
    
    public func resetContext() {
        // No state to reset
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
