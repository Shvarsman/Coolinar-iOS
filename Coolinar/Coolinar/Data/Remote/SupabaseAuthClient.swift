import Foundation

struct SupabaseUserMetadata: Codable, Sendable, Equatable {
    let fullName: String?

    enum CodingKeys: String, CodingKey {
        case fullName = "full_name"
    }

    init(fullName: String? = nil) {
        self.fullName = fullName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.fullName = try container.decodeIfPresent(String.self, forKey: .fullName)
    }
}

struct SupabaseUser: Codable, Sendable, Equatable {
    let id: UUID
    let email: String?
    let userMetadata: SupabaseUserMetadata?

    enum CodingKeys: String, CodingKey {
        case id
        case email
        case userMetadata = "user_metadata"
    }
}

struct SupabaseSession: Codable, Sendable, Equatable {
    let accessToken: String
    let refreshToken: String
    let expiresAt: TimeInterval
    let user: SupabaseUser

    var isExpiringSoon: Bool {
        Date().timeIntervalSince1970 >= (expiresAt - 60)
    }

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresAt = "expires_at"
        case expiresIn = "expires_in"
        case user
    }

    init(accessToken: String, refreshToken: String, expiresAt: TimeInterval, user: SupabaseUser) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
        self.user = user
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.accessToken = try container.decode(String.self, forKey: .accessToken)
        self.refreshToken = try container.decode(String.self, forKey: .refreshToken)
        self.user = try container.decode(SupabaseUser.self, forKey: .user)

        if let explicitExpiresAt = try container.decodeIfPresent(TimeInterval.self, forKey: .expiresAt) {
            self.expiresAt = explicitExpiresAt
        } else if let expiresIn = try container.decodeIfPresent(TimeInterval.self, forKey: .expiresIn) {
            self.expiresAt = Date().timeIntervalSince1970 + expiresIn
        } else {
            self.expiresAt = Date().timeIntervalSince1970 + 3600
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(accessToken, forKey: .accessToken)
        try container.encode(refreshToken, forKey: .refreshToken)
        try container.encode(expiresAt, forKey: .expiresAt)
        try container.encode(user, forKey: .user)
    }
}

enum SignUpOutcome: Sendable, Equatable {
    case signedIn(SupabaseSession)
    case confirmationRequired(email: String)
}

struct UserProfilePayload: Codable, Sendable, Equatable {
    let id: UUID
    let displayName: String
    let defaultHouseholdID: UUID?

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case defaultHouseholdID = "default_household_id"
    }
}

struct HouseholdPayload: Codable, Sendable, Equatable {
    let id: UUID
    let name: String
    let inviteCode: String?
    let createdBy: UUID

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case inviteCode = "invite_code"
        case createdBy = "created_by"
    }
}

enum SupabaseAuthError: LocalizedError, Sendable {
    case notConfigured
    case networkUnavailable
    case unauthorized(String)
    case serverError(statusCode: Int, message: String)
    case invalidResponse

    var isSessionInvalid: Bool {
        if case .unauthorized = self { return true }
        return false
    }

    var isNetworkError: Bool {
        if case .networkUnavailable = self { return true }
        return false
    }

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Облачная конфигурация Supabase не найдена"
        case .networkUnavailable:
            return "Нет подключения к интернету"
        case .unauthorized(let message), .serverError(_, let message):
            return message
        case .invalidResponse:
            return "Не удалось разобрать ответ сервера"
        }
    }
}

final class SupabaseAuthClient {
    private let config: SupabaseConfig
    private let urlSession: URLSession

    init(config: SupabaseConfig, urlSession: URLSession = .shared) {
        self.config = config
        self.urlSession = urlSession
    }

    // MARK: - Auth Endpoints

