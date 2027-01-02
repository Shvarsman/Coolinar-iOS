import Foundation
import Observation

@Observable
@MainActor
final class PersonalNutritionStore {
    private static let keyPrefix = "coolinar.personalNutritionProfile."
    private static let offlineKey = "coolinar.personalNutritionProfile.offline"

    private let defaults: UserDefaults
    private var currentUserID: UUID?
    private let onLocalMutation: (() -> Void)?

    private(set) var profile: PersonalNutritionProfile?

    init(
        defaults: UserDefaults = .standard,
        onLocalMutation: (() -> Void)? = nil
    ) {
        self.defaults = defaults
        self.onLocalMutation = onLocalMutation
    }

    var effectiveTargets: NutritionTargets {
        profile?.effectiveTargets ?? .empty
    }

    var summaryText: String {
        let targets = effectiveTargets
        guard targets.hasAnyTarget else { return "Не заданы" }

        var parts: [String] = []
        if let calories = targets.calories {
            parts.append("\(NutritionFormatter.kcal(calories)) ккал")
        }
        if let protein = targets.protein {
            parts.append("Б \(NutritionFormatter.grams(protein)) г")
        }
        if parts.isEmpty {
            if let fat = targets.fat {
                parts.append("Ж \(NutritionFormatter.grams(fat)) г")
            }
            if let carbs = targets.carbs {
                parts.append("У \(NutritionFormatter.grams(carbs)) г")
            }
        }
        return parts.joined(separator: " · ")
    }

    func load(for userID: UUID?, legacyCalorieLimit: Double? = nil) {
        let isSwitchingUser = (currentUserID != userID) || (profile == nil)
        currentUserID = userID

        let storageKey = key(for: userID)
        if let stored = readProfile(forKey: storageKey) {
            profile = stored
            return
        }

        // If user just signed in and had an offline profile, carry it into their user slot once.
        if userID != nil, let offlineProfile = readProfile(forKey: Self.offlineKey) {
            writeProfile(offlineProfile, forKey: storageKey)
            profile = offlineProfile
            return
        }

        if let legacyCalorieLimit, legacyCalorieLimit > 0 {
            let migrated = PersonalNutritionProfile.migratedFromLegacyCalorieLimit(
                legacyCalorieLimit,
                now: Date(timeIntervalSince1970: 0)
            )
            writeProfile(migrated, forKey: storageKey)
            profile = migrated
            return
        }

        if isSwitchingUser {
            profile = nil
        }
    }

    func save(_ newProfile: PersonalNutritionProfile, triggerSync: Bool = true) {
        var stamped = newProfile
        stamped.updatedAt = Date()
        profile = stamped
        writeProfile(stamped, forKey: key(for: currentUserID))
        if triggerSync {
            onLocalMutation?()
        }
    }

    func clearGoals() {
        var updated = profile ?? PersonalNutritionProfile()
        updated.isEnabled = false
        updated.updatedAt = Date()
        profile = updated
        writeProfile(updated, forKey: key(for: currentUserID))
        onLocalMutation?()
    }

    func applyRemote(_ remoteProfile: PersonalNutritionProfile, for userID: UUID) {
        writeProfile(remoteProfile, forKey: key(for: userID))
        if currentUserID == userID {
            profile = remoteProfile
        }
    }

    private func key(for userID: UUID?) -> String {
        guard let userID else { return Self.offlineKey }
        return "\(Self.keyPrefix)\(userID.uuidString.lowercased())"
    }

    private func readProfile(forKey key: String) -> PersonalNutritionProfile? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(PersonalNutritionProfile.self, from: data)
    }

    private func writeProfile(_ profile: PersonalNutritionProfile, forKey key: String) {
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: key)
        }
    }
}
