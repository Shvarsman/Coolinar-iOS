import Foundation
import Observation

struct RecipeDisplayItem: Identifiable, Equatable {
    let recipe: Recipe
    let estimate: RecipeCostEstimate
    let nutrition: RecipeNutritionEstimate

    init(
        recipe: Recipe,
        estimate: RecipeCostEstimate,
        nutrition: RecipeNutritionEstimate = .empty
    ) {
        self.recipe = recipe
        self.estimate = estimate
        self.nutrition = nutrition
    }

    var id: UUID { recipe.id }

    var isReadyToCook: Bool {
        estimate.availability == .readyToCook
    }

    var availabilityText: String {
        switch estimate.availability {
        case .readyToCook:
            return "Все продукты есть"
        case .missingIngredients(let count):
            return "Не хватает: \(count)"
        }
    }

    var formattedCostPerServing: String? {
        guard let cost = estimate.costPerServing, cost > 0 else { return nil }
        return "~\(Int(cost.rounded())) \(CoolinarCurrency.currentSymbol)/порц."
    }

    var formattedCaloriesPerServing: String? {
        guard nutrition.hasData else { return nil }
        return "~\(NutritionFormatter.kcal(nutrition.perServing.calories)) ккал"
    }
}

@Observable
final class RecipesViewModel {
    let householdID: UUID
    private let recipeRepository: RecipeRepository
    private let productRepository: ProductRepository
    private let productVariantRepository: ProductVariantRepository
    private let fridgeRepository: FridgeRepository
    private let preparedDishRepository: PreparedDishRepository
    private let storePriceRepository: StorePriceRepository
    private let plannerSettingsRepository: PlannerSettingsRepository

    var searchText: String = ""
    var selectedCategory: RecipeCategory?
    var onlyReadyToCook: Bool = false
    var onlyFavorites: Bool = false

    private(set) var items: [RecipeDisplayItem] = []
    private(set) var productsByID: [UUID: Product] = [:]
    private(set) var allProducts: [Product] = []
    private(set) var allVariants: [ProductVariant] = []
    private(set) var variantsByID: [UUID: ProductVariant] = [:]
    private(set) var variantsByProductID: [UUID: [ProductVariant]] = [:]
    private(set) var fridgeItems: [FridgeItem] = []
    private(set) var storePrices: [StoreProductPrice] = []
    private(set) var preferredStoreID: UUID?
    var errorMessage: String?

    init(dependencies: AppDependencies) {
        self.householdID = dependencies.currentHouseholdID
        self.recipeRepository = dependencies.recipeRepository
        self.productRepository = dependencies.productRepository
        self.productVariantRepository = dependencies.productVariantRepository
        self.fridgeRepository = dependencies.fridgeRepository
        self.preparedDishRepository = dependencies.preparedDishRepository
        self.storePriceRepository = dependencies.storePriceRepository
        self.plannerSettingsRepository = dependencies.plannerSettingsRepository
    }

    var fridgeProductIDs: Set<UUID> {
        Set(fridgeItems.filter { $0.deletedAt == nil && $0.quantityInBaseUnit > 0 }.map(\.productID))
    }

    var filteredItems: [RecipeDisplayItem] {
        items.filter { item in
            let matchesCat = selectedCategory == nil || item.recipe.category == selectedCategory
            let matchesReady = !onlyReadyToCook || item.isReadyToCook
            let matchesFav = !onlyFavorites || item.recipe.isFavorite
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty || item.recipe.title.localizedCaseInsensitiveContains(query)
            return matchesCat && matchesReady && matchesFav && matchesSearch
        }
    }

    func load() async {
        do {
            async let recipesTask = recipeRepository.fetchAll(householdID: householdID)
            async let productsTask = productRepository.fetchAll(householdID: householdID)
            async let variantsTask = productVariantRepository.fetchAll(householdID: householdID)
            async let fridgeTask = fridgeRepository.fetchAll(householdID: householdID)
            async let storePricesTask = storePriceRepository.fetchAll(householdID: householdID)
            async let settingsTask = plannerSettingsRepository.fetch(householdID: householdID)

            let (recipes, products, variants, fridge, loadedPrices, settings) = try await (
                recipesTask, productsTask, variantsTask, fridgeTask, storePricesTask, settingsTask
            )
            self.allProducts = products
            self.productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            self.allVariants = variants
            self.variantsByID = Dictionary(uniqueKeysWithValues: variants.map { ($0.id, $0) })
            self.variantsByProductID = Dictionary(grouping: variants, by: \.productID)
            self.fridgeItems = fridge
            self.storePrices = loadedPrices
            self.preferredStoreID = settings.preferredStoreID

            self.items = recipes.map { recipe in
                let estimate = CostAndDeductionEngine.estimateRecipeCost(
                    recipe: recipe,
                    servings: recipe.baseServings,
                    productsByID: productsByID,
                    fridgeItems: fridge,
                    variantsByID: variantsByID,
                    storePrices: loadedPrices,
                    preferredStoreID: settings.preferredStoreID
                )
                let nutrition = NutritionEngine.estimateRecipeNutrition(
                    recipe: recipe,
                    servings: recipe.baseServings,
                    productsByID: productsByID,
                    variantsByID: variantsByID
                )
                return RecipeDisplayItem(recipe: recipe, estimate: estimate, nutrition: nutrition)
            }
        } catch {
            errorMessage = "Не удалось загрузить рецепты: \(error.localizedDescription)"
        }
    }

    func toggleFavorite(_ recipe: Recipe) async {
        var updated = recipe
        updated.isFavorite.toggle()
        updated.updatedAt = Date()
        await saveRecipe(updated)
    }

    func saveRecipe(_ recipe: Recipe) async {
        do {
            try await recipeRepository.save(recipe)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteRecipe(id: UUID) async {
        do {
            try await recipeRepository.delete(id: id)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func cookBatch(recipe: Recipe, servings: Int) async -> Bool {
        let result = CostAndDeductionEngine.cookBatch(
            recipe: recipe,
            cookedServings: servings,
            productsByID: productsByID,
            fridgeItems: fridgeItems
        )
        do {
            try await fridgeRepository.upsertBatch(result.updatedFridgeItems)
            try await preparedDishRepository.save(result.preparedDish)
            await load()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
