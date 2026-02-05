import Foundation

// MARK: - String Extensions

extension String {
    /// Trimmed version of the string
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// Check if string is empty after trimming whitespace
    var isBlank: Bool {
        trimmed.isEmpty
    }
}

// MARK: - Memory Utilities

/// Get available system memory in bytes
func getAvailableMemory() -> UInt64 {
    UInt64(os_proc_available_memory())
}

/// Get available system memory in MB
func getAvailableMemoryMB() -> Int {
    Int(os_proc_available_memory() / (1024 * 1024))
}

/// Get available system memory in GB
func getAvailableMemoryGB() -> Double {
    Double(os_proc_available_memory()) / (1024 * 1024 * 1024)
}

// MARK: - JSON Utilities

extension Encodable {
    /// Convert to JSON string
    func toJSONString(prettyPrinted: Bool = false) -> String? {
        let encoder = JSONEncoder()
        if prettyPrinted {
            encoder.outputFormatting = .prettyPrinted
        }
        guard let data = try? encoder.encode(self) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

extension String {
    /// Parse JSON string to dictionary
    func toJSONDict() -> [String: Any]? {
        guard let data = data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }
}

// MARK: - Async Utilities

extension Task where Success == Never, Failure == Never {
    /// Sleep for specified seconds
    static func sleep(seconds: Double) async throws {
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}
