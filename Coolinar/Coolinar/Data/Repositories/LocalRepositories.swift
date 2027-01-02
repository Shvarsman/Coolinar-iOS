import Foundation
import SwiftData

final class LocalProductRepository: ProductRepository {
    private let context: ModelContext
    private let onLocalMutation: (() -> Void)?

    init(context: ModelContext, onLocalMutation: (() -> Void)? = nil) {
        self.context = context
        self.onLocalMutation = onLocalMutation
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
        onLocalMutation?()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<ProductEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
            onLocalMutation?()
        }
    }
}

final class LocalProductVariantRepository: ProductVariantRepository {
    private let context: ModelContext
    private let onLocalMutation: (() -> Void)?

    init(context: ModelContext, onLocalMutation: (() -> Void)? = nil) {
        self.context = context
        self.onLocalMutation = onLocalMutation
    }

    func fetchAll(householdID: UUID) async throws -> [ProductVariant] {
        let descriptor = FetchDescriptor<ProductVariantEntity>(
            predicate: #Predicate { $0.deletedAt == nil && ($0.householdID == nil || $0.householdID == householdID) },
            sortBy: [SortDescriptor(\.name)]
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    func save(_ variant: ProductVariant) async throws {
        let targetID = variant.id
        let descriptor = FetchDescriptor<ProductVariantEntity>(predicate: #Predicate { $0.id == targetID })
        if let existing = try context.fetch(descriptor).first {
            existing.apply(from: variant)
        } else {
            context.insert(ProductVariantEntity(from: variant))
        }
        try context.save()
        onLocalMutation?()
    }

    func setDefaultChoice(variantID: UUID?, forProductID productID: UUID, householdID: UUID) async throws {
        let descriptor = FetchDescriptor<ProductVariantEntity>(
            predicate: #Predicate {
                $0.deletedAt == nil &&
                $0.productID == productID &&
                ($0.householdID == nil || $0.householdID == householdID)
            }
        )
        let entities = try context.fetch(descriptor)
        let now = Date()
        for entity in entities {
            let shouldBeDefault = (entity.id == variantID)
            if entity.isDefaultChoice != shouldBeDefault {
                entity.isDefaultChoice = shouldBeDefault
                if entity.householdID != nil {
                    entity.updatedAt = now
                }
            }
        }
        try context.save()
        onLocalMutation?()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<ProductVariantEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
            onLocalMutation?()
        }
    }
}

final class LocalFridgeRepository: FridgeRepository {
    private let context: ModelContext
    private let onLocalMutation: (() -> Void)?

    init(context: ModelContext, onLocalMutation: (() -> Void)? = nil) {
        self.context = context
        self.onLocalMutation = onLocalMutation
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
        onLocalMutation?()
    }

    func upsertBatch(_ items: [FridgeItem]) async throws {
        guard !items.isEmpty else { return }
        for item in items {
            try upsertWithoutSaving(item)
        }
        try context.save()
        onLocalMutation?()
    }

    private func upsertWithoutSaving(_ item: FridgeItem) throws {
        let targetID = item.id
        let descriptor = FetchDescriptor<FridgeItemEntity>(predicate: #Predicate { $0.id == targetID })
        let existingByID = try context.fetch(descriptor).first

        var matchingByKey: [FridgeItemEntity] = []
        if item.deletedAt == nil {
            let targetHousehold = item.householdID
            let targetProduct = item.productID
            let byKey = FetchDescriptor<FridgeItemEntity>(
                predicate: #Predicate {
                    $0.householdID == targetHousehold &&
                    $0.productID == targetProduct &&
                    $0.deletedAt == nil
                }
            )
            matchingByKey = try context.fetch(byKey).filter { $0.variantID == item.variantID }
        }

        if let existingByID {
            existingByID.apply(from: item)
            for other in matchingByKey where other.id != existingByID.id {
                other.deletedAt = item.updatedAt
                other.updatedAt = item.updatedAt
            }
        } else if let existingByKey = matchingByKey.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
            existingByKey.apply(from: item)
            for other in matchingByKey where other.id != existingByKey.id {
                other.deletedAt = item.updatedAt
                other.updatedAt = item.updatedAt
            }
        } else {
            context.insert(FridgeItemEntity(from: item))
        }
    }
}

final class LocalRecipeRepository: RecipeRepository {
    private let context: ModelContext
    private let onLocalMutation: (() -> Void)?

    init(context: ModelContext, onLocalMutation: (() -> Void)? = nil) {
        self.context = context
        self.onLocalMutation = onLocalMutation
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
        onLocalMutation?()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<RecipeEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
            onLocalMutation?()
        }
    }
}

final class LocalPreparedDishRepository: PreparedDishRepository {
    private let context: ModelContext
    private let onLocalMutation: (() -> Void)?

    init(context: ModelContext, onLocalMutation: (() -> Void)? = nil) {
        self.context = context
        self.onLocalMutation = onLocalMutation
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
        onLocalMutation?()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<PreparedDishEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
            onLocalMutation?()
        }
    }
}

final class LocalMealPlanRepository: MealPlanRepository {
    private let context: ModelContext
    private let onLocalMutation: (() -> Void)?

    init(context: ModelContext, onLocalMutation: (() -> Void)? = nil) {
        self.context = context
        self.onLocalMutation = onLocalMutation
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
        onLocalMutation?()
    }

