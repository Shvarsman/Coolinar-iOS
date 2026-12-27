---
id: TC-A17
type: auto
layer: Unit
feature: "04. Главная и Меню"
issue: CLNR-9
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.productSlotNutritionAndDaySummary"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A17 · КБЖУ отдельного продукта и сводка дня

## Сценарий проверки
Расчёт `estimateProductNutrition` (г, мл, шт с `gramsPerPiece`, пропуск шт без веса) и `summarizeDayNutrition` на смеси «рецепт + Творог 200 г + Банан 1 шт».

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.productSlotNutritionAndDaySummary`
- Время: `<0.01 с`
