---
id: TC-A24
type: auto
layer: XCUITest
feature: "08. Бюджет и потери"
issue: CLNR-11
status: passed
last_run: 2026-12-26
duration: "~33 с"
test_method: "CoolinarSmokeUITests.test08_SpoiledProductRecordsWasteLossInBudget"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A24 · Списание испорченного продукта попадает в бюджет

## Сценарий проверки
Добавление «Абрикос» (`500 г`, `10 BYN/кг` = `5 BYN`) → удаление «Испортилось / выброшено» → проверка «Холодильник пуст» → проверка потери `5 BYN` в «Бюджет и статистика».

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=BE874239-AAD3-46CF-A9A5-2D7D554720CC'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarSmokeUITests.test08_SpoiledProductRecordsWasteLossInBudget`
- Время: `~33 с`
