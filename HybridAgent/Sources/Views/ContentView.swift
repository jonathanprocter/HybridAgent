import SwiftUI

public struct ContentView: View {
    @StateObject private var agent = HybridAgent()
    @State private var input = ""
    @State private var showSettings = false
    @State private var showThinkingFor: UUID?
    
    public init() {}
    
    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Status bar
                statusBar
                
                // Chat messages
                chatScrollView
                
                // Processing indicator
                if agent.isProcessing {
                    processingIndicator
                }
                
                // Input bar
                inputBar
            }
            .navigationTitle("Hybrid Agent")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showSettings = true
                        } label: {
                            Label("Settings", systemImage: "gear")
                        }
                        
                        Divider()
                        
                        Button {
                            agent.clearHistory()
                        } label: {
                            Label("Clear History", systemImage: "trash")
                        }
                        
                        if agent.qwenLoaded {
                            Button {
                                agent.unloadHeavyModel()
                            } label: {
                                Label("Unload Qwen3", systemImage: "memorychip")
                            }
                        } else {
                            Button {
                                Task { try? await agent.preloadHeavyModel() }
                            } label: {
                                Label("Preload Qwen3", systemImage: "arrow.down.circle")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(config: $agent.config)
            }
        }
        .task {
            await agent.setup()
        }
    }
    
    // MARK: - Status Bar
    
    private var statusBar: some View {
        HStack(spacing: 16) {
            // Memory indicator
            Label("\(agent.availableMemoryMB) MB", systemImage: "memorychip")
                .font(.caption)
                .foregroundStyle(.secondary)
            
            // Battery indicator
            #if os(iOS)
            Label("\(Int(agent.batteryLevel * 100))%", systemImage: batteryIcon)
                .font(.caption)
                .foregroundStyle(agent.isLowPowerMode ? .orange : .secondary)
            #endif
            
            Spacer()
            
            // Model status
            HStack(spacing: 4) {
                Circle()
                    .fill(agent.qwenLoaded ? .green : .gray)
                    .frame(width: 8, height: 8)
                Text(agent.qwenLoaded ? "Qwen3 Ready" : "Qwen3 Not Loaded")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
    }
    
    private var batteryIcon: String {
        if agent.batteryLevel > 0.75 {
            return "battery.100"
        } else if agent.batteryLevel > 0.5 {
            return "battery.75"
        } else if agent.batteryLevel > 0.25 {
            return "battery.50"
        } else {
            return "battery.25"
        }
    }
    
    // MARK: - Chat Scroll View
    
    private var chatScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(agent.messages) { message in
                        MessageBubble(
                            message: message,
                            showThinking: showThinkingFor == message.id,
                            onToggleThinking: {
                                withAnimation {
                                    if showThinkingFor == message.id {
                                        showThinkingFor = nil
                                    } else {
                                        showThinkingFor = message.id
                                    }
                                }
                            }
                        )
                        .id(message.id)
                    }
                }
                .padding()
            }
            .onChange(of: agent.messages.count) { _, _ in
                if let last = agent.messages.last {
                    withAnimation {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }
    
    // MARK: - Processing Indicator
    
    private var processingIndicator: some View {
        HStack(spacing: 8) {
            ProgressView()
                .scaleEffect(0.8)
            Text(agent.currentTier)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }
    
    // MARK: - Input Bar
    
    private var inputBar: some View {
        HStack(spacing: 12) {
            TextField("Ask anything...", text: $input, axis: .vertical)
                .textFieldStyle(.plain)
                .padding(12)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .lineLimit(1...5)
                .onSubmit {
                    send()
                }
            
            Button(action: send) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.title)
                    .foregroundStyle(input.trimmingCharacters(in: .whitespaces).isEmpty || agent.isProcessing ? .gray : .blue)
            }
            .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty || agent.isProcessing)
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(.regularMaterial)
    }
    
    // MARK: - Actions
    
    private func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        
        input = ""
        
        Task {
            await agent.handleUserInput(text)
        }
    }
}

// MARK: - Message Bubble

struct MessageBubble: View {
    let message: ChatMessage
    let showThinking: Bool
    let onToggleThinking: () -> Void
    
    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if message.role == .user {
                Spacer(minLength: 60)
            }
            
            VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 4) {
                // Main content
                Text(message.content)
                    .padding(12)
                    .background(bubbleColor)
                    .foregroundStyle(message.role == .user ? .white : .primary)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                
                // Thinking toggle (if available)
                if message.thinking != nil {
                    Button(action: onToggleThinking) {
                        Label(
                            showThinking ? "Hide thinking" : "Show thinking",
                            systemImage: showThinking ? "chevron.up" : "brain"
                        )
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                }
                
                // Thinking content (if shown)
                if showThinking, let thinking = message.thinking {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Thinking", systemImage: "brain")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        
                        Text(thinking)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(8)
                            .background(Color(.systemGray6))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .frame(maxWidth: 400, alignment: .leading)
                }
                
                // Tier label
                if message.role == .assistant {
                    Text(message.tierDisplayName)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: 600, alignment: message.role == .user ? .trailing : .leading)
            
            if message.role == .assistant {
                Spacer(minLength: 60)
            }
        }
    }
    
    private var bubbleColor: Color {
        switch message.role {
        case .user:
            return .blue
        case .assistant:
            switch message.tier {
            case .light:
                return Color(.systemGray6)
            case .heavy:
                return Color(.systemGray5)
            case .system:
                return Color(.systemBlue).opacity(0.1)
            case .error:
                return Color.red.opacity(0.1)
            }
        case .system:
            return Color(.systemBlue).opacity(0.1)
        }
    }
}

// MARK: - Settings View

struct SettingsView: View {
    @Binding var config: HybridAgentConfig
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Battery & Performance") {
                    HStack {
                        Text("Low Battery Threshold")
                        Spacer()
                        Text("\(Int(config.lowBatteryThreshold * 100))%")
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $config.lowBatteryThreshold, in: 0.05...0.5, step: 0.05)
                    
                    Toggle("Preload Qwen3 at Launch", isOn: $config.preloadHeavyModel)
                }
                
                Section("Display") {
                    Toggle("Show Thinking Blocks", isOn: $config.showThinking)
                }
                
                Section("Model Parameters") {
                    VStack(alignment: .leading) {
                        Text("Heavy Model Temperature: \(config.heavyModelTemperature, specifier: "%.1f")")
                        Slider(value: $config.heavyModelTemperature, in: 0...1, step: 0.1)
                    }
                    
                    VStack(alignment: .leading) {
                        Text("Light Model Temperature: \(config.lightModelTemperature, specifier: "%.1f")")
                        Slider(value: $config.lightModelTemperature, in: 0...1, step: 0.1)
                    }
                }
                
                Section("About") {
                    LabeledContent("Tier 1", value: "Apple Foundation Models (~3B)")
                    LabeledContent("Tier 2", value: "Qwen3-8B via MLX")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    ContentView()
}
