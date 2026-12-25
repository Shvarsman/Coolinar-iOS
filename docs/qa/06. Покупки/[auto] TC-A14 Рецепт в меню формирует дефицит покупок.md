---
id: TC-A14
type: auto
layer: XCUITest
feature: "06. Покупки"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "~36 с"
test_method: "CoolinarSmokeUITests.test03_RecipeToMenuGeneratesShoppingDeficit"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A14 · Рецепт в меню формирует дефицит покупок

## Сценарий проверки
Создание рецепта «Apricot Tart» (100 г «Абрикос») → добавление на завтрак → проверка дефицита `100 г` в «Покупках».

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=BE874239-AAD3-46CF-A9A5-2D7D554720CC'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarSmokeUITests.test03_RecipeToMenuGeneratesShoppingDeficit`
- Время: `~36 с`
