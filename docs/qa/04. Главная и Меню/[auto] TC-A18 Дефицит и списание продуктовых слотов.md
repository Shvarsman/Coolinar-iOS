---
id: TC-A18
type: auto
layer: Unit
feature: "04. Главная и Меню"
issue: CLNR-9
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.productSlotShoppingDeficitAndDeduction"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A18 · Дефицит и списание продуктовых слотов

## Сценарий проверки
Дефицит в «Покупках» для `.planned` и пропуск `.consumed` продуктовых слотов + `deductProduct` (с clamp до `0`) и `restoreProduct`.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.productSlotShoppingDeficitAndDeduction`
- Время: `<0.01 с`
