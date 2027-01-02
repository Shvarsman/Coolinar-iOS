import Foundation
import Testing
@testable import CoolinarDomain

@Suite("CoolinarDomain Core Math & Engines")
struct CoolinarDomainTests {
    private let householdID = UUID()

    // MARK: - UnitConverter

    @Test("Converts kg/g and l/ml accurately, rejects incompatible and estimated units")
    func unitConversion() {
        #expect(UnitConverter.toBaseUnit(quantity: 1.5, from: .kilogram, expectedBaseUnit: .gram) == 1500)
        #expect(UnitConverter.toBaseUnit(quantity: 250, from: .gram, expectedBaseUnit: .gram) == 250)
        #expect(UnitConverter.toBaseUnit(quantity: 0.5, from: .liter, expectedBaseUnit: .milliliter) == 500)
        #expect(UnitConverter.toBaseUnit(quantity: 3, from: .piece, expectedBaseUnit: .piece) == 3)

        // Несовместимые размерности
        #expect(UnitConverter.toBaseUnit(quantity: 100, from: .milliliter, expectedBaseUnit: .gram) == nil)
        // Оценочные единицы
        #expect(UnitConverter.toBaseUnit(quantity: 1, from: .pinch, expectedBaseUnit: .gram) == nil)
        #expect(UnitConverter.toBaseUnit(quantity: 1, from: .toTaste, expectedBaseUnit: .gram) == nil)
    }

    @Test("Formats base quantities nicely into kg/l/pcs")
    func unitFormatting() {
        #expect(UnitConverter.formatBaseQuantity(1500, baseUnit: .gram) == "1.5 кг")
        #expect(UnitConverter.formatBaseQuantity(450, baseUnit: .gram) == "450 г")
        #expect(UnitConverter.formatBaseQuantity(2000, baseUnit: .milliliter) == "2 л")
        #expect(UnitConverter.formatBaseQuantity(4, baseUnit: .piece) == "4 шт")
    }

    // MARK: - ShoppingListCalculator

    @Test("Calculates deficit subtracting fridge and prepared dishes, plus taste reminders")
    func shoppingListCalculation() {
        let pasta = Product(householdID: householdID, name: "Спагетти", category: .grains, baseUnit: .gram)
        let bacon = Product(householdID: householdID, name: "Бекон", category: .meat, baseUnit: .gram)
        let salt = Product(householdID: householdID, name: "Соль", category: .spices, baseUnit: .gram)
        let pepper = Product(householdID: householdID, name: "Чёрный перец", category: .spices, baseUnit: .gram)

        let carbonara = Recipe(
            householdID: householdID,
            title: "Паста Карбонара",
            category: .mainMeat,
            baseServings: 2,
            ingredients: [
                RecipeIngredient(productID: pasta.id, quantity: 200, unit: .gram),
                RecipeIngredient(productID: bacon.id, quantity: 100, unit: .gram),
                RecipeIngredient(productID: salt.id, quantity: 1, unit: .pinch),
                RecipeIngredient(productID: pepper.id, quantity: 1, unit: .toTaste)
            ]
        )

        // В холодильнике: 150 г спагетти, 0 бекона, 100 г соли (значит о соли не напоминаем), перца нет (напомним)
        let fridge: [FridgeItem] = [
            FridgeItem(householdID: householdID, productID: pasta.id, quantityInBaseUnit: 150, lastPricePerBaseUnit: 0.2),
            FridgeItem(householdID: householdID, productID: salt.id, quantityInBaseUnit: 100)
        ]

        // Запланировано 2 ужина по 2 порции (итого 4 порции), но 2 порции уже готовы в холодильнике!
        let prepared = [
            PreparedDish(householdID: householdID, recipeID: carbonara.id, cookedServings: 2, remainingServings: 2)
        ]

        let now = Date()
        let slots = [
            MealSlot(householdID: householdID, date: now, mealType: .dinner, recipeID: carbonara.id, servings: 2),
            MealSlot(householdID: householdID, date: now.addingTimeInterval(86400), mealType: .dinner, recipeID: carbonara.id, servings: 2)
        ]

        let result = ShoppingListCalculator.calculate(
            mealSlots: slots,
            recipesByID: [carbonara.id: carbonara],
            productsByID: [pasta.id: pasta, bacon.id: bacon, salt.id: salt, pepper.id: pepper],
            fridgeItems: fridge,
            preparedDishes: prepared,
            manualItems: []
        )

        // На оставшиеся 2 порции нужно 200 г спагетти (есть 150 -> купить 50 г) и 100 г бекона (есть 0 -> купить 100 г)
        #expect(result.requirements.count == 2)
        let pastaReq = result.requirements.first { $0.product.id == pasta.id }
        let baconReq = result.requirements.first { $0.product.id == bacon.id }
        #expect(pastaReq?.deficitInBaseUnit == 50)
        #expect(baconReq?.deficitInBaseUnit == 100)

        // Напоминание только про перец, т.к. соль есть дома
        #expect(result.tasteReminders.count == 1)
        #expect(result.tasteReminders.first?.product.id == pepper.id)
    }

    // MARK: - CostAndDeductionEngine

    @Test("Estimates recipe cost, cooks batch atomically, and consumes prepared servings")
    func costAndCookingFlow() {
        let chicken = Product(householdID: householdID, name: "Куриное филе", category: .meat, baseUnit: .gram)
        let rice = Product(householdID: householdID, name: "Рис", category: .grains, baseUnit: .gram)

        let recipe = Recipe(
            householdID: householdID,
            title: "Курица с рисом",
            category: .mainMeat,
            baseServings: 2,
            ingredients: [
                RecipeIngredient(productID: chicken.id, quantity: 300, unit: .gram),
                RecipeIngredient(productID: rice.id, quantity: 200, unit: .gram)
            ]
        )

        let fridge = [
            FridgeItem(householdID: householdID, productID: chicken.id, quantityInBaseUnit: 1000, lastPricePerBaseUnit: 0.4), // 400 ₽/кг
            FridgeItem(householdID: householdID, productID: rice.id, quantityInBaseUnit: 500, lastPricePerBaseUnit: 0.15)     // 150 ₽/кг
        ]
        let productsByID = [chicken.id: chicken, rice.id: rice]

        // Оценка стоимости на 4 порции: 600г курицы (240₽) + 400г риса (60₽) = 300₽ (75₽/порция)
        let estimate = CostAndDeductionEngine.estimateRecipeCost(
            recipe: recipe,
            servings: 4,
            productsByID: productsByID,
            fridgeItems: fridge
        )
        #expect(estimate.availability == .readyToCook)
        #expect(estimate.totalCost == 300)
        #expect(estimate.costPerServing == 75)

        // Готовим сразу 4 порции впрок
        let cookResult = CostAndDeductionEngine.cookBatch(
            recipe: recipe,
            cookedServings: 4,
            productsByID: productsByID,
            fridgeItems: fridge
        )
        let remainingChicken = cookResult.updatedFridgeItems.first { $0.productID == chicken.id }?.quantityInBaseUnit
        let remainingRice = cookResult.updatedFridgeItems.first { $0.productID == rice.id }?.quantityInBaseUnit
        #expect(remainingChicken == 400)
        #expect(remainingRice == 100)
        #expect(cookResult.preparedDish.remainingServings == 4)

        // Съели 1 порцию вечером
        let afterDinner = CostAndDeductionEngine.consumePreparedDish(cookResult.preparedDish, servings: 1)
        #expect(afterDinner.remainingServings == 3)
    }

    @Test("Completes purchase and updates fridge pricePerBaseUnit and purchase history")
    func purchaseCompletion() {
        let milk = Product(householdID: householdID, name: "Молоко", category: .dairy, baseUnit: .milliliter)
        let existing = FridgeItem(householdID: householdID, productID: milk.id, quantityInBaseUnit: 200, lastPricePerBaseUnit: 0.08)

        let result = CostAndDeductionEngine.completePurchase(
            householdID: householdID,
            product: milk,
            purchasedQuantityInBaseUnit: 1000,
            totalPrice: 100,
            existingFridgeItem: existing
        )

        #expect(result.updatedFridgeItem.quantityInBaseUnit == 1200)
        #expect(result.updatedFridgeItem.lastPricePerBaseUnit == 0.1)
        #expect(result.purchaseRecord.totalPrice == 100)
        #expect(result.purchaseRecord.pricePerBaseUnit == 0.1)
    }

    @Test("Deducts shared ingredients atomically across multiple dishes and clamps at zero")
    func multiDishDeduction() {
        let householdID = UUID()
        let flour = Product(householdID: householdID, name: "Мука", category: .grains, baseUnit: .gram)
        let milk = Product(householdID: householdID, name: "Молоко", category: .dairy, baseUnit: .milliliter)

        let pancakes = Recipe(
            householdID: householdID,
            title: "Блины",
            category: .breadBaking,
            baseServings: 2,
            ingredients: [
                RecipeIngredient(productID: flour.id, quantity: 200, unit: .gram),
                RecipeIngredient(productID: milk.id, quantity: 300, unit: .milliliter)
            ]
        )
        let sauce = Recipe(
            householdID: householdID,
            title: "Бешамель",
            category: .sidesSauces,
            baseServings: 2,
            ingredients: [
                RecipeIngredient(productID: flour.id, quantity: 100, unit: .gram),
                RecipeIngredient(productID: milk.id, quantity: 500, unit: .milliliter)
            ]
        )

        let fridge = [
            FridgeItem(householdID: householdID, productID: flour.id, quantityInBaseUnit: 500),
            FridgeItem(householdID: householdID, productID: milk.id, quantityInBaseUnit: 600)
        ]

        let updated = CostAndDeductionEngine.deductIngredients(
            dishes: [(recipe: pancakes, servings: 2), (recipe: sauce, servings: 2)],
            productsByID: [flour.id: flour, milk.id: milk],
            fridgeItems: fridge
        )

        let updatedByID = Dictionary(uniqueKeysWithValues: updated.map { ($0.productID, $0) })
        #expect(updatedByID[flour.id]?.quantityInBaseUnit == 200)
        #expect(updatedByID[milk.id]?.quantityInBaseUnit == 0)
    }

    @Test("Maps legacy RecipeCategory raw values to the 12 current categories and verifies localized titles")
    func legacyRecipeCategoryMapping() {
        #expect(RecipeCategory.allCases.count == 12)
        #expect(RecipeCategory(legacyRawValue: "breakfast") == .breakfast)
        #expect(RecipeCategory(legacyRawValue: "soup") == .soups)
        #expect(RecipeCategory(legacyRawValue: "main") == .mainMeat)
        #expect(RecipeCategory(legacyRawValue: "salad") == .saladsAndAppetizers)
        #expect(RecipeCategory(legacyRawValue: "dessert") == .desserts)
        #expect(RecipeCategory(legacyRawValue: "drinks") == .drinks)
        #expect(RecipeCategory(legacyRawValue: "drinks_alcohol") == .drinks)
        #expect(RecipeCategory(legacyRawValue: "drinks_non_alcohol") == .drinks)
        #expect(RecipeCategory(legacyRawValue: "snack") == .other)
        #expect(RecipeCategory(legacyRawValue: "main_fish_seafood") == .mainFishSeafood)

        #expect(RecipeCategory.breakfast.localizedTitle == "Завтраки")
        #expect(RecipeCategory.mainMeat.localizedTitle == "Мясо")
        #expect(RecipeCategory.mainPoultry.localizedTitle == "Птица")
        #expect(RecipeCategory.mainFishSeafood.localizedTitle == "Рыба и морепродукты")
        #expect(RecipeCategory.drinks.localizedTitle == "Напитки")

        #expect(CookingMethod(rawValue: "blender") == .blender)
        #expect(CookingMethod.stovetop.localizedTitle == "Варка")
        #expect(CookingMethod.blender.localizedTitle == "Блендер")
    }

    // MARK: - NutritionEngine

    @Test("Calculates recipe KBJU per serving for g/ml/piece, spoons, and skips pinch/toTaste")
    func recipeNutritionCalculation() {
        let chicken = Product(
            householdID: householdID,
            name: "Куриное филе",
            category: .poultry,
            baseUnit: .gram,
            caloriesPer100: 110,
            proteinPer100: 23,
            fatPer100: 2,
            carbsPer100: 0
        )
        let oil = Product(
            householdID: householdID,
            name: "Оливковое масло",
            category: .grocery,
            baseUnit: .milliliter,
            caloriesPer100: 884,
            proteinPer100: 0,
            fatPer100: 100,
            carbsPer100: 0
        )
        let egg = Product(
            householdID: householdID,
            name: "Яйцо куриное",
            category: .eggs,
            baseUnit: .piece,
            caloriesPer100: 155,
            proteinPer100: 12.6,
            fatPer100: 10.6,
            carbsPer100: 1.1,
            gramsPerPiece: 55
        )
        let salt = Product(
            householdID: householdID,
            name: "Соль",
            category: .spices,
            baseUnit: .gram
        )

        let recipe = Recipe(
            householdID: householdID,
            title: "Курица с яйцом",
            category: .mainPoultry,
            baseServings: 2,
            ingredients: [
                RecipeIngredient(productID: chicken.id, quantity: 200, unit: .gram),        // 220 kcal, 46 P, 4 F, 0 C
                RecipeIngredient(productID: oil.id, quantity: 1, unit: .tablespoon),        // 15 ml -> 132.6 kcal, 15 F
                RecipeIngredient(productID: egg.id, quantity: 2, unit: .piece),             // 110 g -> 170.5 kcal, 13.86 P, 11.66 F, 1.21 C
                RecipeIngredient(productID: salt.id, quantity: 1, unit: .pinch)             // skipped
            ]
        )

        let productsByID = [chicken.id: chicken, oil.id: oil, egg.id: egg, salt.id: salt]
        let estimate = NutritionEngine.estimateRecipeNutrition(recipe: recipe, servings: 2, productsByID: productsByID)

        #expect(estimate.hasData)
        #expect(!estimate.hasMissingNutrition)
        #expect(estimate.coveredIngredientsCount == 3)
        #expect(estimate.totalExactIngredientsCount == 3)
        #expect(abs(estimate.total.calories - 523.1) < 0.2)
        #expect(abs(estimate.perServing.calories - 261.55) < 0.2)
        #expect(abs(estimate.perServing.protein - 29.93) < 0.2)

        // Scaling to 4 servings doubles total while keeping per-serving identical
        let scaled = NutritionEngine.estimateRecipeNutrition(recipe: recipe, servings: 4, productsByID: productsByID)
        #expect(abs(scaled.total.calories - 1046.2) < 0.4)
        #expect(abs(scaled.perServing.calories - estimate.perServing.calories) < 0.01)
    }