    func saveBatch(_ slots: [MealSlot]) async throws {
        guard !slots.isEmpty else { return }
        for slot in slots {
            try saveWithoutSaving(slot)
        }
        try context.save()
        onLocalMutation?()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<MealSlotEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
            onLocalMutation?()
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
    private let onLocalMutation: (() -> Void)?

    init(context: ModelContext, onLocalMutation: (() -> Void)? = nil) {
        self.context = context
        self.onLocalMutation = onLocalMutation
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
        onLocalMutation?()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<ShoppingListItemEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
            onLocalMutation?()
        }
    }
}

final class LocalPurchaseHistoryRepository: PurchaseHistoryRepository {
    private let context: ModelContext
    private let onLocalMutation: (() -> Void)?

    init(context: ModelContext, onLocalMutation: (() -> Void)? = nil) {
        self.context = context
        self.onLocalMutation = onLocalMutation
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
        onLocalMutation?()
    }
}

final class LocalWasteRepository: WasteRepository {
    private let context: ModelContext
    private let onLocalMutation: (() -> Void)?

    init(context: ModelContext, onLocalMutation: (() -> Void)? = nil) {
        self.context = context
        self.onLocalMutation = onLocalMutation
    }

    func fetchRecords(householdID: UUID, from startDate: Date, to endDate: Date) async throws -> [WasteRecord] {
        let descriptor = FetchDescriptor<WasteRecordEntity>(
            predicate: #Predicate {
                $0.deletedAt == nil && $0.householdID == householdID && $0.wastedAt >= startDate && $0.wastedAt <= endDate
            },
            sortBy: [SortDescriptor(\.wastedAt, order: .reverse)]
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    func recordWaste(_ record: WasteRecord) async throws {
        let targetID = record.id
        let descriptor = FetchDescriptor<WasteRecordEntity>(predicate: #Predicate { $0.id == targetID })
        if let existing = try context.fetch(descriptor).first {
            existing.apply(from: record)
        } else {
            context.insert(WasteRecordEntity(from: record))
        }
        try context.save()
        onLocalMutation?()
    }

    func delete(id: UUID) async throws {
        let descriptor = FetchDescriptor<WasteRecordEntity>(predicate: #Predicate { $0.id == id })
        if let existing = try context.fetch(descriptor).first {
            existing.deletedAt = Date()
            existing.updatedAt = Date()
            try context.save()
            onLocalMutation?()
        }
    }
}

final class LocalPlannerSettingsRepository: PlannerSettingsRepository {
    private let context: ModelContext
    private let onLocalMutation: (() -> Void)?

    init(context: ModelContext, onLocalMutation: (() -> Void)? = nil) {
        self.context = context
        self.onLocalMutation = onLocalMutation
    }

    func fetch(householdID: UUID) async throws -> PlannerSettings {
        let descriptor = FetchDescriptor<PlannerSettingsEntity>(
            predicate: #Predicate { $0.householdID == householdID }
        )
        if let existing = try context.fetch(descriptor).first {
            return existing.toDomain()
        }
        let defaults = PlannerSettings(
            householdID: householdID,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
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
        onLocalMutation?()
    }
}

final class LocalStoreRepository: StoreRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func fetchAll() async throws -> [Store] {
        let descriptor = FetchDescriptor<StoreEntity>(
            predicate: #Predicate { $0.isActive == true },
            sortBy: [SortDescriptor(\.name)]
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }
}

final class LocalStorePriceRepository: StorePriceRepository {
    private let context: ModelContext
    private let onLocalMutation: (() -> Void)?

    init(context: ModelContext, onLocalMutation: (() -> Void)? = nil) {
        self.context = context
        self.onLocalMutation = onLocalMutation
    }

    func fetchAll(householdID: UUID) async throws -> [StoreProductPrice] {
        let descriptor = FetchDescriptor<StoreProductPriceEntity>(
            predicate: #Predicate { $0.deletedAt == nil }
        )
        return try context.fetch(descriptor)
            .filter { $0.householdID == nil || $0.householdID == householdID }
            .map { $0.toDomain() }
    }

    func upsert(_ price: StoreProductPrice) async throws {
        try upsertWithoutSaving(price)
        try context.save()
        onLocalMutation?()
    }

    func upsertBatch(_ prices: [StoreProductPrice]) async throws {
        guard !prices.isEmpty else { return }
        for price in prices {
            try upsertWithoutSaving(price)
        }
        try context.save()
        onLocalMutation?()
    }

    private func upsertWithoutSaving(_ price: StoreProductPrice) throws {
        let targetID = price.id
        let byID = FetchDescriptor<StoreProductPriceEntity>(predicate: #Predicate { $0.id == targetID })
        if let existing = try context.fetch(byID).first {
            existing.apply(from: price)
            return
        }

        let targetHousehold = price.householdID
        let targetStore = price.storeID
        let targetProduct = price.productID
        let targetVariant = price.variantID
        let byKey = FetchDescriptor<StoreProductPriceEntity>(
            predicate: #Predicate {
                $0.storeID == targetStore &&
                $0.productID == targetProduct
            }
        )
        if let existing = try context.fetch(byKey).first(where: {
            $0.deletedAt == nil &&
            $0.householdID == targetHousehold &&
            $0.variantID == targetVariant
        }) {
            existing.apply(from: price)
        } else {
            context.insert(StoreProductPriceEntity(from: price))
        }
    }
}
