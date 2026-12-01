import Foundation

public enum SmartPlannerMode: String, Codable, Sendable, CaseIterable {
    case maxFromFridge
    case minBudget
    case variety

    public var localizedTitle: String {
        switch self {
        case .maxFromFridge: return "Максимум из остатков"
        case .minBudget: return "Минимальный бюджет"
        case .variety: return "Разнообразие"
        }
    }
}

public struct SmartSlotTarget: Sendable, Hashable {
    public let date: Date
    public let mealType: MealType
    public let servings: Int

    public init(date: Date, mealType: MealType, servings: Int) {
        self.date = date
        self.mealType = mealType
        self.servings = max(1, servings)
    }
}

/// Локальный офлайн-алгоритм автоподбора меню из коллекции рецептов пользователя.
public enum SmartPlannerEngine {

    public static func generatePlan(
        householdID: UUID,
        targets: [SmartSlotTarget],
        recipes: [Recipe],
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        mode: SmartPlannerMode
    ) -> [MealSlot] {
        let activeRecipes = recipes.filter { $0.deletedAt == nil }
        guard !activeRecipes.isEmpty, !targets.isEmpty else { return [] }

        var usageCounts: [UUID: Int] = [:]
        var result: [MealSlot] = []

        for target in targets.sorted(by: { $0.date < $1.date }) {
            let matchingCategoryRecipes = filterByMealType(activeRecipes, mealType: target.mealType)
            let candidates = matchingCategoryRecipes.isEmpty ? activeRecipes : matchingCategoryRecipes

            let scored = candidates.map { recipe -> (recipe: Recipe, score: Double) in
                let score = scoreRecipe(
                    recipe,
                    servings: target.servings,
                    productsByID: productsByID,
                    fridgeItems: fridgeItems,
                    usageCount: usageCounts[recipe.id, default: 0],
                    mode: mode
                )
                return (recipe, score)
            }

            if let best = scored.max(by: { lhs, rhs in
                if lhs.score == rhs.score {
                    return lhs.recipe.title > rhs.recipe.title
                }
                return lhs.score < rhs.score
            })?.recipe {
                usageCounts[best.id, default: 0] += 1
                result.append(
                    MealSlot(
                        householdID: householdID,
                        date: target.date,
                        mealType: target.mealType,
                        recipeID: best.id,
                        servings: target.servings,
                        status: .planned
                    )
                )
            }
        }

        return result
    }

    private static func filterByMealType(_ recipes: [Recipe], mealType: MealType) -> [Recipe] {
        switch mealType {
        case .breakfast:
            return recipes.filter {
                $0.category == .breadBaking || $0.category == .desserts || $0.category == .drinksNonAlcohol || $0.category == .mainVegetarian || $0.category == .other
            }
        case .lunch:
            return recipes.filter {
                $0.category == .soups || $0.category == .mainMeat || $0.category == .mainPoultry || $0.category == .mainFishSeafood || $0.category == .mainVegetarian || $0.category == .saladsAndAppetizers || $0.category == .sidesSauces
            }
        case .dinner:
            return recipes.filter {
                $0.category == .mainMeat || $0.category == .mainPoultry || $0.category == .mainFishSeafood || $0.category == .mainVegetarian || $0.category == .saladsAndAppetizers || $0.category == .sidesSauces
            }
        case .snack:
            return recipes.filter {
                $0.category == .other || $0.category == .desserts || $0.category == .saladsAndAppetizers || $0.category == .breadBaking || $0.category == .drinksNonAlcohol
            }
        }
    }

    private static func scoreRecipe(
        _ recipe: Recipe,
        servings: Int,
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        usageCount: Int,
        mode: SmartPlannerMode
    ) -> Double {
        let estimate = CostAndDeductionEngine.estimateRecipeCost(
            recipe: recipe,
            servings: servings,
            productsByID: productsByID,
            fridgeItems: fridgeItems
        )

        let totalExact = max(1, recipe.ingredients.filter { $0.unit.isExact && !$0.isOptional }.count)
        let missingCount: Int
        switch estimate.availability {
        case .readyToCook:
            missingCount = 0
        case .missingIngredients(let count):
            missingCount = count
        }

        let coverageRatio = Double(max(0, totalExact - missingCount)) / Double(totalExact)
        let repeatPenalty = Double(usageCount)

        switch mode {
        case .maxFromFridge:
            return coverageRatio * 100.0 - repeatPenalty * 15.0
        case .minBudget:
            let perServing = estimate.costPerServing ?? 1_000_000.0
            return -perServing - repeatPenalty * 50.0 + coverageRatio * 10.0
        case .variety:
            return -repeatPenalty * 100.0 + coverageRatio * 20.0
        }
    }
}
