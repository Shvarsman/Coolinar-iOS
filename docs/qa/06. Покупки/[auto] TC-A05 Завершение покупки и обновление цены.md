---
id: TC-A05
type: auto
layer: Unit
feature: "06. Покупки"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.purchaseCompletion"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A05 · Завершение покупки и обновление цены

## Сценарий проверки
Завершение покупки: пополнение запаса, обновление `lastPricePerBaseUnit` и создание `PurchaseRecord`.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.purchaseCompletion`
- Время: `<0.01 с`
