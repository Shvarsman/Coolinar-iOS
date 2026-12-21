import Foundation

final class SupabaseStorageClient {
    private let config: SupabaseConfig
    private let urlSession: URLSession

    init(config: SupabaseConfig, urlSession: URLSession = .shared) {
        self.config = config
        self.urlSession = urlSession
    }

    func upload(
        bucket: String = "recipes",
        objectPath: String,
        data: Data,
        contentType: String = "image/jpeg",
        accessToken: String
    ) async throws {
        let url = makeURL(segments: ["storage", "v1", "object", bucket] + splitSegments(objectPath))
        var request = makeBaseRequest(url: url, method: "POST", accessToken: accessToken)
        request.timeoutInterval = 45
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        request.setValue("true", forHTTPHeaderField: "x-upsert")
        request.setValue("max-age=31536000", forHTTPHeaderField: "cache-control")
        request.httpBody = data

        let (responseData, httpResponse) = try await perform(request)
        guard (200...299).contains(httpResponse.statusCode) else {
            throw mapError(statusCode: httpResponse.statusCode, data: responseData)
        }
    }

    func download(
        bucket: String = "recipes",
        objectPath: String,
        accessToken: String
    ) async throws -> Data? {
        let url = makeURL(segments: ["storage", "v1", "object", "authenticated", bucket] + splitSegments(objectPath))
        var request = makeBaseRequest(url: url, method: "GET", accessToken: accessToken)
        request.timeoutInterval = 45

        let (responseData, httpResponse) = try await perform(request)
        if (200...299).contains(httpResponse.statusCode) {
            return responseData
        }
        if httpResponse.statusCode == 400 || httpResponse.statusCode == 404 {
            return nil
        }
        throw mapError(statusCode: httpResponse.statusCode, data: responseData)
    }

    func list(
        bucket: String = "recipes",
        prefix: String,
        accessToken: String
    ) async throws -> [String] {
        let url = makeURL(segments: ["storage", "v1", "object", "list", bucket])
        var request = makeBaseRequest(url: url, method: "POST", accessToken: accessToken)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "prefix": prefix,
            "limit": 1000,
            "offset": 0
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (responseData, httpResponse) = try await perform(request)
        guard (200...299).contains(httpResponse.statusCode) else {
            throw mapError(statusCode: httpResponse.statusCode, data: responseData)
        }

        struct ListedObject: Decodable {
            let name: String
            let id: String?
        }

        let items = try JSONDecoder().decode([ListedObject].self, from: responseData)
        return items
            .filter { $0.id != nil && $0.name != ".emptyFolderPlaceholder" }
            .map(\.name)
    }

    func remove(
        bucket: String = "recipes",
        objectPaths: [String],
        accessToken: String
    ) async throws {
        guard !objectPaths.isEmpty else { return }
        let url = makeURL(segments: ["storage", "v1", "object", bucket])

        let chunkSize = 100
        var index = 0
        while index < objectPaths.count {
            let end = min(index + chunkSize, objectPaths.count)
            let chunk = Array(objectPaths[index..<end])
            index = end

            var request = makeBaseRequest(url: url, method: "DELETE", accessToken: accessToken)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["prefixes": chunk])

            let (responseData, httpResponse) = try await perform(request)
            guard (200...299).contains(httpResponse.statusCode) else {
                throw mapError(statusCode: httpResponse.statusCode, data: responseData)
            }
        }
    }

    // MARK: - Helpers

    private func splitSegments(_ path: String) -> [String] {
        path.split(separator: "/").map(String.init)
    }

    private func makeURL(segments: [String]) -> URL {
        segments.reduce(config.url) { partial, segment in
            partial.appendingPathComponent(segment)
        }
    }

    private func makeBaseRequest(url: URL, method: String, accessToken: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 30
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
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
        return (data, httpResponse)
    }

    private func mapError(statusCode: Int, data: Data) -> SupabaseAuthError {
        struct ErrorEnvelope: Decodable {
            let message: String?
            let error: String?
        }

        let parsed = try? JSONDecoder().decode(ErrorEnvelope.self, from: data)
        let message = parsed?.message ?? parsed?.error ?? "Ошибка хранилища (\(statusCode))"
        if statusCode == 401 {
            return .unauthorized(message)
        }
        return .serverError(statusCode: statusCode, message: message)
    }
}
