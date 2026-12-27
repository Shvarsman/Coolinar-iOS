---
id: TC-A22
type: auto
layer: XCUITest
feature: "08. Бюджет и потери"
issue: CLNR-10
status: passed
last_run: 2026-12-26
duration: "~30 с"
test_method: "CoolinarSmokeUITests.test07_BudgetLimitConfigurationAndProgressDisplay"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A22 · Настройка независимых лимитов недели и месяца

## Сценарий проверки
Профиль → «Бюджет и статистика» → недельный лимит `100 BYN` (проверка метрик) → месячный лимит `400 BYN` → возврат на неделю (`100 BYN` сохранён независимо).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=BE874239-AAD3-46CF-A9A5-2D7D554720CC'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarSmokeUITests.test07_BudgetLimitConfigurationAndProgressDisplay`
- Время: `~30 с`
