---
id: TC-A23
type: auto
layer: Unit
feature: "08. Бюджет и потери"
issue: CLNR-11
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.wasteRecordLossAndPeriodSummary"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A23 · Расчёт потерь и сводка порчи за период

## Сценарий проверки
`makeWasteRecord` (`lastPricePerBaseUnit × qty`, `0` без цены, авто-причина `.expired` / `.spoiled`) и `summarizeWaste` (фильтрация по неделе/месяцу, исключение `deletedAt != nil`, `shareOfSpent`).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.wasteRecordLossAndPeriodSummary`
- Время: `<0.01 с`
