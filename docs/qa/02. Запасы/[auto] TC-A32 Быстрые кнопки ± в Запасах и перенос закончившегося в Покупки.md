---
id: TC-A32
type: auto
layer: XCUITest
feature: "02. Запасы"
issue: CLNR-15
status: passed
last_run: 2026-12-26
duration: "32.8 с"
test_method: "CoolinarSmokeUITests.test12_PantryQuickStepperAndFinishedToShopping"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A32 · Быстрые кнопки ± в Запасах и перенос закончившегося в Покупки

## Сценарий проверки
1. Добавить «Абрикос» (`500 г`) в «Запасы».
2. Нажать `pantry.plus.Абрикос` → проверить значение `600 г`; нажать `pantry.minus.Абрикос` → `500 г`.
3. Добавить «Ананасы консервированные» (`1 шт`), нажать `pantry.minus.Ананасы консервированные` → появляется баннер «Закончилось» с кнопкой `pantry.banner.addToShoppingButton`.
4. Нажать `pantry.banner.addToShoppingButton` → появляется статус `pantry.banner.addedToShoppingLabel`.
5. Перейти на вкладку «Покупки» и убедиться, что «Ананасы консервированные» добавлены в список.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=C725D036-A644-4737-B70E-4667AA8005AF'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`, симулятор `iPhone 15`, `iOS 27.2`)
- Метод: `CoolinarSmokeUITests.test12_PantryQuickStepperAndFinishedToShopping`
- Время: `32.837 с` (весь набор `12/12` — `416.162 с`, `0 failures`)