    @Test("Marks missing nutrition when product lacks KBJU or piece weight")
    func nutritionMissingDetection() {
        let mystery = Product(householdID: householdID, name: "Секрет", category: .other, baseUnit: .gram)
        let unknownPiece = Product(
            householdID: householdID,
            name: "Экзотика",
            category: .fruits,
            baseUnit: .piece,
            caloriesPer100: 50,
            proteinPer100: 1,
            fatPer100: 0,
            carbsPer100: 12
        )
        let apple = Product(
            householdID: householdID,
            name: "Яблоко",
            category: .fruits,
            baseUnit: .gram,
            caloriesPer100: 52,
            proteinPer100: 0.3,
            fatPer100: 0.2,
            carbsPer100: 13.8
        )

        let recipe = Recipe(
            householdID: householdID,
            title: "Микс",
            category: .saladsAndAppetizers,
            baseServings: 1,
            ingredients: [
                RecipeIngredient(productID: apple.id, quantity: 100, unit: .gram),
                RecipeIngredient(productID: mystery.id, quantity: 50, unit: .gram),
                RecipeIngredient(productID: unknownPiece.id, quantity: 1, unit: .piece)
            ]
        )

        let estimate = NutritionEngine.estimateRecipeNutrition(
            recipe: recipe,
            productsByID: [apple.id: apple, mystery.id: mystery, unknownPiece.id: unknownPiece]
        )

        #expect(estimate.hasData)
        #expect(estimate.hasMissingNutrition)
        #expect(estimate.coveredIngredientsCount == 1)
        #expect(estimate.totalExactIngredientsCount == 3)
        #expect(abs(estimate.perServing.calories - 52) < 0.01)
    }

    @Test("Summarizes daily nutrition across meal slots with per-serving and total sums")
    func dayNutritionSummary() {
        let oats = Product(
            householdID: householdID,
            name: "Овсянка",
            category: .grains,
            baseUnit: .gram,
            caloriesPer100: 350,
            proteinPer100: 12,
            fatPer100: 6,
            carbsPer100: 62
        )
        let porridge = Recipe(
            householdID: householdID,
            title: "Каша",
            category: .breadBaking,
            baseServings: 2,
            ingredients: [RecipeIngredient(productID: oats.id, quantity: 100, unit: .gram)] // 350 total, 175/serving
        )

        let now = Date()
        let slots = [
            MealSlot(householdID: householdID, date: now, mealType: .breakfast, recipeID: porridge.id, servings: 2),
            MealSlot(householdID: householdID, date: now, mealType: .dinner, recipeID: porridge.id, servings: 1)
        ]

        let summary = NutritionEngine.summarizeDayNutrition(
            slots: slots,
            recipesByID: [porridge.id: porridge],
            productsByID: [oats.id: oats]
        )

        #expect(summary.hasData)
        #expect(summary.hasMultiServingSlots)
        #expect(summary.coveredSlotsCount == 2)
        #expect(summary.totalSlotsCount == 2)
        #expect(abs(summary.perServingSum.calories - 350) < 0.01)
        #expect(abs(summary.totalPlanned.calories - 525) < 0.01)
    }

    @Test("Estimates product nutrition and combines recipe with product slots in daily summary")
    func productSlotNutritionAndDaySummary() {
        let oats = Product(
            householdID: householdID,
            name: "Овсянка",
            category: .grains,
            baseUnit: .gram,
            caloriesPer100: 350,
            proteinPer100: 12,
            fatPer100: 6,
            carbsPer100: 62
        )
        let cottageCheese = Product(
            householdID: householdID,
            name: "Творог",
            category: .dairy,
            baseUnit: .gram,
            caloriesPer100: 100,
            proteinPer100: 18,
            fatPer100: 2,
            carbsPer100: 3
        )
        let banana = Product(
            householdID: householdID,
            name: "Банан",
            category: .fruits,
            baseUnit: .piece,
            caloriesPer100: 90,
            proteinPer100: 1,
            fatPer100: 0.3,
            carbsPer100: 23,
            gramsPerPiece: 120
        )
        let unknownPiece = Product(
            householdID: householdID,
            name: "Фрукт без веса",
            category: .fruits,
            baseUnit: .piece,
            caloriesPer100: 50,
            proteinPer100: 1,
            fatPer100: 0,
            carbsPer100: 12
        )
        let porridge = Recipe(
            householdID: householdID,
            title: "Каша",
            category: .breadBaking,
            baseServings: 1,
            ingredients: [RecipeIngredient(productID: oats.id, quantity: 100, unit: .gram)]
        )

        let cheeseMacros = NutritionEngine.estimateProductNutrition(product: cottageCheese, quantityInBaseUnit: 200)
        #expect(cheeseMacros != nil)
        #expect(abs((cheeseMacros?.calories ?? 0) - 200) < 0.01)
        #expect(abs((cheeseMacros?.protein ?? 0) - 36) < 0.01)

        let bananaMacros = NutritionEngine.estimateProductNutrition(product: banana, quantityInBaseUnit: 1)
        #expect(bananaMacros != nil)
        #expect(abs((bananaMacros?.calories ?? 0) - 108) < 0.01)

        #expect(NutritionEngine.estimateProductNutrition(product: unknownPiece, quantityInBaseUnit: 1) == nil)

        let now = Date()
        let slots = [
            MealSlot(householdID: householdID, date: now, mealType: .breakfast, recipeID: porridge.id, servings: 1),
            MealSlot(householdID: householdID, date: now, mealType: .snack, productID: cottageCheese.id, productQuantityInBaseUnit: 200, servings: 1, status: .consumed),
            MealSlot(householdID: householdID, date: now, mealType: .snack, productID: banana.id, productQuantityInBaseUnit: 1, servings: 1, status: .planned)
        ]

        let summary = NutritionEngine.summarizeDayNutrition(
            slots: slots,
            recipesByID: [porridge.id: porridge],
            productsByID: [oats.id: oats, cottageCheese.id: cottageCheese, banana.id: banana]
        )

        #expect(summary.coveredSlotsCount == 3)
        #expect(summary.totalSlotsCount == 3)
        #expect(abs(summary.perServingSum.calories - 658) < 0.01)
        #expect(abs(summary.totalPlanned.calories - 658) < 0.01)
    }

    @Test("Calculates shopping deficit for planned product slots and deducts/restores fridge stock")
    func productSlotShoppingDeficitAndDeduction() {
        let milk = Product(householdID: householdID, name: "Молоко", category: .dairy, baseUnit: .milliliter)
        let banana = Product(householdID: householdID, name: "Банан", category: .fruits, baseUnit: .piece)
        let fridgeItems = [
            FridgeItem(householdID: householdID, productID: milk.id, quantityInBaseUnit: 150, lastPricePerBaseUnit: 0.004)
        ]

        let now = Date()
        let slots = [
            MealSlot(householdID: householdID, date: now, mealType: .snack, productID: milk.id, productQuantityInBaseUnit: 300, servings: 1, status: .planned),
            MealSlot(householdID: householdID, date: now, mealType: .snack, productID: banana.id, productQuantityInBaseUnit: 2, servings: 1, status: .consumed)
        ]

        let result = ShoppingListCalculator.calculate(
            mealSlots: slots,
            recipesByID: [:],
            productsByID: [milk.id: milk, banana.id: banana],
            fridgeItems: fridgeItems,
            preparedDishes: [],
            manualItems: []
        )

        #expect(result.requirements.count == 1)
        #expect(result.requirements[0].product.id == milk.id)
        #expect(abs(result.requirements[0].deficitInBaseUnit - 150) < 0.01)

        let deducted = CostAndDeductionEngine.deductProduct(productID: milk.id, quantityInBaseUnit: 100, fridgeItems: fridgeItems)
        #expect(abs((deducted?.quantityInBaseUnit ?? -1) - 50) < 0.01)

        let clamped = CostAndDeductionEngine.deductProduct(productID: milk.id, quantityInBaseUnit: 500, fridgeItems: fridgeItems)
        #expect((clamped?.quantityInBaseUnit ?? -1) == 0)

        let restored = CostAndDeductionEngine.restoreProduct(productID: milk.id, quantityInBaseUnit: 100, fridgeItems: fridgeItems)
        #expect(abs((restored?.quantityInBaseUnit ?? -1) - 250) < 0.01)
    }

    @Test("Calculates weekly budget progress, remaining per day, and forecast states")
    func weeklyBudgetProgressAndForecast() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        // Среда, 24 декабря 2025 (3-й день недели Пн–Вс, осталось 5 дней включая сегодня)
        let wednesday = calendar.date(from: DateComponents(year: 2025, month: 12, day: 24, hour: 12))!
        let monday = calendar.date(from: DateComponents(year: 2025, month: 12, day: 22, hour: 10))!
        let lastSunday = calendar.date(from: DateComponents(year: 2025, month: 12, day: 21, hour: 18))!

        let bounds = BudgetEngine.periodBounds(for: .week, now: wednesday, calendar: calendar)
        #expect(bounds.totalDays == 7)
        #expect(bounds.elapsedDays == 3)
        #expect(bounds.remainingDaysIncludingToday == 5)

        let recordsOnTrack = [
            PurchaseRecord(householdID: householdID, itemName: "Прошлая неделя", quantityInBaseUnit: 1, totalPrice: 90, pricePerBaseUnit: 90, purchasedAt: lastSunday),
            PurchaseRecord(householdID: householdID, itemName: "Хлеб", quantityInBaseUnit: 1, totalPrice: 30, pricePerBaseUnit: 30, purchasedAt: monday)
        ]
        let onTrack = BudgetEngine.summarize(
            period: .week,
            limit: 100,
            records: recordsOnTrack,
            plannedRemainingCost: 20,
            now: wednesday,
            calendar: calendar
        )
        #expect(abs(onTrack.actualSpent - 30) < 0.01)
        #expect(abs((onTrack.remainingTotal ?? 0) - 70) < 0.01)
        #expect(abs((onTrack.remainingPerDay ?? 0) - 14) < 0.01)
        #expect(abs(onTrack.paceProjection - 70) < 0.01)
        #expect(abs(onTrack.planProjection - 50) < 0.01)
        #expect(abs(onTrack.projectedTotal - 70) < 0.01)
        #expect(onTrack.healthState == .onTrack)

        let recordsWarning = [
            PurchaseRecord(householdID: householdID, itemName: "Закупка", quantityInBaseUnit: 1, totalPrice: 60, pricePerBaseUnit: 60, purchasedAt: monday)
        ]
        let warning = BudgetEngine.summarize(
            period: .week,
            limit: 100,
            records: recordsWarning,
            plannedRemainingCost: 0,
            now: wednesday,
            calendar: calendar
        )
        #expect(abs(warning.paceProjection - 140) < 0.01)
        #expect(warning.healthState == .warning)

