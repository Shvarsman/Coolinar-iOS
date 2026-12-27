---
id: TC-A04
type: auto
layer: Unit
feature: "05. Готовка"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.costAndCookingFlow"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A04 · Себестоимость, готовка партии и расход порций

## Сценарий проверки
Оценка себестоимости на N порций, атомарное списание ингредиентов при готовке партии и расход порций `PreparedDish`.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.costAndCookingFlow`
- Время: `<0.01 с`
