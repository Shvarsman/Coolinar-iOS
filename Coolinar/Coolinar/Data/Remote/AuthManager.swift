import Foundation
import Observation

enum AuthState: Equatable {
    case offline
    case authenticated(
        userID: UUID,
        email: String,
        displayName: String,
        householdID: UUID,
        householdName: String,
        inviteCode: String?
    )

    var isAuthenticated: Bool {
        if case .authenticated = self { return true }
        return false
    }
}

private struct CachedCloudAccount: Codable {
    let userID: UUID
    let email: String
    let displayName: String
    let householdID: UUID
    let householdName: String
    let inviteCode: String?
}

@Observable
@MainActor
final class AuthManager {
    private static let cachedAccountKey = "coolinar.auth.cachedAccount"

    private let client: SupabaseAuthClient?
    private(set) var session: SupabaseSession?

    private(set) var state: AuthState = .offline
    private(set) var isLoading = false
    var errorMessage: String?
    var infoMessage: String?

    var isConfigured: Bool { client != nil }

    /// (newHouseholdID, migrateLocalData)
    var onHouseholdChanged: ((UUID, Bool) -> Void)?
    var onSignedOut: (() -> Void)?

    init(config: SupabaseConfig? = SupabaseConfig.load(), skipStoredSession: Bool = false) {
        if let config {
            self.client = SupabaseAuthClient(config: config)
        } else {
            self.client = nil
        }

        if !skipStoredSession, let storedSession = KeychainSessionStore.load() {
            self.session = storedSession
            if let cached = Self.loadCachedAccount(), cached.userID == storedSession.user.id {
                self.state = .authenticated(
                    userID: cached.userID,
                    email: cached.email,
                    displayName: cached.displayName,
                    householdID: cached.householdID,
                    householdName: cached.householdName,
                    inviteCode: cached.inviteCode
                )
            }
        }
    }

    func restoreSession() async {
        guard let client, let currentSession = KeychainSessionStore.load() else { return }

        do {
            let activeSession: SupabaseSession
            if currentSession.isExpiringSoon {
                activeSession = try await client.refreshSession(refreshToken: currentSession.refreshToken)
                KeychainSessionStore.save(activeSession)
            } else {
                activeSession = currentSession
            }
            self.session = activeSession

            let (profile, household) = try await client.fetchProfileAndHousehold(session: activeSession)
            applyAuthenticatedState(session: activeSession, profile: profile, household: household, migrateLocalData: false)
        } catch let authError as SupabaseAuthError where authError.isSessionInvalid {
            clearLocalCloudSession(notifySignOut: true)
        } catch {
            // При отсутствии сети остаёмся в кешированном состоянии .authenticated
        }
    }

