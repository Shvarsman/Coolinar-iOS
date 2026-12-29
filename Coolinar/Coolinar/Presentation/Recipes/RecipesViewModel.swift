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

enum RecipeSortOption: String, CaseIterable, Identifiable {
    case titleAsc
    case prepTimeAsc
    case caloriesAsc
    case costAsc
    case newestFirst

    var id: String { rawValue }

    var menuTitle: String {
        switch self {
        case .titleAsc: return "По названию (А–Я)"
        case .prepTimeAsc: return "Быстрые сначала"
        case .caloriesAsc: return "По калорийности"
        case .costAsc: return "По стоимости"
        case .newestFirst: return "Сначала новые"
        }
    }

    var shortTitle: String {
        switch self {
        case .titleAsc: return "Сортировка"
        case .prepTimeAsc: return "По времени"
        case .caloriesAsc: return "Ккал"
        case .costAsc: return "По цене"
        case .newestFirst: return "Новые"
        }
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
    var sortOption: RecipeSortOption = .titleAsc
    var onlyReadyToCook: Bool = false
    var onlyFavorites: Bool = false
    var selectedCookingMethod: CookingMethod?
    var selectedDifficulty: RecipeDifficulty?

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

    var fridgeQuantityByProductID: [UUID: String] {
        ProductCatalogContextBuilder.fridgeQuantities(
            fridgeItems: fridgeItems,
            productsByID: productsByID
        )
    }

    var frequentScoreByProductID: [UUID: Int] {
        ProductCatalogContextBuilder.frequentScores(
            recipes: items.map(\.recipe),
            fridgeItems: fridgeItems
        )
    }

    func recipeCount(for category: RecipeCategory) -> Int {
        items.filter { $0.recipe.category == category }.count
    }

    func filteredAndSortedItems(
        category: RecipeCategory? = nil,
        searchText: String,
        onlyReadyToCook: Bool,
        onlyFavorites: Bool,
        cookingMethod: CookingMethod?,
        difficulty: RecipeDifficulty?,
        sortOption: RecipeSortOption
    ) -> [RecipeDisplayItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = items.filter { item in
            let matchesCat = category == nil || item.recipe.category == category
            let matchesReady = !onlyReadyToCook || item.isReadyToCook
            let matchesFav = !onlyFavorites || item.recipe.isFavorite
            let matchesMethod = cookingMethod == nil || item.recipe.cookingMethod == cookingMethod
            let matchesDifficulty = difficulty == nil || item.recipe.difficulty == difficulty
            let matchesSearch = query.isEmpty || item.recipe.title.matchesCoolinarSearch(query)
            return matchesCat && matchesReady && matchesFav && matchesMethod && matchesDifficulty && matchesSearch
        }

        return filtered.sorted { lhs, rhs in
            let titleTieBreak = lhs.recipe.title.localizedCaseInsensitiveCompare(rhs.recipe.title) == .orderedAscending
            switch sortOption {
            case .titleAsc:
                let cmp = lhs.recipe.title.localizedCaseInsensitiveCompare(rhs.recipe.title)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return lhs.recipe.id.uuidString < rhs.recipe.id.uuidString

            case .prepTimeAsc:
                let lTime = lhs.recipe.prepTimeMinutes ?? Int.max
                let rTime = rhs.recipe.prepTimeMinutes ?? Int.max
                if lTime != rTime { return lTime < rTime }
                return titleTieBreak

            case .caloriesAsc:
                let lHas = lhs.nutrition.hasData
                let rHas = rhs.nutrition.hasData
                if lHas != rHas { return lHas }
                if lHas && rHas {
                    let lKcal = lhs.nutrition.perServing.calories
                    let rKcal = rhs.nutrition.perServing.calories
                    if abs(lKcal - rKcal) > 0.01 { return lKcal < rKcal }
                }
                return titleTieBreak

            case .costAsc:
                let lCost = lhs.estimate.costPerServing.flatMap { $0 > 0 ? $0 : nil }
                let rCost = rhs.estimate.costPerServing.flatMap { $0 > 0 ? $0 : nil }
                switch (lCost, rCost) {
                case let (l?, r?):
                    if abs(l - r) > 0.001 { return l < r }
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                case (nil, nil):
                    break
                }
                return titleTieBreak

            case .newestFirst:
                if lhs.recipe.updatedAt != rhs.recipe.updatedAt {
                    return lhs.recipe.updatedAt > rhs.recipe.updatedAt
                }
                return titleTieBreak
            }
        }
    }

    var filteredItems: [RecipeDisplayItem] {
        filteredAndSortedItems(
            category: nil,
            searchText: searchText,
            onlyReadyToCook: onlyReadyToCook,
            onlyFavorites: onlyFavorites,
            cookingMethod: selectedCookingMethod,
            difficulty: selectedDifficulty,
            sortOption: sortOption
        )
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
