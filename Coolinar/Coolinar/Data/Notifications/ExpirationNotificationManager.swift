import Foundation
import Observation
import UserNotifications

final class CoolinarNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}

@Observable
@MainActor
final class ExpirationNotificationManager {
    private static let settingsKey = "coolinar.notifications.expirationSettings"
    private static let testNotificationID = "coolinar.expiry.test"

    private let isDisabled: Bool
    private(set) var settings: ExpirationNotificationSettings
    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    private(set) var scheduledCount: Int = 0
    private(set) var testNotificationSentMessage: String?

    init(disabled: Bool = false) {
        self.isDisabled = disabled
        if disabled {
            self.settings = .default
            self.authorizationStatus = .authorized
        } else if let data = UserDefaults.standard.data(forKey: Self.settingsKey),
                  let decoded = try? JSONDecoder().decode(ExpirationNotificationSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = .default
        }
    }

    func refreshAuthorizationStatus() async {
        guard !isDisabled else {
            authorizationStatus = .authorized
            return
        }
        let current = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = current.authorizationStatus
    }

    @discardableResult
    func setEnabled(
        _ enabled: Bool,
        householdID: UUID,
        fridgeRepository: FridgeRepository,
        productRepository: ProductRepository
    ) async -> Bool {
        testNotificationSentMessage = nil

        if !enabled {
            settings.isEnabled = false
            persistSettings()
            scheduledCount = 0
            if !isDisabled {
                await clearPendingExpirationNotifications()
            }
            return true
        }

        if !isDisabled {
            let center = UNUserNotificationCenter.current()
            let current = await center.notificationSettings()
            authorizationStatus = current.authorizationStatus

            if current.authorizationStatus == .notDetermined {
                let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
                let updated = await center.notificationSettings()
                authorizationStatus = updated.authorizationStatus
                if !granted {
                    settings.isEnabled = false
                    persistSettings()
                    scheduledCount = 0
                    return false
                }
            } else if current.authorizationStatus == .denied {
                settings.isEnabled = false
                persistSettings()
                scheduledCount = 0
                return false
            }
        }

        settings.isEnabled = true
        persistSettings()
        await reschedule(
            householdID: householdID,
            fridgeRepository: fridgeRepository,
            productRepository: productRepository
        )
        return true
    }

    func updateLeadDays(
        _ days: Int,
        householdID: UUID,
        fridgeRepository: FridgeRepository,
        productRepository: ProductRepository
    ) async {
        settings.leadDays = min(3, max(1, days))
        persistSettings()
        await reschedule(
            householdID: householdID,
            fridgeRepository: fridgeRepository,
            productRepository: productRepository
        )
    }

    func updateReminderTime(
        hour: Int,
        minute: Int,
        householdID: UUID,
        fridgeRepository: FridgeRepository,
        productRepository: ProductRepository
    ) async {
        settings.reminderHour = min(23, max(0, hour))
        settings.reminderMinute = min(59, max(0, minute))
        persistSettings()
        await reschedule(
            householdID: householdID,
            fridgeRepository: fridgeRepository,
            productRepository: productRepository
        )
    }

    func reschedule(
        householdID: UUID,
        fridgeRepository: FridgeRepository,
        productRepository: ProductRepository
    ) async {
        guard settings.isEnabled else {
            scheduledCount = 0
            if !isDisabled {
                await clearPendingExpirationNotifications()
            }
            return
        }

        do {
            async let fridgeTask = fridgeRepository.fetchAll(householdID: householdID)
            async let productsTask = productRepository.fetchAll(householdID: householdID)
            let (fridgeItems, products) = try await (fridgeTask, productsTask)
            let productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })

            let planned = ExpirationNotificationPlanner.buildNotifications(
                fridgeItems: fridgeItems,
                productsByID: productsByID,
                settings: settings
            )
            scheduledCount = planned.count

            guard !isDisabled else { return }

            let center = UNUserNotificationCenter.current()
            await clearPendingExpirationNotifications()

            let calendar = Calendar.current
            for item in planned {
                let content = UNMutableNotificationContent()
                content.title = item.title
                content.body = item.body
                content.sound = .default

                let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.fireDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let request = UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
                try? await center.add(request)
            }
        } catch {
            // Ошибка чтения локального кэша не должна мешать работе приложения
        }
    }

    func scheduleTestNotification() async {
        testNotificationSentMessage = "Тестовое уведомление придёт через 5 сек."
        guard !isDisabled else { return }

        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = "Проверка уведомлений Coolinar"
        content.body = "Напоминания об истекающем сроке годности работают."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        let request = UNNotificationRequest(identifier: Self.testNotificationID, content: content, trigger: trigger)
        center.removePendingNotificationRequests(withIdentifiers: [Self.testNotificationID])
        try? await center.add(request)
    }

    private func clearPendingExpirationNotifications() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let idsToRemove = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(ExpirationNotificationPlanner.identifierPrefix) && $0 != Self.testNotificationID }
        if !idsToRemove.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: idsToRemove)
        }
    }

    private func persistSettings() {
        guard !isDisabled else { return }
        if let encoded = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(encoded, forKey: Self.settingsKey)
        }
    }
}
