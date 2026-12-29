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

    private func tapRecipeAddOption(_ title: String, in app: XCUIApplication) {
        let addRecipeButton = app.buttons["recipes.addButton"]
        XCTAssertTrue(addRecipeButton.waitForExistence(timeout: 5))
        addRecipeButton.tap()

        let optionButton = app.buttons[title]
        XCTAssertTrue(optionButton.waitForExistence(timeout: 5))
        optionButton.tap()
    }

    private func createRecipeAndAddToBreakfast(in app: XCUIApplication, recipeTitle: String) {
        tapTab("Рецепты", in: app)
        tapRecipeAddOption("Создать вручную", in: app)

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

        let commitButton = app.buttons["shopping.commitButton"]
        XCTAssertTrue(commitButton.waitForExistence(timeout: 5))
        commitButton.tap()

        let editItemButton = app.buttons["checkout.edit.Абрикос"]
        XCTAssertTrue(editItemButton.waitForExistence(timeout: 5))
        editItemButton.tap()

        let priceField = app.textFields["purchase.priceField"]
        XCTAssertTrue(priceField.waitForExistence(timeout: 5))
        priceField.tap()
        priceField.typeText("15")

        let doneButton = app.toolbars.buttons["Готово"]
        if doneButton.waitForExistence(timeout: 2) {
            doneButton.tap()
        }

        let confirmPurchase = app.buttons["purchase.confirmButton"]
        XCTAssertTrue(confirmPurchase.waitForExistence(timeout: 5))
        confirmPurchase.tap()

        let confirmCommit = app.buttons["checkout.confirmCommitButton"]
        XCTAssertTrue(confirmCommit.waitForExistence(timeout: 5))
        confirmCommit.tap()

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

    // MARK: - 5. Запасы: переключение между весовым и штучным продуктом сбрасывает состояние карточки

    func test05_PantrySwitchingWeightedAndPieceProductsResetsState() {
        let app = launchApp(showOnboarding: false)
        tapTab("Запасы", in: app)

        // 1. Добавляем весовой продукт («Абрикос», 500 г)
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

        let apricotRow = app.buttons["pantry.row.Абрикос"]
        XCTAssertTrue(apricotRow.waitForExistence(timeout: 5))

        // 2. Добавляем штучный продукт («Яйцо куриное», 1 шт)
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let pantrySearch = app.searchFields["Поиск по каталогу"]
        XCTAssertTrue(pantrySearch.waitForExistence(timeout: 5))
        pantrySearch.tap()
        pantrySearch.typeText("Chicken egg")

        let eggPicker = app.buttons["picker.product.Яйцо куриное"]
        XCTAssertTrue(eggPicker.waitForExistence(timeout: 5))
        eggPicker.tap()

        scrollToElement(saveCardButton, in: app)
        XCTAssertTrue(saveCardButton.waitForExistence(timeout: 5))
        saveCardButton.tap()

        let eggRow = app.buttons["pantry.row.Яйцо куриное"]
        XCTAssertTrue(eggRow.waitForExistence(timeout: 5))

        // 3. Открываем весовой продукт -> закрываем
        apricotRow.tap()

        let unitLabel = app.staticTexts["productCard.unitLabel"]
        let quantityField = app.textFields["productCard.quantityField"]
        XCTAssertTrue(unitLabel.waitForExistence(timeout: 5))
        XCTAssertTrue(quantityField.waitForExistence(timeout: 5))
        XCTAssertEqual(unitLabel.label, "г")
        XCTAssertEqual(quantityField.value as? String, "500")

        let closeButton = app.navigationBars.buttons.element(boundBy: 0)
        XCTAssertTrue(closeButton.waitForExistence(timeout: 5))
        closeButton.tap()

        // 4. Сразу открываем штучный продукт -> должны быть шт и 1 (не г и 500)
        XCTAssertTrue(eggRow.waitForExistence(timeout: 5))
        eggRow.tap()

        XCTAssertTrue(unitLabel.waitForExistence(timeout: 5))
        XCTAssertTrue(quantityField.waitForExistence(timeout: 5))
        XCTAssertEqual(unitLabel.label, "шт")
        XCTAssertEqual(quantityField.value as? String, "1")

        XCTAssertTrue(closeButton.waitForExistence(timeout: 5))
        closeButton.tap()

        // 5. Снова открываем весовой продукт -> должны быть г и 500
        XCTAssertTrue(apricotRow.waitForExistence(timeout: 5))
        apricotRow.tap()

        XCTAssertTrue(unitLabel.waitForExistence(timeout: 5))
        XCTAssertTrue(quantityField.waitForExistence(timeout: 5))
        XCTAssertEqual(unitLabel.label, "г")
        XCTAssertEqual(quantityField.value as? String, "500")
    }

    // MARK: - 6. Меню: быстрое добавление продукта из Запасов без рецепта, списание и КБЖУ

    func test06_QuickAddProductToMenuDeductsPantryAndShowsKBJU() {
        let app = launchApp(showOnboarding: false)
        tapTab("Запасы", in: app)

        // 1. Добавляем «Абрикос» (500 г) в Запасы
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

        // 2. Переходим на «Главная» и добавляем продукт в завтрак
        tapTab("Главная", in: app)

        let emptyBreakfast = app.buttons["menu.emptySlot.breakfast"]
        XCTAssertTrue(emptyBreakfast.waitForExistence(timeout: 5))
        emptyBreakfast.tap()

        // Когда рецептов нет, режим «Продукт» активен по умолчанию; на всякий случай переключаем
        let productModeButton = app.segmentedControls["menu.addModePicker"].buttons["Продукт"]
        if productModeButton.waitForExistence(timeout: 3) && !productModeButton.isSelected {
            productModeButton.tap()
        }

        let pickApricot = app.buttons["menu.pickProduct.Абрикос"]
        XCTAssertTrue(pickApricot.waitForExistence(timeout: 5))
        pickApricot.tap()

        let addProductSlotButton = app.buttons["menu.productSlot.addButton"]
        scrollToElement(addProductSlotButton, in: app)
        XCTAssertTrue(addProductSlotButton.waitForExistence(timeout: 5))
        addProductSlotButton.tap()

        // 3. Проверяем слот, статус и карточку КБЖУ дня
        XCTAssertTrue(app.buttons["menu.slot.Абрикос"].waitForExistence(timeout: 5))

        let summarySubtitle = app.staticTexts["menu.daySummarySubtitle"]
        XCTAssertTrue(summarySubtitle.waitForExistence(timeout: 5))
        XCTAssertEqual(summarySubtitle.label, "Готово 1 из 1")

        XCTAssertTrue(app.otherElements["menu.dayNutritionCard"].waitForExistence(timeout: 5) || app.staticTexts["КБЖУ ДНЯ"].waitForExistence(timeout: 5))

        // 4. Проверяем списание 100 г из Запасов (500 г → 400 г)
        tapTab("Запасы", in: app)
        XCTAssertTrue(pantryRow.waitForExistence(timeout: 5))
        let updatedQtyPredicate = NSPredicate(format: "value == %@", "400 г")
        expectation(for: updatedQtyPredicate, evaluatedWith: pantryRow)
        waitForExpectations(timeout: 5)
    }

    // MARK: - 7. Бюджет: настройка лимитов на неделю и месяц независимо

    func test07_BudgetLimitConfigurationAndProgressDisplay() {
        let app = launchApp(showOnboarding: false)

        let profileButton = app.buttons["menu.profileButton"]
        XCTAssertTrue(profileButton.waitForExistence(timeout: 5))
        profileButton.tap()

        let budgetLink = app.buttons["profile.budgetLink"]
        XCTAssertTrue(budgetLink.waitForExistence(timeout: 5))
        budgetLink.tap()

        let setLimitButton = app.buttons["budget.setLimitButton"]
        XCTAssertTrue(setLimitButton.waitForExistence(timeout: 5))
        setLimitButton.tap()

        let preset100 = app.buttons["budget.preset.100"]
        XCTAssertTrue(preset100.waitForExistence(timeout: 5))
        preset100.tap()

        let saveLimitButton = app.buttons["budget.saveLimitButton"]
        XCTAssertTrue(saveLimitButton.waitForExistence(timeout: 5))
        saveLimitButton.tap()

        XCTAssertTrue(app.staticTexts["budget.remainingValue"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["budget.perDayValue"].exists)
        XCTAssertTrue(app.staticTexts["budget.forecastValue"].exists)
        XCTAssertTrue(app.staticTexts["из 100 BYN"].waitForExistence(timeout: 5))

        let monthSegment = app.segmentedControls["budget.periodPicker"].buttons["Месяц"]
        XCTAssertTrue(monthSegment.waitForExistence(timeout: 5))
        monthSegment.tap()

        XCTAssertTrue(setLimitButton.waitForExistence(timeout: 5))
        setLimitButton.tap()

        let preset400 = app.buttons["budget.preset.400"]
        XCTAssertTrue(preset400.waitForExistence(timeout: 5))
        preset400.tap()
        saveLimitButton.tap()

        XCTAssertTrue(app.staticTexts["из 400 BYN"].waitForExistence(timeout: 5))

        let weekSegment = app.segmentedControls["budget.periodPicker"].buttons["Неделя"]
        XCTAssertTrue(weekSegment.waitForExistence(timeout: 5))
        weekSegment.tap()

        XCTAssertTrue(app.staticTexts["из 100 BYN"].waitForExistence(timeout: 5))
    }

    // MARK: - 8. Потери: списание продукта как испорченного отражается в аналитике бюджета

    func test08_SpoiledProductRecordsWasteLossInBudget() {
        let app = launchApp(showOnboarding: false)
        tapTab("Запасы", in: app)

        // 1. Добавляем «Абрикос» (500 г) с ценой 10 BYN/кг (500 г = 5 BYN)
        let addButton = app.buttons["pantry.addButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let apricotPicker = app.buttons["picker.product.Абрикос"]
        XCTAssertTrue(apricotPicker.waitForExistence(timeout: 5))
        apricotPicker.tap()

        let priceField = app.textFields["productCard.priceField"]
        scrollToElement(priceField, in: app)
        XCTAssertTrue(priceField.waitForExistence(timeout: 5))
        priceField.tap()
        priceField.typeText("10")

        let saveCardButton = app.buttons["productCard.saveButton"]
        scrollToElement(saveCardButton, in: app)
        XCTAssertTrue(saveCardButton.waitForExistence(timeout: 5))
        saveCardButton.tap()

        let pantryRow = app.buttons["pantry.row.Абрикос"]
        XCTAssertTrue(pantryRow.waitForExistence(timeout: 5))

        // 2. Списываем как испорченное через карточку продукта
        pantryRow.tap()

        let deleteButton = app.buttons["productCard.deleteButton"]
        scrollToElement(deleteButton, in: app)
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 5))
        deleteButton.tap()

        let spoiledAction = app.alerts.buttons["Испортилось / выброшено"]
        XCTAssertTrue(spoiledAction.waitForExistence(timeout: 5))
        spoiledAction.tap()

        XCTAssertTrue(app.staticTexts["Холодильник пуст"].waitForExistence(timeout: 5))

        // 3. Проверяем потерю 5 BYN в «Профиль → Бюджет и статистика»
        tapTab("Главная", in: app)

        let profileButton = app.buttons["menu.profileButton"]
        XCTAssertTrue(profileButton.waitForExistence(timeout: 5))
        profileButton.tap()

        let budgetLink = app.buttons["profile.budgetLink"]
        XCTAssertTrue(budgetLink.waitForExistence(timeout: 5))
        budgetLink.tap()

        let wasteLoss = app.staticTexts["budget.wasteLossValue"]
        XCTAssertTrue(wasteLoss.waitForExistence(timeout: 5))
        XCTAssertEqual(wasteLoss.label, "5 BYN")
        XCTAssertTrue(app.staticTexts["Абрикос"].waitForExistence(timeout: 5))
    }

    // MARK: - 9. Уведомления: включение напоминаний о сроке годности в Профиле

    func test09_ExpirationNotificationSettingsInProfile() {
        let app = launchApp(showOnboarding: false)
        tapTab("Запасы", in: app)

        // 1. Добавляем «Абрикос» (500 г) со сроком годности (+7 дней по умолчанию)
        let addButton = app.buttons["pantry.addButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let apricotPicker = app.buttons["picker.product.Абрикос"]
        XCTAssertTrue(apricotPicker.waitForExistence(timeout: 5))
        apricotPicker.tap()

        let expirationToggle = app.switches["productCard.expirationToggle"]
        scrollToElement(expirationToggle, in: app)
        XCTAssertTrue(expirationToggle.waitForExistence(timeout: 5))
        expirationToggle.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.5)).tap()

        let saveCardButton = app.buttons["productCard.saveButton"]
        scrollToElement(saveCardButton, in: app)
        XCTAssertTrue(saveCardButton.waitForExistence(timeout: 5))
        saveCardButton.tap()

        XCTAssertTrue(app.buttons["pantry.row.Абрикос"].waitForExistence(timeout: 5))

        // 2. Открываем Профиль и включаем уведомления
        tapTab("Главная", in: app)

        let profileButton = app.buttons["menu.profileButton"]
        XCTAssertTrue(profileButton.waitForExistence(timeout: 5))
        profileButton.tap()

        let toggle = app.switches["profile.expiryNotificationsToggle"]
        scrollToElement(toggle, in: app)
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.5)).tap()

        let scheduledLabel = app.staticTexts["profile.scheduledNotificationsLabel"]
        XCTAssertTrue(scheduledLabel.waitForExistence(timeout: 5))
        let countPredicate = NSPredicate(format: "label == %@", "Запланировано уведомлений: 1")
        expectation(for: countPredicate, evaluatedWith: scheduledLabel)
        waitForExpectations(timeout: 5)

        XCTAssertTrue(app.buttons["profile.expiryLeadDaysPicker"].exists || app.otherElements["profile.expiryLeadDaysPicker"].exists || app.staticTexts["Предупреждать за"].exists)
        XCTAssertTrue(app.staticTexts["Время напоминания"].exists)

        // 3. Выключаем уведомления -> счётчик скрывается
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.5)).tap()
        XCTAssertFalse(scheduledLabel.waitForExistence(timeout: 2))
    }

    // MARK: - 10. Шаблоны меню: повтор на будни и копирование прошлой недели (TC-A28)

    func test10_RepeatSlotOnWeekdaysAndCopyPreviousWeek() {
        let app = launchApp(showOnboarding: false)

        // 1. Добавляем «Абрикос» (100 г) на завтрак из каталога
        let emptyBreakfast = app.buttons["menu.emptySlot.breakfast"]
        XCTAssertTrue(emptyBreakfast.waitForExistence(timeout: 5))
        emptyBreakfast.tap()

        let productModeButton = app.segmentedControls["menu.addModePicker"].buttons["Продукт"]
        if productModeButton.waitForExistence(timeout: 3) && !productModeButton.isSelected {
            productModeButton.tap()
        }

        let pickApricot = app.buttons["menu.pickProduct.Абрикос"]
        XCTAssertTrue(pickApricot.waitForExistence(timeout: 5))
        pickApricot.tap()

        let addProductSlotButton = app.buttons["menu.productSlot.addButton"]
        scrollToElement(addProductSlotButton, in: app)
        XCTAssertTrue(addProductSlotButton.waitForExistence(timeout: 5))
        addProductSlotButton.tap()

        XCTAssertTrue(app.buttons["menu.slot.Абрикос"].waitForExistence(timeout: 5))

        // 2. Повторяем слот на будни (Пн–Пт) через меню слота
        let slotMenuButton = app.buttons["menu.slotMenu.Абрикос"]
        XCTAssertTrue(slotMenuButton.waitForExistence(timeout: 5))
        slotMenuButton.tap()

        let repeatMenuAction = app.buttons["Повторить на дни…"]
        XCTAssertTrue(repeatMenuAction.waitForExistence(timeout: 5))
        repeatMenuAction.tap()

        let confirmRepeatButton = app.buttons["menu.repeat.confirmButton"]
        XCTAssertTrue(confirmRepeatButton.waitForExistence(timeout: 5))
        confirmRepeatButton.tap()

        let toast = app.staticTexts["menu.toastLabel"]
        XCTAssertTrue(toast.waitForExistence(timeout: 5))
        XCTAssertTrue(toast.label.hasPrefix("Добавлено в меню:"), "Неожиданный тост: \(toast.label)")

        // 3. Переходим на следующую неделю и копируем прошлую неделю
        let moreActions = app.buttons["menu.moreActionsButton"]
        XCTAssertTrue(moreActions.waitForExistence(timeout: 5))
        moreActions.tap()

        let nextWeekButton = app.buttons["Следующая неделя"]
        XCTAssertTrue(nextWeekButton.waitForExistence(timeout: 5))
        nextWeekButton.tap()

        XCTAssertTrue(moreActions.waitForExistence(timeout: 5))
        moreActions.tap()

        let copyPrevWeekButton = app.buttons["menu.copyPrevWeekButton"]
        XCTAssertTrue(copyPrevWeekButton.waitForExistence(timeout: 5))
        copyPrevWeekButton.tap()

        let copiedPredicate = NSPredicate(format: "exists == true AND label BEGINSWITH %@", "Скопировано с прошлой недели:")
        expectation(for: copiedPredicate, evaluatedWith: toast)
        waitForExpectations(timeout: 6)
    }

    // MARK: - 11. Импорт рецепта из скопированного текста (TC-A30)

    func test11_ImportRecipeFromTextAndSave() {
        let app = launchApp(showOnboarding: false)
        tapTab("Рецепты", in: app)

        tapRecipeAddOption("Импортировать из текста", in: app)

        let textEditor = app.textViews["recipeImport.textEditor"]
        XCTAssertTrue(textEditor.waitForExistence(timeout: 5))
        textEditor.tap()
        textEditor.typeText("Apple Smoothie\nServings: 3\nIngredients:\nApple - 200 g\nBanana - 150 g\nSteps:\n1. Slice fruits\n2. Blend until smooth")

        let navTitle = app.navigationBars["Импорт из текста"].staticTexts["Импорт из текста"]
        if navTitle.exists {
            navTitle.tap()
        }

        let parseButton = app.buttons["recipeImport.parseButton"]
        scrollToElement(parseButton, in: app)
        XCTAssertTrue(parseButton.waitForExistence(timeout: 5))
        parseButton.tap()

        XCTAssertTrue(app.staticTexts["Яблоко"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Банан"].waitForExistence(timeout: 5))

        let applyButton = app.buttons["recipeImport.applyButton"]
        scrollToElement(applyButton, in: app)
        XCTAssertTrue(applyButton.waitForExistence(timeout: 5))
        applyButton.tap()

        let titleField = app.textFields["recipeEditor.titleField"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        XCTAssertEqual(titleField.value as? String, "Apple Smoothie")
        XCTAssertTrue(app.staticTexts["Яблоко"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Банан"].waitForExistence(timeout: 5))

        let stepField = app.textViews["recipeEditor.stepField.1"].exists
            ? app.textViews["recipeEditor.stepField.1"]
            : app.textFields["recipeEditor.stepField.1"]
        scrollToElement(stepField, in: app)
        XCTAssertTrue(stepField.waitForExistence(timeout: 5))
        XCTAssertTrue(stepField.isHittable)

        let saveButton = app.buttons["recipeEditor.saveButton"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 5))
        saveButton.tap()

        XCTAssertTrue(app.staticTexts["Apple Smoothie"].waitForExistence(timeout: 5))
    }

    // MARK: - 12. «Закончилось» → «В покупки» и «Отменить» (TC-A32)

    func test12_PantryQuickStepperAndFinishedToShopping() {
        let app = launchApp(showOnboarding: false)
        tapTab("Запасы", in: app)

        // 1. Добавляем «Абрикос» (500 г) и «Ананасы консервированные» (1 шт)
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

        let apricotRow = app.buttons["pantry.row.Абрикос"]
        XCTAssertTrue(apricotRow.waitForExistence(timeout: 5))
        XCTAssertEqual(apricotRow.value as? String, "500 г")

        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let pantrySearch = app.searchFields["Поиск по каталогу"]
        XCTAssertTrue(pantrySearch.waitForExistence(timeout: 5))
        pantrySearch.tap()
        pantrySearch.typeText("Canned pineapple")

        let pineapplePicker = app.buttons["picker.product.Ананасы консервированные"]
        XCTAssertTrue(pineapplePicker.waitForExistence(timeout: 5))
        pineapplePicker.tap()

        scrollToElement(saveCardButton, in: app)
        XCTAssertTrue(saveCardButton.waitForExistence(timeout: 5))
        saveCardButton.tap()

        let pineappleRow = app.buttons["pantry.row.Ананасы консервированные"]
        XCTAssertTrue(pineappleRow.waitForExistence(timeout: 5))

        // 2. Свайп вправо «Закончилось» на «Абрикос» → «В покупки» → «Отменить»
        // Товар возвращается в «Запасы» и удаляется из «Покупок»
        apricotRow.swipeRight()
        let finishAction = app.buttons["Закончилось"]
        if finishAction.waitForExistence(timeout: 2) {
            finishAction.tap()
        }

        let addToShoppingButton = app.buttons["pantry.banner.addToShoppingButton"]
        XCTAssertTrue(addToShoppingButton.waitForExistence(timeout: 5))
        addToShoppingButton.tap()
        XCTAssertTrue(app.staticTexts["pantry.banner.addedToShoppingLabel"].waitForExistence(timeout: 5))

        let undoButton = app.buttons["pantry.banner.undoButton"]
        XCTAssertTrue(undoButton.waitForExistence(timeout: 5))
        undoButton.tap()
        XCTAssertTrue(apricotRow.waitForExistence(timeout: 5))

        // 3. Свайп вправо «Закончилось» на «Ананасы консервированные» → «В покупки»
        pineappleRow.swipeRight()
        if finishAction.waitForExistence(timeout: 2) {
            finishAction.tap()
        }
        XCTAssertTrue(addToShoppingButton.waitForExistence(timeout: 5))
        addToShoppingButton.tap()
        XCTAssertTrue(app.staticTexts["pantry.banner.addedToShoppingLabel"].waitForExistence(timeout: 5))

        // 4. В «Покупках» есть «Ананасы консервированные», а отменённого «Абрикоса» нет
        tapTab("Покупки", in: app)
        XCTAssertTrue(app.staticTexts["Ананасы консервированные"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Абрикос"].exists)
    }

    // MARK: - 13. Хронологическое бронирование остатков по дням и приёмам пищи (TC-A34)

    func test13_ChronologicalAvailabilityAcrossDays() {
        let app = launchApp(showOnboarding: false)
        tapTab("Запасы", in: app)

        // 1. Добавляем «Яйцо куриное» (1 шт)
        let addButton = app.buttons["pantry.addButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let pantrySearch = app.searchFields["Поиск по каталогу"]
        XCTAssertTrue(pantrySearch.waitForExistence(timeout: 5))
        pantrySearch.tap()
        pantrySearch.typeText("Chicken egg")

        let eggPicker = app.buttons["picker.product.Яйцо куриное"]
        XCTAssertTrue(eggPicker.waitForExistence(timeout: 5))
        eggPicker.tap()

        let saveCardButton = app.buttons["productCard.saveButton"]
        scrollToElement(saveCardButton, in: app)
        XCTAssertTrue(saveCardButton.waitForExistence(timeout: 5))
        saveCardButton.tap()

        let pantryRow = app.buttons["pantry.row.Яйцо куриное"]
        XCTAssertTrue(pantryRow.waitForExistence(timeout: 5))
        XCTAssertEqual(pantryRow.value as? String, "1 шт")

        // 2. Переходим на «Главная» -> «Следующая неделя» (автосписание выключено)
        tapTab("Главная", in: app)
        let moreActions = app.buttons["menu.moreActionsButton"]
        XCTAssertTrue(moreActions.waitForExistence(timeout: 5))
        moreActions.tap()

        let nextWeekButton = app.buttons["Следующая неделя"]
        XCTAssertTrue(nextWeekButton.waitForExistence(timeout: 5))
        nextWeekButton.tap()

        // 3. Добавляем 1 шт на завтрак -> продуктов хватает
        let emptyBreakfast = app.buttons["menu.emptySlot.breakfast"]
        XCTAssertTrue(emptyBreakfast.waitForExistence(timeout: 5))
        emptyBreakfast.tap()

        let productModeButton = app.segmentedControls["menu.addModePicker"].buttons["Продукт"]
        if productModeButton.waitForExistence(timeout: 3) && !productModeButton.isSelected {
            productModeButton.tap()
        }

        let pickEgg = app.buttons["menu.pickProduct.Яйцо куриное"]
        XCTAssertTrue(pickEgg.waitForExistence(timeout: 5))
        pickEgg.tap()

        let addProductSlotButton = app.buttons["menu.productSlot.addButton"]
        scrollToElement(addProductSlotButton, in: app)
        XCTAssertTrue(addProductSlotButton.waitForExistence(timeout: 5))
        addProductSlotButton.tap()

        let summarySubtitle = app.staticTexts["menu.daySummarySubtitle"]
        XCTAssertTrue(summarySubtitle.waitForExistence(timeout: 5))
        XCTAssertEqual(summarySubtitle.label, "Готово 0 из 1")

        // 4. Добавляем ещё 1 шт на обед -> второй слот заранее показывает нехватку
        let emptyLunch = app.buttons["menu.emptySlot.lunch"]
        XCTAssertTrue(emptyLunch.waitForExistence(timeout: 5))
        emptyLunch.tap()

        if productModeButton.waitForExistence(timeout: 3) && !productModeButton.isSelected {
            productModeButton.tap()
        }

        XCTAssertTrue(pickEgg.waitForExistence(timeout: 5))
        pickEgg.tap()

        scrollToElement(addProductSlotButton, in: app)
        XCTAssertTrue(addProductSlotButton.waitForExistence(timeout: 5))
        addProductSlotButton.tap()

        let missingPredicate = NSPredicate(format: "label == %@", "Готово 0 из 2 · Не хватает продуктов")
        expectation(for: missingPredicate, evaluatedWith: summarySubtitle)
        waitForExpectations(timeout: 5)

        // 5. Реальные остатки в «Запасах» не списались
        tapTab("Запасы", in: app)
        XCTAssertTrue(pantryRow.waitForExistence(timeout: 5))
        XCTAssertEqual(pantryRow.value as? String, "1 шт")
    }

    // MARK: - 14. Разновидности продуктов: строгий вариант в рецепте и дефицит в Покупках (TC-A36)

    func test14_ProductVariantsStrictVsAnyInRecipeAndShopping() {
        let app = launchApp(showOnboarding: false)

        // 1. В «Запасах» добавляем «Молоко коровье» разновидность «3.2%»
        tapTab("Запасы", in: app)
        let addButton = app.buttons["pantry.addButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let pantrySearch = app.searchFields["Поиск по каталогу"]
        XCTAssertTrue(pantrySearch.waitForExistence(timeout: 5))
        pantrySearch.tap()
        pantrySearch.typeText("Cow's milk")

        let milkPicker = app.buttons["picker.product.Молоко коровье"]
        XCTAssertTrue(milkPicker.waitForExistence(timeout: 5))
        milkPicker.tap()

        let variant32 = app.buttons["productCard.variant.3.2%"]
        XCTAssertTrue(variant32.waitForExistence(timeout: 5))
        variant32.tap()

        let saveCardButton = app.buttons["productCard.saveButton"]
        scrollToElement(saveCardButton, in: app)
        XCTAssertTrue(saveCardButton.waitForExistence(timeout: 5))
        saveCardButton.tap()

        XCTAssertTrue(app.buttons["pantry.row.Молоко коровье · 3.2%"].waitForExistence(timeout: 5))

        // 2. Создаём рецепт со строгим требованием «Молоко коровье · 2.5%»
        tapTab("Рецепты", in: app)
        tapRecipeAddOption("Создать вручную", in: app)

        let titleField = app.textFields["recipeEditor.titleField"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        titleField.tap()
        titleField.typeText("Strict Milk")

        let navTitle = app.navigationBars["Новый рецепт"].staticTexts["Новый рецепт"]
        if navTitle.exists {
            navTitle.tap()
        }

        let addIngredientButton = app.buttons["recipeEditor.addIngredientButton"]
        scrollToElement(addIngredientButton, in: app)
        XCTAssertTrue(addIngredientButton.waitForExistence(timeout: 5))
        addIngredientButton.tap()

        let ingSearch = app.searchFields["Поиск по каталогу"]
        XCTAssertTrue(ingSearch.waitForExistence(timeout: 5))
        ingSearch.tap()
        ingSearch.typeText("Cow's milk")

        let milkIngRow = app.buttons["ingredientPicker.product.Молоко коровье"]
        XCTAssertTrue(milkIngRow.waitForExistence(timeout: 5))
        milkIngRow.tap()

        let variant25 = app.buttons["ingredientPicker.variant.2.5%"]
        scrollToElement(variant25, in: app)
        XCTAssertTrue(variant25.waitForExistence(timeout: 5))
        variant25.tap()

        let confirmIngButton = app.buttons["ingredientPicker.addButton"]
        scrollToElement(confirmIngButton, in: app)
        XCTAssertTrue(confirmIngButton.waitForExistence(timeout: 5))
        confirmIngButton.tap()

        let saveRecipeButton = app.buttons["recipeEditor.saveButton"]
        XCTAssertTrue(saveRecipeButton.waitForExistence(timeout: 5))
        saveRecipeButton.tap()

        XCTAssertTrue(app.staticTexts["Strict Milk"].waitForExistence(timeout: 5))

        // 3. Добавляем рецепт в меню -> в «Покупках» появляется дефицит именно на «Молоко коровье (2.5%)»
        tapTab("Главная", in: app)
        let emptyBreakfast = app.buttons["menu.emptySlot.breakfast"]
        XCTAssertTrue(emptyBreakfast.waitForExistence(timeout: 5))
        emptyBreakfast.tap()

        let recipePick = app.buttons["menu.pickRecipe.Strict Milk"]
        XCTAssertTrue(recipePick.waitForExistence(timeout: 5))
        recipePick.tap()

        tapTab("Покупки", in: app)
        XCTAssertTrue(app.staticTexts["Молоко коровье (2.5%)"].waitForExistence(timeout: 5))
    }

    // MARK: - 15. Выбор предпочитаемого магазина и сравнение цен в карточке товара (TC-A38)

    func test15_PreferredStoreAndProductCardStorePricesSummary() {
        let app = launchApp(showOnboarding: false)

        // 1. В Профиле выбираем предпочитаемый магазин «Green» и проверяем сохранение
        let profileButton = app.buttons["menu.profileButton"]
        XCTAssertTrue(profileButton.waitForExistence(timeout: 5))
        profileButton.tap()

        let storePicker = app.buttons["profile.preferredStorePicker"]
        let storePickerControl = storePicker.exists ? storePicker : app.descendants(matching: .any)["profile.preferredStorePicker"]
        scrollToElement(storePickerControl, in: app)
        XCTAssertTrue(storePickerControl.waitForExistence(timeout: 5))
        storePickerControl.tap()

        let greenOption = app.buttons["Green"]
        XCTAssertTrue(greenOption.waitForExistence(timeout: 5))
        greenOption.tap()

        let backButton = app.navigationBars["Профиль"].buttons.element(boundBy: 0)
        XCTAssertTrue(backButton.waitForExistence(timeout: 5))
        backButton.tap()

        XCTAssertTrue(profileButton.waitForExistence(timeout: 5))
        profileButton.tap()
        scrollToElement(storePickerControl, in: app)
        XCTAssertTrue(storePickerControl.waitForExistence(timeout: 5))
        XCTAssertTrue(storePickerControl.label.contains("Green") || (storePickerControl.value as? String)?.contains("Green") == true)
        XCTAssertTrue(backButton.waitForExistence(timeout: 5))
        backButton.tap()

        // 2. В Запасах открываем карточку «Молоко коровье» и проверяем среднюю цену и сравнение по магазинам
        tapTab("Запасы", in: app)
        let addButton = app.buttons["pantry.addButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let pantrySearch = app.searchFields["Поиск по каталогу"]
        XCTAssertTrue(pantrySearch.waitForExistence(timeout: 5))
        pantrySearch.tap()
        pantrySearch.typeText("Cow's milk")

        let milkPicker = app.buttons["picker.product.Молоко коровье"]
        XCTAssertTrue(milkPicker.waitForExistence(timeout: 5))
        milkPicker.tap()

        let variant25 = app.buttons["productCard.variant.2.5%"]
        XCTAssertTrue(variant25.waitForExistence(timeout: 5))
        variant25.tap()

        let avgPriceLabel = app.staticTexts["productCard.avgStorePriceLabel"]
        scrollToElement(avgPriceLabel, in: app)
        XCTAssertTrue(avgPriceLabel.waitForExistence(timeout: 5))
        let avg25 = avgPriceLabel.label

        let disclosure = app.descendants(matching: .any)["productCard.storePricesDisclosure"]
        scrollToElement(disclosure, in: app)
        XCTAssertTrue(disclosure.waitForExistence(timeout: 5))
        disclosure.tap()

        let cheapestBadge = app.staticTexts["productCard.cheapestStoreBadge"]
        scrollToElement(cheapestBadge, in: app)
        XCTAssertTrue(cheapestBadge.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Хит!"].waitForExistence(timeout: 5))

        // 3. Переключаем на «Безлактозное» -> средняя цена меняется (варианты не смешиваются)
        let scrollView = app.scrollViews.firstMatch
        let variantLF = app.buttons["productCard.variant.Безлактозное"]
        for _ in 0..<5 where !variantLF.isHittable {
            scrollView.swipeDown()
        }
        XCTAssertTrue(variantLF.waitForExistence(timeout: 5))
        variantLF.tap()

        scrollToElement(avgPriceLabel, in: app)
        XCTAssertTrue(avgPriceLabel.waitForExistence(timeout: 5))
        let changedPricePredicate = NSPredicate(format: "label != %@", avg25)
        expectation(for: changedPricePredicate, evaluatedWith: avgPriceLabel)
        waitForExpectations(timeout: 5)
    }

    // MARK: - 16. Сканер чека: импорт позиций в Запасы и обновление цен магазина (TC-A40)

    func test16_ReceiptScannerImportUpdatesPantryAndStorePrices() {
        let app = launchApp(showOnboarding: false)

        tapTab("Покупки", in: app)
        let scanButton = app.buttons["shopping.scanReceiptButton"]
        XCTAssertTrue(scanButton.waitForExistence(timeout: 5))
        scanButton.tap()

        let editor = app.textViews["receiptScanner.rawTextEditor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.tap()
        editor.typeText("САНТА РИТЕЙЛ\nМолоко 2.5% 1000 мл 1.85\nЯблоко 500 г 1.90\nИТОГО: 3.75")

        let parseButton = app.buttons["receiptScanner.parseTextButton"]
        scrollToElement(parseButton, in: app)
        XCTAssertTrue(parseButton.waitForExistence(timeout: 5))
        parseButton.tap()

        let detectedLabel = app.staticTexts["receiptScanner.detectedStoreLabel"]
        XCTAssertTrue(detectedLabel.waitForExistence(timeout: 5))
        XCTAssertTrue(detectedLabel.label.contains("Санта"))

        let confirmButton = app.buttons["receiptScanner.confirmButton"]
        XCTAssertTrue(confirmButton.waitForExistence(timeout: 5))
        confirmButton.tap()

        // Проверяем пополнение «Запасов»
        tapTab("Запасы", in: app)
        let milkRow = app.buttons["pantry.row.Молоко коровье · 2.5%"]
        let appleRow = app.buttons["pantry.row.Яблоко"]
        XCTAssertTrue(milkRow.waitForExistence(timeout: 5))
        XCTAssertTrue(appleRow.waitForExistence(timeout: 5))

        // Открываем карточку молока 2.5% -> проверяем, что чек Санта стал самой выгодной ценой (1.85 BYN/л)
        milkRow.tap()
        let disclosure = app.descendants(matching: .any)["productCard.storePricesDisclosure"]
        scrollToElement(disclosure, in: app)
        XCTAssertTrue(disclosure.waitForExistence(timeout: 5))
        disclosure.tap()

        XCTAssertTrue(app.staticTexts["Санта"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Из ваших чеков"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["productCard.cheapestStoreBadge"].waitForExistence(timeout: 5))
    }

    // MARK: - 17. Шаринг рецепта и списка покупок (CLNR-31)

    func test17_ShareRecipeAndShoppingListMenuAndCopy() {
        let app = launchApp(showOnboarding: false)

        // Создаём рецепт и ставим на завтрак, чтобы появились позиции в Покупках
        createRecipeAndAddToBreakfast(in: app, recipeTitle: "Share Berry Bowl")

        // 1. Открываем рецепт и проверяем меню «Поделиться» + копирование
        tapTab("Рецепты", in: app)
        let recipeCard = app.staticTexts["Share Berry Bowl"]
        XCTAssertTrue(recipeCard.waitForExistence(timeout: 5))
        recipeCard.tap()

        let shareRecipeMenu = app.buttons["recipeDetail.shareMenu"]
        XCTAssertTrue(shareRecipeMenu.waitForExistence(timeout: 5))
        shareRecipeMenu.tap()

        XCTAssertTrue(app.buttons["Поделиться PDF"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Поделиться текстом"].exists)
        let copyRecipeButton = app.buttons["Скопировать текст"]
        XCTAssertTrue(copyRecipeButton.exists)
        copyRecipeButton.tap()

        let recipeToast = app.descendants(matching: .any)["share.copiedToast"]
        XCTAssertTrue(recipeToast.waitForExistence(timeout: 5))

        // Проверяем реальную генерацию PDF и открытие системного Share Sheet
        shareRecipeMenu.tap()
        let sharePDFButton = app.buttons["Поделиться PDF"]
        XCTAssertTrue(sharePDFButton.waitForExistence(timeout: 5))
        sharePDFButton.tap()

        let activityCloseButton = app.buttons["Close"]
        let activityShareList = app.collectionViews.firstMatch
        let sheetOpened = activityShareList.waitForExistence(timeout: 8) || activityCloseButton.waitForExistence(timeout: 3)
        XCTAssertTrue(sheetOpened, "Ожидалось открытие системного меню шаринга с PDF")

        // Закрываем системный Share Sheet
        let closeLabels = ["Close", "Закрыть", "Отмена", "Cancel"]
        var closedByButton = false
        for label in closeLabels {
            let btn = app.buttons[label]
            if btn.exists && btn.isHittable {
                btn.tap()
                closedByButton = true
                break
            }
        }
        if !closedByButton {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
            start.press(forDuration: 0.1, thenDragTo: end)
        }
        sleep(1)

        // Возвращаемся из просмотра рецепта (там док скрыт), чтобы переключиться на «Покупки»
        let backButton = app.navigationBars.buttons["Рецепты"]
        if backButton.exists {
            backButton.tap()
        } else {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }

        // 2. Переходим в «Покупки» и проверяем меню «Поделиться списком» (с ценами / без цен, без дублей «Скопировать»)
        tapTab("Покупки", in: app)
        let shareShoppingMenu = app.buttons["shopping.shareMenu"]
        XCTAssertTrue(shareShoppingMenu.waitForExistence(timeout: 5))
        shareShoppingMenu.tap()

        XCTAssertTrue(app.buttons["PDF с иконками (без цен)"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["PDF с иконками (с ценами)"].exists)
        let shareTextNoPricesButton = app.buttons["Текст (без цен)"]
        XCTAssertTrue(shareTextNoPricesButton.exists)
        XCTAssertTrue(app.buttons["Текст (с ценами)"].exists)
        XCTAssertFalse(app.buttons["Скопировать (без цен)"].exists)
        XCTAssertFalse(app.buttons["Скопировать (с ценами)"].exists)
        shareTextNoPricesButton.tap()

        let shoppingSheetOpened = app.collectionViews.firstMatch.waitForExistence(timeout: 8) || app.buttons["Close"].waitForExistence(timeout: 3)
        XCTAssertTrue(shoppingSheetOpened, "Ожидалось открытие системного меню шаринга с текстом списка покупок")
    }

    func test18_EditIngredientAndSpoonUnitsInRecipeEditor() {
        let app = launchApp(showOnboarding: false)

        tapTab("Рецепты", in: app)
        tapRecipeAddOption("Создать вручную", in: app)

        let titleField = app.textFields["recipeEditor.titleField"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        titleField.tap()
        titleField.typeText("Ложки и правка")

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

        // Выбираем «ст. л.» и задаём количество (переход из 100 г -> 6.5 ст. л., жмём «+» -> 7 ст. л. / 105 г)
        let tbspUnit = app.buttons["ingredientPicker.unit.tbsp"]
        XCTAssertTrue(tbspUnit.waitForExistence(timeout: 5))
        tbspUnit.tap()

        let quantityField = app.textFields["ingredientPicker.quantityField"]
        XCTAssertTrue(quantityField.waitForExistence(timeout: 5))

        let incrementButton = app.buttons["ingredientPicker.incrementButton"]
        XCTAssertTrue(incrementButton.exists)
        incrementButton.tap()

        let confirmAdd = app.buttons["ingredientPicker.addButton"]
        scrollToElement(confirmAdd, in: app)
        XCTAssertTrue(confirmAdd.waitForExistence(timeout: 5))
        confirmAdd.tap()

        // Проверяем строку с «ст. л.» и эквивалентом в граммах
        let addedRow = app.buttons["recipeEditor.ingredientRow.Абрикос"]
        XCTAssertTrue(addedRow.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["7 ст. л. (105 г)"].waitForExistence(timeout: 5))

        // Нажимаем на уже добавленный ингредиент, меняем количество и сохраняем
        addedRow.tap()
        XCTAssertTrue(app.buttons["ingredientPicker.saveButton"].waitForExistence(timeout: 5))
        app.buttons["ingredientPicker.incrementButton"].tap() // 7.5 ст. л. (112.5 г)

        let saveIngredientButton = app.buttons["ingredientPicker.saveButton"]
        scrollToElement(saveIngredientButton, in: app)
        saveIngredientButton.tap()

        XCTAssertTrue(app.staticTexts["7.5 ст. л. (112.5 г)"].waitForExistence(timeout: 5))

        // Сохраняем рецепт и проверяем на экране просмотра
        let saveRecipeButton = app.buttons["recipeEditor.saveButton"]
        XCTAssertTrue(saveRecipeButton.waitForExistence(timeout: 5))
        saveRecipeButton.tap()

        let card = app.staticTexts["Ложки и правка"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        XCTAssertTrue(app.staticTexts["7.5 ст. л. (112.5 г)"].waitForExistence(timeout: 5))
    }
}