    func signUp(email: String, password: String, displayName: String) async throws -> SignUpOutcome {
        let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        var payload: [String: Any] = [
            "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
            "password": password
        ]
        if !trimmedName.isEmpty {
            payload["data"] = ["full_name": trimmedName]
        }

        let data = try await sendJSON(
            path: "/auth/v1/signup",
            method: "POST",
            body: payload,
            accessToken: nil
        )

        if let session = try? JSONDecoder().decode(SupabaseSession.self, from: data) {
            return .signedIn(session)
        }

        struct WrappedSignUpResponse: Decodable {
            let session: SupabaseSession?
            let user: SupabaseUser?
            let email: String?
        }

        if let wrapped = try? JSONDecoder().decode(WrappedSignUpResponse.self, from: data) {
            if let session = wrapped.session {
                return .signedIn(session)
            }
            let targetEmail = wrapped.user?.email ?? wrapped.email ?? email
            return .confirmationRequired(email: targetEmail)
        }

        return .confirmationRequired(email: email)
    }

    func signIn(email: String, password: String) async throws -> SupabaseSession {
        let payload: [String: Any] = [
            "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
            "password": password
        ]

        let data = try await sendJSON(
            path: "/auth/v1/token",
            queryItems: [URLQueryItem(name: "grant_type", value: "password")],
            method: "POST",
            body: payload,
            accessToken: nil
        )

        guard let session = try? JSONDecoder().decode(SupabaseSession.self, from: data) else {
            throw SupabaseAuthError.invalidResponse
        }
        return session
    }

    func refreshSession(refreshToken: String) async throws -> SupabaseSession {
        let payload: [String: Any] = [
            "refresh_token": refreshToken
        ]

        let data = try await sendJSON(
            path: "/auth/v1/token",
            queryItems: [URLQueryItem(name: "grant_type", value: "refresh_token")],
            method: "POST",
            body: payload,
            accessToken: nil
        )

        guard let session = try? JSONDecoder().decode(SupabaseSession.self, from: data) else {
            throw SupabaseAuthError.invalidResponse
        }
        return session
    }

    func signOut(accessToken: String) async {
        _ = try? await sendJSON(
            path: "/auth/v1/logout",
            method: "POST",
            body: nil,
            accessToken: accessToken
        )
    }

    func resetPassword(email: String) async throws {
        let payload: [String: Any] = [
            "email": email.trimmingCharacters(in: .whitespacesAndNewlines)
        ]

        _ = try await sendJSON(
            path: "/auth/v1/recover",
            method: "POST",
            body: payload,
            accessToken: nil
        )
    }

    // MARK: - Profile & Household Endpoints

    func fetchProfileAndHousehold(session: SupabaseSession) async throws -> (profile: UserProfilePayload, household: HouseholdPayload) {
        let profileData = try await sendJSON(
            path: "/rest/v1/profiles",
            queryItems: [
                URLQueryItem(name: "id", value: "eq.\(session.user.id.uuidString.lowercased())"),
                URLQueryItem(name: "select", value: "id,display_name,default_household_id")
            ],
            method: "GET",
            body: nil,
            accessToken: session.accessToken
        )

        guard let profiles = try? JSONDecoder().decode([UserProfilePayload].self, from: profileData),
              let profile = profiles.first,
              let householdID = profile.defaultHouseholdID
        else {
            throw SupabaseAuthError.invalidResponse
        }

        let household = try await fetchHousehold(id: householdID, accessToken: session.accessToken)
        return (profile, household)
    }

    func fetchHousehold(id: UUID, accessToken: String) async throws -> HouseholdPayload {
        let data = try await sendJSON(
            path: "/rest/v1/households",
            queryItems: [
                URLQueryItem(name: "id", value: "eq.\(id.uuidString.lowercased())"),
                URLQueryItem(name: "select", value: "id,name,invite_code,created_by")
            ],
            method: "GET",
            body: nil,
            accessToken: accessToken
        )

        guard let households = try? JSONDecoder().decode([HouseholdPayload].self, from: data),
              let household = households.first
        else {
            throw SupabaseAuthError.invalidResponse
        }
        return household
    }

