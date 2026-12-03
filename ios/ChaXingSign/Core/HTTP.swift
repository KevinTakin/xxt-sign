import Foundation

enum HTTPError: LocalizedError {
    case badURL
    case status(Int)
    case message(String)

    var errorDescription: String? {
        switch self {
        case .badURL: return "地址不正确"
        case .status(let code): return "HTTP \(code)"
        case .message(let text): return text
        }
    }
}

enum HTTP {
    static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 30
        return URLSession(configuration: config)
    }()

    static func data(
        url: URL,
        method: String = "GET",
        headers: [String: String] = [:],
        body: Data? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 20
        headers.forEach { request.setValue($1, forHTTPHeaderField: $0) }
        request.httpBody = body
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw HTTPError.message("响应异常")
        }
        return (data, http)
    }

    static func formBody(_ params: [String: String]) -> Data {
        let text = params.map { "\(escape($0.key))=\(escape($0.value))" }.joined(separator: "&")
        return Data(text.utf8)
    }

    static func query(_ params: [String: String]) -> String {
        params.map { "\(escape($0.key))=\(escape($0.value))" }.joined(separator: "&")
    }

    static func escape(_ value: String) -> String {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}
