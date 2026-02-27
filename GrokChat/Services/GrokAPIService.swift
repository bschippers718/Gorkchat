import Foundation

enum GrokError: LocalizedError {
    case missingAPIKey
    case invalidResponse
    case httpError(Int, String)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .missingAPIKey: return "No API key set. Go to Settings (⌘,) to add your xAI API key."
        case .invalidResponse: return "Invalid response from Grok API."
        case .httpError(let code, let msg): return "API error \(code): \(msg)"
        case .cancelled: return nil
        }
    }
}

struct GrokMessage: Codable {
    let role: String
    let content: GrokContent
}

enum GrokContent: Codable {
    case text(String)
    case parts([GrokContentPart])

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .text(let s): try container.encode(s)
        case .parts(let p): try container.encode(p)
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let s = try? container.decode(String.self) {
            self = .text(s)
        } else {
            self = .parts(try container.decode([GrokContentPart].self))
        }
    }
}

struct GrokContentPart: Codable {
    let type: String
    let text: String?
    let imageUrl: ImageURL?

    enum CodingKeys: String, CodingKey {
        case type, text
        case imageUrl = "image_url"
    }
}

struct ImageURL: Codable {
    let url: String
}

struct GrokRequest: Codable {
    let model: String
    let messages: [GrokMessage]
    let stream: Bool
    let temperature: Double
    let maxTokens: Int

    enum CodingKeys: String, CodingKey {
        case model, messages, stream, temperature
        case maxTokens = "max_tokens"
    }
}

struct StreamDelta: Codable {
    let content: String?
}

struct StreamChoice: Codable {
    let delta: StreamDelta
    let finishReason: String?

    enum CodingKeys: String, CodingKey {
        case delta
        case finishReason = "finish_reason"
    }
}

struct StreamChunk: Codable {
    let choices: [StreamChoice]
}

// MARK: - Image generation response shapes

private struct ImageGenRequest: Codable {
    let model: String
    let prompt: String
    let n: Int
    let responseFormat: String
    enum CodingKeys: String, CodingKey {
        case model, prompt, n
        case responseFormat = "response_format"
    }
}

private struct ImageGenResponse: Codable {
    struct ImageData: Codable {
        let b64Json: String?
        let url: String?
        enum CodingKeys: String, CodingKey {
            case b64Json = "b64_json"
            case url
        }
    }
    let data: [ImageData]
}

actor GrokAPIService {
    static let shared = GrokAPIService()

    private let apiBase   = "https://api.x.ai/v1/chat/completions"
    private let imageBase = "https://api.x.ai/v1/images/generations"
    private var currentTask: Task<Void, Never>?

    var apiKey: String { UserDefaults.standard.string(forKey: "grokAPIKey") ?? "" }
    var selectedModel: String { UserDefaults.standard.string(forKey: "grokModel") ?? GrokAPIService.defaultModel }
    static let defaultModel    = "grok-4-1-fast-non-reasoning"
    static let visionModel     = "grok-2-vision-1212"
    static let imageGenModel   = "grok-imagine-image"

    func cancelCurrentRequest() {
        currentTask?.cancel()
        currentTask = nil
    }

    // MARK: - Image generation

    func generateImage(prompt: String) async throws -> Data {
        let key = apiKey
        guard !key.isEmpty else { throw GrokError.missingAPIKey }

        let body = ImageGenRequest(model: GrokAPIService.imageGenModel,
                                   prompt: prompt, n: 1, responseFormat: "b64_json")
        var urlRequest = URLRequest(url: URL(string: imageBase)!)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: urlRequest)
        guard let http = response as? HTTPURLResponse else { throw GrokError.invalidResponse }
        if http.statusCode != 200 {
            let msg = String(data: data, encoding: .utf8) ?? ""
            throw GrokError.httpError(http.statusCode, msg)
        }
        let parsed = try JSONDecoder().decode(ImageGenResponse.self, from: data)
        guard let b64 = parsed.data.first?.b64Json,
              let imageData = Data(base64Encoded: b64) else { throw GrokError.invalidResponse }
        return imageData
    }

    func streamChat(messages: [Message]) async throws -> AsyncThrowingStream<String, Error> {
        let key = apiKey
        guard !key.isEmpty else { throw GrokError.missingAPIKey }

        // Auto-switch to vision model if any message contains an image
        let hasImage = messages.contains { $0.imageData != nil && !($0.imageData!.isEmpty) }
        let model = hasImage ? GrokAPIService.visionModel : selectedModel

        let grokMessages: [GrokMessage] = messages.map { msg in
            if let image = msg.imageData, !image.isEmpty {
                let b64 = image.base64EncodedString()
                let mimeType = image.jpegMimeType
                let parts: [GrokContentPart] = [
                    GrokContentPart(type: "image_url", text: nil,
                                    imageUrl: ImageURL(url: "data:\(mimeType);base64,\(b64)")),
                    GrokContentPart(type: "text", text: msg.content.isEmpty ? "What's in this image?" : msg.content,
                                    imageUrl: nil)
                ]
                return GrokMessage(role: msg.role.rawValue, content: .parts(parts))
            } else {
                return GrokMessage(role: msg.role.rawValue, content: .text(msg.content))
            }
        }

        let request = GrokRequest(model: model, messages: grokMessages,
                                  stream: true, temperature: 0.7, maxTokens: 4096)

        var urlRequest = URLRequest(url: URL(string: apiBase)!)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(request)

        let (bytes, response) = try await URLSession.shared.bytes(for: urlRequest)

        guard let httpResponse = response as? HTTPURLResponse else { throw GrokError.invalidResponse }

        if httpResponse.statusCode != 200 {
            var body = ""
            for try await line in bytes.lines { body += line }
            throw GrokError.httpError(httpResponse.statusCode, body)
        }

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await line in bytes.lines {
                        if Task.isCancelled { break }
                        guard line.hasPrefix("data: ") else { continue }
                        let jsonStr = String(line.dropFirst(6))
                        guard jsonStr != "[DONE]" else { break }
                        guard let data = jsonStr.data(using: .utf8) else { continue }
                        if let chunk = try? JSONDecoder().decode(StreamChunk.self, from: data),
                           let content = chunk.choices.first?.delta.content {
                            continuation.yield(content)
                        }
                    }
                    continuation.finish()
                } catch {
                    if Task.isCancelled {
                        continuation.finish()
                    } else {
                        continuation.finish(throwing: error)
                    }
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

extension Data {
    var jpegMimeType: String {
        var byte: UInt8 = 0
        copyBytes(to: &byte, count: 1)
        switch byte {
        case 0xFF: return "image/jpeg"
        case 0x89: return "image/png"
        case 0x47: return "image/gif"
        case 0x52: return "image/webp"
        default:   return "image/jpeg"
        }
    }
}