    func updateHouseholdName(session: SupabaseSession, householdID: UUID, name: String) async throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        _ = try await sendJSON(
            path: "/rest/v1/households",
            queryItems: [URLQueryItem(name: "id", value: "eq.\(householdID.uuidString.lowercased())")],
            method: "PATCH",
            body: ["name": trimmed],
            accessToken: session.accessToken,
            extraHeaders: ["Prefer": "return=minimal"]
        )
    }

    func joinHousehold(session: SupabaseSession, inviteCode: String) async throws -> HouseholdPayload {
        let cleaned = inviteCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let data = try await sendJSON(
            path: "/rest/v1/rpc/join_household_by_code",
            method: "POST",
            body: ["p_code": cleaned],
            accessToken: session.accessToken
        )

        guard let householdID = try? JSONDecoder().decode(UUID.self, from: data) else {
            throw SupabaseAuthError.invalidResponse
        }

        return try await fetchHousehold(id: householdID, accessToken: session.accessToken)
    }

    // MARK: - HTTP Helper

    private func sendJSON(
        path: String,
        queryItems: [URLQueryItem]? = nil,
        method: String,
        body: [String: Any]?,
        accessToken: String?,
        extraHeaders: [String: String] = [:]
    ) async throws -> Data {
        var components = URLComponents(url: config.url.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        components?.queryItems = queryItems
        guard let url = components?.url else {
            throw SupabaseAuthError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 20
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }

        for (header, value) in extraHeaders {
            request.setValue(value, forHTTPHeaderField: header)
        }

        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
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

        let readable = Self.parseErrorMessage(from: data, statusCode: httpResponse.statusCode)
        if httpResponse.statusCode == 401 || (httpResponse.statusCode == 400 && Self.isInvalidGrant(from: data)) {
            throw SupabaseAuthError.unauthorized(readable)
        }
        throw SupabaseAuthError.serverError(statusCode: httpResponse.statusCode, message: readable)
    }

    private static func isInvalidGrant(from data: Data) -> Bool {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return false
        }
        let code = (json["error_code"] as? String) ?? (json["error"] as? String) ?? ""
        return code == "refresh_token_not_found" || code == "invalid_grant" || code == "session_not_found"
    }

    private static func parseErrorMessage(from data: Data, statusCode: Int) -> String {
        struct ErrorEnvelope: Decodable {
            let error: String?
            let errorCode: String?
            let errorDescription: String?
            let msg: String?
            let message: String?

            enum CodingKeys: String, CodingKey {
                case error
                case errorCode = "error_code"
                case errorDescription = "error_description"
                case msg
                case message
            }
        }

        guard let envelope = try? JSONDecoder().decode(ErrorEnvelope.self, from: data) else {
            return "Ошибка сервера (\(statusCode))"
        }

        let code = (envelope.errorCode ?? envelope.error ?? "").lowercased()
        let rawMessage = envelope.msg ?? envelope.message ?? envelope.errorDescription ?? envelope.error ?? ""
        let lower = rawMessage.lowercased()

        if code == "invalid_credentials" || lower.contains("invalid login credentials") {
            return "Неверный email или пароль"
        }
        if code == "email_not_confirmed" || lower.contains("email not confirmed") {
            return "Подтвердите email по ссылке из письма"
        }
        if code == "user_already_exists" || lower.contains("already registered") {
            return "Пользователь с таким email уже зарегистрирован"
        }
        if code == "weak_password" || lower.contains("password should be") {
            return "Пароль должен содержать не менее 6 символов"
        }
        if code == "over_email_send_rate_limit" || lower.contains("rate limit") {
            return "Слишком много запросов. Подождите пару минут и повторите"
        }
        if code == "validation_failed" || lower.contains("unable to validate email") {
            return "Проверьте корректность email и пароля"
        }
        if !rawMessage.isEmpty {
            return rawMessage
        }
        return "Ошибка авторизации (\(statusCode))"
    }
}
