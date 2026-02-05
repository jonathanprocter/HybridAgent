import Foundation
import MLX
import MLXLLM
import MLXLMCommon

/// Manages downloading, loading, and inference for Qwen3-8B via MLX
@MainActor
public class ModelManager: ObservableObject {
    
    // MARK: - Published State
    
    @Published public var isLoaded = false
    @Published public var isLoading = false
    @Published public var downloadProgress: Double = 0
    @Published public var status: String = "Ready"
    @Published public var availableMemoryMB: Int = 0
    
    // MARK: - Private Properties
    
    private var modelContainer: ModelContainer?
    
    /// Qwen3-8B-4bit — primary heavy reasoning model (~5GB)
    private let qwen8BConfig = ModelConfiguration(
        id: "mlx-community/Qwen3-8B-4bit"
    )
    
    /// Qwen3-4B-4bit — fallback for lower-memory devices (~2.5GB)
    private let qwen4BConfig = ModelConfiguration(
        id: "mlx-community/Qwen3-4B-4bit"
    )
    
    // MARK: - Initialization
    
    public init() {
        updateAvailableMemory()
    }
    
    // MARK: - Memory Management
    
    public func updateAvailableMemory() {
        let availableBytes = os_proc_available_memory()
        availableMemoryMB = Int(availableBytes / (1024 * 1024))
    }
    
    public func recommendedModel() -> ModelConfiguration {
        updateAvailableMemory()
        if availableMemoryMB > 8000 {
            return qwen8BConfig
        } else {
            return qwen4BConfig
        }
    }
    
    // MARK: - Model Loading
    
    public func loadQwen(forceSmall: Bool = false) async throws {
        guard !isLoading else { return }
        
        isLoading = true
        status = "Preparing to load model..."
        
        MLX.GPU.set(cacheLimit: 20 * 1024 * 1024)
        
        let config = forceSmall ? qwen4BConfig : recommendedModel()
        status = "Loading \(config.id)..."
        
        do {
            modelContainer = try await LLMModelFactory.shared.loadContainer(
                configuration: config
            ) { [weak self] progress in
                Task { @MainActor [weak self] in
                    self?.downloadProgress = progress.fractionCompleted
                    self?.status = "Downloading: \(Int(progress.fractionCompleted * 100))%"
                }
            }
            
            status = "Model loaded: \(config.id)"
            isLoaded = true
            isLoading = false
            
        } catch {
            status = "Failed to load: \(error.localizedDescription)"
            isLoading = false
            throw ModelError.loadFailed(error)
        }
    }
    
    public func unloadModel() {
        modelContainer = nil
        isLoaded = false
        status = "Model unloaded"
        
        MLX.GPU.set(cacheLimit: 0)
        MLX.GPU.set(cacheLimit: 20 * 1024 * 1024)
    }
    
    // MARK: - Generation
    
    public func generate(
        prompt: String,
        systemPrompt: String = "",
        enableThinking: Bool = true,
        temperature: Float = 0.7,
        maxTokens: Int = 2048
    ) async throws -> String {
        
        guard let container = modelContainer else {
            throw ModelError.notLoaded
        }
        
        var finalSystemPrompt = systemPrompt
        if enableThinking && !systemPrompt.contains("/think") {
            finalSystemPrompt = "/think\n" + systemPrompt
        }
        
        let messages: [[String: String]] = [
            ["role": "system", "content": finalSystemPrompt],
            ["role": "user", "content": prompt]
        ]
        
        let result = try await container.perform { context in
            let input = try await context.processor.prepare(
                input: .init(messages: messages)
            )
            
            var tokens: [Int] = []
            let generateResult = try MLXLMCommon.generate(
                input: input,
                parameters: GenerateParameters(
                    temperature: temperature,
                    topP: 0.9,
                    repetitionPenalty: 1.05
                ),
                context: context
            ) { newTokens in
                tokens.append(contentsOf: newTokens)
                if tokens.count >= maxTokens {
                    return .stop
                }
                return .more
            }
            
            return context.tokenizer.decode(tokens: tokens)
        }
        
        return result
    }
}

// MARK: - Supporting Types

public enum ModelError: Error, LocalizedError {
    case notLoaded
    case loadFailed(Error)
    case generationFailed(Error)
    
    public var errorDescription: String? {
        switch self {
        case .notLoaded:
            return "Model not loaded. Call loadQwen() first."
        case .loadFailed(let error):
            return "Failed to load model: \(error.localizedDescription)"
        case .generationFailed(let error):
            return "Generation failed: \(error.localizedDescription)"
        }
    }
}

public struct ToolDefinition: Sendable {
    public let name: String
    public let description: String
    public let parametersJSON: String
    
    public init(name: String, description: String, parametersJSON: String) {
        self.name = name
        self.description = description
        self.parametersJSON = parametersJSON
    }
}

public enum ToolCallResult: Sendable {
    case toolCall(name: String, arguments: [String: String], thinking: String?)
    case textResponse(String, thinking: String?)
    
    public var thinking: String? {
        switch self {
        case .toolCall(_, _, let thinking), .textResponse(_, let thinking):
            return thinking
        }
    }
}
