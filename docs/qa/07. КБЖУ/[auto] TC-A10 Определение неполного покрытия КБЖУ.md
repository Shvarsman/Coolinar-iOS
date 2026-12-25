---
id: TC-A10
type: auto
layer: Unit
feature: "07. КБЖУ"
issue: CLNR-8
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.nutritionMissingDetection"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A10 · Определение неполного покрытия КБЖУ

## Сценарий проверки
Определение неполного покрытия КБЖУ при отсутствии данных у продукта или отсутствии `gramsPerPiece` у штучного.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.nutritionMissingDetection`
- Время: `<0.01 с`
