import Foundation
import SwiftData
import Observation

/// DI-контейнер приложения: связывает слой Presentation с Domain-репозиториями.
@Observable
final class AppDependencies {
    private static let localHouseholdKey = "coolinar.local.householdID"
    private static let activeHouseholdKey = "coolinar.active.householdID"

    let modelContainer: ModelContainer
    private let localOfflineHouseholdID: UUID
    private(set) var currentHouseholdID: UUID

    let authManager: AuthManager
    let syncEngine: SyncEngine
    let notificationManager: ExpirationNotificationManager
    let personalNutritionStore: PersonalNutritionStore

    let productRepository: ProductRepository
    let productVariantRepository: ProductVariantRepository
    let fridgeRepository: FridgeRepository
    let recipeRepository: RecipeRepository
    let preparedDishRepository: PreparedDishRepository
    let mealPlanRepository: MealPlanRepository
    let shoppingRepository: ShoppingRepository
    let purchaseHistoryRepository: PurchaseHistoryRepository
    let wasteRepository: WasteRepository
    let storeRepository: StoreRepository
    let storePriceRepository: StorePriceRepository
    let plannerSettingsRepository: PlannerSettingsRepository

    init(modelContainer: ModelContainer, isUITestMode: Bool = false) {
        self.modelContainer = modelContainer

        let localID: UUID
        let auth: AuthManager
        if isUITestMode {
            localID = UUID()
            auth = AuthManager(config: nil, skipStoredSession: true)
            self.localOfflineHouseholdID = localID
            self.currentHouseholdID = localID
        } else {
            if let savedLocal = UserDefaults.standard.string(forKey: Self.localHouseholdKey),
               let parsedLocal = UUID(uuidString: savedLocal) {
                localID = parsedLocal
            } else {
                let created = UUID()
                UserDefaults.standard.set(created.uuidString, forKey: Self.localHouseholdKey)
                localID = created
            }
            self.localOfflineHouseholdID = localID

            auth = AuthManager()
            if case .authenticated(_, _, _, let cloudHouseholdID, _, _) = auth.state {
                self.currentHouseholdID = cloudHouseholdID
                UserDefaults.standard.set(cloudHouseholdID.uuidString, forKey: Self.activeHouseholdKey)
            } else {
                self.currentHouseholdID = localID
                UserDefaults.standard.set(localID.uuidString, forKey: Self.activeHouseholdKey)
            }
        }
        self.authManager = auth

        let context = modelContainer.mainContext
        CatalogSeeder.seedIfNeeded(context: context)

        final class WeakSyncEngineBox {
            weak var engine: SyncEngine?
        }
        let engineBox = WeakSyncEngineBox()
        let mutationHook: (() -> Void)? = isUITestMode ? nil : {
            engineBox.engine?.scheduleDebouncedSync()
        }

        let nutritionStore = PersonalNutritionStore(onLocalMutation: mutationHook)
        self.personalNutritionStore = nutritionStore

        let engine = SyncEngine(
            modelContainer: modelContainer,
            authManager: auth,
            personalNutritionStore: nutritionStore,
            config: nil,
            disabled: isUITestMode
        )
        engineBox.engine = engine
        self.syncEngine = engine
        self.notificationManager = ExpirationNotificationManager(disabled: isUITestMode)

        let initialUserID: UUID?
        if case .authenticated(let userID, _, _, _, _, _) = auth.state {
            initialUserID = userID
        } else {
            initialUserID = nil
        }
        nutritionStore.load(for: initialUserID)

        self.productRepository = LocalProductRepository(context: context, onLocalMutation: mutationHook)
        self.productVariantRepository = LocalProductVariantRepository(context: context, onLocalMutation: mutationHook)
        self.fridgeRepository = LocalFridgeRepository(context: context, onLocalMutation: mutationHook)
        self.recipeRepository = LocalRecipeRepository(context: context, onLocalMutation: mutationHook)
        self.preparedDishRepository = LocalPreparedDishRepository(context: context, onLocalMutation: mutationHook)
        self.mealPlanRepository = LocalMealPlanRepository(context: context, onLocalMutation: mutationHook)
        self.shoppingRepository = LocalShoppingRepository(context: context, onLocalMutation: mutationHook)
        self.purchaseHistoryRepository = LocalPurchaseHistoryRepository(context: context, onLocalMutation: mutationHook)
        self.wasteRepository = LocalWasteRepository(context: context, onLocalMutation: mutationHook)
        self.storeRepository = LocalStoreRepository(context: context)
        self.storePriceRepository = LocalStorePriceRepository(context: context, onLocalMutation: mutationHook)
        self.plannerSettingsRepository = LocalPlannerSettingsRepository(context: context, onLocalMutation: mutationHook)

        auth.onHouseholdChanged = { [weak self] newHouseholdID, migrateLocalData in
            self?.switchHousehold(to: newHouseholdID, migrateLocalData: migrateLocalData)
        }
        auth.onSignedOut = { [weak self] in
            self?.switchToOfflineHousehold()
        }
    }

    func switchHousehold(to newHouseholdID: UUID, migrateLocalData: Bool) {
        let oldHouseholdID = currentHouseholdID
        if migrateLocalData && oldHouseholdID == localOfflineHouseholdID && oldHouseholdID != newHouseholdID {
            migrateLocalRecords(from: oldHouseholdID, to: newHouseholdID)
        }

        currentHouseholdID = newHouseholdID
        UserDefaults.standard.set(newHouseholdID.uuidString, forKey: Self.activeHouseholdKey)

        if case .authenticated(let userID, _, _, _, _, _) = authManager.state {
            personalNutritionStore.load(for: userID)
        }

        Task {
            await syncEngine.syncNow(force: true)
            await rescheduleExpirationNotifications()
        }
    }