        let recordsExceeded = [
            PurchaseRecord(householdID: householdID, itemName: "Большая закупка", quantityInBaseUnit: 1, totalPrice: 120, pricePerBaseUnit: 120, purchasedAt: monday)
        ]
        let exceeded = BudgetEngine.summarize(
            period: .week,
            limit: 100,
            records: recordsExceeded,
            plannedRemainingCost: 0,
            now: wednesday,
            calendar: calendar
        )
        #expect(abs((exceeded.remainingTotal ?? 0) - (-20)) < 0.01)
        #expect((exceeded.remainingPerDay ?? -1) == 0)
        #expect(exceeded.healthState == .exceeded)
    }

    @Test("Calculates monthly budget summary, handles no limit, and uses plan projection when spent is zero")
    func monthlyBudgetAndNoLimitSummary() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let firstOfMonth = calendar.date(from: DateComponents(year: 2025, month: 12, day: 1, hour: 12))!
        let prevMonth = calendar.date(from: DateComponents(year: 2025, month: 11, day: 30, hour: 20))!

        let records = [
            PurchaseRecord(householdID: householdID, itemName: "Ноябрь", quantityInBaseUnit: 1, totalPrice: 200, pricePerBaseUnit: 200, purchasedAt: prevMonth)
        ]

        let noLimit = BudgetEngine.summarize(
            period: .month,
            limit: nil,
            records: records,
            plannedRemainingCost: 150,
            now: firstOfMonth,
            calendar: calendar
        )
        #expect(noLimit.bounds.totalDays == 31)
        #expect(noLimit.bounds.elapsedDays == 1)
        #expect(noLimit.bounds.remainingDaysIncludingToday == 31)
        #expect(noLimit.actualSpent == 0)
        #expect(noLimit.healthState == .noLimit)
        #expect(abs(noLimit.projectedTotal - 150) < 0.01)
    }

    @Test("Creates waste record loss with automatic expiry reason and summarizes losses per period")
    func wasteRecordLossAndPeriodSummary() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let wednesday = calendar.date(from: DateComponents(year: 2025, month: 12, day: 24, hour: 12))!
        let yesterday = calendar.date(from: DateComponents(year: 2025, month: 12, day: 23, hour: 10))!
        let lastWeek = calendar.date(from: DateComponents(year: 2025, month: 12, day: 18, hour: 10))!

        let cheese = Product(householdID: householdID, name: "Сыр", category: .cheese, baseUnit: .gram)
        let expiredItem = FridgeItem(
            householdID: householdID,
            productID: cheese.id,
            quantityInBaseUnit: 250,
            lastPricePerBaseUnit: 0.02, // 20 BYN/kg -> 5 BYN
            expiresAt: yesterday
        )
        let expiredWaste = CostAndDeductionEngine.makeWasteRecord(
            householdID: householdID,
            product: cheese,
            fridgeItem: expiredItem,
            wastedAt: wednesday,
            calendar: calendar
        )
        #expect(expiredWaste.reason == .expired)
        #expect(abs(expiredWaste.estimatedLoss - 5) < 0.01)

        let milk = Product(householdID: householdID, name: "Молоко", category: .dairy, baseUnit: .milliliter)
        let unpricedItem = FridgeItem(householdID: householdID, productID: milk.id, quantityInBaseUnit: 500)
        let unpricedWaste = CostAndDeductionEngine.makeWasteRecord(
            householdID: householdID,
            product: milk,
            fridgeItem: unpricedItem,
            wastedAt: wednesday,
            calendar: calendar
        )
        #expect(unpricedWaste.reason == .spoiled)
        #expect(unpricedWaste.estimatedLoss == 0)

        let lastWeekWaste = WasteRecord(
            householdID: householdID,
            productID: milk.id,
            itemName: "Молоко",
            quantityInBaseUnit: 1000,
            estimatedLoss: 3,
            reason: .spoiled,
            wastedAt: lastWeek
        )
        let deletedWaste = WasteRecord(
            householdID: householdID,
            productID: milk.id,
            itemName: "Удалённое",
            quantityInBaseUnit: 100,
            estimatedLoss: 10,
            reason: .other,
            wastedAt: wednesday,
            deletedAt: wednesday
        )

        let weekly = BudgetEngine.summarizeWaste(
            period: .week,
            records: [expiredWaste, unpricedWaste, lastWeekWaste, deletedWaste],
            actualSpent: 50,
            now: wednesday,
            calendar: calendar
        )
        #expect(weekly.itemCount == 2)
        #expect(abs(weekly.totalLoss - 5) < 0.01)
        #expect(abs((weekly.shareOfSpent ?? 0) - 0.1) < 0.001)

        let monthly = BudgetEngine.summarizeWaste(
            period: .month,
            records: [expiredWaste, unpricedWaste, lastWeekWaste, deletedWaste],
            actualSpent: 80,
            now: wednesday,
            calendar: calendar
        )
        #expect(monthly.itemCount == 3)
        #expect(abs(monthly.totalLoss - 8) < 0.01)
        #expect(abs((monthly.shareOfSpent ?? 0) - 0.1) < 0.001)
    }

    @Test("Plans grouped expiration notifications with lead days fallback and filtering")
    func expirationNotificationsGroupingAndFallback() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2025, month: 12, day: 20, hour: 12))!
        let in3Days = calendar.date(from: DateComponents(year: 2025, month: 12, day: 23, hour: 9))!
        let tomorrow = calendar.date(from: DateComponents(year: 2025, month: 12, day: 21, hour: 9))!
        let yesterday = calendar.date(from: DateComponents(year: 2025, month: 12, day: 19, hour: 9))!

        let milk = Product(householdID: householdID, name: "Молоко", category: .dairy, baseUnit: .milliliter)
        let yogurt = Product(householdID: householdID, name: "Йогурт", category: .dairy, baseUnit: .gram)
        let berry = Product(householdID: householdID, name: "Ягода", category: .berries, baseUnit: .gram)
        let cheese = Product(householdID: householdID, name: "Сыр", category: .cheese, baseUnit: .gram)
        let empty = Product(householdID: householdID, name: "Пусто", category: .other, baseUnit: .gram)

        let productsByID = [
            milk.id: milk,
            yogurt.id: yogurt,
            berry.id: berry,
            cheese.id: cheese,
            empty.id: empty
        ]

        let items = [
            FridgeItem(householdID: householdID, productID: milk.id, quantityInBaseUnit: 500, expiresAt: in3Days),
            FridgeItem(householdID: householdID, productID: yogurt.id, quantityInBaseUnit: 200, expiresAt: in3Days),
            FridgeItem(householdID: householdID, productID: berry.id, quantityInBaseUnit: 150, expiresAt: tomorrow),
            FridgeItem(householdID: householdID, productID: cheese.id, quantityInBaseUnit: 100, expiresAt: yesterday),
            FridgeItem(householdID: householdID, productID: empty.id, quantityInBaseUnit: 0, expiresAt: in3Days),
            FridgeItem(householdID: householdID, productID: milk.id, quantityInBaseUnit: 200, expiresAt: in3Days, deletedAt: now)
        ]

        // Выключенные уведомления -> пустой список
        let disabled = ExpirationNotificationPlanner.buildNotifications(
            fridgeItems: items,
            productsByID: productsByID,
            settings: ExpirationNotificationSettings(isEnabled: false, leadDays: 2, reminderHour: 10, reminderMinute: 0),
            now: now,
            calendar: calendar
        )
        #expect(disabled.isEmpty)

        // Включённые с leadDays = 2 в 10:00:
        // - berry (tomorrow): 2 дня назад (19.12) и 1 день назад (20.12 10:00) уже в прошлом -> fallback на утро дня истечения (21.12 10:00)
        // - milk + yogurt (in3Days): сгруппированы в 1 уведомление на 21.12 10:00!
        let planned = ExpirationNotificationPlanner.buildNotifications(
            fridgeItems: items,
            productsByID: productsByID,
            settings: ExpirationNotificationSettings(isEnabled: true, leadDays: 2, reminderHour: 10, reminderMinute: 0),
            now: now,
            calendar: calendar
        )
        #expect(planned.count == 1)
        #expect(planned[0].id == "coolinar.expiry.2025-12-21")
        #expect(planned[0].productNames == ["Йогурт", "Молоко", "Ягода"])
        #expect(planned[0].title == "Истекает срок у 3 продуктов")

        // Разные даты и проверка maxNotifications
        let in5Days = calendar.date(from: DateComponents(year: 2025, month: 12, day: 25, hour: 9))!
        let twoDates = [
            FridgeItem(householdID: householdID, productID: milk.id, quantityInBaseUnit: 500, expiresAt: in3Days),
            FridgeItem(householdID: householdID, productID: cheese.id, quantityInBaseUnit: 100, expiresAt: in5Days)
        ]
        let limited = ExpirationNotificationPlanner.buildNotifications(
            fridgeItems: twoDates,
            productsByID: productsByID,
            settings: ExpirationNotificationSettings(isEnabled: true, leadDays: 1, reminderHour: 10, reminderMinute: 0),
            now: now,
            calendar: calendar,
            maxNotifications: 1
        )
        #expect(limited.count == 1)
        #expect(limited[0].id == "coolinar.expiry.2025-12-22")
        #expect(limited[0].title == "Завтра истекает срок годности")
    }

    // MARK: - MenuTemplateEngine (TC-A27)

    @Test("Repeats recipe and product slots on selected weekdays and copies previous week without duplicates")
    func menuTemplateRepeatAndCopyPreviousWeek() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        // Среда 24 декабря 2025 (неделя Пн 22.12 – Вс 28.12)
        let wednesday = calendar.date(from: DateComponents(year: 2025, month: 12, day: 24, hour: 10))!
        let monday = calendar.date(from: DateComponents(year: 2025, month: 12, day: 22, hour: 0))!
        let prevMonday = calendar.date(from: DateComponents(year: 2025, month: 12, day: 15, hour: 0))!
        let prevWednesday = calendar.date(from: DateComponents(year: 2025, month: 12, day: 17, hour: 0))!
        let now = calendar.date(from: DateComponents(year: 2025, month: 12, day: 24, hour: 12))!

        let weekdays = MenuTemplateEngine.weekDates(for: [1, 2, 3, 4, 5], around: wednesday, calendar: calendar)
        #expect(weekdays.count == 5)
        #expect(calendar.isDate(weekdays[0], inSameDayAs: monday))
        #expect(calendar.isDate(weekdays[4], inSameDayAs: calendar.date(byAdding: .day, value: 4, to: monday)!))

        let recipeID = UUID()
        let productID = UUID()
        let sourceRecipeSlot = MealSlot(
            householdID: householdID,
            date: wednesday,
            mealType: .breakfast,
            recipeID: recipeID,
            servings: 2,
            status: .cooked,
            preparedDishID: UUID()
        )
        let repeatedRecipe = MenuTemplateEngine.repeatSlot(
            sourceRecipeSlot,
            on: weekdays,
            existingSlots: [sourceRecipeSlot],
            now: now,
            calendar: calendar
        )
        // Среда уже существует -> 4 новых слота (Пн, Вт, Чт, Пт) со сброшенным статусом и новым UUID
        #expect(repeatedRecipe.count == 4)
        #expect(repeatedRecipe.allSatisfy { $0.id != sourceRecipeSlot.id && $0.status == .planned && $0.preparedDishID == nil && $0.recipeID == recipeID && $0.servings == 2 })

        let sourceProductSlot = MealSlot(
            householdID: householdID,
            date: monday,
            mealType: .snack,
            productID: productID,
            productQuantityInBaseUnit: 150,
            servings: 1,
            status: .consumed
        )
        let repeatedProduct = MenuTemplateEngine.repeatSlot(
            sourceProductSlot,
            on: [monday, wednesday],
            existingSlots: [sourceProductSlot],
            now: now,
            calendar: calendar
        )
        #expect(repeatedProduct.count == 1)
        #expect(repeatedProduct[0].productID == productID)
        #expect(repeatedProduct[0].productQuantityInBaseUnit == 150)
        #expect(repeatedProduct[0].status == .planned)

        // Копирование прошлой недели (+7 дней, удалённые пропускаются, дубликаты пропускаются)
        let prevMonSlot = MealSlot(
            householdID: householdID,
            date: prevMonday,
            mealType: .lunch,
            recipeID: recipeID,
            servings: 2,
            status: .cooked
        )
        let prevWedDeleted = MealSlot(
            householdID: householdID,
            date: prevWednesday,
            mealType: .dinner,
            recipeID: recipeID,
            servings: 2,
            status: .planned,
            deletedAt: now
        )
        let prevWedProduct = MealSlot(
            householdID: householdID,
            date: prevWednesday,
            mealType: .snack,
            productID: productID,
            productQuantityInBaseUnit: 200,
            servings: 1,
            status: .consumed
        )
        let alreadyOnCurrentMon = MealSlot(
            householdID: householdID,
            date: monday,
            mealType: .lunch,
            recipeID: recipeID,
            servings: 2,
            status: .planned
        )

        let allSlots = [prevMonSlot, prevWedDeleted, prevWedProduct, alreadyOnCurrentMon]
        let copied = MenuTemplateEngine.copyPreviousWeek(around: wednesday, allSlots: allSlots, now: now, calendar: calendar)
        #expect(copied.count == 1)
        #expect(copied[0].productID == productID)
        #expect(copied[0].productQuantityInBaseUnit == 200)
        #expect(copied[0].status == .planned)
        #expect(calendar.isDate(copied[0].date, inSameDayAs: wednesday))

        // Повторный вызов идемпотентен -> 0 новых записей
        let copiedAgain = MenuTemplateEngine.copyPreviousWeek(around: wednesday, allSlots: allSlots + copied, now: now, calendar: calendar)
        #expect(copiedAgain.isEmpty)
    }

    // MARK: - RecipeTextParser (TC-A29)

    @Test("Parses structured Russian and English recipes and unstructured text with catalog matching")
    func recipeTextParserExtractsTitleIngredientsAndSteps() {
        let chicken = Product(householdID: householdID, name: "Куриное филе", nameEn: "Chicken breast", category: .poultry, baseUnit: .gram)
        let egg = Product(householdID: householdID, name: "Яйцо куриное", nameEn: "Egg", category: .eggs, baseUnit: .piece)
        let milk = Product(householdID: householdID, name: "Молоко", nameEn: "Milk", category: .dairy, baseUnit: .milliliter)
        let salt = Product(householdID: householdID, name: "Соль", nameEn: "Salt", category: .spices, baseUnit: .gram)
        let pepper = Product(householdID: householdID, name: "Чёрный перец", nameEn: "Black pepper", category: .spices, baseUnit: .gram)
        let apple = Product(householdID: householdID, name: "Яблоко", nameEn: "Apple", category: .fruits, baseUnit: .gram)
        let banana = Product(householdID: householdID, name: "Банан", nameEn: "Banana", category: .fruits, baseUnit: .gram)
        let catalog = [chicken, egg, milk, salt, pepper, apple, banana]

        // 1. Структурированный русский рецепт
        let russianText = """
        Омлет с курицей
        3 порции
        Время приготовления: 1 ч 15 мин
        Нежный завтрак на всю семью.

        Ингредиенты:
        - Куриного филе — 300 г
        • Яйца — 2 шт
        0,5 л молока
        Соль по вкусу
        1/2 ч. л. чёрного перца
        Драконий фрукт — 100 г

        Приготовление:
        1. Нарезать куриное филе кубиками.
        2) Взбить яйца с молоком и специями.
        Шаг 3: Обжарить всё до готовности.
        """
        let ruDraft = RecipeTextParser.parse(russianText, products: catalog)
        #expect(ruDraft.title == "Омлет с курицей")
        #expect(ruDraft.servings == 3)
        #expect(ruDraft.prepTimeMinutes == 75)
        #expect(ruDraft.descriptionText == "Нежный завтрак на всю семью.")
        #expect(ruDraft.ingredients.count == 6)

        #expect(ruDraft.ingredients[0].matchedProductID == chicken.id)
        #expect(ruDraft.ingredients[0].quantity == 300)
        #expect(ruDraft.ingredients[0].unit == .gram)

        #expect(ruDraft.ingredients[1].matchedProductID == egg.id)
        #expect(ruDraft.ingredients[1].quantity == 2)
        #expect(ruDraft.ingredients[1].unit == .piece)

        #expect(ruDraft.ingredients[2].matchedProductID == milk.id)
        #expect(abs(ruDraft.ingredients[2].quantity - 0.5) < 0.01)
        #expect(ruDraft.ingredients[2].unit == .liter)

        #expect(ruDraft.ingredients[3].matchedProductID == salt.id)
        #expect(ruDraft.ingredients[3].unit == .toTaste)

        #expect(ruDraft.ingredients[4].matchedProductID == pepper.id)
        #expect(abs(ruDraft.ingredients[4].quantity - 0.5) < 0.01)
        #expect(ruDraft.ingredients[4].unit == .teaspoon)

        #expect(ruDraft.ingredients[5].matchedProductID == nil)
        #expect(ruDraft.ingredients[5].parsedName == "Драконий фрукт")

        #expect(ruDraft.steps == [
            "Нарезать куриное филе кубиками.",
            "Взбить яйца с молоком и специями.",
            "Обжарить всё до готовности."
        ])

        // 2. Английский рецепт (матчинг по nameEn)
        let englishText = """
        Apple Smoothie
        Servings: 2
        Ingredients:
        Apple - 200 g
        Banana - 150 g
        Steps:
        1. Slice fruits
        2. Blend until smooth
        """
        let enDraft = RecipeTextParser.parse(englishText, products: catalog)
        #expect(enDraft.title == "Apple Smoothie")
        #expect(enDraft.servings == 2)
        #expect(enDraft.ingredients.count == 2)
        #expect(enDraft.ingredients[0].matchedProductID == apple.id)
        #expect(enDraft.ingredients[1].matchedProductID == banana.id)
        #expect(enDraft.steps.count == 2)

        // 3. Рецепт без заголовков секций и пустая строка
        let plainText = """
        Фруктовый перекус
        Яблоко 150 г
        Банан 100 г
        1. Нарезать фрукты и подавать охлаждёнными.
        """
        let plainDraft = RecipeTextParser.parse(plainText, products: catalog)
        #expect(plainDraft.title == "Фруктовый перекус")
        #expect(plainDraft.ingredients.count == 2)
        #expect(plainDraft.ingredients[0].matchedProductID == apple.id)
        #expect(plainDraft.ingredients[1].matchedProductID == banana.id)
        #expect(plainDraft.steps == ["Нарезать фрукты и подавать охлаждёнными."])

        #expect(RecipeTextParser.parse("   \n  ", products: catalog).isEmpty)
    }

    // MARK: - Pantry Quick Actions (TC-A31)

    @Test("Adjusts pantry quantities with unit-aware steps, clamps at zero, and returns restock defaults")
    func pantryQuickAdjustmentAndRestockDefaults() {
        #expect(CostAndDeductionEngine.quickAdjustmentStep(for: .gram) == 100)
        #expect(CostAndDeductionEngine.quickAdjustmentStep(for: .milliliter) == 100)
        #expect(CostAndDeductionEngine.quickAdjustmentStep(for: .piece) == 1)

        let appleID = UUID()
        let milkID = UUID()
        let eggID = UUID()
        let now = Date()

        let appleItem = FridgeItem(householdID: householdID, productID: appleID, quantityInBaseUnit: 500)
        let applePlus = CostAndDeductionEngine.quickAdjustFridgeItem(appleItem, baseUnit: .gram, direction: 1, now: now)
        let appleMinus = CostAndDeductionEngine.quickAdjustFridgeItem(appleItem, baseUnit: .gram, direction: -1, now: now)
        #expect(applePlus.quantityInBaseUnit == 600)
        #expect(appleMinus.quantityInBaseUnit == 400)
        #expect(applePlus.updatedAt == now)

        let milkItem = FridgeItem(householdID: householdID, productID: milkID, quantityInBaseUnit: 50)
        let milkClamped = CostAndDeductionEngine.quickAdjustFridgeItem(milkItem, baseUnit: .milliliter, direction: -1, now: now)
        #expect(milkClamped.quantityInBaseUnit == 0)

        let eggItem = FridgeItem(householdID: householdID, productID: eggID, quantityInBaseUnit: 2)
        #expect(CostAndDeductionEngine.quickAdjustFridgeItem(eggItem, baseUnit: .piece, direction: 1, now: now).quantityInBaseUnit == 3)
        #expect(CostAndDeductionEngine.quickAdjustFridgeItem(eggItem, baseUnit: .piece, direction: -1, now: now).quantityInBaseUnit == 1)

        let gramRestock = CostAndDeductionEngine.defaultRestockQuantity(for: .gram)
        #expect(gramRestock.quantityInBaseUnit == 500 && gramRestock.displayUnit == .gram)
        let mlRestock = CostAndDeductionEngine.defaultRestockQuantity(for: .milliliter)
        #expect(mlRestock.quantityInBaseUnit == 1000 && mlRestock.displayUnit == .liter)
        let pcsRestock = CostAndDeductionEngine.defaultRestockQuantity(for: .piece)
        #expect(pcsRestock.quantityInBaseUnit == 1 && pcsRestock.displayUnit == .piece)
    }

    // MARK: - Chronological Availability (TC-A33)

    @Test("Reserves pantry stock chronologically across days and meal types without mutating fridge items")
    func chronologicalAvailabilityReservesStockAcrossDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = calendar.date(from: DateComponents(year: 2025, month: 12, day: 20, hour: 12))!
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
        let dayAfter = calendar.date(byAdding: .day, value: 2, to: today)!

        let apple = Product(householdID: householdID, name: "Яблоко", category: .fruits, baseUnit: .piece)
        let chicken = Product(householdID: householdID, name: "Куриное филе", category: .poultry, baseUnit: .gram)
        let productsByID = [apple.id: apple, chicken.id: chicken]

        let charlotte = Recipe(
            householdID: householdID,
            title: "Шарлотка",
            category: .breadBaking,
            baseServings: 1,
            ingredients: [RecipeIngredient(productID: apple.id, quantity: 3, unit: .piece)]
        )
        let chickenDish = Recipe(
            householdID: householdID,
            title: "Курица",
            category: .mainPoultry,
            baseServings: 1,
            ingredients: [RecipeIngredient(productID: chicken.id, quantity: 200, unit: .gram)]
        )
        let recipesByID = [charlotte.id: charlotte, chickenDish.id: chickenDish]

        let fridge = [
            FridgeItem(householdID: householdID, productID: apple.id, quantityInBaseUnit: 3),
            FridgeItem(householdID: householdID, productID: chicken.id, quantityInBaseUnit: 300)
        ]

        // 1. Вчерашний, приготовленный и удалённый слоты НЕ должны отбирать остаток у будущих планов
        let yesterdaySlot = MealSlot(householdID: householdID, date: yesterday, mealType: .snack, productID: apple.id, productQuantityInBaseUnit: 2, status: .planned)
        let cookedSlot = MealSlot(householdID: householdID, date: today, mealType: .breakfast, productID: apple.id, productQuantityInBaseUnit: 3, status: .consumed)
        let deletedSlot = MealSlot(householdID: householdID, date: today, mealType: .lunch, productID: apple.id, productQuantityInBaseUnit: 3, status: .planned, deletedAt: today)

        // 2. Яблоки: завтра шарлотка (3 шт) -> ready, послезавтра яблоко (1 шт) -> missing
        let tomorrowCharlotte = MealSlot(householdID: householdID, date: tomorrow, mealType: .dinner, recipeID: charlotte.id, servings: 1, status: .planned)
        let dayAfterApple = MealSlot(householdID: householdID, date: dayAfter, mealType: .snack, productID: apple.id, productQuantityInBaseUnit: 1, status: .planned)

        // 3. Курица: в один день завтрак (200 г) бронирует раньше ужина (200 г)
        let breakfastChicken = MealSlot(householdID: householdID, date: tomorrow, mealType: .breakfast, recipeID: chickenDish.id, servings: 1, status: .planned)
        let dinnerChicken = MealSlot(householdID: householdID, date: tomorrow, mealType: .dinner, recipeID: chickenDish.id, servings: 1, status: .planned)

        let availability = CostAndDeductionEngine.evaluateChronologicalAvailability(
            slots: [yesterdaySlot, cookedSlot, deletedSlot, dayAfterApple, dinnerChicken, tomorrowCharlotte, breakfastChicken],
            recipesByID: recipesByID,
            productsByID: productsByID,
            fridgeItems: fridge,
            from: today,
            calendar: calendar
        )

        #expect(availability[yesterdaySlot.id] == nil)
        #expect(availability[cookedSlot.id] == nil)
        #expect(availability[deletedSlot.id] == nil)

        #expect(availability[tomorrowCharlotte.id] == .readyToCook)
        #expect(availability[dayAfterApple.id] == .missingIngredients(count: 1))
        #expect(availability[breakfastChicken.id] == .readyToCook)
        #expect(availability[dinnerChicken.id] == .missingIngredients(count: 1))

        // Реальные остатки не изменились
        #expect(fridge[0].quantityInBaseUnit == 3)
        #expect(fridge[1].quantityInBaseUnit == 300)
    }

    // MARK: - Product Variants (TC-A35)

    @Test("Supports Any vs strict ProductVariant in recipes, pantry deduction, shopping deficit, and nutrition")
    func productVariantsInRecipesPantryShoppingAndNutrition() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = calendar.date(from: DateComponents(year: 2025, month: 12, day: 20, hour: 12))!
        let soon = calendar.date(byAdding: .day, value: 1, to: today)!
        let later = calendar.date(byAdding: .day, value: 5, to: today)!

        let milk = Product(
            householdID: householdID,
            name: "Молоко коровье",
            category: .dairy,
            baseUnit: .milliliter,
            caloriesPer100: 60,
            proteinPer100: 3.0,
            fatPer100: 3.2,
            carbsPer100: 4.7
        )
        let milk15 = ProductVariant(
            householdID: householdID,
            productID: milk.id,
            name: "1.5%",
            caloriesPer100: 45,
            proteinPer100: 3.0,
            fatPer100: 1.5,
            carbsPer100: 4.8,
            isDefaultChoice: true
        )
        let milk25 = ProductVariant(
            householdID: householdID,
            productID: milk.id,
            name: "2.5%",
            caloriesPer100: 54,
            proteinPer100: 2.9,
            fatPer100: 2.5,
            carbsPer100: 4.8
        )
        let milk32 = ProductVariant(
            householdID: householdID,
            productID: milk.id,
            name: "3.2%",
            caloriesPer100: 60,
            proteinPer100: 3.0,
            fatPer100: 3.2,
            carbsPer100: 4.7
        )
        let productsByID = [milk.id: milk]
        let variantsByID = [milk15.id: milk15, milk25.id: milk25, milk32.id: milk32]

        // В холодильнике: 3.2% (истекает раньше, 200 мл) и 1.5% (истекает позже, 500 мл). Молока 2.5% нет!
        let fridge = [
            FridgeItem(householdID: householdID, productID: milk.id, variantID: milk32.id, quantityInBaseUnit: 200, expiresAt: soon),
            FridgeItem(householdID: householdID, productID: milk.id, variantID: milk15.id, quantityInBaseUnit: 500, expiresAt: later)
        ]

        let anyMilkRecipe = Recipe(
            householdID: householdID,
            title: "Каша на любом молоке",
            category: .breadBaking,
            baseServings: 1,
            ingredients: [RecipeIngredient(productID: milk.id, variantID: nil, quantity: 300, unit: .milliliter)]
        )
        let strictMilkRecipe = Recipe(
            householdID: householdID,
            title: "Кофе на 2.5%",
            category: .drinks,
            baseServings: 1,
            ingredients: [RecipeIngredient(productID: milk.id, variantID: milk25.id, quantity: 200, unit: .milliliter)]
        )

        // 1. «Любое» молоко покрывается суммой (200 + 500 = 700 мл), а строгое 2.5% даёт missing
        let anyEstimate = CostAndDeductionEngine.estimateRecipeCost(recipe: anyMilkRecipe, servings: 1, productsByID: productsByID, fridgeItems: fridge, variantsByID: variantsByID)
        let strictEstimate = CostAndDeductionEngine.estimateRecipeCost(recipe: strictMilkRecipe, servings: 1, productsByID: productsByID, fridgeItems: fridge, variantsByID: variantsByID)
        #expect(anyEstimate.availability == .readyToCook)
        #expect(strictEstimate.availability == .missingIngredients(count: 1))

        // 2. Списание «Любое» тратит сначала 3.2% (ближайший срок годности: 200 мл), потом 100 мл из 1.5%
        let deducted = CostAndDeductionEngine.deductIngredients(dishes: [(recipe: anyMilkRecipe, servings: 1)], productsByID: productsByID, fridgeItems: fridge)
        let deductedByVariant = Dictionary(uniqueKeysWithValues: deducted.map { ($0.variantID, $0.quantityInBaseUnit) })
        #expect(deductedByVariant[milk32.id] == 0)
        #expect(deductedByVariant[milk15.id] == 400)

        // 3. Покупки: строгое 2.5% образует дефицит «Молоко коровье (2.5%)», даже если дома есть 700 мл другого молока
        let slotStrict = MealSlot(householdID: householdID, date: soon, mealType: .breakfast, recipeID: strictMilkRecipe.id, servings: 1, status: .planned)
        let slotAny = MealSlot(householdID: householdID, date: soon, mealType: .lunch, recipeID: anyMilkRecipe.id, servings: 1, status: .planned)
        let shopping = ShoppingListCalculator.calculate(
            mealSlots: [slotStrict, slotAny],
            recipesByID: [strictMilkRecipe.id: strictMilkRecipe, anyMilkRecipe.id: anyMilkRecipe],
            productsByID: productsByID,
            fridgeItems: fridge,
            preparedDishes: [],
            manualItems: [],
            variantsByID: variantsByID
        )
        #expect(shopping.requirements.count == 1)
        #expect(shopping.requirements[0].variant?.id == milk25.id)
        #expect(shopping.requirements[0].displayName == "Молоко коровье (2.5%)")
        #expect(shopping.requirements[0].deficitInBaseUnit == 200)

        // 4. КБЖУ: строгий 2.5% -> 54 ккал/100мл (108 ккал); «Любое» -> ⭐ isDefaultChoice (1.5%, 45 ккал/100мл -> 135 ккал)
        let strictNutrition = NutritionEngine.estimateRecipeNutrition(recipe: strictMilkRecipe, productsByID: productsByID, variantsByID: variantsByID)
        let anyNutrition = NutritionEngine.estimateRecipeNutrition(recipe: anyMilkRecipe, productsByID: productsByID, variantsByID: variantsByID)
        #expect(abs(strictNutrition.perServing.calories - 108) < 0.01)
        #expect(abs(anyNutrition.perServing.calories - 135) < 0.01)

        // 5. Хронологическое бронирование разделяет строгий вариант и «Любое»
        let chrono = CostAndDeductionEngine.evaluateChronologicalAvailability(
            slots: [slotStrict, slotAny],
            recipesByID: [strictMilkRecipe.id: strictMilkRecipe, anyMilkRecipe.id: anyMilkRecipe],
            productsByID: productsByID,
            fridgeItems: fridge,
            from: today,
            calendar: calendar
        )
        #expect(chrono[slotStrict.id] == .missingIngredients(count: 1))
        #expect(chrono[slotAny.id] == .readyToCook)
    }

    // MARK: - StorePriceEngine (TC-A37)

    @Test("Resolves 3-tier price priority and summarizes cheapest store without mixing variants")
    func storePriceResolutionAndCheapestSummary() {
        let hitStore = Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000007")!, slug: "hit", name: "Хит!", chain: "Хит!")
        let edostavka = Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000001")!, slug: "edostavka", name: "Едоставка (Евроопт)", chain: "Евроопт")
        let greenStore = Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000002")!, slug: "green", name: "Green", chain: "Green")
        let stores = [greenStore, edostavka, hitStore]

        let milk = Product(householdID: householdID, name: "Молоко коровье", category: .dairy, baseUnit: .milliliter)
        let milk15 = ProductVariant(householdID: householdID, productID: milk.id, name: "1.5%", isDefaultChoice: true)
        let milkLF = ProductVariant(householdID: householdID, productID: milk.id, name: "Безлактозное")
        let variantsByID = [milk15.id: milk15, milkLF.id: milkLF]

        let storePrices = [
            StoreProductPrice(storeID: hitStore.id, productID: milk.id, variantID: milk15.id, pricePerBaseUnit: 0.0020),
            StoreProductPrice(storeID: edostavka.id, productID: milk.id, variantID: milk15.id, pricePerBaseUnit: 0.0022),
            StoreProductPrice(storeID: greenStore.id, productID: milk.id, variantID: milk15.id, pricePerBaseUnit: 0.0024),
            StoreProductPrice(storeID: edostavka.id, productID: milk.id, variantID: milkLF.id, pricePerBaseUnit: 0.0045),
            StoreProductPrice(storeID: greenStore.id, productID: milk.id, variantID: milkLF.id, pricePerBaseUnit: 0.0049)
        ]

        // 1. Без личной цены и без выбранного магазина -> средняя по всем (для variantID == nil берёт ⭐ привычный 1.5%)
        let avgPrice = StorePriceEngine.resolveUnitPrice(
            productID: milk.id,
            variantID: nil,
            fridgeItems: [],
            variantsByID: variantsByID,
            storePrices: storePrices,
            preferredStoreID: nil
        )
        #expect(avgPrice != nil)
        #expect(abs(avgPrice! - 0.0022) < 0.00001)

        // 2. С выбранным магазином Green -> берёт цену Green (0.0024)
        let preferredPrice = StorePriceEngine.resolveUnitPrice(
            productID: milk.id,
            variantID: milk15.id,
            fridgeItems: [],
            variantsByID: variantsByID,
            storePrices: storePrices,
            preferredStoreID: greenStore.id
        )
        #expect(preferredPrice != nil)
        #expect(abs(preferredPrice! - 0.0024) < 0.00001)

        // 3. Цена выбранного магазина строго изолирована и не перекрывается storeless FridgeItem.lastPricePerBaseUnit
        let fridgeWithPersonal = [
            FridgeItem(householdID: householdID, productID: milk.id, variantID: milk15.id, quantityInBaseUnit: 500, lastPricePerBaseUnit: 0.0019)
        ]
        let personalPrice = StorePriceEngine.resolveUnitPrice(
            productID: milk.id,
            variantID: milk15.id,
            fridgeItems: fridgeWithPersonal,
            variantsByID: variantsByID,
            storePrices: storePrices,
            preferredStoreID: greenStore.id
        )
        #expect(personalPrice != nil)
        #expect(abs(personalPrice! - 0.0024) < 0.00001)

        // 4. Сводка строго по 1.5% не смешивается с Безлактозным и выделяет самый дешёвый магазин (Хит!)
        let summary15 = StorePriceEngine.summarizePrices(
            forProductID: milk.id,
            variantID: milk15.id,
            stores: stores,
            storePrices: storePrices,
            preferredStoreID: greenStore.id
        )
        #expect(summary15.entries.count == 3)
        #expect(summary15.cheapestStoreID == hitStore.id)
        #expect(summary15.entries[0].isCheapest == true)
        #expect(summary15.entries[1].isCheapest == false)
        #expect(summary15.entries[2].isPreferred == true)
        #expect(abs(summary15.averagePricePerBaseUnit! - 0.0022) < 0.00001)

        let summaryLF = StorePriceEngine.summarizePrices(
            forProductID: milk.id,
            variantID: milkLF.id,
            stores: stores,
            storePrices: storePrices,
            preferredStoreID: greenStore.id
        )
        #expect(summaryLF.entries.count == 2)
        #expect(summaryLF.cheapestStoreID == edostavka.id)
        #expect(abs(summaryLF.averagePricePerBaseUnit! - 0.0047) < 0.00001)

        // 5. Интеграция с CostAndDeductionEngine и ShoppingListCalculator
        let recipe = Recipe(
            householdID: householdID,
            title: "Какао",
            category: .drinks,
            baseServings: 1,
            ingredients: [RecipeIngredient(productID: milk.id, variantID: milkLF.id, quantity: 500, unit: .milliliter)]
        )
        let estimate = CostAndDeductionEngine.estimateRecipeCost(
            recipe: recipe,
            servings: 1,
            productsByID: [milk.id: milk],
            fridgeItems: [],
            variantsByID: variantsByID,
            storePrices: storePrices,
            preferredStoreID: edostavka.id
        )
        #expect(estimate.totalCost != nil)
        #expect(abs(estimate.totalCost! - 2.25) < 0.01)

        let slot = MealSlot(householdID: householdID, date: Date(), mealType: .breakfast, recipeID: recipe.id, servings: 1, status: .planned)
        let shopping = ShoppingListCalculator.calculate(
            mealSlots: [slot],
            recipesByID: [recipe.id: recipe],
            productsByID: [milk.id: milk],
            fridgeItems: [],
            preparedDishes: [],
            manualItems: [],
            variantsByID: variantsByID,
            storePrices: storePrices,
            preferredStoreID: edostavka.id
        )
        #expect(shopping.requirements.count == 1)
        #expect(abs((shopping.estimatedTotalCost ?? 0) - 2.25) < 0.01)
    }

    // MARK: - ReceiptTextParser (TC-A39)

    @Test("Parses Belarus receipt lines, detects store, matches variants, learns aliases, and builds commit plan")
    func receiptTextParserMatchesStoresProductsVariantsAndAliases() {
        let santaStore = Store(
            id: UUID(uuidString: "50000000-0000-4000-8000-000000000006")!,
            slug: "santa",
            name: "Санта",
            chain: "Санта"
        )
        let greenStore = Store(
            id: UUID(uuidString: "50000000-0000-4000-8000-000000000002")!,
            slug: "green",
            name: "Green",
            chain: "Green"
        )
        let milk = Product(householdID: householdID, name: "Молоко коровье", category: .dairy, baseUnit: .milliliter)
        let milk25 = ProductVariant(householdID: householdID, productID: milk.id, name: "2.5%")
        let apple = Product(householdID: householdID, name: "Яблоко", category: .fruits, baseUnit: .gram)

        let rawReceipt = """
        ООО «САНТА РИТЕЙЛ»
        г. Минск, ул. Притыцкого 15
        Дата: 26.12.2026
        --------------------------------
        МОЛОКО САВУШКИН 2,5% 900МЛ
        2 x 2.15 = 4.30
        ЯБЛ. ГОЛДЕН ВЕС.
        0.750 кг x 3.80 = 2.85
        --------------------------------
        ИТОГО К ОПЛАТЕ: 7.15
        СПАСИБО ЗА ПОКУПКУ!
        """

        let draft = ReceiptTextParser.parse(
            rawReceipt,
            products: [milk, apple],
            variants: [milk25],
            stores: [santaStore, greenStore]
        )

        #expect(draft.detectedStoreID == santaStore.id)
        #expect(draft.detectedTotal == 7.15)
        #expect(draft.detectedDate != nil)
        #expect(draft.items.count == 2)

        let milkItem = draft.items[0]
        #expect(milkItem.matchedProductID == milk.id)
        #expect(milkItem.matchedVariantID == milk25.id)
        #expect(abs(milkItem.quantityInBaseUnit - 1800) < 0.01)
        #expect(abs(milkItem.totalPrice - 4.30) < 0.01)

        let appleItem = draft.items[1]
        #expect(appleItem.matchedProductID == apple.id)
        #expect(abs(appleItem.quantityInBaseUnit - 750) < 0.01)
        #expect(abs(appleItem.totalPrice - 2.85) < 0.01)

        let plan = ReceiptTextParser.buildCommitPlan(
            householdID: householdID,
            storeID: draft.detectedStoreID,
            receiptDate: draft.detectedDate ?? Date(),
            items: draft.items,
            productsByID: [milk.id: milk, apple.id: apple],
            variantsByID: [milk25.id: milk25],
            existingFridgeItems: []
        )

        #expect(plan.updatedFridgeItems.count == 2)
        #expect(plan.purchaseRecords.count == 2)
        #expect(plan.storePrices.count == 2)
        #expect(plan.storePrices.allSatisfy { $0.source == .receipt && $0.householdID == householdID && $0.storeID == santaStore.id })
        #expect(plan.updatedVariants.count == 1)
        #expect(!plan.updatedVariants[0].aliases.isEmpty)

        // Повторное распознавание с обученным алиасом -> 100% автоузнавание
        let reparsed = ReceiptTextParser.parse(
            "МОЛОКО САВУШКИН 2,5% 900МЛ 2.15",
            products: [milk, apple],
            variants: plan.updatedVariants,
            stores: [santaStore]
        )
        #expect(reparsed.items.count == 1)
        #expect(reparsed.items[0].matchedProductID == milk.id)
        #expect(reparsed.items[0].matchedVariantID == milk25.id)
        #expect(reparsed.items[0].confidence == 1.0)

        // Автоопределение новых торговых сетей (Копеечка, Грошык, Светофор, 7 пятниц)
        let extraStores = [
            Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000009")!, slug: "kopeechka", name: "Копеечка", chain: "Доброном"),
            Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000010")!, slug: "groshyk", name: "Грошык", chain: "Евроторг"),
            Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000011")!, slug: "svetofor", name: "Светофор", chain: "Светофор"),
            Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000012")!, slug: "seven_fridays", name: "7 пятниц", chain: "7 пятниц"),
            Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000008")!, slug: "evroopt", name: "Евроопт", chain: "Евроопт"),
            Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000014")!, slug: "dobronom", name: "Доброном", chain: "Доброном")
        ]
        #expect(ReceiptTextParser.detectStore(from: "ЗАО «Доброном»\nМагазин «Копеечка»", stores: extraStores)?.slug == "kopeechka")
        #expect(ReceiptTextParser.detectStore(from: "ООО «Евроторг»\nДискаунтер Грошык", stores: extraStores)?.slug == "groshyk")
        #expect(ReceiptTextParser.detectStore(from: "Магазин Светофор\nг. Минск", stores: extraStores)?.slug == "svetofor")
        #expect(ReceiptTextParser.detectStore(from: "ООО «ЮниСтор Групп»\n7 пятниц", stores: extraStores)?.slug == "seven_fridays")
    }

    // MARK: - Sharing (CLNR-31)

    @Test("Formats recipe text scaled by servings with variant/timer and round-trips through RecipeTextParser")
    func shareFormatterRecipeRoundTrip() {
        let milk = Product(
            householdID: householdID,
            name: "Молоко коровье",
            nameEn: "Cow's milk",
            category: .dairy,
            baseUnit: .milliliter,
            caloriesPer100: 54,
            proteinPer100: 2.9,
            fatPer100: 2.5,
            carbsPer100: 4.8
        )
        let apple = Product(
            householdID: householdID,
            name: "Яблоко",
            nameEn: "Apple",
            category: .fruits,
            baseUnit: .gram,
            caloriesPer100: 52,
            proteinPer100: 0.3,
            fatPer100: 0.2,
            carbsPer100: 13.8
        )
        let milk25 = ProductVariant(householdID: householdID, productID: milk.id, name: "2.5%")
        let recipe = Recipe(
            householdID: householdID,
            title: "Яблочный коктейль",
            descriptionText: "Быстрый перекус",
            category: .drinks,
            difficulty: .easy,
            prepTimeMinutes: 10,
            baseServings: 2,
            ingredients: [
                RecipeIngredient(productID: milk.id, variantID: milk25.id, quantity: 200, unit: .milliliter, sortOrder: 0),
                RecipeIngredient(productID: apple.id, quantity: 150, unit: .gram, sortOrder: 1)
            ],
            steps: [
                RecipeStep(order: 1, kind: .text, text: "Нарезать яблоки"),
                RecipeStep(order: 2, kind: .timer, text: "", timerSeconds: 180),
                RecipeStep(order: 3, kind: .text, text: "Взбить с молоком")
            ]
        )
        let productsByID = [milk.id: milk, apple.id: apple]
        let variantsByID = [milk25.id: milk25]
        let nutrition = NutritionEngine.estimateRecipeNutrition(recipe: recipe, servings: 4, productsByID: productsByID)

        let text = ShareFormatter.formatRecipeText(
            recipe: recipe,
            servings: 4,
            productsByID: productsByID,
            variantsByID: variantsByID,
            nutrition: nutrition
        )

        #expect(text.contains("Яблочный коктейль"))
        #expect(text.contains("Порций: 4"))
        #expect(text.contains("Молоко коровье (2.5%) — 400 мл"))
        #expect(text.contains("Яблоко — 300 г"))
        #expect(text.contains("⏱ 3 мин"))
        #expect(text.contains("КБЖУ на 1 порцию:"))

        let parsed = RecipeTextParser.parse(text, products: [milk, apple])
        #expect(parsed.title == "Яблочный коктейль")
        #expect(parsed.ingredients.count == 2)
        #expect(parsed.ingredients.contains(where: { $0.matchedProductID == milk.id }))
        #expect(parsed.ingredients.contains(where: { $0.matchedProductID == apple.id }))
        #expect(parsed.steps.count >= 2)
    }

    @Test("Builds grouped shopping share payload excluding checked items and toggles prices cleanly")
    func shareFormatterShoppingGroupingAndPrices() {
        let milk = Product(householdID: householdID, name: "Молоко коровье", category: .dairy, baseUnit: .milliliter, iconName: "cow_milk")
        let tomato = Product(householdID: householdID, name: "Помидор", category: .vegetables, baseUnit: .gram, iconName: "tomato")
        let salt = Product(householdID: householdID, name: "Соль", category: .spices, baseUnit: .gram, iconName: "table_salt", isDefaultToTaste: true)
        let milk25 = ProductVariant(householdID: householdID, productID: milk.id, name: "2.5%")

        let reqMilk = ShoppingRequirement(product: milk, variant: milk25, neededInBaseUnit: 1000, availableInBaseUnit: 0, deficitInBaseUnit: 1000, estimatedTotalPrice: 2.35)
        let reqTomato = ShoppingRequirement(product: tomato, neededInBaseUnit: 500, availableInBaseUnit: 0, deficitInBaseUnit: 500, estimatedTotalPrice: 3.50)

        let manualChecked = ShoppingListItem(householdID: householdID, customName: "Купленный хлеб", isManual: true, isPurchased: true)
        let manualActive = ShoppingListItem(householdID: householdID, customName: "Салфетки", isManual: true, isPurchased: false)

        let payload = ShareFormatter.buildShoppingSharePayload(
            requirements: [reqMilk, reqTomato],
            manualItems: [manualChecked, manualActive],
            tasteReminders: [TasteReminder(product: salt, unit: .toTaste)],
            checkedRequirementIDs: [reqTomato.id],
            productsByID: [milk.id: milk, tomato.id: tomato, salt.id: salt],
            manualEstimatedPrices: [:],
            storeName: "Санта"
        )

        #expect(payload.storeName == "Санта")
        #expect(payload.itemCount == 2)
        #expect(payload.groups.map(\.category) == [.dairy, .other])
        #expect(payload.totalEstimatedCost == nil)
        #expect(payload.groups.first?.items.first?.estimatedCost == 2.35)
        #expect(payload.tasteReminders.count == 1)

        let allPricedPayload = ShareFormatter.buildShoppingSharePayload(
            requirements: [reqMilk, reqTomato],
            manualItems: [manualChecked],
            tasteReminders: [],
            checkedRequirementIDs: [reqTomato.id],
            productsByID: [milk.id: milk, tomato.id: tomato],
            manualEstimatedPrices: [:],
            storeName: "Санта"
        )
        #expect(allPricedPayload.totalEstimatedCost == 2.35)

        let noPrices = ShareFormatter.formatShoppingText(payload: payload, includePrices: false, currencySymbol: "BYN")
        #expect(noPrices.contains("Список покупок (Санта)"))
        #expect(noPrices.contains("☐ Молоко коровье (2.5%) — 1 л"))
        #expect(noPrices.contains("☐ Салфетки"))
        #expect(!noPrices.contains("Помидор"))
        #expect(!noPrices.contains("Купленный хлеб"))
        #expect(!noPrices.contains("2.35"))
        #expect(noPrices.contains("Проверить дома (по вкусу):"))
        #expect(noPrices.contains("• Соль"))

        let withPrices = ShareFormatter.formatShoppingText(payload: payload, includePrices: true, currencySymbol: "BYN")
        #expect(withPrices.contains("2.35 BYN"))
    }

    @Test("Converts tbsp/tsp to grams/ml across UnitConverter, NutritionEngine, CostAndDeductionEngine, ShoppingListCalculator, and ShareFormatter")
    func spoonUnitsEndToEnd() {
        #expect(MeasurementUnit.tablespoon.isExact)
        #expect(MeasurementUnit.teaspoon.isExact)
        #expect(MeasurementUnit.tablespoon.isSpoon)
        #expect(MeasurementUnit.teaspoon.isSpoon)
        #expect(!MeasurementUnit.pinch.isExact)
        #expect(!MeasurementUnit.toTaste.isExact)

        #expect(UnitConverter.toBaseUnit(quantity: 2, from: .tablespoon, expectedBaseUnit: .gram) == 30)
        #expect(UnitConverter.toBaseUnit(quantity: 1.5, from: .tablespoon, expectedBaseUnit: .milliliter) == 22.5)
        #expect(UnitConverter.toBaseUnit(quantity: 3, from: .teaspoon, expectedBaseUnit: .gram) == 15)
        #expect(UnitConverter.toBaseUnit(quantity: 2, from: .teaspoon, expectedBaseUnit: .milliliter) == 10)
        #expect(UnitConverter.toBaseUnit(quantity: 1, from: .tablespoon, expectedBaseUnit: .piece) == nil)
        #expect(UnitConverter.toBaseUnit(quantity: 1, from: .teaspoon, expectedBaseUnit: .piece) == nil)

        #expect(UnitConverter.fromBaseUnit(quantity: 30, baseUnit: .gram, to: .tablespoon) == 2)
        #expect(UnitConverter.fromBaseUnit(quantity: 15, baseUnit: .milliliter, to: .teaspoon) == 3)
        #expect(UnitConverter.fromBaseUnit(quantity: 15, baseUnit: .piece, to: .tablespoon) == nil)

        #expect(UnitConverter.formatNumber(22.5) == "22.5")
        #expect(UnitConverter.formatNumber(105.5) == "105.5")
        #expect(UnitConverter.formatIngredientQuantity(quantity: 1.5, unit: .tablespoon, baseUnit: .gram) == "1.5 ст. л. (22.5 г)")
        #expect(UnitConverter.formatIngredientQuantity(quantity: 2, unit: .teaspoon, baseUnit: .milliliter) == "2 ч. л. (10 мл)")
        #expect(UnitConverter.formatIngredientQuantity(quantity: 1, unit: .pinch, baseUnit: .gram) == "щеп.")

        let oil = Product(
            householdID: householdID,
            name: "Масло подсолнечное",
            category: .grocery,
            baseUnit: .milliliter,
            caloriesPer100: 900,
            proteinPer100: 0,
            fatPer100: 100,
            carbsPer100: 0
        )
        let sugar = Product(
            householdID: householdID,
            name: "Сахар",
            category: .grocery,
            baseUnit: .gram,
            caloriesPer100: 400,
            proteinPer100: 0,
            fatPer100: 0,
            carbsPer100: 100
        )
        let recipe = Recipe(
            householdID: householdID,
            title: "Заправка",
            category: .sidesSauces,
            baseServings: 2,
            ingredients: [
                RecipeIngredient(productID: oil.id, quantity: 2, unit: .tablespoon, sortOrder: 0), // 30 мл
                RecipeIngredient(productID: sugar.id, quantity: 3, unit: .teaspoon, sortOrder: 1)  // 15 г
            ]
        )
        let productsByID = [oil.id: oil, sugar.id: sugar]

        // 1. КБЖУ: масло 30 мл = 270 ккал, сахар 15 г = 60 ккал -> всего 330, на 1 порцию 165
        let nutrition = NutritionEngine.estimateRecipeNutrition(recipe: recipe, servings: 2, productsByID: productsByID)
        #expect(nutrition.hasData)
        #expect(!nutrition.hasMissingNutrition)
        #expect(abs(nutrition.total.calories - 330) < 0.01)
        #expect(abs(nutrition.perServing.calories - 165) < 0.01)

        let scaledNutrition = NutritionEngine.estimateRecipeNutrition(recipe: recipe, servings: 4, productsByID: productsByID)
        #expect(abs(scaledNutrition.total.calories - 660) < 0.01)
        #expect(abs(scaledNutrition.perServing.calories - 165) < 0.01)

        // 2. Себестоимость и списание из запасов
        let fridge = [
            FridgeItem(householdID: householdID, productID: oil.id, quantityInBaseUnit: 100, lastPricePerBaseUnit: 0.01), // 10 BYN/л
            FridgeItem(householdID: householdID, productID: sugar.id, quantityInBaseUnit: 50, lastPricePerBaseUnit: 0.02) // 20 BYN/кг
        ]
        let cost = CostAndDeductionEngine.estimateRecipeCost(
            recipe: recipe,
            servings: 2,
            productsByID: productsByID,
            fridgeItems: fridge
        )
        #expect(cost.availability == .readyToCook)
        #expect(abs((cost.totalCost ?? 0) - 0.6) < 0.001)

        let cooked = CostAndDeductionEngine.cookBatch(
            recipe: recipe,
            cookedServings: 2,
            productsByID: productsByID,
            fridgeItems: fridge
        )
        let oilLeft = cooked.updatedFridgeItems.first { $0.productID == oil.id }?.quantityInBaseUnit
        let sugarLeft = cooked.updatedFridgeItems.first { $0.productID == sugar.id }?.quantityInBaseUnit
        #expect(oilLeft == 70)
        #expect(sugarLeft == 35)

        // 3. Список покупок: точный дефицит в г/мл, не в tasteReminders
        let slot = MealSlot(householdID: householdID, date: Date(), mealType: .lunch, recipeID: recipe.id, servings: 4) // нужно 60 мл и 30 г
        let partialFridge = [
            FridgeItem(householdID: householdID, productID: oil.id, quantityInBaseUnit: 20)
        ]
        let shopping = ShoppingListCalculator.calculate(
            mealSlots: [slot],
            recipesByID: [recipe.id: recipe],
            productsByID: productsByID,
            fridgeItems: partialFridge,
            preparedDishes: [],
            manualItems: []
        )
        #expect(shopping.tasteReminders.isEmpty)
        #expect(shopping.requirements.count == 2)
        #expect(shopping.requirements.first { $0.product.id == oil.id }?.deficitInBaseUnit == 40)
        #expect(shopping.requirements.first { $0.product.id == sugar.id }?.deficitInBaseUnit == 30)

        // 4. Шаринг текста рецепта с масштабированием по порциям
        let text = ShareFormatter.formatRecipeText(
            recipe: recipe,
            servings: 4,
            productsByID: productsByID,
            nutrition: scaledNutrition
        )
        #expect(text.contains("Масло подсолнечное — 4 ст. л."))
        #expect(text.contains("Сахар — 6 ч. л."))
    }

    @Test("Converts piece to grams via gramsPerPiece across RecipeTextParser, UnitConverter, NutritionEngine, CostAndDeductionEngine, and ShoppingListCalculator")
    func pieceToGramConversionEndToEnd() {
        let potato = Product(
            householdID: householdID,
            name: "Картофель",
            nameEn: "Potato",
            category: .vegetables,
            baseUnit: .gram,
            caloriesPer100: 77,
            proteinPer100: 2,
            fatPer100: 0.4,
            carbsPer100: 16.3,
            gramsPerPiece: 150
        )
        let garlic = Product(
            householdID: householdID,
            name: "Чеснок",
            nameEn: "Garlic",
            category: .vegetables,
            baseUnit: .gram,
            caloriesPer100: 149,
            proteinPer100: 6.5,
            fatPer100: 0.5,
            carbsPer100: 29.9,
            gramsPerPiece: 5
        )
        let catalog = [potato, garlic]

        // 1. Парсер сохраняет штуки и зубчики как `.piece`
        let draft = RecipeTextParser.parse(
            """
            Печёный картофель
            Ингредиенты:
            - Картофель — 5 шт
            - 2 зубчика чеснока
            Приготовление:
            1. Запечь до готовности.
            """,
            products: catalog
        )
        #expect(draft.ingredients.count == 2)
        let parsedPotato = draft.ingredients.first { $0.matchedProductID == potato.id }
        let parsedGarlic = draft.ingredients.first { $0.matchedProductID == garlic.id }
        #expect(parsedPotato?.unit == .piece)
        #expect(parsedPotato?.quantity == 5)
        #expect(parsedGarlic?.unit == .piece)
        #expect(parsedGarlic?.quantity == 2)

        // 2. UnitConverter + форматирование
        #expect(UnitConverter.toBaseUnit(quantity: 5, from: .piece, expectedBaseUnit: .gram, gramsPerPiece: 150) == 750)
        #expect(UnitConverter.fromBaseUnit(quantity: 750, baseUnit: .gram, to: .piece, gramsPerPiece: 150) == 5)
        #expect(UnitConverter.toBaseUnit(quantity: 5, from: .piece, expectedBaseUnit: .gram, gramsPerPiece: nil) == nil)
        #expect(UnitConverter.formatIngredientQuantity(quantity: 5, unit: .piece, baseUnit: .gram, gramsPerPiece: 150) == "5 шт (750 г)")
        #expect(UnitConverter.formatIngredientQuantity(quantity: 5, unit: .piece, baseUnit: .gram, gramsPerPiece: nil) == "5 шт")

        // 3. КБЖУ, стоимость, списание и покупки
        let recipe = Recipe(
            householdID: householdID,
            title: "Печёный картофель",
            category: .sidesSauces,
            baseServings: 3,
            ingredients: [
                RecipeIngredient(productID: potato.id, quantity: 5, unit: .piece, sortOrder: 0), // 750 г
                RecipeIngredient(productID: garlic.id, quantity: 2, unit: .piece, sortOrder: 1)  // 10 г
            ]
        )
        let productsByID = [potato.id: potato, garlic.id: garlic]

        let nutrition = NutritionEngine.estimateRecipeNutrition(recipe: recipe, servings: 3, productsByID: productsByID)
        #expect(nutrition.hasData)
        #expect(!nutrition.hasMissingNutrition)
        // 750 * 0.77 + 10 * 1.49 = 577.5 + 14.9 = 592.4
        #expect(abs(nutrition.total.calories - 592.4) < 0.1)

        let fridge = [
            FridgeItem(householdID: householdID, productID: potato.id, quantityInBaseUnit: 1000, lastPricePerBaseUnit: 0.002),
            FridgeItem(householdID: householdID, productID: garlic.id, quantityInBaseUnit: 50, lastPricePerBaseUnit: 0.01)
        ]
        let cost = CostAndDeductionEngine.estimateRecipeCost(
            recipe: recipe,
            servings: 3,
            productsByID: productsByID,
            fridgeItems: fridge
        )
        #expect(cost.availability == .readyToCook)
        #expect(abs((cost.totalCost ?? 0) - 1.6) < 0.001)

        let cooked = CostAndDeductionEngine.cookBatch(
            recipe: recipe,
            cookedServings: 3,
            productsByID: productsByID,
            fridgeItems: fridge
        )
        #expect(cooked.updatedFridgeItems.first { $0.productID == potato.id }?.quantityInBaseUnit == 250)
        #expect(cooked.updatedFridgeItems.first { $0.productID == garlic.id }?.quantityInBaseUnit == 40)

        let slot = MealSlot(householdID: householdID, date: Date(), mealType: .dinner, recipeID: recipe.id, servings: 3)
        let partialFridge = [FridgeItem(householdID: householdID, productID: potato.id, quantityInBaseUnit: 300)]
        let shopping = ShoppingListCalculator.calculate(
            mealSlots: [slot],
            recipesByID: [recipe.id: recipe],
            productsByID: productsByID,
            fridgeItems: partialFridge,
            preparedDishes: [],
            manualItems: []
        )
        #expect(shopping.tasteReminders.isEmpty)
        #expect(shopping.requirements.first { $0.product.id == potato.id }?.deficitInBaseUnit == 450)
        #expect(shopping.requirements.first { $0.product.id == garlic.id }?.deficitInBaseUnit == 10)
    }

    @Test("Separates package units (can/pack/bunch) from inner pieces for sprats, pickles, sausages, and herbs")
    func packageUnitsVsInnerPiecesEndToEnd() {
        let sprats = Product(
            householdID: householdID,
            name: "Шпроты",
            nameEn: "Sprats",
            category: .fish,
            baseUnit: .gram,
            defaultDisplayUnit: .can,
            caloriesPer100: 363,
            proteinPer100: 17.4,
            fatPer100: 32.4,
            carbsPer100: 0.4,
            gramsPerPiece: 12,
            gramsPerPackage: 160,
            packageUnit: .can
        )
        let pickles = Product(
            householdID: householdID,
            name: "Огурцы маринованные",
            nameEn: "Pickled cucumbers",
            category: .canned,
            baseUnit: .gram,
            defaultDisplayUnit: .can,
            caloriesPer100: 16,
            proteinPer100: 0.8,
            fatPer100: 0.1,
            carbsPer100: 2.5,
            gramsPerPiece: 45,
            gramsPerPackage: 500,
            packageUnit: .can
        )
        let sausages = Product(
            householdID: householdID,
            name: "Сосиски",
            nameEn: "Sausages",
            category: .meat,
            baseUnit: .gram,
            defaultDisplayUnit: .pack,
            caloriesPer100: 257,
            proteinPer100: 11,
            fatPer100: 23,
            carbsPer100: 1.5,
            gramsPerPiece: 50,
            gramsPerPackage: 450,
            packageUnit: .pack
        )
        let dill = Product(
            householdID: householdID,
            name: "Укроп",
            nameEn: "Dill",
            category: .greens,
            baseUnit: .gram,
            defaultDisplayUnit: .bunch,
            caloriesPer100: 40,
            proteinPer100: 2.5,
            fatPer100: 0.5,
            carbsPer100: 6.3,
            gramsPerPiece: 5,
            gramsPerPackage: 30,
            packageUnit: .bunch
        )
        let catalog = [sprats, pickles, sausages, dill]
        let productsByID = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })

        // 1. Форматирование и конвертация
        #expect(UnitConverter.formatIngredientQuantity(quantity: 9, unit: .piece, baseUnit: .gram, gramsPerPiece: 12, gramsPerPackage: 160) == "9 шт (108 г)")
        #expect(UnitConverter.formatIngredientQuantity(quantity: 1, unit: .can, baseUnit: .gram, gramsPerPiece: 12, gramsPerPackage: 160) == "1 бан. (160 г)")
        #expect(UnitConverter.formatIngredientQuantity(quantity: 3, unit: .piece, baseUnit: .gram, gramsPerPiece: 45, gramsPerPackage: 500) == "3 шт (135 г)")
        #expect(UnitConverter.formatIngredientQuantity(quantity: 1, unit: .bunch, baseUnit: .gram, gramsPerPiece: 5, gramsPerPackage: 30) == "1 пуч. (30 г)")
        #expect(UnitConverter.formatIngredientQuantity(quantity: 3, unit: .piece, baseUnit: .gram, gramsPerPiece: 5, gramsPerPackage: 30) == "3 шт (15 г)")
        #expect(UnitConverter.formatIngredientQuantity(quantity: 2, unit: .piece, baseUnit: .gram, gramsPerPiece: 50, gramsPerPackage: 450) == "2 шт (100 г)")
        #expect(UnitConverter.formatIngredientQuantity(quantity: 1, unit: .pack, baseUnit: .gram, gramsPerPiece: 50, gramsPerPackage: 450) == "1 уп. (450 г)")

        // 2. Парсер различает «шт» / «веточки» и «банка» / «пучок» / «уп.»
        let draft = RecipeTextParser.parse(
            """
            Бутерброды со шпротами
            Ингредиенты:
            - Шпроты — 9 шт
            - Огурцы маринованные — 3 шт
            - Укроп — 3 веточки
            - Сосиски — 1 уп.
            Приготовление:
            1. Подать на стол.
            """,
            products: catalog
        )
        #expect(draft.ingredients.count == 4)
        #expect(draft.ingredients.first { $0.matchedProductID == sprats.id }?.unit == .piece)
        #expect(draft.ingredients.first { $0.matchedProductID == sprats.id }?.quantity == 9)
        #expect(draft.ingredients.first { $0.matchedProductID == pickles.id }?.unit == .piece)
        #expect(draft.ingredients.first { $0.matchedProductID == dill.id }?.unit == .piece)
        #expect(draft.ingredients.first { $0.matchedProductID == dill.id }?.quantity == 3)
        #expect(draft.ingredients.first { $0.matchedProductID == sausages.id }?.unit == .pack)

        let draftPkg = RecipeTextParser.parse(
            """
            Салат
            Ингредиенты:
            - Шпроты — 1 банка
            - Укроп — 1 пучок
            """,
            products: catalog
        )
        #expect(draftPkg.ingredients.first { $0.matchedProductID == sprats.id }?.unit == .can)
        #expect(draftPkg.ingredients.first { $0.matchedProductID == dill.id }?.unit == .bunch)

        // 3. КБЖУ и списание: 9 шпрот = 108 г (НЕ 9 банок = 1440 г!); из 1 банки (160 г) остаётся 52 г
        let sandwiches = Recipe(
            householdID: householdID,
            title: "Бутерброды со шпротами",
            category: .saladsAndAppetizers,
            baseServings: 2,
            ingredients: [
                RecipeIngredient(productID: sprats.id, quantity: 9, unit: .piece, sortOrder: 0), // 108 г
                RecipeIngredient(productID: dill.id, quantity: 1, unit: .bunch, sortOrder: 1)   // 30 г
            ]
        )
        let nutrition = NutritionEngine.estimateRecipeNutrition(recipe: sandwiches, servings: 2, productsByID: productsByID)
        let expectedKcal = 108 * 3.63 + 30 * 0.40
        #expect(abs(nutrition.total.calories - expectedKcal) < 0.2)

        let fridge = [
            FridgeItem(householdID: householdID, productID: sprats.id, quantityInBaseUnit: 160), // 1 банка
            FridgeItem(householdID: householdID, productID: dill.id, quantityInBaseUnit: 30)     // 1 пучок
        ]
        let cooked = CostAndDeductionEngine.cookBatch(
            recipe: sandwiches,
            cookedServings: 2,
            productsByID: productsByID,
            fridgeItems: fridge
        )
        #expect(cooked.updatedFridgeItems.first { $0.productID == sprats.id }?.quantityInBaseUnit == 52)
        #expect(cooked.updatedFridgeItems.first { $0.productID == dill.id }?.quantityInBaseUnit == 0)

        // 4. Список покупок учитывает точный дефицит в граммах (для 9 шпрот + 30 г укропа)
        let slot = MealSlot(householdID: householdID, date: Date(), mealType: .lunch, recipeID: sandwiches.id, servings: 2)
        let shopping = ShoppingListCalculator.calculate(
            mealSlots: [slot],
            recipesByID: [sandwiches.id: sandwiches],
            productsByID: productsByID,
            fridgeItems: [FridgeItem(householdID: householdID, productID: sprats.id, quantityInBaseUnit: 50)],
            preparedDishes: [],
            manualItems: []
        )
        #expect(shopping.tasteReminders.isEmpty)
        #expect(shopping.requirements.first { $0.product.id == sprats.id }?.deficitInBaseUnit == 58)
        #expect(shopping.requirements.first { $0.product.id == dill.id }?.deficitInBaseUnit == 30)
    }

    @Test("Evaluates daily calorie limit status thresholds and normalizes non-positive limits")
    func dailyCalorieLimitStatusAndSettingsNormalization() {
        #expect(NutritionEngine.calorieLimitStatus(calories: 1800, limit: nil) == .noLimit)
        #expect(NutritionEngine.calorieLimitStatus(calories: 1800, limit: 0) == .noLimit)
        #expect(NutritionEngine.calorieLimitStatus(calories: 1800, limit: -100) == .noLimit)

        #expect(NutritionEngine.calorieLimitStatus(calories: 0, limit: 2000) == .normal)
        #expect(NutritionEngine.calorieLimitStatus(calories: 1699, limit: 2000) == .normal)
        #expect(NutritionEngine.calorieLimitStatus(calories: 1700, limit: 2000) == .approaching)
        #expect(NutritionEngine.calorieLimitStatus(calories: 1999, limit: 2000) == .approaching)
        #expect(NutritionEngine.calorieLimitStatus(calories: 2000, limit: 2000) == .exceeded)
        #expect(NutritionEngine.calorieLimitStatus(calories: 2450, limit: 2000) == .exceeded)

        let zeroSettings = PlannerSettings(householdID: householdID, dailyCalorieLimit: 0)
        let negativeSettings = PlannerSettings(householdID: householdID, dailyCalorieLimit: -500)
        let validSettings = PlannerSettings(householdID: householdID, dailyCalorieLimit: 2100)
        #expect(zeroSettings.dailyCalorieLimit == nil)
        #expect(negativeSettings.dailyCalorieLimit == nil)
        #expect(validSettings.dailyCalorieLimit == 2100)
    }

    @Test("Calculates BMR, TDEE, weight goals, macro presets, safe floors, and progress statuses")
    func personalNutritionGoalEngineCalculations() {
        let maleBody = BodyMetrics(sex: .male, age: 30, heightCm: 180, weightKg: 80, activity: .moderate)
        let bmr = NutritionGoalEngine.calculateBMR(body: maleBody)
        // 10*80 + 6.25*180 - 5*30 + 5 = 800 + 1125 - 150 + 5 = 1780
        #expect(abs(bmr - 1780) < 0.01)
        let tdee = NutritionGoalEngine.calculateTDEE(body: maleBody)
        #expect(abs(tdee - 1780 * 1.55) < 0.01)

        // Balanced maintain
        let maintain = NutritionGoalEngine.calculate(body: maleBody, weightGoal: .maintain, macroPreset: .balanced)
        #expect(maintain.calories == 2760)
        #expect(maintain.protein == 120)
        #expect(maintain.fat == 72)
        #expect(maintain.carbs == 408)
        #expect(maintain.calorieMode == .goal)

        // Recomp high protein (balanced preset automatically raises protein to 1.8 g/kg)
        let recomp = NutritionGoalEngine.calculate(body: maleBody, weightGoal: .recomp, macroPreset: .balanced)
        #expect(recomp.protein == 144)
        #expect(recomp.calorieMode == .limit)

        // High protein & low carb presets
        let highProtein = NutritionGoalEngine.calculate(body: maleBody, weightGoal: .loseMild, macroPreset: .highProtein)
        #expect(highProtein.protein == 160)
        #expect(highProtein.calorieMode == .limit)

        let lowCarb = NutritionGoalEngine.calculate(body: maleBody, weightGoal: .loseActive, macroPreset: .lowCarb)
        #expect(lowCarb.protein == 144)
        #expect((lowCarb.fat ?? 0) >= 56) // >= 0.7 g/kg floor
        #expect(lowCarb.carbs != nil)

        // Protein only & calories only
        let proteinOnly = NutritionGoalEngine.calculate(body: maleBody, weightGoal: .gainMild, macroPreset: .proteinOnly)
        #expect(proteinOnly.calories == nil)
        #expect(proteinOnly.protein == 144)
        #expect(proteinOnly.fat == nil)
        #expect(proteinOnly.carbs == nil)

        let caloriesOnly = NutritionGoalEngine.calculate(body: maleBody, weightGoal: .gainActive, macroPreset: .caloriesOnly)
        #expect(caloriesOnly.calories == 3170)
        #expect(caloriesOnly.protein == nil)
        #expect(caloriesOnly.fat == nil)
        #expect(caloriesOnly.carbs == nil)
        #expect(caloriesOnly.calorieMode == .goal)

        // Safe minimum calorie floors
        let lightFemale = BodyMetrics(sex: .female, age: 40, heightCm: 150, weightKg: 42, activity: .sedentary)
        let femaleLose = NutritionGoalEngine.calculate(body: lightFemale, weightGoal: .loseActive, macroPreset: .caloriesOnly)
        #expect(femaleLose.calories == 1200)

        let lightMale = BodyMetrics(sex: .male, age: 50, heightCm: 160, weightKg: 48, activity: .sedentary)
        let maleLose = NutritionGoalEngine.calculate(body: lightMale, weightGoal: .loseActive, macroPreset: .caloriesOnly)
        #expect(maleLose.calories == 1500)

        // Calorie progress statuses: limit vs goal
        #expect(NutritionGoalEngine.calorieStatus(actual: 1600, target: 2000, mode: .limit) == .inProgress)
        #expect(NutritionGoalEngine.calorieStatus(actual: 1700, target: 2000, mode: .limit) == .approaching)
        #expect(NutritionGoalEngine.calorieStatus(actual: 2000, target: 2000, mode: .limit) == .exceeded)

        #expect(NutritionGoalEngine.calorieStatus(actual: 1600, target: 2000, mode: .goal) == .inProgress)
        #expect(NutritionGoalEngine.calorieStatus(actual: 1850, target: 2000, mode: .goal) == .onTrack)
        #expect(NutritionGoalEngine.calorieStatus(actual: 2350, target: 2000, mode: .goal) == .approaching)

        // Macro progress statuses
        #expect(NutritionGoalEngine.macroStatus(actual: 100, target: 120, isMinimumGoal: true) == .inProgress)
        #expect(NutritionGoalEngine.macroStatus(actual: 120, target: 120, isMinimumGoal: true) == .onTrack)
        #expect(NutritionGoalEngine.macroStatus(actual: 160, target: 120, isMinimumGoal: true) == .onTrack)

        #expect(NutritionGoalEngine.macroStatus(actual: 60, target: 80, isMinimumGoal: false) == .inProgress)
        #expect(NutritionGoalEngine.macroStatus(actual: 75, target: 80, isMinimumGoal: false) == .onTrack)
        #expect(NutritionGoalEngine.macroStatus(actual: 100, target: 80, isMinimumGoal: false) == .approaching)

        // PersonalNutritionProfile modes & migration
        var profile = PersonalNutritionProfile.migratedFromLegacyCalorieLimit(1900)
        #expect(profile.mode == .manual)
        #expect(profile.effectiveTargets.calories == 1900)
        #expect(profile.effectiveTargets.calorieMode == .limit)
        #expect(profile.effectiveTargets.protein == nil)

        profile.isEnabled = false
        #expect(profile.effectiveTargets == .empty)
        #expect(profile.effectiveTargets.hasAnyTarget == false)
    }

    @Test("Auto-updates store price strictly for the selected store without affecting other stores")
    func storePriceAutoUpdateIsolatesSelectedStore() {
        let korona = Store(id: UUID(), slug: "korona", name: "Корона", chain: "Корона")
        let groshyk = Store(id: UUID(), slug: "groshyk", name: "Грошык", chain: "Грошык")
        let milk = Product(householdID: householdID, name: "Молоко", category: .dairy, baseUnit: .milliliter)
        let water = Product(householdID: householdID, name: "Вода без цен", category: .softDrinks, baseUnit: .milliliter)

        var storePrices: [StoreProductPrice] = [
            StoreProductPrice(householdID: nil, storeID: korona.id, productID: milk.id, pricePerBaseUnit: 0.003),
            StoreProductPrice(householdID: nil, storeID: groshyk.id, productID: milk.id, pricePerBaseUnit: 0.0025)
        ]

        // 1. Покупка в Грошыке за 2.00 BYN/л -> обновляется только Грошык, Корона остаётся 3.00
        let firstUpdate = StorePriceEngine.updatedStorePriceIfChanged(
            householdID: householdID,
            storeID: groshyk.id,
            productID: milk.id,
            variantID: nil,
            purchasedUnitPrice: 0.002,
            existingStorePrices: storePrices,
            source: .manual
        )
        #expect(firstUpdate != nil)
        #expect(firstUpdate?.storeID == groshyk.id)
        #expect(firstUpdate?.householdID == householdID)
        #expect(abs((firstUpdate?.pricePerBaseUnit ?? 0) - 0.002) < 0.000001)
        storePrices.append(firstUpdate!)

        // 2. Повторная покупка в Грошыке за ту же цену 2.00 -> nil
        let duplicateUpdate = StorePriceEngine.updatedStorePriceIfChanged(
            householdID: householdID,
            storeID: groshyk.id,
            productID: milk.id,
            variantID: nil,
            purchasedUnitPrice: 0.002,
            existingStorePrices: storePrices,
            source: .manual
        )
        #expect(duplicateUpdate == nil)

        // 3. Третья покупка в Грошыке за 2.20 -> переиспользует id household-записи Грошыка
        let secondUpdate = StorePriceEngine.updatedStorePriceIfChanged(
            householdID: householdID,
            storeID: groshyk.id,
            productID: milk.id,
            variantID: nil,
            purchasedUnitPrice: 0.0022,
            existingStorePrices: storePrices,
            source: .manual
        )
        #expect(secondUpdate?.id == firstUpdate?.id)
        #expect(abs((secondUpdate?.pricePerBaseUnit ?? 0) - 0.0022) < 0.000001)
        storePrices.removeAll { $0.id == firstUpdate!.id }
        storePrices.append(secondUpdate!)

        // 4. Проверка изоляции: Корона = 3.00, Грошык = 2.20, Все магазины = среднее 2.60
        let koronaPrice = StorePriceEngine.resolveUnitPrice(
            productID: milk.id, variantID: nil, fridgeItems: [], storePrices: storePrices, preferredStoreID: korona.id
        )
        let groshykPrice = StorePriceEngine.resolveUnitPrice(
            productID: milk.id, variantID: nil, fridgeItems: [], storePrices: storePrices, preferredStoreID: groshyk.id
        )
        let averagePrice = StorePriceEngine.resolveUnitPrice(
            productID: milk.id, variantID: nil, fridgeItems: [], storePrices: storePrices, preferredStoreID: nil
        )
        #expect(abs((koronaPrice ?? 0) - 0.003) < 0.000001)
        #expect(abs((groshykPrice ?? 0) - 0.0022) < 0.000001)
        #expect(abs((averagePrice ?? 0) - 0.0026) < 0.000001)

        // 5. Товар без storePrices использует legacy FridgeItem.lastPricePerBaseUnit
        let legacyPrice = StorePriceEngine.resolveUnitPrice(
            productID: water.id,
            variantID: nil,
            fridgeItems: [FridgeItem(householdID: householdID, productID: water.id, quantityInBaseUnit: 1000, lastPricePerBaseUnit: 0.0015)],
            storePrices: storePrices,
            preferredStoreID: korona.id
        )
        #expect(abs((legacyPrice ?? 0) - 0.0015) < 0.000001)
    }

    @Test("Never treats unpriced items as free in recipe cost or shopping list totals")
    func honestPricingReturnsNilWhenAnyItemLacksPrice() {
        let chicken = Product(householdID: householdID, name: "Курица", category: .meat, baseUnit: .gram)
        let exoticSpice = Product(householdID: householdID, name: "Специя без цены", category: .spices, baseUnit: .gram)
        let salt = Product(householdID: householdID, name: "Соль", category: .spices, baseUnit: .gram)
        let productsByID = [chicken.id: chicken, exoticSpice.id: exoticSpice, salt.id: salt]

        let fridgeOnlyChickenPriced = [
            FridgeItem(householdID: householdID, productID: chicken.id, quantityInBaseUnit: 0, lastPricePerBaseUnit: 0.02)
        ]

        // 1. Обязательный ингредиент без цены -> totalCost и costPerServing == nil, hasMissingPrices == true
        let recipeMissingPrice = Recipe(
            householdID: householdID,
            title: "Курица со специей",
            category: .mainPoultry,
            baseServings: 2,
            ingredients: [
                RecipeIngredient(productID: chicken.id, quantity: 300, unit: .gram),
                RecipeIngredient(productID: exoticSpice.id, quantity: 10, unit: .gram)
            ]
        )
        let missingEstimate = CostAndDeductionEngine.estimateRecipeCost(
            recipe: recipeMissingPrice,
            servings: 2,
            productsByID: productsByID,
            fridgeItems: fridgeOnlyChickenPriced
        )
        #expect(missingEstimate.hasMissingPrices == true)
        #expect(missingEstimate.totalCost == nil)
        #expect(missingEstimate.costPerServing == nil)

        // 2. Если товар без цены опциональный или «по вкусу» -> стоимость считается честно
        let recipeOptionalAndToTaste = Recipe(
            householdID: householdID,
            title: "Курица простая",
            category: .mainPoultry,
            baseServings: 2,
            ingredients: [
                RecipeIngredient(productID: chicken.id, quantity: 300, unit: .gram),
                RecipeIngredient(productID: exoticSpice.id, quantity: 10, unit: .gram, isOptional: true),
                RecipeIngredient(productID: salt.id, quantity: 1, unit: .toTaste)
            ]
        )
        let honestEstimate = CostAndDeductionEngine.estimateRecipeCost(
            recipe: recipeOptionalAndToTaste,
            servings: 2,
            productsByID: productsByID,
            fridgeItems: fridgeOnlyChickenPriced
        )
        #expect(honestEstimate.hasMissingPrices == false)
        #expect(abs((honestEstimate.totalCost ?? 0) - 6.0) < 0.001)
        #expect(abs((honestEstimate.costPerServing ?? 0) - 3.0) < 0.001)

        // 3. Список покупок: 1 товар с ценой + 1 без цены -> estimatedTotalCost == nil
        let slot = MealSlot(householdID: householdID, date: Date(), mealType: .dinner, recipeID: recipeMissingPrice.id, servings: 2)
        let partialShopping = ShoppingListCalculator.calculate(
            mealSlots: [slot],
            recipesByID: [recipeMissingPrice.id: recipeMissingPrice],
            productsByID: productsByID,
            fridgeItems: fridgeOnlyChickenPriced,
            preparedDishes: [],
            manualItems: []
        )
        #expect(partialShopping.requirements.count == 2)
        #expect(partialShopping.hasMissingRequirementPrices == true)
        #expect(partialShopping.estimatedTotalCost == nil)

        // 4. Когда оба товара имеют цену -> точная сумма
        let bothPricedFridge = fridgeOnlyChickenPriced + [
            FridgeItem(householdID: householdID, productID: exoticSpice.id, quantityInBaseUnit: 0, lastPricePerBaseUnit: 0.1)
        ]
        let fullShopping = ShoppingListCalculator.calculate(
            mealSlots: [slot],
            recipesByID: [recipeMissingPrice.id: recipeMissingPrice],
            productsByID: productsByID,
            fridgeItems: bothPricedFridge,
            preparedDishes: [],
            manualItems: []
        )
        #expect(fullShopping.hasMissingRequirementPrices == false)
        #expect(abs((fullShopping.estimatedTotalCost ?? 0) - 7.0) < 0.001)
    }

    @Test("Groups recipe ingredients by ProductCategory order and preserves round-trip share text")
    func recipeIngredientCategoryGroupingAndShareOrder() {
        let pepper = Product(householdID: householdID, name: "Перец чёрный", category: .spices, baseUnit: .gram)
        let tomato = Product(householdID: householdID, name: "Помидор", category: .vegetables, baseUnit: .gram)
        let cucumber = Product(householdID: householdID, name: "Огурец", category: .vegetables, baseUnit: .gram)
        let apple = Product(householdID: householdID, name: "Яблоко", category: .fruits, baseUnit: .gram)
        let milk = Product(householdID: householdID, name: "Молоко", category: .dairy, baseUnit: .milliliter)

        let products = [pepper, tomato, cucumber, apple, milk]
        let productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })

        let recipe = Recipe(
            householdID: householdID,
            title: "Тестовый салат",
            category: .saladsAndAppetizers,
            baseServings: 2,
            ingredients: [
                RecipeIngredient(productID: pepper.id, quantity: 5, unit: .gram, sortOrder: 0),
                RecipeIngredient(productID: tomato.id, quantity: 200, unit: .gram, sortOrder: 1),
                RecipeIngredient(productID: milk.id, quantity: 100, unit: .milliliter, sortOrder: 2),
                RecipeIngredient(productID: apple.id, quantity: 150, unit: .gram, sortOrder: 3),
                RecipeIngredient(productID: cucumber.id, quantity: 150, unit: .gram, sortOrder: 4)
            ],
            steps: [
                RecipeStep(order: 1, kind: .text, text: "Нарезать ингредиенты и перемешать.")
            ]
        )

        let groups = recipe.groupedIngredients(productsByID: productsByID)
        #expect(groups.map(\.category) == [.fruits, .vegetables, .dairy, .spices])
        #expect(groups[1].ingredients.compactMap { productsByID[$0.productID]?.name } == ["Огурец", "Помидор"])

        let text = ShareFormatter.formatRecipeText(
            recipe: recipe,
            servings: 2,
            productsByID: productsByID
        )

        let appleRange = text.range(of: "Яблоко")
        let cucumberRange = text.range(of: "Огурец")
        let tomatoRange = text.range(of: "Помидор")
        let milkRange = text.range(of: "Молоко")
        let pepperRange = text.range(of: "Перец чёрный")
        #expect(appleRange != nil && cucumberRange != nil && tomatoRange != nil && milkRange != nil && pepperRange != nil)
        if let a = appleRange, let c = cucumberRange, let t = tomatoRange, let m = milkRange, let p = pepperRange {
            #expect(a.lowerBound < c.lowerBound)
            #expect(c.lowerBound < t.lowerBound)
            #expect(t.lowerBound < m.lowerBound)
            #expect(m.lowerBound < p.lowerBound)
        }

        let parsed = RecipeTextParser.parse(text, products: products)
        #expect(parsed.ingredients.count == 5)
    }

    @Test("Manual store price overrides seed price without purchase and reuses household record ID")
    func manualStorePriceOverrideWithoutPurchase() {
        let storeID = UUID()
        let productID = UUID()
        let t0 = Date(timeIntervalSince1970: 1_000)
        let t1 = Date(timeIntervalSince1970: 2_000)
        let t2 = Date(timeIntervalSince1970: 3_000)

        let seedPrice = StoreProductPrice(
            householdID: nil,
            storeID: storeID,
            productID: productID,
            variantID: nil,
            pricePerBaseUnit: 0.0040, // 4.00 BYN/kg
            source: .seed,
            fetchedAt: t0,
            updatedAt: t0
        )

        // First manual price (without purchase) creates a household row overriding seed
        let manual1 = StorePriceEngine.updatedStorePriceIfChanged(
            householdID: householdID,
            storeID: storeID,
            productID: productID,
            variantID: nil,
            purchasedUnitPrice: 0.0055, // 5.50 BYN/kg
            existingStorePrices: [seedPrice],
            source: .manual,
            now: t1
        )
        #expect(manual1 != nil)
        #expect(manual1?.householdID == householdID)
        #expect(manual1?.source == .manual)
        #expect(manual1?.id != seedPrice.id)

        guard let m1 = manual1 else { return }
        let poolAfterFirst = [seedPrice, m1]

        let exactAfterFirst = StorePriceEngine.resolveExactStoreUnitPrice(
            productID: productID,
            variantID: nil,
            storeID: storeID,
            storePrices: poolAfterFirst
        )
        #expect(exactAfterFirst == 0.0055)

        let resolvedAfterFirst = StorePriceEngine.resolveUnitPrice(
            productID: productID,
            variantID: nil,
            fridgeItems: [],
            storePrices: poolAfterFirst,
            preferredStoreID: storeID
        )
        #expect(resolvedAfterFirst == 0.0055)

        // Same price returns nil (no duplicate write)
        let noop = StorePriceEngine.updatedStorePriceIfChanged(
            householdID: householdID,
            storeID: storeID,
            productID: productID,
            variantID: nil,
            purchasedUnitPrice: 0.0055,
            existingStorePrices: poolAfterFirst,
            source: .manual,
            now: t2
        )
        #expect(noop == nil)

        // Subsequent manual price update reuses existing household record ID
        let manual2 = StorePriceEngine.updatedStorePriceIfChanged(
            householdID: householdID,
            storeID: storeID,
            productID: productID,
            variantID: nil,
            purchasedUnitPrice: 0.0062, // 6.20 BYN/kg
            existingStorePrices: poolAfterFirst,
            source: .manual,
            now: t2
        )
        #expect(manual2 != nil)
        #expect(manual2?.id == m1.id)
        #expect(manual2?.pricePerBaseUnit == 0.0062)
        #expect(manual2?.source == .manual)
    }
}
