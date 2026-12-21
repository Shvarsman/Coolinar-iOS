import XCTest

@MainActor
final class CoolinarSmokeUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Helpers

    private func launchApp(showOnboarding: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = showOnboarding
            ? ["-UITestMode", "-UITestShowOnboarding"]
            : ["-UITestMode"]
        app.launch()
        return app
    }

    private func tapTab(_ title: String, in app: XCUIApplication) {
        let tabBarButton = app.tabBars.buttons[title].firstMatch
        if tabBarButton.waitForExistence(timeout: 5) {
            tabBarButton.tap()
            return
        }
        let fallbackButton = app.buttons[title].firstMatch
        XCTAssertTrue(fallbackButton.waitForExistence(timeout: 5), "Вкладка «\(title)» не найдена")
        fallbackButton.tap()
    }

    private func scrollToElement(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 5) {
        var swipes = 0
        while (!element.exists || !element.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
    }

    private func createRecipeAndAddToBreakfast(in app: XCUIApplication, recipeTitle: String) {
        tapTab("Рецепты", in: app)

        let addRecipeButton = app.buttons["recipes.addButton"]
        XCTAssertTrue(addRecipeButton.waitForExistence(timeout: 5))
        addRecipeButton.tap()

        let titleField = app.textFields["recipeEditor.titleField"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        titleField.tap()
        titleField.typeText(recipeTitle)

        // Закрываем клавиатуру тапом по заголовку навигации
        let navTitle = app.navigationBars["Новый рецепт"].staticTexts["Новый рецепт"]
        if navTitle.exists {
            navTitle.tap()
        }

        let addIngredientButton = app.buttons["recipeEditor.addIngredientButton"]
        scrollToElement(addIngredientButton, in: app)
        XCTAssertTrue(addIngredientButton.waitForExistence(timeout: 5))
        addIngredientButton.tap()

        let apricotRow = app.buttons["ingredientPicker.product.Абрикос"]
        XCTAssertTrue(apricotRow.waitForExistence(timeout: 5))
        apricotRow.tap()

        let confirmIngredientButton = app.buttons["ingredientPicker.addButton"]
        scrollToElement(confirmIngredientButton, in: app)
        XCTAssertTrue(confirmIngredientButton.waitForExistence(timeout: 5))
        confirmIngredientButton.tap()

        let saveRecipeButton = app.buttons["recipeEditor.saveButton"]
        XCTAssertTrue(saveRecipeButton.waitForExistence(timeout: 5))
        saveRecipeButton.tap()

        XCTAssertTrue(app.staticTexts[recipeTitle].waitForExistence(timeout: 5))

        tapTab("Главная", in: app)

        let emptyBreakfast = app.buttons["menu.emptySlot.breakfast"]
        XCTAssertTrue(emptyBreakfast.waitForExistence(timeout: 5))
        emptyBreakfast.tap()

        let recipePick = app.buttons["menu.pickRecipe.\(recipeTitle)"]
        XCTAssertTrue(recipePick.waitForExistence(timeout: 5))
        recipePick.tap()

        XCTAssertTrue(app.staticTexts[recipeTitle].waitForExistence(timeout: 5))
    }

    // MARK: - 1. Онбординг → Главная

    func test01_OnboardingFlowLeadsToHome() {
        let app = launchApp(showOnboarding: true)

        XCTAssertTrue(app.staticTexts["Добро пожаловать в Coolinar"].waitForExistence(timeout: 5))
        app.buttons["onboarding.nextButton"].tap()

        XCTAssertTrue(app.staticTexts["Семья и приёмы пищи"].waitForExistence(timeout: 5))
        app.buttons["onboarding.nextButton"].tap()

        XCTAssertTrue(app.staticTexts["Когда вы обычно готовите?"].waitForExistence(timeout: 5))
        app.buttons["onboarding.nextButton"].tap()

        XCTAssertTrue(app.tabBars.buttons["Главная"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Запасы"].exists)
        XCTAssertTrue(app.tabBars.buttons["Покупки"].exists)
        XCTAssertTrue(app.tabBars.buttons["Рецепты"].exists)
    }

    // MARK: - 2. Запасы: добавление, изменение количества, удаление

    func test02_PantryAddEditAndDeleteProduct() {
        let app = launchApp(showOnboarding: false)
        tapTab("Запасы", in: app)

        let addButton = app.buttons["pantry.addButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let apricotPicker = app.buttons["picker.product.Абрикос"]
        XCTAssertTrue(apricotPicker.waitForExistence(timeout: 5))
        apricotPicker.tap()

        let saveCardButton = app.buttons["productCard.saveButton"]
        scrollToElement(saveCardButton, in: app)
        XCTAssertTrue(saveCardButton.waitForExistence(timeout: 5))
        saveCardButton.tap()

        let pantryRow = app.buttons["pantry.row.Абрикос"]
        XCTAssertTrue(pantryRow.waitForExistence(timeout: 5))
        XCTAssertEqual(pantryRow.value as? String, "500 г")

        // Редактирование количества (+50 г → 550 г)
        pantryRow.tap()

        let plusButton = app.buttons["productCard.plusButton"]
        XCTAssertTrue(plusButton.waitForExistence(timeout: 5))
        plusButton.tap()

        scrollToElement(saveCardButton, in: app)
        saveCardButton.tap()

        XCTAssertTrue(pantryRow.waitForExistence(timeout: 5))
        let updatedQtyPredicate = NSPredicate(format: "value == %@", "550 г")
        expectation(for: updatedQtyPredicate, evaluatedWith: pantryRow)
        waitForExpectations(timeout: 5)

        // Удаление из запасов
        pantryRow.tap()

        let deleteButton = app.buttons["productCard.deleteButton"]
        scrollToElement(deleteButton, in: app)
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 5))
        deleteButton.tap()

        let confirmDelete = app.alerts.buttons["Убрать"]
        XCTAssertTrue(confirmDelete.waitForExistence(timeout: 5))
        confirmDelete.tap()

        XCTAssertTrue(app.staticTexts["Холодильник пуст"].waitForExistence(timeout: 5))
        XCTAssertFalse(pantryRow.exists)
    }

    // MARK: - 3. Рецепт → Меню → Недостающие продукты в Покупках

    func test03_RecipeToMenuGeneratesShoppingDeficit() {
        let app = launchApp(showOnboarding: false)
        createRecipeAndAddToBreakfast(in: app, recipeTitle: "Apricot Tart")

        tapTab("Покупки", in: app)

        XCTAssertTrue(app.staticTexts["Нужно купить"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Абрикос"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["100 г"].exists)
    }

    // MARK: - 4. Покупки → В запасы → Готовка и списание ингредиентов

    func test04_ShoppingToPantryAndCookingDeduction() {
        let app = launchApp(showOnboarding: false)
        createRecipeAndAddToBreakfast(in: app, recipeTitle: "Apricot Tart")

        tapTab("Покупки", in: app)

        let checkButton = app.buttons["shopping.check.Абрикос"]
        XCTAssertTrue(checkButton.waitForExistence(timeout: 5))
        checkButton.tap()

        let priceField = app.textFields["purchase.priceField"]
        XCTAssertTrue(priceField.waitForExistence(timeout: 5))
        priceField.tap()
        priceField.typeText("15")

        let navBar = app.navigationBars["Покупка"]
        if navBar.exists {
            navBar.tap()
        }

        let confirmPurchase = app.buttons["purchase.confirmButton"]
        scrollToElement(confirmPurchase, in: app)
        XCTAssertTrue(confirmPurchase.waitForExistence(timeout: 5))
        confirmPurchase.tap()

        let commitButton = app.buttons["shopping.commitButton"]
        XCTAssertTrue(commitButton.waitForExistence(timeout: 5))
        commitButton.tap()

        XCTAssertTrue(app.staticTexts["Список покупок пуст"].waitForExistence(timeout: 5))

        tapTab("Запасы", in: app)
        let pantryRow = app.buttons["pantry.row.Абрикос"]
        XCTAssertTrue(pantryRow.waitForExistence(timeout: 5))
        XCTAssertEqual(pantryRow.value as? String, "100 г")

        tapTab("Главная", in: app)
        let cookButton = app.buttons["menu.cookButton"]
        XCTAssertTrue(cookButton.waitForExistence(timeout: 5))
        cookButton.tap()

        let startCookingButton = app.buttons["cooking.startButton"]
        XCTAssertTrue(startCookingButton.waitForExistence(timeout: 5))
        startCookingButton.tap()

        let finishCookingButton = app.buttons["cooking.finishButton"]
        XCTAssertTrue(finishCookingButton.waitForExistence(timeout: 5))
        finishCookingButton.tap()

        let summarySubtitle = app.staticTexts["menu.daySummarySubtitle"]
        XCTAssertTrue(summarySubtitle.waitForExistence(timeout: 5))
        let cookedPredicate = NSPredicate(format: "label == %@", "Готово 1 из 1")
        expectation(for: cookedPredicate, evaluatedWith: summarySubtitle)
        waitForExpectations(timeout: 5)

        tapTab("Запасы", in: app)
        XCTAssertTrue(app.staticTexts["Холодильник пуст"].waitForExistence(timeout: 5))
    }
}