    func switchToOfflineHousehold() {
        syncEngine.resetForOffline()
        currentHouseholdID = localOfflineHouseholdID
        UserDefaults.standard.set(localOfflineHouseholdID.uuidString, forKey: Self.activeHouseholdKey)
        personalNutritionStore.load(for: nil)
        Task {
            await rescheduleExpirationNotifications()
        }
    }

    func rescheduleExpirationNotifications() async {
        await notificationManager.reschedule(
            householdID: currentHouseholdID,
            fridgeRepository: fridgeRepository,
            productRepository: productRepository
        )
    }

    private func migrateLocalRecords(from oldID: UUID, to newID: UUID) {
        let context = modelContainer.mainContext

        if let products = try? context.fetch(
            FetchDescriptor<ProductEntity>(predicate: #Predicate { $0.householdID == oldID })
        ) {
            for item in products {
                item.householdID = newID
            }
        }

        if let variants = try? context.fetch(
            FetchDescriptor<ProductVariantEntity>(predicate: #Predicate { $0.householdID == oldID })
        ) {
            for item in variants {
                item.householdID = newID
            }
        }

        let existingNewFridge = (try? context.fetch(
            FetchDescriptor<FridgeItemEntity>(predicate: #Predicate { $0.householdID == newID && $0.deletedAt == nil })
        )) ?? []
        var existingByKey = Dictionary(
            uniqueKeysWithValues: existingNewFridge.map { (FridgeVariantKey(productID: $0.productID, variantID: $0.variantID), $0) }
        )

        if let fridgeItems = try? context.fetch(
            FetchDescriptor<FridgeItemEntity>(predicate: #Predicate { $0.householdID == oldID })
        ) {
            for item in fridgeItems {
                let key = FridgeVariantKey(productID: item.productID, variantID: item.variantID)
                if item.deletedAt == nil, let existing = existingByKey[key] {
                    existing.quantityInBaseUnit += item.quantityInBaseUnit
                    if existing.lastPricePerBaseUnit == nil {
                        existing.lastPricePerBaseUnit = item.lastPricePerBaseUnit
                    }
                    existing.updatedAt = max(existing.updatedAt, item.updatedAt)
                    context.delete(item)
                } else {
                    item.householdID = newID
                    if item.deletedAt == nil {
                        existingByKey[key] = item
                    }
                }
            }
        }

        if let recipes = try? context.fetch(
            FetchDescriptor<RecipeEntity>(predicate: #Predicate { $0.householdID == oldID })
        ) {
            for item in recipes {
                item.householdID = newID
            }
        }

        if let preparedDishes = try? context.fetch(
            FetchDescriptor<PreparedDishEntity>(predicate: #Predicate { $0.householdID == oldID })
        ) {
            for item in preparedDishes {
                item.householdID = newID
            }
        }

        if let mealSlots = try? context.fetch(
            FetchDescriptor<MealSlotEntity>(predicate: #Predicate { $0.householdID == oldID })
        ) {
            for item in mealSlots {
                item.householdID = newID
            }
        }

        if let shoppingItems = try? context.fetch(
            FetchDescriptor<ShoppingListItemEntity>(predicate: #Predicate { $0.householdID == oldID })
        ) {
            for item in shoppingItems {
                item.householdID = newID
            }
        }

        if let purchaseRecords = try? context.fetch(
            FetchDescriptor<PurchaseRecordEntity>(predicate: #Predicate { $0.householdID == oldID })
        ) {
            for item in purchaseRecords {
                item.householdID = newID
            }
        }

        if let wasteRecords = try? context.fetch(
            FetchDescriptor<WasteRecordEntity>(predicate: #Predicate { $0.householdID == oldID })
        ) {
            for item in wasteRecords {
                item.householdID = newID
            }
        }

        if let storePrices = try? context.fetch(
            FetchDescriptor<StoreProductPriceEntity>(predicate: #Predicate { $0.householdID == oldID })
        ) {
            for item in storePrices {
                item.householdID = newID
            }
        }

        let oldSettings = (try? context.fetch(
            FetchDescriptor<PlannerSettingsEntity>(predicate: #Predicate { $0.householdID == oldID })
        ))?.first
        let existingNewSettings = (try? context.fetch(
            FetchDescriptor<PlannerSettingsEntity>(predicate: #Predicate { $0.householdID == newID })
        ))?.first

        if let oldSettings {
            if existingNewSettings == nil {
                var migrated = oldSettings.toDomain()
                migrated = PlannerSettings(
                    householdID: newID,
                    defaultServings: migrated.defaultServings,
                    cookingWeekdays: migrated.cookingWeekdays,
                    enabledMealTypes: migrated.enabledMealTypes,
                    currency: migrated.currency,
                    budgetPeriod: migrated.budgetPeriod,
                    weeklyBudgetLimit: migrated.weeklyBudgetLimit,
                    monthlyBudgetLimit: migrated.monthlyBudgetLimit,
                    dailyCalorieLimit: migrated.dailyCalorieLimit,
                    preferredStoreID: migrated.preferredStoreID,
                    updatedAt: Date()
                )
                context.delete(oldSettings)
                context.insert(PlannerSettingsEntity(from: migrated))
            } else {
                context.delete(oldSettings)
            }
        }

        try? context.save()
    }
}
