---
id: TC-A07
type: auto
layer: Unit
feature: "05. Готовка"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.multiDishDeduction"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A07 · Атомарное списание общих ингредиентов

## Сценарий проверки
Атомарное списание общих ингредиентов сразу для нескольких блюд с ограничением остатка нулём.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.multiDishDeduction`
- Время: `<0.01 с`
