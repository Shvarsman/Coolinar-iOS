import Foundation
import SwiftData
import Observation

/// DI-контейнер приложения: связывает слой Presentation с Domain-репозиториями.
@Observable
final class AppDependencies {
    let modelContainer: ModelContainer
    let currentHouseholdID: UUID

    let productRepository: ProductRepository
    let fridgeRepository: FridgeRepository
    let recipeRepository: RecipeRepository
    let preparedDishRepository: PreparedDishRepository
    let mealPlanRepository: MealPlanRepository
    let shoppingRepository: ShoppingRepository
    let purchaseHistoryRepository: PurchaseHistoryRepository
    let plannerSettingsRepository: PlannerSettingsRepository

    init(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer

        // Временный локальный householdID до подключения экрана авторизации Supabase
        let defaultsKey = "coolinar.local.householdID"
        if let saved = UserDefaults.standard.string(forKey: defaultsKey), let uuid = UUID(uuidString: saved) {
            self.currentHouseholdID = uuid
        } else {
            let created = UUID()
            UserDefaults.standard.set(created.uuidString, forKey: defaultsKey)
            self.currentHouseholdID = created
        }

        let context = modelContainer.mainContext
        CatalogSeeder.seedIfNeeded(context: context)

        self.productRepository = LocalProductRepository(context: context)
        self.fridgeRepository = LocalFridgeRepository(context: context)
        self.recipeRepository = LocalRecipeRepository(context: context)
        self.preparedDishRepository = LocalPreparedDishRepository(context: context)
        self.mealPlanRepository = LocalMealPlanRepository(context: context)
        self.shoppingRepository = LocalShoppingRepository(context: context)
        self.purchaseHistoryRepository = LocalPurchaseHistoryRepository(context: context)
        self.plannerSettingsRepository = LocalPlannerSettingsRepository(context: context)
    }
}