    func signIn(email: String, password: String) async -> Bool {
        guard let client else {
            errorMessage = SupabaseAuthError.notConfigured.localizedDescription
            return false
        }

        let cleanedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedEmail.isEmpty, !password.isEmpty else {
            errorMessage = "Введите email и пароль"
            return false
        }

        isLoading = true
        errorMessage = nil
        infoMessage = nil
        defer { isLoading = false }

        do {
            let newSession = try await client.signIn(email: cleanedEmail, password: password)
            KeychainSessionStore.save(newSession)
            self.session = newSession

            let (profile, household) = try await client.fetchProfileAndHousehold(session: newSession)
            applyAuthenticatedState(session: newSession, profile: profile, household: household, migrateLocalData: true)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func signUp(email: String, password: String, displayName: String) async -> Bool {
        guard let client else {
            errorMessage = SupabaseAuthError.notConfigured.localizedDescription
            return false
        }

        let cleanedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedEmail.isEmpty else {
            errorMessage = "Введите email"
            return false
        }
        guard password.count >= 6 else {
            errorMessage = "Пароль должен содержать не менее 6 символов"
            return false
        }

        isLoading = true
        errorMessage = nil
        infoMessage = nil
        defer { isLoading = false }

        do {
            let outcome = try await client.signUp(email: cleanedEmail, password: password, displayName: displayName)
            switch outcome {
            case .signedIn(let newSession):
                KeychainSessionStore.save(newSession)
                self.session = newSession

                let (profile, household) = try await client.fetchProfileAndHousehold(session: newSession)
                applyAuthenticatedState(session: newSession, profile: profile, household: household, migrateLocalData: true)
                return true

            case .confirmationRequired(let targetEmail):
                infoMessage = "Мы отправили письмо со ссылкой подтверждения на \(targetEmail). После подтверждения выполните вход."
                return false
            }
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func resetPassword(email: String) async -> Bool {
        guard let client else {
            errorMessage = SupabaseAuthError.notConfigured.localizedDescription
            return false
        }

        let cleanedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedEmail.isEmpty else {
            errorMessage = "Введите email для восстановления пароля"
            return false
        }

        isLoading = true
        errorMessage = nil
        infoMessage = nil
        defer { isLoading = false }

        do {
            try await client.resetPassword(email: cleanedEmail)
            infoMessage = "Инструкция по сбросу пароля отправлена на \(cleanedEmail)"
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func joinHousehold(code: String) async -> Bool {
        guard let client else {
            errorMessage = SupabaseAuthError.notConfigured.localizedDescription
            return false
        }
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !cleaned.isEmpty else {
            errorMessage = "Введите код приглашения"
            return false
        }

        isLoading = true
        errorMessage = nil
        infoMessage = nil
        defer { isLoading = false }

        do {
            let activeSession = try await refreshedSessionIfNeeded(client: client)
            let household = try await client.joinHousehold(session: activeSession, inviteCode: cleaned)
            let displayName: String
            if case .authenticated(_, _, let currentName, _, _, _) = state {
                displayName = currentName
            } else {
                displayName = activeSession.user.userMetadata?.fullName ?? activeSession.user.email ?? "Пользователь"
            }

            let updatedProfile = UserProfilePayload(
                id: activeSession.user.id,
                displayName: displayName,
                defaultHouseholdID: household.id
            )
            applyAuthenticatedState(session: activeSession, profile: updatedProfile, household: household, migrateLocalData: false)
            infoMessage = "Вы подключились к дому «\(household.name)»"
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func updateHouseholdName(_ name: String) async -> Bool {
        guard let client else {
            errorMessage = SupabaseAuthError.notConfigured.localizedDescription
            return false
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        guard case .authenticated(let userID, let email, let displayName, let householdID, _, let inviteCode) = state else {
            return false
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let activeSession = try await refreshedSessionIfNeeded(client: client)
            try await client.updateHouseholdName(session: activeSession, householdID: householdID, name: trimmed)

            let updatedState = AuthState.authenticated(
                userID: userID,
                email: email,
                displayName: displayName,
                householdID: householdID,
                householdName: trimmed,
                inviteCode: inviteCode
            )
            self.state = updatedState
            Self.saveCachedAccount(
                CachedCloudAccount(
                    userID: userID,
                    email: email,
                    displayName: displayName,
                    householdID: householdID,
                    householdName: trimmed,
                    inviteCode: inviteCode
                )
            )
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func signOut() async {
        isLoading = true
        defer { isLoading = false }

        if let client, let token = session?.accessToken {
            await client.signOut(accessToken: token)
        }
        clearLocalCloudSession(notifySignOut: true)
    }

    func validAccessToken() async throws -> String {
        guard let client else { throw SupabaseAuthError.notConfigured }
        let activeSession = try await refreshedSessionIfNeeded(client: client)
        return activeSession.accessToken
    }

    // MARK: - Helpers

    private func refreshedSessionIfNeeded(client: SupabaseAuthClient) async throws -> SupabaseSession {
        guard let currentSession = session ?? KeychainSessionStore.load() else {
            throw SupabaseAuthError.unauthorized("Требуется повторный вход")
        }
        if currentSession.isExpiringSoon {
            let refreshed = try await client.refreshSession(refreshToken: currentSession.refreshToken)
            KeychainSessionStore.save(refreshed)
            self.session = refreshed
            return refreshed
        }
        return currentSession
    }

    private func applyAuthenticatedState(
        session: SupabaseSession,
        profile: UserProfilePayload,
        household: HouseholdPayload,
        migrateLocalData: Bool
    ) {
        let email = session.user.email ?? ""
        let resolvedName = profile.displayName.isEmpty
            ? (session.user.userMetadata?.fullName ?? email)
            : profile.displayName

        let newState = AuthState.authenticated(
            userID: session.user.id,
            email: email,
            displayName: resolvedName,
            householdID: household.id,
            householdName: household.name,
            inviteCode: household.inviteCode
        )
        self.state = newState

        Self.saveCachedAccount(
            CachedCloudAccount(
                userID: session.user.id,
                email: email,
                displayName: resolvedName,
                householdID: household.id,
                householdName: household.name,
                inviteCode: household.inviteCode
            )
        )

        onHouseholdChanged?(household.id, migrateLocalData)
    }

    private func clearLocalCloudSession(notifySignOut: Bool) {
        KeychainSessionStore.clear()
        Self.clearCachedAccount()
        session = nil
        state = .offline
        errorMessage = nil
        infoMessage = nil
        if notifySignOut {
            onSignedOut?()
        }
    }

    private static func saveCachedAccount(_ account: CachedCloudAccount) {
        guard let data = try? JSONEncoder().encode(account) else { return }
        UserDefaults.standard.set(data, forKey: cachedAccountKey)
    }

    private static func loadCachedAccount() -> CachedCloudAccount? {
        guard let data = UserDefaults.standard.data(forKey: cachedAccountKey) else { return nil }
        return try? JSONDecoder().decode(CachedCloudAccount.self, from: data)
    }

    private static func clearCachedAccount() {
        UserDefaults.standard.removeObject(forKey: cachedAccountKey)
    }
}
