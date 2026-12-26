import Foundation

public protocol ProductRepository: Sendable {
    func fetchAll(householdID: UUID) async throws -> [Product]
    func save(_ product: Product) async throws
    func delete(id: UUID) async throws
}

public protocol ProductVariantRepository: Sendable {
    func fetchAll(householdID: UUID) async throws -> [ProductVariant]
    func save(_ variant: ProductVariant) async throws
    func setDefaultChoice(variantID: UUID?, forProductID productID: UUID, householdID: UUID) async throws
    func delete(id: UUID) async throws
}

public protocol FridgeRepository: Sendable {
    func fetchAll(householdID: UUID) async throws -> [FridgeItem]
    func upsert(_ item: FridgeItem) async throws
    func upsertBatch(_ items: [FridgeItem]) async throws
}

public protocol RecipeRepository: Sendable {
    func fetchAll(householdID: UUID) async throws -> [Recipe]
    func save(_ recipe: Recipe) async throws
    func delete(id: UUID) async throws
}

public protocol PreparedDishRepository: Sendable {
    func fetchActive(householdID: UUID) async throws -> [PreparedDish]
    func save(_ dish: PreparedDish) async throws
    func delete(id: UUID) async throws
}

public protocol MealPlanRepository: Sendable {
    func fetchSlots(householdID: UUID, from startDate: Date, to endDate: Date) async throws -> [MealSlot]
    func save(_ slot: MealSlot) async throws
    func saveBatch(_ slots: [MealSlot]) async throws
    func delete(id: UUID) async throws
}

public protocol ShoppingRepository: Sendable {
    func fetchManualItems(householdID: UUID) async throws -> [ShoppingListItem]
    func save(_ item: ShoppingListItem) async throws
    func delete(id: UUID) async throws
}

public protocol PurchaseHistoryRepository: Sendable {
    func fetchRecords(householdID: UUID, from startDate: Date, to endDate: Date) async throws -> [PurchaseRecord]
    func recordPurchase(_ record: PurchaseRecord) async throws
}

public protocol WasteRepository: Sendable {
    func fetchRecords(householdID: UUID, from startDate: Date, to endDate: Date) async throws -> [WasteRecord]
    func recordWaste(_ record: WasteRecord) async throws
    func delete(id: UUID) async throws
}

public protocol PlannerSettingsRepository: Sendable {
    func fetch(householdID: UUID) async throws -> PlannerSettings
    func save(_ settings: PlannerSettings) async throws
}

public protocol StoreRepository: Sendable {
    func fetchAll() async throws -> [Store]
}

public protocol StorePriceRepository: Sendable {
    func fetchAll(householdID: UUID) async throws -> [StoreProductPrice]
    func upsert(_ price: StoreProductPrice) async throws
    func upsertBatch(_ prices: [StoreProductPrice]) async throws
}
