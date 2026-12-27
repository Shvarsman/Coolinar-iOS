import Foundation

public struct ShoppingShareItem: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let title: String
    public let quantityText: String?
    public let iconName: String?
    public let category: ProductCategory
    public let estimatedCost: Double?

    public init(
        id: UUID = UUID(),
        title: String,
        quantityText: String?,
        iconName: String?,
        category: ProductCategory,
        estimatedCost: Double?
    ) {
        self.id = id
        self.title = title
        self.quantityText = quantityText
        self.iconName = iconName
        self.category = category
        self.estimatedCost = estimatedCost
    }
}

public struct ShoppingShareReminder: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let name: String
    public let iconName: String?
    public let category: ProductCategory

    public init(id: UUID = UUID(), name: String, iconName: String?, category: ProductCategory) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.category = category
    }
}

public struct ShoppingShareGroup: Identifiable, Sendable, Equatable {
    public var id: ProductCategory { category }
    public let category: ProductCategory
    public let items: [ShoppingShareItem]

    public init(category: ProductCategory, items: [ShoppingShareItem]) {
        self.category = category
        self.items = items
    }
}

public struct ShoppingSharePayload: Sendable, Equatable {
    public let groups: [ShoppingShareGroup]
    public let tasteReminders: [ShoppingShareReminder]
    public let storeName: String?
    public let totalEstimatedCost: Double?

    public var isEmpty: Bool {
        groups.isEmpty && tasteReminders.isEmpty
    }

    public var itemCount: Int {
        groups.reduce(0) { $0 + $1.items.count }
    }

    public init(
        groups: [ShoppingShareGroup],
        tasteReminders: [ShoppingShareReminder],
        storeName: String?,
        totalEstimatedCost: Double?
    ) {
        self.groups = groups
        self.tasteReminders = tasteReminders
        self.storeName = storeName
        self.totalEstimatedCost = totalEstimatedCost
    }
}

