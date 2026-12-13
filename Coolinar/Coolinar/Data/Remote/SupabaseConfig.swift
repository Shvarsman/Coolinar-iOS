import Foundation

nonisolated struct SupabaseConfig: Sendable {
    let url: URL
    let publishableKey: String

    static func load() -> SupabaseConfig? {
        guard let plistURL = Bundle.main.url(forResource: "SupabaseConfig", withExtension: "plist"),
              let rawDict = NSDictionary(contentsOf: plistURL) as? [String: Any],
              let urlString = rawDict["SUPABASE_URL"] as? String,
              let key = rawDict["SUPABASE_PUBLISHABLE_KEY"] as? String
        else {
            return nil
        }

        let trimmedURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedURL.isEmpty,
              !trimmedKey.isEmpty,
              !trimmedURL.contains("YOUR_PROJECT_REF"),
              !trimmedKey.contains("YOUR_SUPABASE"),
              let url = URL(string: trimmedURL)
        else {
            return nil
        }

        return SupabaseConfig(url: url, publishableKey: trimmedKey)
    }
}
