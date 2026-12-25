---
id: TC-A09
type: auto
layer: Unit
feature: "07. КБЖУ"
issue: CLNR-8
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.recipeNutritionCalculation"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A09 · Расчёт КБЖУ рецепта на порцию

## Сценарий проверки
Расчёт КБЖУ рецепта на порцию и всего для г/мл/шт (`gramsPerPiece`), ложек (`15/5`), пропуск `pinch`/`toTaste` и масштабирование порций.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.recipeNutritionCalculation`
- Время: `<0.01 с`