/// Чистый форматтер текста и данных для шаринга рецептов и списка покупок
/// (работает офлайн; формат текста рецепта совместим с `RecipeTextParser`).
public enum ShareFormatter {
    public static func formatNumber(_ value: Double) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(value))
        }
        let rounded = (value * 100).rounded() / 100
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(rounded))
        }
        return String(format: "%.2g", rounded)
    }

    public static func ingredientDisplayText(
        ingredient: RecipeIngredient,
        scale: Double,
        productsByID: [UUID: Product],
        variantsByID: [UUID: ProductVariant]
    ) -> (name: String, quantityText: String) {
        let productName = productsByID[ingredient.productID]?.name ?? "Продукт"
        let variantSuffix = ingredient.variantID
            .flatMap { variantsByID[$0]?.name }
            .map { " (\($0))" } ?? ""
        let optionalSuffix = ingredient.isOptional ? " (опционально)" : ""
        let name = "\(productName)\(variantSuffix)\(optionalSuffix)"

        let qtyText: String
        if ingredient.unit.isExact {
            qtyText = "\(formatNumber(ingredient.quantity * scale)) \(ingredient.unit.localizedShortTitle)"
        } else {
            qtyText = ingredient.unit.localizedShortTitle
        }
        return (name, qtyText)
    }

    public static func formatRecipeText(
        recipe: Recipe,
        servings: Int,
        productsByID: [UUID: Product],
        variantsByID: [UUID: ProductVariant] = [:],
        nutrition: RecipeNutritionEstimate = .empty
    ) -> String {
        let effectiveServings = max(1, servings)
        let scale = Double(effectiveServings) / Double(max(1, recipe.baseServings))
        var lines: [String] = []

        lines.append(recipe.title)

        let description = recipe.descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !description.isEmpty {
            lines.append(description)
        }

        var metaParts: [String] = [
            "Порций: \(effectiveServings)"
        ]
        if let mins = recipe.prepTimeMinutes, mins > 0 {
            metaParts.append("Время: \(mins) мин")
        }
        metaParts.append(recipe.category.localizedTitle)
        if let method = recipe.cookingMethod {
            metaParts.append(method.localizedTitle)
        }
        metaParts.append(recipe.difficulty.localizedTitle)
        lines.append(metaParts.joined(separator: " · "))

        if nutrition.hasData {
            let m = nutrition.perServing
            let kcal = Int(m.calories.rounded())
            let p = formatMacro(m.protein)
            let f = formatMacro(m.fat)
            let c = formatMacro(m.carbs)
            lines.append("КБЖУ на 1 порцию: \(kcal) ккал (Б \(p) · Ж \(f) · У \(c))")
        }

        if !recipe.ingredients.isEmpty {
            lines.append("")
            lines.append("Ингредиенты:")
            let sorted = recipe.ingredients.sorted { $0.sortOrder < $1.sortOrder }
            for ing in sorted {
                let parts = ingredientDisplayText(
                    ingredient: ing,
                    scale: scale,
                    productsByID: productsByID,
                    variantsByID: variantsByID
                )
                lines.append("• \(parts.name) — \(parts.quantityText)")
            }
        }

        let sortedSteps = recipe.steps.sorted { $0.order < $1.order }
        var stepLines: [String] = []
        var textCounter = 0

        for step in sortedSteps {
            if step.kind == .text {
                let trimmed = step.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                textCounter += 1
                var line = "\(textCounter). \(trimmed)"
                if let sec = step.timerSeconds, sec > 0 {
                    let mins = max(1, Int((Double(sec) / 60.0).rounded()))
                    line += " (⏱ \(mins) мин)"
                }
                stepLines.append(line)
            } else if step.kind == .timer, let sec = step.timerSeconds, sec > 0 {
                let mins = max(1, Int((Double(sec) / 60.0).rounded()))
                if let last = stepLines.last {
                    stepLines[stepLines.count - 1] = "\(last) (⏱ \(mins) мин)"
                } else {
                    stepLines.append("⏱ Таймер: \(mins) мин")
                }
            }
        }

        if !stepLines.isEmpty {
            lines.append("")
            lines.append("Приготовление:")
            lines.append(contentsOf: stepLines)
        }

        lines.append("")
        lines.append("Отправлено из Coolinar")
        return lines.joined(separator: "\n")
    }

    public static func buildShoppingSharePayload(
        requirements: [ShoppingRequirement],
        manualItems: [ShoppingListItem],
        tasteReminders: [TasteReminder],
        checkedRequirementIDs: Set<UUID> = [],
        productsByID: [UUID: Product] = [:],
        manualEstimatedPrices: [UUID: Double] = [:],
        storeName: String? = nil
    ) -> ShoppingSharePayload {
        var bucket: [ProductCategory: [ShoppingShareItem]] = [:]
        var runningTotal: Double = 0
        var hasAnyPrice = false

        for req in requirements where !checkedRequirementIDs.contains(req.id) {
            let cost = req.estimatedTotalPrice.flatMap { $0 > 0 ? $0 : nil }
            if let cost {
                runningTotal += cost
                hasAnyPrice = true
            }
            let item = ShoppingShareItem(
                id: req.id,
                title: req.displayName,
                quantityText: UnitConverter.formatBaseQuantity(req.deficitInBaseUnit, baseUnit: req.product.baseUnit),
                iconName: req.product.iconName,
                category: req.product.category,
                estimatedCost: cost
            )
            bucket[req.product.category, default: []].append(item)
        }

        for manual in manualItems where !manual.isPurchased && manual.deletedAt == nil {
            let product = manual.productID.flatMap { productsByID[$0] }
            let category = product?.category ?? .other
            let title: String
            if let custom = manual.customName?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
                title = custom
            } else if let product {
                title = product.name
            } else {
                title = "Покупка"
            }

            let qtyText: String?
            if let qty = manual.quantityInBaseUnit, qty > 0, let baseUnit = product?.baseUnit {
                qtyText = UnitConverter.formatBaseQuantity(qty, baseUnit: baseUnit)
            } else if let qty = manual.quantityInBaseUnit, qty > 0, let displayUnit = manual.displayUnit {
                qtyText = "\(formatNumber(qty)) \(displayUnit.localizedShortTitle)"
            } else {
                qtyText = nil
            }

            let cost = manualEstimatedPrices[manual.id].flatMap { $0 > 0 ? $0 : nil }
            if let cost {
                runningTotal += cost
                hasAnyPrice = true
            }

            let item = ShoppingShareItem(
                id: manual.id,
                title: title,
                quantityText: qtyText,
                iconName: product?.iconName,
                category: category,
                estimatedCost: cost
            )
            bucket[category, default: []].append(item)
        }

        let groups: [ShoppingShareGroup] = ProductCategory.allCases.compactMap { category in
            guard let items = bucket[category], !items.isEmpty else { return nil }
            let sorted = items.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            return ShoppingShareGroup(category: category, items: sorted)
        }

        let reminders: [ShoppingShareReminder] = tasteReminders.map {
            ShoppingShareReminder(
                id: $0.id,
                name: $0.product.name,
                iconName: $0.product.iconName,
                category: $0.product.category
            )
        }

        return ShoppingSharePayload(
            groups: groups,
            tasteReminders: reminders,
            storeName: storeName,
            totalEstimatedCost: hasAnyPrice ? runningTotal : nil
        )
    }

    public static func formatShoppingText(
        payload: ShoppingSharePayload,
        includePrices: Bool,
        currencySymbol: String = CoolinarCurrency.currentSymbol
    ) -> String {
        var lines: [String] = []

        var headerDetails: [String] = []
        if let store = payload.storeName, !store.isEmpty {
            headerDetails.append(store)
        }
        if includePrices, let total = payload.totalEstimatedCost, total > 0 {
            headerDetails.append("~\(StorePriceEngine.formatAmount(total, currencySymbol: currencySymbol))")
        }

        if headerDetails.isEmpty {
            lines.append("Список покупок")
        } else {
            lines.append("Список покупок (\(headerDetails.joined(separator: ", ")))")
        }

        for group in payload.groups {
            lines.append("")
            lines.append("\(group.category.localizedTitle):")
            for item in group.items {
                var line = "☐ \(item.title)"
                if let qty = item.quantityText, !qty.isEmpty {
                    line += " — \(qty)"
                }
                if includePrices, let cost = item.estimatedCost, cost > 0 {
                    line += " (~\(StorePriceEngine.formatAmount(cost, currencySymbol: currencySymbol)))"
                }
                lines.append(line)
            }
        }

        if !payload.tasteReminders.isEmpty {
            lines.append("")
            lines.append("Проверить дома (по вкусу):")
            for reminder in payload.tasteReminders {
                lines.append("• \(reminder.name)")
            }
        }

        return lines.joined(separator: "\n")
    }

    private static func formatMacro(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded >= 10 || rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(rounded.rounded()))"
        }
        return String(format: "%.1f", rounded)
    }
}
