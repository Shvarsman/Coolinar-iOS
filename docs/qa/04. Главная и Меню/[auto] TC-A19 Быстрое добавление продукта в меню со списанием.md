---
id: TC-A19
type: auto
layer: XCUITest
feature: "04. Главная и Меню"
issue: CLNR-9
status: passed
last_run: 2026-12-26
duration: "~38 с"
test_method: "CoolinarSmokeUITests.test06_QuickAddProductToMenuDeductsPantryAndShowsKBJU"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A19 · Быстрое добавление продукта в меню со списанием

## Сценарий проверки
Добавление «Абрикос» (`500 г`) в Запасы → быстрое добавление в завтрак (режим «Продукт», `100 г`, списание) → слот, `Готово 1 из 1`, карточка `КБЖУ ДНЯ` → остаток `400 г` в Запасах.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=BE874239-AAD3-46CF-A9A5-2D7D554720CC'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarSmokeUITests.test06_QuickAddProductToMenuDeductsPantryAndShowsKBJU`
- Время: `~38 с`
