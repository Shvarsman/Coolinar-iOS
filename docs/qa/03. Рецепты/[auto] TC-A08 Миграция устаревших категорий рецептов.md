---
id: TC-A08
type: auto
layer: Unit
feature: "03. Рецепты"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.legacyRecipeCategoryMapping"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A08 · Миграция устаревших категорий рецептов

## Сценарий проверки
Миграция устаревших raw-значений `RecipeCategory` в 12 актуальных категорий рецептов.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.legacyRecipeCategoryMapping`
- Время: `<0.01 с`
