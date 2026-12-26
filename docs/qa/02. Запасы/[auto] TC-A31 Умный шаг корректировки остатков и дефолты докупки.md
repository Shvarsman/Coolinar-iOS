---
id: TC-A31
type: auto
layer: Unit
feature: "02. Запасы"
issue: CLNR-15
status: passed
last_run: 2026-12-26
test_method: "CoolinarDomainTests.pantryQuickAdjustmentAndRestockDefaults"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A31 · Умный шаг корректировки остатков и дефолты докупки

## Сценарий проверки
1. `quickAdjustmentStep`: `100` для `.gram` и `.milliliter`, `1` для `.piece`.
2. `quickAdjustFridgeItem`: `+1`/`-1` корректирует остаток на соответствующий шаг, обновляет `updatedAt` и ограничивает результат нулём (`50 мл - 100 мл -> 0`).
3. `defaultRestockQuantity`: `.gram` → `(500, .gram)`, `.milliliter` → `(1000, .liter)`, `.piece` → `(1, .piece)`.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.pantryQuickAdjustmentAndRestockDefaults`
- Время: `0.001 с` (весь пакет `20/20` — `0.007 с`)
