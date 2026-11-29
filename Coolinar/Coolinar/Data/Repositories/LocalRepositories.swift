import Foundation
import SwiftData

final class LocalProductRepository: ProductRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func fetchAll(householdID: UUID) async throws -> [Product] {
        let descriptor = FetchDescriptor<ProductEntity>(
            predicate: #Predicate { $0.deletedAt == nil && ($0.householdID == nil || $0.householdID == householdID) },
            sortBy: [SortDescriptor(\.name)]
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    func save(_ product: Product) async throws {
        let targetID = product.id
        let descriptor = FetchDescriptor<ProductEntity>(predicate: #Predicate { $0.id == targetID })
        if let existing = try context.fetch(descriptor).first {
            existing.apply(from: product)
        } else {
            context.insert(ProductEntity(from: product))
        }
        try context.save()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<ProductEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
        }
    }
}

final class LocalFridgeRepository: FridgeRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func fetchAll(householdID: UUID) async throws -> [FridgeItem] {
        let descriptor = FetchDescriptor<FridgeItemEntity>(
            predicate: #Predicate { $0.deletedAt == nil && $0.householdID == householdID }
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    func upsert(_ item: FridgeItem) async throws {
        try upsertWithoutSaving(item)
        try context.save()
    }

    func upsertBatch(_ items: [FridgeItem]) async throws {
        for item in items {
            try upsertWithoutSaving(item)
        }
        try context.save()
    }

    private func upsertWithoutSaving(_ item: FridgeItem) throws {
        let targetID = item.id
        let descriptor = FetchDescriptor<FridgeItemEntity>(predicate: #Predicate { $0.id == targetID })
        if let existing = try context.fetch(descriptor).first {
            existing.apply(from: item)
        } else {
            context.insert(FridgeItemEntity(from: item))
        }
    }
}

final class LocalRecipeRepository: RecipeRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func fetchAll(householdID: UUID) async throws -> [Recipe] {
        let descriptor = FetchDescriptor<RecipeEntity>(
            predicate: #Predicate { $0.deletedAt == nil && $0.householdID == householdID },
            sortBy: [SortDescriptor(\.title)]
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    func save(_ recipe: Recipe) async throws {
        let targetID = recipe.id
        let descriptor = FetchDescriptor<RecipeEntity>(predicate: #Predicate { $0.id == targetID })
        if let existing = try context.fetch(descriptor).first {
            existing.apply(from: recipe)
        } else {
            context.insert(RecipeEntity(from: recipe))
        }
        try context.save()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<RecipeEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
        }
    }
}

final class LocalPreparedDishRepository: PreparedDishRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func fetchActive(householdID: UUID) async throws -> [PreparedDish] {
        let descriptor = FetchDescriptor<PreparedDishEntity>(
            predicate: #Predicate {
                $0.deletedAt == nil && $0.householdID == householdID && $0.remainingServings > 0
            },
            sortBy: [SortDescriptor(\.cookedAt, order: .reverse)]
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    func save(_ dish: PreparedDish) async throws {
        let targetID = dish.id
        let descriptor = FetchDescriptor<PreparedDishEntity>(predicate: #Predicate { $0.id == targetID })
        if let existing = try context.fetch(descriptor).first {
            existing.apply(from: dish)
        } else {
            context.insert(PreparedDishEntity(from: dish))
        }
        try context.save()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<PreparedDishEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
        }
    }
}

final class LocalMealPlanRepository: MealPlanRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func fetchSlots(householdID: UUID, from startDate: Date, to endDate: Date) async throws -> [MealSlot] {
        let descriptor = FetchDescriptor<MealSlotEntity>(
            predicate: #Predicate {
                $0.deletedAt == nil && $0.householdID == householdID && $0.date >= startDate && $0.date <= endDate
            },
            sortBy: [SortDescriptor(\.date)]
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    func save(_ slot: MealSlot) async throws {
        try saveWithoutSaving(slot)
        try context.save()
    }

    func saveBatch(_ slots: [MealSlot]) async throws {
        for slot in slots {
            try saveWithoutSaving(slot)
        }
        try context.save()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<MealSlotEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
        }
    }

    private func saveWithoutSaving(_ slot: MealSlot) throws {
        let targetID = slot.id
        let descriptor = FetchDescriptor<MealSlotEntity>(predicate: #Predicate { $0.id == targetID })
        if let existing = try context.fetch(descriptor).first {
            existing.apply(from: slot)
        } else {
            context.insert(MealSlotEntity(from: slot))
        }
    }
}

final class LocalShoppingRepository: ShoppingRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func fetchManualItems(householdID: UUID) async throws -> [ShoppingListItem] {
        let descriptor = FetchDescriptor<ShoppingListItemEntity>(
            predicate: #Predicate { $0.deletedAt == nil && $0.householdID == householdID && $0.isManual == true }
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    func save(_ item: ShoppingListItem) async throws {
        let targetID = item.id
        let descriptor = FetchDescriptor<ShoppingListItemEntity>(predicate: #Predicate { $0.id == targetID })
        if let existing = try context.fetch(descriptor).first {
            existing.apply(from: item)
        } else {
            context.insert(ShoppingListItemEntity(from: item))
        }
        try context.save()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<ShoppingListItemEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
        }
    }
}

final class LocalPurchaseHistoryRepository: PurchaseHistoryRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func fetchRecords(householdID: UUID, from startDate: Date, to endDate: Date) async throws -> [PurchaseRecord] {
        let descriptor = FetchDescriptor<PurchaseRecordEntity>(
            predicate: #Predicate {
                $0.householdID == householdID && $0.purchasedAt >= startDate && $0.purchasedAt <= endDate
            },
            sortBy: [SortDescriptor(\.purchasedAt, order: .reverse)]
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    func recordPurchase(_ record: PurchaseRecord) async throws {
        context.insert(PurchaseRecordEntity(from: record))
        try context.save()
    }
}

final class LocalPlannerSettingsRepository: PlannerSettingsRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func fetch(householdID: UUID) async throws -> PlannerSettings {
        let descriptor = FetchDescriptor<PlannerSettingsEntity>(
            predicate: #Predicate { $0.householdID == householdID }
        )
        if let existing = try context.fetch(descriptor).first {
            return existing.toDomain()
        }
        let defaults = PlannerSettings(householdID: householdID)
        context.insert(PlannerSettingsEntity(from: defaults))
        try context.save()
        return defaults
    }

    func save(_ settings: PlannerSettings) async throws {
        let targetID = settings.householdID
        let descriptor = FetchDescriptor<PlannerSettingsEntity>(
            predicate: #Predicate { $0.householdID == targetID }
        )
        if let existing = try context.fetch(descriptor).first {
            existing.apply(from: settings)
        } else {
            context.insert(PlannerSettingsEntity(from: settings))
        }
        try context.save()
    }
}
