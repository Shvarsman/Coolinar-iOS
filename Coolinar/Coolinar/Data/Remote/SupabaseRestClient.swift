import Foundation

final class SupabaseRestClient {
    private let config: SupabaseConfig
    private let urlSession: URLSession

    init(config: SupabaseConfig, urlSession: URLSession = .shared) {
        self.config = config
        self.urlSession = urlSession
    }

    func fetch<T: Decodable>(
        table: String,
        queryItems: [URLQueryItem],
        accessToken: String
    ) async throws -> [T] {
        let data = try await send(
            path: "/rest/v1/\(table)",
            queryItems: queryItems,
            method: "GET",
            bodyData: nil,
            accessToken: accessToken
        )
        return try JSONDecoder().decode([T].self, from: data)
    }

    func upsert<Body: Encodable, Response: Decodable>(
        table: String,
        body: Body,
        onConflict: String,
        ignoreDuplicates: Bool = false,
        accessToken: String
    ) async throws -> [Response] {
        let resolution = ignoreDuplicates ? "ignore-duplicates" : "merge-duplicates"
        let encoded = try JSONEncoder().encode(body)
        let data = try await send(
            path: "/rest/v1/\(table)",
            queryItems: [URLQueryItem(name: "on_conflict", value: onConflict)],
            method: "POST",
            bodyData: encoded,
            accessToken: accessToken,
            extraHeaders: ["Prefer": "resolution=\(resolution),return=representation"]
        )
        return try JSONDecoder().decode([Response].self, from: data)
    }

    func upsertMinimal<Body: Encodable>(
        table: String,
        body: Body,
        onConflict: String,
        ignoreDuplicates: Bool = false,
        accessToken: String
    ) async throws {
        let resolution = ignoreDuplicates ? "ignore-duplicates" : "merge-duplicates"
        let encoded = try JSONEncoder().encode(body)
        _ = try await send(
            path: "/rest/v1/\(table)",
            queryItems: [URLQueryItem(name: "on_conflict", value: onConflict)],
            method: "POST",
            bodyData: encoded,
            accessToken: accessToken,
            extraHeaders: ["Prefer": "resolution=\(resolution),return=minimal"]
        )
    }

    func insert<Body: Encodable>(
        table: String,
        body: Body,
        accessToken: String
    ) async throws {
        let encoded = try JSONEncoder().encode(body)
        _ = try await send(
            path: "/rest/v1/\(table)",
            queryItems: [],
            method: "POST",
            bodyData: encoded,
            accessToken: accessToken,
            extraHeaders: ["Prefer": "return=minimal"]
        )
    }

    func patch<Body: Encodable>(
        table: String,
        queryItems: [URLQueryItem],
        body: Body,
        accessToken: String
    ) async throws {
        let encoded = try JSONEncoder().encode(body)
        _ = try await send(
            path: "/rest/v1/\(table)",
            queryItems: queryItems,
            method: "PATCH",
            bodyData: encoded,
            accessToken: accessToken,
            extraHeaders: ["Prefer": "return=minimal"]
        )
    }

    func delete(
        table: String,
        queryItems: [URLQueryItem],
        accessToken: String
    ) async throws {
        _ = try await send(
            path: "/rest/v1/\(table)",
            queryItems: queryItems,
            method: "DELETE",
            bodyData: nil,
            accessToken: accessToken,
            extraHeaders: ["Prefer": "return=minimal"]
        )
    }

    // MARK: - HTTP Helper

    private func send(
        path: String,
        queryItems: [URLQueryItem],
        method: String,
        bodyData: Data?,
        accessToken: String,
        extraHeaders: [String: String] = [:]
    ) async throws -> Data {
        var components = URLComponents(url: config.url.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        components?.queryItems = queryItems.isEmpty ? nil : queryItems
        guard let url = components?.url else {
            throw SupabaseAuthError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 25
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        for (header, value) in extraHeaders {
            request.setValue(value, forHTTPHeaderField: header)
        }

        if let bodyData {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = bodyData
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await urlSession.data(for: request)
        } catch {
            throw SupabaseAuthError.networkUnavailable
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw SupabaseAuthError.invalidResponse
        }

        if (200...299).contains(httpResponse.statusCode) {
            return data
        }

        let message = Self.parseErrorMessage(from: data, statusCode: httpResponse.statusCode)
        if httpResponse.statusCode == 401 {
            throw SupabaseAuthError.unauthorized(message)
        }
        throw SupabaseAuthError.serverError(statusCode: httpResponse.statusCode, message: message)
    }

    private static func parseErrorMessage(from data: Data, statusCode: Int) -> String {
        struct ErrorEnvelope: Decodable {
            let message: String?
            let details: String?
            let hint: String?
            let code: String?
        }

        if let envelope = try? JSONDecoder().decode(ErrorEnvelope.self, from: data),
           let msg = envelope.message, !msg.isEmpty {
            return msg
        }
        return "Ошибка синхронизации (\(statusCode))"
    }
}
