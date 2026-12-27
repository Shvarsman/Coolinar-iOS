---
id: TC-A26
type: auto
layer: XCUITest
feature: "10. Уведомления"
issue: CLNR-12
status: passed
last_run: 2026-12-26
duration: "~32 с"
test_method: "CoolinarSmokeUITests.test09_ExpirationNotificationSettingsInProfile"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A26 · Настройка уведомлений о сроках годности в Профиле

## Сценарий проверки
1. Добавляет «Абрикос» (`500 г`) в «Запасы» с включённым сроком годности (+7 дней по умолчанию).
2. Открывает «Профиль» и включает переключатель `Напоминания о сроке годности`.
3. Проверяет отображение `Предупреждать за`, `Время напоминания` и счётчика **`Запланировано уведомлений: 1`**.
4. Выключает переключатель и проверяет, что счётчик скрывается.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=BE874239-AAD3-46CF-A9A5-2D7D554720CC' \
  -only-testing:CoolinarUITests/CoolinarSmokeUITests/test09_ExpirationNotificationSettingsInProfile
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarSmokeUITests.test09_ExpirationNotificationSettingsInProfile`
- Время: `~32 с`
