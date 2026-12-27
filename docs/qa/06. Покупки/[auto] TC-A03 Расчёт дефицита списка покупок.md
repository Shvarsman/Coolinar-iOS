---
id: TC-A03
type: auto
layer: Unit
feature: "06. Покупки"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.shoppingListCalculation"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A03 · Расчёт дефицита списка покупок

## Сценарий проверки
Расчёт дефицита покупок с вычетом запасов и готовых блюд + напоминания «по вкусу» (только если продукта нет дома).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.shoppingListCalculation`
- Время: `<0.01 с`
