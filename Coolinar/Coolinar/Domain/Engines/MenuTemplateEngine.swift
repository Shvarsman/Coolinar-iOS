import Foundation

public enum MenuTemplateEngine {
    /// Возвращает даты для выбранных дней недели (1 = Пн … 7 = Вс) внутри недели Пн–Вс, содержащей `anchorDate`.
    public static func weekDates(
        for weekdays: Set<Int>,
        around anchorDate: Date,
        calendar: Calendar = .current
    ) -> [Date] {
        let validWeekdays = weekdays.filter { (1...7).contains($0) }.sorted()
        guard !validWeekdays.isEmpty else { return [] }

        let monday = startOfWeek(for: anchorDate, calendar: calendar)
        return validWeekdays.compactMap { isoWeekday in
            calendar.date(byAdding: .day, value: isoWeekday - 1, to: monday)
                .map { calendar.startOfDay(for: $0) }
        }
    }

    /// Возвращает понедельник (начало дня) недели Пн–Вс, содержащей `date`.
    public static func startOfWeek(for date: Date, calendar: Calendar = .current) -> Date {
        let anchor = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: anchor) // 1 = Sun, 2 = Mon, ..., 7 = Sat
        let mondayOffset = (weekday + 5) % 7
        return calendar.date(byAdding: .day, value: -mondayOffset, to: anchor) ?? anchor
    }

    /// Создаёт копии слота (рецепта или продукта) на указанные даты, пропуская полные дубликаты
    /// в тот же день и приём пищи.
    public static func repeatSlot(
        _ source: MealSlot,
        on targetDates: [Date],
        existingSlots: [MealSlot],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [MealSlot] {
        let activeExisting = existingSlots.filter { $0.deletedAt == nil }
        var knownKeys = Set(activeExisting.compactMap { duplicateKey(for: $0, calendar: calendar) })
        var created: [MealSlot] = []

        for rawDate in targetDates {
            let day = calendar.startOfDay(for: rawDate)
            let candidate = MealSlot(
                id: UUID(),
                householdID: source.householdID,
                date: day,
                mealType: source.mealType,
                recipeID: source.recipeID,
                productID: source.productID,
                productQuantityInBaseUnit: source.productQuantityInBaseUnit,
                servings: source.servings,
                status: .planned,
                preparedDishID: nil,
                updatedAt: now,
                deletedAt: nil
            )
            guard let key = duplicateKey(for: candidate, calendar: calendar),
                  !knownKeys.contains(key) else {
                continue
            }
            knownKeys.insert(key)
            created.append(candidate)
        }

        return created
    }

    /// Возвращает активные слоты прошлой недели (относительно недели `anchorDate`).
    public static func previousWeekSlots(
        around anchorDate: Date,
        allSlots: [MealSlot],
        calendar: Calendar = .current
    ) -> [MealSlot] {
        let currentMonday = startOfWeek(for: anchorDate, calendar: calendar)
        guard let previousMonday = calendar.date(byAdding: .day, value: -7, to: currentMonday) else {
            return []
        }

        return allSlots.filter { slot in
            guard slot.deletedAt == nil else { return false }
            let day = calendar.startOfDay(for: slot.date)
            return day >= previousMonday && day < currentMonday
        }
    }

    /// Копирует все активные слоты прошлой недели (сдвиг на +7 дней) в неделю `anchorDate`,
    /// сбрасывая статус в `.planned` и пропуская дубликаты.
    public static func copyPreviousWeek(
        around anchorDate: Date,
        allSlots: [MealSlot],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [MealSlot] {
        let sourceSlots = previousWeekSlots(around: anchorDate, allSlots: allSlots, calendar: calendar)
        guard !sourceSlots.isEmpty else { return [] }

        var knownKeys = Set(
            allSlots
                .filter { $0.deletedAt == nil }
                .compactMap { duplicateKey(for: $0, calendar: calendar) }
        )
        var created: [MealSlot] = []

        for slot in sourceSlots {
            let sourceDay = calendar.startOfDay(for: slot.date)
            guard let targetDay = calendar.date(byAdding: .day, value: 7, to: sourceDay) else {
                continue
            }
            let candidate = MealSlot(
                id: UUID(),
                householdID: slot.householdID,
                date: calendar.startOfDay(for: targetDay),
                mealType: slot.mealType,
                recipeID: slot.recipeID,
                productID: slot.productID,
                productQuantityInBaseUnit: slot.productQuantityInBaseUnit,
                servings: slot.servings,
                status: .planned,
                preparedDishID: nil,
                updatedAt: now,
                deletedAt: nil
            )
            guard let key = duplicateKey(for: candidate, calendar: calendar),
                  !knownKeys.contains(key) else {
                continue
            }
            knownKeys.insert(key)
            created.append(candidate)
        }

        return created
    }

    private struct DuplicateKey: Hashable {
        let day: Date
        let mealType: MealType
        let recipeID: UUID?
        let productID: UUID?
    }

    private static func duplicateKey(for slot: MealSlot, calendar: Calendar) -> DuplicateKey? {
        if slot.recipeID == nil && slot.productID == nil {
            return nil
        }
        return DuplicateKey(
            day: calendar.startOfDay(for: slot.date),
            mealType: slot.mealType,
            recipeID: slot.recipeID,
            productID: slot.productID
        )
    }
}
