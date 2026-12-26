---
id: TC-A33
type: auto
layer: Unit
feature: "04. Главная и Меню"
issue: CLNR-18
status: passed
last_run: 2026-12-26
test_method: "CoolinarDomainTests.chronologicalAvailabilityReservesStockAcrossDays"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A33 · Хронологическое бронирование остатков по дням и приёмам пищи

## Сценарий проверки
1. Дома `3 шт` яблок → завтра «Шарлотка» (`3 шт`) получает `.readyToCook`, послезавтра яблоко (`1 шт`) получает `.missingIngredients(count: 1)`.
2. Дома `300 г` курицы → завтрак (`200 г`) получает `.readyToCook`, ужин того же дня (`200 г`) получает `.missingIngredients(count: 1)`.
3. Вчерашний `.planned`, уже приготовленный/съеденный (`.consumed`) и мягко удалённый (`deletedAt != nil`) слоты не участвуют в бронировании и не отбирают остатки у будущих планов.
4. Исходные `FridgeItem` не изменяются.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.chronologicalAvailabilityReservesStockAcrossDays`
- Время: `0.001 с` (весь пакет `21/21` — `0.007 с`)
