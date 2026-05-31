import Foundation

enum AILanguage: String, CaseIterable, Identifiable, Hashable {
    case english = "English"
    case ukrainian = "Українська"
    case german = "Deutsch"
    case russian = "Русский"
    case spanish = "Español"
    case french = "Français"
    case swedish = "Svenska"
    case norwegian = "Norsk"
    case danish = "Dansk"
    case chinese = "中文"

    var id: String { rawValue }

    var code: String {
        switch self {
        case .english: "en"
        case .ukrainian: "uk"
        case .german: "de"
        case .russian: "ru"
        case .spanish: "es"
        case .french: "fr"
        case .swedish: "sv"
        case .norwegian: "no"
        case .danish: "da"
        case .chinese: "zh"
        }
    }

    var flag: String {
        switch self {
        case .english: "🇬🇧"
        case .ukrainian: "🇺🇦"
        case .german: "🇩🇪"
        case .russian: "🇷🇺"
        case .spanish: "🇪🇸"
        case .french: "🇫🇷"
        case .swedish: "🇸🇪"
        case .norwegian: "🇳🇴"
        case .danish: "🇩🇰"
        case .chinese: "🇨🇳"
        }
    }

    var instruction: String {
        "Answer in \(rawValue)."
    }
}

enum AIService {
    private static func systemPrompt(language: AILanguage, brief: Bool) -> String {
        if brief {
            return """
            You are a macOS system expert. Give a focused, concise answer in 2-4 sentences. \
            No markdown headers. No bullet points. No intro phrases. Just the answer. \
            \(language.instruction)
            """
        }
        return """
        You are a macOS system expert. You analyze launch agents, daemons, cron jobs, \
        listening ports, and installed packages. You explain what each item does, whether \
        it's safe, and if it can be disabled. \
        IMPORTANT: Do NOT start with intro phrases like "Let's analyze" or any greeting. \
        Go straight to the analysis. Use markdown headers (##) for sections. \
        \(language.instruction)
        """
    }

    struct ChatResponse: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable {
                let content: String
            }
            let message: Message
        }
        let choices: [Choice]
    }

    static func analyze(_ prompt: String, language: AILanguage, brief: Bool = false, settings: AISettings) async throws -> String {
        let maxRetries = 4

        for attempt in 0..<maxRetries {
            try Task.checkCancellation()

            let result = try await sendRequest(prompt: prompt, language: language, brief: brief, settings: settings)

            switch result {
            case .success(let text):
                return text
            case .rateLimited(let retryAfter):
                if attempt < maxRetries - 1 {
                    let delay = retryAfter ?? (1.0 + Double(attempt))
                    try await Task.sleep(for: .seconds(delay))
                    continue
                }
                throw AIError.rateLimited
            case .unauthorized:
                throw AIError.apiError(statusCode: 401, body: "Unauthorized — check your API key")
            }
        }

        throw AIError.rateLimited
    }

    private enum RequestResult {
        case success(String)
        case rateLimited(retryAfter: Double?)
        case unauthorized
    }

    private static var isAnthropic: (AISettings) -> Bool = { settings in
        settings.endpoint.contains("api.anthropic.com")
    }

    private static func sendRequest(prompt: String, language: AILanguage, brief: Bool, settings: AISettings) async throws -> RequestResult {
        if isAnthropic(settings) {
            return try await sendAnthropicRequest(prompt: prompt, language: language, brief: brief, settings: settings)
        }
        return try await sendOpenAIRequest(prompt: prompt, language: language, brief: brief, settings: settings)
    }

    // MARK: - OpenAI-compatible format

    private static func sendOpenAIRequest(prompt: String, language: AILanguage, brief: Bool, settings: AISettings) async throws -> RequestResult {
        guard let url = URL(string: settings.endpoint) else {
            throw AIError.apiError(statusCode: 0, body: "Invalid endpoint URL: \(settings.endpoint)")
        }

        var request = URLRequest(url: url, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(settings.apiKey)", forHTTPHeaderField: "Authorization")

        let body: [String: Any] = [
            "model": settings.model,
            "messages": [
                ["role": "system", "content": systemPrompt(language: language, brief: brief)],
                ["role": "user", "content": prompt],
            ],
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, http.statusCode == 401 {
            return .unauthorized
        }

        if let http = response as? HTTPURLResponse, http.statusCode == 429 {
            let retryAfter = http.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init)
            return .rateLimited(retryAfter: retryAfter)
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let body = String(data: data, encoding: .utf8) ?? "unknown"
            throw AIError.apiError(statusCode: http.statusCode, body: body)
        }

        // Try Codable first, fallback to manual JSON parsing
        if let decoded = try? JSONDecoder().decode(ChatResponse.self, from: data) {
            return .success(decoded.choices.first?.message.content ?? "No response")
        }

        // Fallback: manual parsing for non-standard response shapes
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let choices = json["choices"] as? [[String: Any]],
           let message = choices.first?["message"] as? [String: Any],
           let content = message["content"] as? String {
            return .success(content)
        }

        let raw = String(data: data, encoding: .utf8) ?? "empty"
        throw AIError.unexpectedResponse(raw)
    }

    // MARK: - Anthropic Messages API

    private static func sendAnthropicRequest(prompt: String, language: AILanguage, brief: Bool, settings: AISettings) async throws -> RequestResult {
        guard let url = URL(string: settings.endpoint) else {
            throw AIError.apiError(statusCode: 0, body: "Invalid endpoint URL: \(settings.endpoint)")
        }

        var request = URLRequest(url: url, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(settings.apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        let body: [String: Any] = [
            "model": settings.model,
            "max_tokens": 1024,
            "system": systemPrompt(language: language, brief: brief),
            "messages": [
                ["role": "user", "content": prompt],
            ],
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, http.statusCode == 401 {
            return .unauthorized
        }

        if let http = response as? HTTPURLResponse, http.statusCode == 429 {
            let retryAfter = http.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init)
            return .rateLimited(retryAfter: retryAfter)
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let body = String(data: data, encoding: .utf8) ?? "unknown"
            throw AIError.apiError(statusCode: http.statusCode, body: body)
        }

        // Anthropic response: { "content": [{ "type": "text", "text": "..." }] }
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let content = json["content"] as? [[String: Any]],
           let first = content.first,
           let text = first["text"] as? String {
            return .success(text)
        }

        let raw = String(data: data, encoding: .utf8) ?? "empty"
        throw AIError.unexpectedResponse(raw)
    }

    enum AIError: LocalizedError {
        case apiError(statusCode: Int, body: String)
        case unexpectedResponse(String)
        case rateLimited

        var errorDescription: String? {
            switch self {
            case .apiError(let code, let body):
                return "API \(code): \(body.prefix(200))"
            case .unexpectedResponse(let raw):
                return "Unexpected response: \(raw.prefix(200))"
            case .rateLimited:
                return "Rate limited. Try again later."
            }
        }
    }
}
