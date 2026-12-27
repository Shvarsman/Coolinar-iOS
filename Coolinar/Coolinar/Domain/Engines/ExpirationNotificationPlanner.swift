import Foundation

public struct ExpirationNotificationSettings: Codable, Sendable, Equatable, Hashable {
    public var isEnabled: Bool
    public var leadDays: Int
    public var reminderHour: Int
    public var reminderMinute: Int

    public static let `default` = ExpirationNotificationSettings()

    public init(
        isEnabled: Bool = false,
        leadDays: Int = 1,
        reminderHour: Int = 10,
        reminderMinute: Int = 0
    ) {
        self.isEnabled = isEnabled
        self.leadDays = min(3, max(1, leadDays))
        self.reminderHour = min(23, max(0, reminderHour))
        self.reminderMinute = min(59, max(0, reminderMinute))
    }
}

public struct ScheduledExpirationNotification: Identifiable, Sendable, Equatable {
    public let id: String
    public let fireDate: Date
    public let title: String
    public let body: String
    public let productNames: [String]

    public init(
        id: String,
        fireDate: Date,
        title: String,
        body: String,
        productNames: [String]
    ) {
        self.id = id
        self.fireDate = fireDate
        self.title = title
        self.body = body
        self.productNames = productNames
    }
}

/// Чистый доменный планировщик локальных уведомлений об истекающем сроке годности.
public enum ExpirationNotificationPlanner {
    public static let identifierPrefix = "coolinar.expiry."

    private struct Candidate {
        let product: Product
        let fridgeItem: FridgeItem
        let fireDate: Date
        let daysUntilExpiryAtFire: Int
    }

    public static func buildNotifications(
        fridgeItems: [FridgeItem],
        productsByID: [UUID: Product],
        settings: ExpirationNotificationSettings,
        now: Date = Date(),
        calendar: Calendar = .current,
        maxNotifications: Int = 60
    ) -> [ScheduledExpirationNotification] {
        guard settings.isEnabled, maxNotifications > 0 else { return [] }

        var candidates: [Candidate] = []
        let lead = min(3, max(1, settings.leadDays))
        let hour = min(23, max(0, settings.reminderHour))
        let minute = min(59, max(0, settings.reminderMinute))

        for item in fridgeItems where item.deletedAt == nil && item.quantityInBaseUnit > 0 {
            guard let expiresAt = item.expiresAt,
                  let product = productsByID[item.productID],
                  product.deletedAt == nil else {
                continue
            }

            let expiryDay = calendar.startOfDay(for: expiresAt)
            let offsetsToTry: [Int]
            if lead > 1 {
                offsetsToTry = [lead, 1, 0]
            } else {
                offsetsToTry = [1, 0]
            }

            var chosen: (date: Date, offset: Int)?
            for offset in offsetsToTry {
                guard let targetDay = calendar.date(byAdding: .day, value: -offset, to: expiryDay),
                      let fireDate = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: targetDay) else {
                    continue
                }
                if fireDate > now {
                    chosen = (fireDate, offset)
                    break
                }
            }

            if let chosen {
                candidates.append(
                    Candidate(
                        product: product,
                        fridgeItem: item,
                        fireDate: chosen.date,
                        daysUntilExpiryAtFire: chosen.offset
                    )
                )
            }
        }

        guard !candidates.isEmpty else { return [] }

        let grouped = Dictionary(grouping: candidates, by: { calendar.startOfDay(for: $0.fireDate) })
        let sortedDays = grouped.keys.sorted()

        var result: [ScheduledExpirationNotification] = []
        for day in sortedDays {
            guard let group = grouped[day], !group.isEmpty else { continue }
            let sortedGroup = group.sorted {
                $0.product.name.localizedCaseInsensitiveCompare($1.product.name) == .orderedAscending
            }
            let fireDate = sortedGroup[0].fireDate
            let comps = calendar.dateComponents([.year, .month, .day], from: fireDate)
            let identifier = String(
                format: "%@%04d-%02d-%02d",
                identifierPrefix,
                comps.year ?? 0,
                comps.month ?? 0,
                comps.day ?? 0
            )
            let productNames = sortedGroup.map(\.product.name)

            let title: String
            let body: String
            if sortedGroup.count == 1 {
                let single = sortedGroup[0]
                switch single.daysUntilExpiryAtFire {
                case 0:
                    title = "Сегодня истекает срок годности"
                case 1:
                    title = "Завтра истекает срок годности"
                default:
                    title = "Через \(single.daysUntilExpiryAtFire) дн. истекает срок годности"
                }
                let formattedQty = UnitConverter.formatBaseQuantity(
                    single.fridgeItem.quantityInBaseUnit,
                    baseUnit: single.product.baseUnit
                )
                body = "\(single.product.name) (\(formattedQty)) — используйте вовремя, чтобы не выбросить."
            } else {
                let count = sortedGroup.count
                title = "Истекает срок у \(count) \(genitiveProductsWord(for: count))"
                let topThree = productNames.prefix(3).joined(separator: ", ")
                let rest = count - 3
                if rest > 0 {
                    body = "Проверьте в Запасах: \(topThree) и ещё \(rest)."
                } else {
                    body = "Проверьте в Запасах: \(topThree)."
                }
            }

            result.append(
                ScheduledExpirationNotification(
                    id: identifier,
                    fireDate: fireDate,
                    title: title,
                    body: body,
                    productNames: productNames
                )
            )
        }

        return Array(result.prefix(maxNotifications))
    }

    private static func genitiveProductsWord(for count: Int) -> String {
        let mod100 = count % 100
        let mod10 = count % 10
        if mod10 == 1 && mod100 != 11 {
            return "продукта"
        }
        return "продуктов"
    }
}
