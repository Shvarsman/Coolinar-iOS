---
id: TC-A06
type: auto
layer: Unit
feature: "04. Главная и Меню"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.smartPlannerVariety"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A06 · Разнообразие в умном планировщике меню

## Сценарий проверки
`SmartPlannerEngine` в режиме разнообразия не повторяет рецепты, когда доступных блюд достаточно.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.smartPlannerVariety`
- Время: `<0.01 с`
