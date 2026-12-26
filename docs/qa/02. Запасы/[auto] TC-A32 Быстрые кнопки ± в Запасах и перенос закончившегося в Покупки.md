---
id: TC-A32
type: auto
layer: XCUITest
feature: "02. Запасы"
issue: CLNR-15
status: passed
last_run: 2026-12-27
duration: "40.8 с"
test_method: "CoolinarSmokeUITests.test12_PantryQuickStepperAndFinishedToShopping"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A32 · Свайп «Закончилось» → «В покупки» и «Отменить» с откатом

## Сценарий проверки
1. Добавить «Абрикос» (`500 г`) и «Ананасы консервированные» (`1 шт`) в «Запасы».
2. Свайп вправо «Закончилось» на «Абрикос» → нажать «В покупки» → убедиться, что статус изменился на «В покупках ✓».
3. Нажать «Отменить» → убедиться, что «Абрикос» вернулся в «Запасы».
4. Свайп вправо «Закончилось» на «Ананасы консервированные» → нажать «В покупки».
5. Перейти в «Покупки» и убедиться, что «Ананасы консервированные» добавлены, а отменённого «Абрикоса» нет.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=C725D036-A644-4737-B70E-4667AA8005AF' \
  -only-testing:CoolinarUITests/CoolinarSmokeUITests/test12_PantryQuickStepperAndFinishedToShopping
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-27`, симулятор `iPhone 15`, `iOS 27.2`)
- Метод: `CoolinarSmokeUITests.test12_PantryQuickStepperAndFinishedToShopping`
- Время: `40.761 с` (прогон 6 тестов `test02`, `test05`, `test12`, `test14`, `test15`, `test16` — `239.061 с`, `0 failures`)
