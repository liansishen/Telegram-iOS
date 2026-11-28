import Foundation
import SwiftSignalKit

public enum CustomAITranslateError: Error {
    case invalidUrl
    case emptyApiKey
    case emptyModel
    case network(String)
    case httpStatus(Int, String)
    case invalidResponse(String)
}

private let sgCustomAISessionConfiguration: URLSessionConfiguration = {
    let config = URLSessionConfiguration.ephemeral
    config.timeoutIntervalForRequest = 30.0
    config.timeoutIntervalForResource = 45.0
    return config
}()

private let sgCustomAISession: URLSession = URLSession(configuration: sgCustomAISessionConfiguration)

public func resolveCustomAIChatCompletionsURL(_ rawUrl: String) -> URL? {
    let trimmed = rawUrl.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
        return nil
    }
    let normalizedInput: String
    if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
        normalizedInput = trimmed
    } else {
        normalizedInput = "https://" + trimmed
    }
    guard var components = URLComponents(string: normalizedInput), components.host != nil else {
        return nil
    }
    let currentPath = components.path
    if currentPath.isEmpty || currentPath == "/" {
        components.path = "/v1/chat/completions"
    } else if !currentPath.hasSuffix("/chat/completions") && !currentPath.hasSuffix("/responses") {
        let stripped = currentPath.hasSuffix("/") ? String(currentPath.dropLast()) : currentPath
        components.path = stripped + "/chat/completions"
    }
    return components.url
}

private func resolvedTargetLanguageName(_ toLang: String) -> String {
    let normalized = toLang.trimmingCharacters(in: .whitespacesAndNewlines)
    let lower = normalized.lowercased()
    switch lower {
    case "zh", "zh-hans", "zh-cn":
        return "Simplified Chinese (zh-Hans)"
    case "zh-hant", "zh-tw", "zh-hk":
        return "Traditional Chinese (zh-Hant)"
    case "en":
        return "English"
    case "ja":
        return "Japanese"
    case "ko":
        return "Korean"
    case "ru":
        return "Russian"
    case "fr":
        return "French"
    case "de":
        return "German"
    case "es":
        return "Spanish"
    default:
        return normalized.isEmpty ? "English" : normalized
    }
}

private func buildSystemPrompt(toLang: String, customPrompt: String) -> String {
    let targetLanguage = resolvedTargetLanguageName(toLang)
    let trimmedCustom = customPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmedCustom.isEmpty {
        return "You are a professional translator. Translate the user's text into \(targetLanguage). Preserve formatting, line breaks, emojis, mentions, links, and code snippets. Output ONLY the translated text without explanations or surrounding quotes."
    }
    if trimmedCustom.contains("{target_lang}") || trimmedCustom.contains("{{target_lang}}") {
        return trimmedCustom
            .replacingOccurrences(of: "{{target_lang}}", with: targetLanguage)
            .replacingOccurrences(of: "{target_lang}", with: targetLanguage)
    }
    return "\(trimmedCustom)\nTarget language: \(targetLanguage). Output ONLY the translated text."
}

private func stripReasoningTagsIfPresent(_ text: String) -> String {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if let startRange = trimmed.range(of: "<think>"),
       let endRange = trimmed.range(of: "</think>", range: startRange.upperBound ..< trimmed.endIndex) {
        let after = String(trimmed[endRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        if !after.isEmpty {
            return after
        }
    }
    return trimmed
}

private func extractTranslatedText(from data: Data) -> Result<String, CustomAITranslateError> {
    guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        let preview = String(data: data.prefix(200), encoding: .utf8) ?? "<binary>"
        return .failure(.invalidResponse("Non-JSON response: \(preview)"))
    }
    if let errorDict = json["error"] as? [String: Any],
       let message = errorDict["message"] as? String {
        return .failure(.invalidResponse(message))
    }
    guard let choices = json["choices"] as? [[String: Any]],
          let firstChoice = choices.first else {
        return .failure(.invalidResponse("Missing choices in response"))
    }
    if let message = firstChoice["message"] as? [String: Any] {
        if let content = message["content"] as? String {
            let cleaned = stripReasoningTagsIfPresent(content)
            return cleaned.isEmpty ? .failure(.invalidResponse("Empty content")) : .success(cleaned)
        }
        if let parts = message["content"] as? [[String: Any]] {
            let joined = parts.compactMap { $0["text"] as? String }.joined()
            let cleaned = stripReasoningTagsIfPresent(joined)
            return cleaned.isEmpty ? .failure(.invalidResponse("Empty content parts")) : .success(cleaned)
        }
    }
    if let text = firstChoice["text"] as? String {
        let cleaned = stripReasoningTagsIfPresent(text)
        return cleaned.isEmpty ? .failure(.invalidResponse("Empty choice text")) : .success(cleaned)
    }
    return .failure(.invalidResponse("Unsupported response payload"))
}

public func customAITranslateDetailed(
    text: String,
    fromLang: String? = nil,
    toLang: String,
    apiUrl: String,
    apiKey: String,
    model: String,
    customPrompt: String
) -> Signal<String, CustomAITranslateError> {
    return Signal { subscriber in
        guard let url = resolveCustomAIChatCompletionsURL(apiUrl) else {
            subscriber.putError(.invalidUrl)
            return EmptyDisposable
        }
        let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedModel.isEmpty else {
            subscriber.putError(.emptyModel)
            return EmptyDisposable
        }
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)

        let systemPrompt = buildSystemPrompt(toLang: toLang, customPrompt: customPrompt)
        let userContent: String
        if let fromLang, !fromLang.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            userContent = "Source language hint: \(fromLang)\n\n\(text)"
        } else {
            userContent = text
        }

        let payload: [String: Any] = [
            "model": trimmedModel,
            "temperature": 0.2,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userContent]
            ]
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload, options: []) else {
            subscriber.putError(.invalidResponse("Failed to encode JSON payload"))
            return EmptyDisposable
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !trimmedKey.isEmpty {
            request.setValue("Bearer \(trimmedKey)", forHTTPHeaderField: "Authorization")
        }

        let completed = Atomic<Bool>(value: false)
        let task = sgCustomAISession.dataTask(with: request) { data, response, error in
            let _ = completed.swap(true)
            if let error {
                subscriber.putError(.network(error.localizedDescription))
                return
            }
            guard let httpResponse = response as? HTTPURLResponse else {
                subscriber.putError(.network("No HTTP response"))
                return
            }
            guard let data else {
                subscriber.putError(.httpStatus(httpResponse.statusCode, "Empty body"))
                return
            }
            guard (200 ..< 300).contains(httpResponse.statusCode) else {
                let preview = String(data: data.prefix(240), encoding: .utf8) ?? ""
                subscriber.putError(.httpStatus(httpResponse.statusCode, preview))
                return
            }
            switch extractTranslatedText(from: data) {
            case let .success(translated):
                subscriber.putNext(translated)
                subscriber.putCompletion()
            case let .failure(err):
                subscriber.putError(err)
            }
        }
        task.resume()

        return ActionDisposable {
            if !completed.with({ $0 }) {
                task.cancel()
            }
        }
    }
}

public func customAITranslate(
    text: String,
    fromLang: String? = nil,
    toLang: String,
    apiUrl: String,
    apiKey: String,
    model: String,
    customPrompt: String
) -> Signal<String, TranslateFetchError> {
    return customAITranslateDetailed(
        text: text,
        fromLang: fromLang,
        toLang: toLang,
        apiUrl: apiUrl,
        apiKey: apiKey,
        model: model,
        customPrompt: customPrompt
    )
    |> mapError { _ in
        return .network
    }
}
