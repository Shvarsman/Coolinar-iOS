# QA · 01. Автотесты (Unit & XCUITest)

**Последний полный прогон:** `2026-12-26` · ветка `develop` · фича `CLNR-11`
**Результат:** **24 / 24 passed** (`CoolinarDomain`: **16/16**, `CoolinarSmokeUITests`: **8/8**)

---

## Команды запуска

```bash
# 1. Доменные юнит-тесты (Swift Testing)
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain

# 2. Smoke UI-автотесты (XCUITest, изолированный режим -UITestMode)
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=BE874239-AAD3-46CF-A9A5-2D7D554720CC'
```

---

## Unit-тесты (`Packages/CoolinarDomain/Tests/CoolinarDomainTests/CoolinarDomainTests.swift`)

| ID | Метод теста | Что проверяет | Статус |
|---|---|---|---|
| `TC-A01` | `unitConversion` | Точность конвертации кг↔г, л↔мл, шт; отказ для несовместимых размерностей и оценочных единиц (`pinch`, `toTaste`) | ✅ Passed |
| `TC-A02` | `unitFormatting` | Форматирование базовых единиц в читаемый вид (`1.5 кг`, `450 г`, `2 л`, `4 шт`) | ✅ Passed |
| `TC-A03` | `shoppingListCalculation` | Расчёт дефицита покупок с вычетом запасов и готовых блюд + напоминания «по вкусу» (только если продукта нет дома) | ✅ Passed |
| `TC-A04` | `costAndCookingFlow` | Оценка себестоимости на N порций, атомарное списание ингредиентов при готовке партии и расход порций `PreparedDish` | ✅ Passed |
| `TC-A05` | `purchaseCompletion` | Завершение покупки: пополнение запаса, обновление `lastPricePerBaseUnit` и создание `PurchaseRecord` | ✅ Passed |
| `TC-A06` | `smartPlannerVariety` | `SmartPlannerEngine` в режиме разнообразия не повторяет рецепты, когда доступных блюд достаточно | ✅ Passed |
| `TC-A07` | `multiDishDeduction` | Атомарное списание общих ингредиентов сразу для нескольких блюд с ограничением остатка нулём | ✅ Passed |
| `TC-A08` | `legacyRecipeCategoryMapping` | Миграция устаревших raw-значений `RecipeCategory` в 12 актуальных категорий | ✅ Passed |
| `TC-A09` | `recipeNutritionCalculation` | Расчёт КБЖУ рецепта на порцию и всего для г/мл/шт (`gramsPerPiece`), ложек (`15/5`), пропуск `pinch`/`toTaste` и масштабирование порций | ✅ Passed |
| `TC-A10` | `nutritionMissingDetection` | Определение неполного покрытия КБЖУ при отсутствии данных у продукта или отсутствии `gramsPerPiece` у штучного | ✅ Passed |
| `TC-A11` | `dayNutritionSummary` | Дневная сводка КБЖУ по слотам меню: `perServingSum` (по 1 порции блюда) и `totalPlanned` (все порции) | ✅ Passed |
| `TC-A17` | `productSlotNutritionAndDaySummary` | `CLNR-9`: расчёт КБЖУ отдельного продукта (г, мл, шт с `gramsPerPiece`, пропуск шт без веса) и дневная сводка «рецепт + Творог 200 г + Банан 1 шт» | ✅ Passed |
| `TC-A18` | `productSlotShoppingDeficitAndDeduction` | `CLNR-9`: дефицит в Покупках для `.planned` и пропуск `.consumed` продуктовых слотов + `deductProduct` (с clamp до `0`) и `restoreProduct` | ✅ Passed |
| `TC-A20` | `weeklyBudgetProgressAndForecast` | `CLNR-10`: границы недели Пн–Вс, отсечение трат прошлой недели, `remainingTotal`, `remainingPerDay`, `paceProjection`, `planProjection`, состояния `.onTrack` / `.warning` / `.exceeded` | ✅ Passed |
| `TC-A21` | `monthlyBudgetAndNoLimitSummary` | `CLNR-10`: границы месяца, игнорирование записей прошлого месяца, `.noLimit` и прогноз по плану меню при нулевых фактических тратах | ✅ Passed |
| `TC-A23` | `wasteRecordLossAndPeriodSummary` | `CLNR-11`: расчёт потерь (`lastPricePerBaseUnit × qty`, `0` без цены), авто-причина `.expired` / `.spoiled`, фильтрация по неделе/месяцу, исключение `deletedAt != nil`, `shareOfSpent` | ✅ Passed |

---

## Smoke UI-автотесты (`Coolinar/CoolinarUITests/CoolinarSmokeUITests.swift`)

> Запускаются с флагами `-UITestMode` / `-UITestShowOnboarding`: in-memory `SwiftData`, отдельный `householdID`, без чтения/записи `UserDefaults`, Keychain и без сети Supabase.

| ID | Метод теста | Сценарий | Время (последний прогон) | Статус |
|---|---|---|---|---|
| `TC-A12` | `test01_OnboardingFlowLeadsToHome` | 3-шаговый онбординг («Далее» → «Далее» → «Начать пользоваться») → отображаются 4 вкладки `TabView` | ~11 с | ✅ Passed |
| `TC-A13` | `test02_PantryAddEditAndDeleteProduct` | Запасы: добавление «Абрикос» (500 г) → увеличение (+50 г → 550 г) → удаление с подтверждением → пустое состояние | ~29 с | ✅ Passed |
| `TC-A14` | `test03_RecipeToMenuGeneratesShoppingDeficit` | Создание рецепта «Apricot Tart» (100 г «Абрикос») → добавление на завтрак → проверка дефицита `100 г` в «Покупках» | ~36 с | ✅ Passed |
| `TC-A15` | `test04_ShoppingToPantryAndCookingDeduction` | Рецепт → завтрак → отметка покупки с ценой `15` → «В запасы» (`100 г`) → готовка → «Готово 1 из 1» и списание в `0` («Холодильник пуст») | ~63 с | ✅ Passed |
| `TC-A16` | `test05_PantrySwitchingWeightedAndPieceProductsResetsState` | Регрессия `CLNR-16`: переключение между весовым («Абрикос», `500 г`) и штучным («Ананасы консервированные», `1 шт`) продуктом и обратно сбрасывает `@State` карточки (единицы и остаток) | ~35 с | ✅ Passed |
| `TC-A19` | `test06_QuickAddProductToMenuDeductsPantryAndShowsKBJU` | `CLNR-9`: добавление «Абрикос» (`500 г`) в Запасы → быстрое добавление в завтрак (режим «Продукт», `100 г`, списание) → слот, `Готово 1 из 1`, `КБЖУ ДНЯ` → остаток `400 г` в Запасах | ~38 с | ✅ Passed |
| `TC-A22` | `test07_BudgetLimitConfigurationAndProgressDisplay` | `CLNR-10`: Профиль → «Бюджет и статистика» → недельный лимит `100 BYN` (проверка метрик) → месячный лимит `400 BYN` → возврат на неделю (`100 BYN` сохранён независимо) | ~30 с | ✅ Passed |
| `TC-A24` | `test08_SpoiledProductRecordsWasteLossInBudget` | `CLNR-11`: добавление «Абрикос» (`500 г`, `10 BYN/кг` = `5 BYN`) → удаление «Испортилось / выброшено» → проверка потери `5 BYN` в «Бюджет и статистика» | ~33 с | ✅ Passed |
