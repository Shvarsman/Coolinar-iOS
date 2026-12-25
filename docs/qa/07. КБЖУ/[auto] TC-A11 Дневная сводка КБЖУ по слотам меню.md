---
id: TC-A11
type: auto
layer: Unit
feature: "07. КБЖУ"
issue: CLNR-8
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.dayNutritionSummary"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A11 · Дневная сводка КБЖУ по слотам меню

## Сценарий проверки
Дневная сводка КБЖУ по слотам меню: `perServingSum` (по 1 порции блюда) и `totalPlanned` (все порции).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.dayNutritionSummary`
- Время: `<0.01 с`
