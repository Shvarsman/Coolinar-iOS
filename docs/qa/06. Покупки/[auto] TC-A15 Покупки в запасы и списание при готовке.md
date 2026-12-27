---
id: TC-A15
type: auto
layer: XCUITest
feature: "06. Покупки"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "~63 с"
test_method: "CoolinarSmokeUITests.test04_ShoppingToPantryAndCookingDeduction"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A15 · Покупки в запасы и списание при готовке

## Сценарий проверки
Рецепт → завтрак → отметка покупки с ценой `15` → «В запасы» (`100 г`) → готовка → «Готово 1 из 1» и списание в `0` («Холодильник пуст»).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=BE874239-AAD3-46CF-A9A5-2D7D554720CC'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarSmokeUITests.test04_ShoppingToPantryAndCookingDeduction`
- Время: `~63 с`
