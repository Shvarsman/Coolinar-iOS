---
id: TC-A34
type: auto
layer: XCUITest
feature: "04. Главная и Меню"
issue: CLNR-18
status: passed
last_run: 2026-12-26
duration: "42.5 с"
test_method: "CoolinarSmokeUITests.test13_ChronologicalAvailabilityAcrossDays"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A34 · Хронологический дефицит при нехватке запасов на второй слот

## Сценарий проверки
1. Добавить «Ананасы консервированные» (`1 шт`) в «Запасы».
2. На «Главной» перейти на «Следующая неделя» (автосписание выключено).
3. Добавить `1 шт` на завтрак → проверить подпись дня `"Готово 0 из 1"`.
4. Добавить ещё `1 шт` на обед того же дня → подпись дня меняется на `"Готово 0 из 2 · Не хватает продуктов"`.
5. Вернуться в «Запасы» и убедиться, что реальный остаток по-прежнему `"1 шт"`.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=C725D036-A644-4737-B70E-4667AA8005AF'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`, симулятор `iPhone 15`, `iOS 27.2`)
- Метод: `CoolinarSmokeUITests.test13_ChronologicalAvailabilityAcrossDays`
- Время: `42.529 с` (весь набор `13/13` — `453.669 с`, `0 failures`)
