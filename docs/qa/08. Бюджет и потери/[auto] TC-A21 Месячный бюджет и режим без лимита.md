---
id: TC-A21
type: auto
layer: Unit
feature: "08. Бюджет и потери"
issue: CLNR-10
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.monthlyBudgetAndNoLimitSummary"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A21 · Месячный бюджет и режим без лимита

## Сценарий проверки
Границы месяца, игнорирование записей прошлого месяца, `.noLimit` и прогноз по плану меню при нулевых фактических тратах.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.monthlyBudgetAndNoLimitSummary`
- Время: `<0.01 с`
