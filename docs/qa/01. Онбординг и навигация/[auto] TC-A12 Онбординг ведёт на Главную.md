---
id: TC-A12
type: auto
layer: XCUITest
feature: "01. Онбординг и навигация"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "~13 с"
test_method: "CoolinarSmokeUITests.test01_OnboardingFlowLeadsToHome"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A12 · Онбординг ведёт на Главную

## Сценарий проверки
3-шаговый онбординг («Далее» → «Далее» → «Начать пользоваться») → отображаются 4 вкладки `TabView`: Главная, Запасы, Покупки, Рецепты.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=BE874239-AAD3-46CF-A9A5-2D7D554720CC'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarSmokeUITests.test01_OnboardingFlowLeadsToHome`
- Время: `~13 с`
