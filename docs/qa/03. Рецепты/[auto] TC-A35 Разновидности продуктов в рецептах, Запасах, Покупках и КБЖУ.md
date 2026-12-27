---
id: TC-A35
type: auto
layer: Unit
feature: "03. Рецепты"
issue: CLNR-22
status: passed
last_run: 2026-12-26
test_method: "CoolinarDomainTests.productVariantsInRecipesPantryShoppingAndNutrition"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A35 · Разновидности продуктов в рецептах, Запасах, Покупках и КБЖУ

## Сценарий проверки
1. Дома `3.2%` (`200 мл`, истекает раньше) и `1.5%` (`500 мл`, ⭐ `isDefaultChoice`, истекает позже). `2.5%` нет.
2. Рецепт с `variantID == nil` («Любое») покрывается суммой `700 мл`, а строгий рецепт с `2.5%` получает `.missingIngredients(count: 1)`.
3. Списание «Любое» сначала тратит `3.2%` (ближайший срок), затем `100 мл` из `1.5%`.
4. `ShoppingListCalculator` формирует дефицит строго на `Молоко коровье (2.5%)` (`200 мл`).
5. `NutritionEngine` считает точные КБЖУ по `variantID`, а для «Любое» берёт ⭐ привычный вариант `1.5%`.
6. `evaluateChronologicalAvailability` корректно разделяет бронирование строгого варианта и «Любое».

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.productVariantsInRecipesPantryShoppingAndNutrition`
- Время: `0.001 с` (весь пакет `22/22` — `0.007 с`)
