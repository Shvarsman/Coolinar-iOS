---
id: TC-A13
type: auto
layer: XCUITest
feature: "02. Запасы"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "~29 с"
test_method: "CoolinarSmokeUITests.test02_PantryAddEditAndDeleteProduct"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A13 · Добавление, редактирование и удаление продукта

## Сценарий проверки
Запасы: добавление «Абрикос» (500 г) → увеличение (+50 г → 550 г) → удаление с подтверждением → пустое состояние «Холодильник пуст».

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=BE874239-AAD3-46CF-A9A5-2D7D554720CC'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarSmokeUITests.test02_PantryAddEditAndDeleteProduct`
- Время: `~29 с`
