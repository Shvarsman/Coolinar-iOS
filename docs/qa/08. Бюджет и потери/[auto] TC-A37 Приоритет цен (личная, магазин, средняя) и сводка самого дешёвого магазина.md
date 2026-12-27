---
id: TC-A37
type: auto
layer: Unit
feature: "08. Бюджет и потери"
issue: CLNR-19
status: passed
last_run: 2026-12-26
test_method: "CoolinarDomainTests.storePriceResolutionAndCheapestSummary"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A37 · Приоритет цен (личная, магазин, средняя) и сводка самого дешёвого магазина

## Сценарий проверки
1. Без личной цены и без выбранного магазина `StorePriceEngine.resolveUnitPrice` возвращает среднюю цену по всем магазинам (для `variantID == nil` использует ⭐ привычный вариант `1.5%`).
2. При выбранном магазине (`Green`) выбирается цена этого магазина выше средней по всем.
3. При наличии свежей личной цены (`FridgeItem.lastPricePerBaseUnit`) личная цена имеет приоритет над ценой выбранного магазина.
4. `StorePriceEngine.summarizePrices` не смешивает `1.5%` и `Безлактозное`, сортирует магазины по возрастанию цены и выделяет самый дешёвый магазин флагом `isCheapest`.
5. `CostAndDeductionEngine.estimateRecipeCost` и `ShoppingListCalculator.calculate` учитывают `storePrices` и `preferredStoreID`.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.storePriceResolutionAndCheapestSummary`
- Время: `0.001 с` (весь пакет `23/23` — `0.007 с`)
