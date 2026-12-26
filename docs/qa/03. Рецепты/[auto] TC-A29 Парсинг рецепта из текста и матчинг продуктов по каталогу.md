---
id: TC-A29
type: auto
layer: Unit
feature: "03. Рецепты"
issue: CLNR-14
status: passed
last_run: 2026-12-26
test_method: "CoolinarDomainTests.recipeTextParserExtractsTitleIngredientsAndSteps"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A29 · Парсинг рецепта из текста и матчинг продуктов по каталогу

## Сценарий проверки
1. Структурированный русский рецепт с заголовками `Ингредиенты:` / `Приготовление:`, порциями (`3`), временем (`1 ч 15 мин`), описанием, склонениями (`Куриного филе — 300 г`, `Яйца — 2 шт`, `0,5 л молока`, `Соль по вкусу`, `1/2 ч. л. чёрного перца`), неизвестным продуктом (`Драконий фрукт` → `matchedProductID == nil`) и 3 шагами с разными префиксами (`1.`, `2)`, `Шаг 3:`).
2. Английский рецепт (`Apple Smoothie`, `Servings: 2`, `Apple - 200 g`, `Banana - 150 g`) с матчингом по `nameEn`.
3. Рецепт без заголовков секций и проверка пустой строки (`isEmpty == true`).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.recipeTextParserExtractsTitleIngredientsAndSteps`
- Время: `0.011 с` (весь пакет `19/19` — `0.011 с`)
