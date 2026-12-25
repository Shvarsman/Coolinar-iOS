---
id: TC-A16
type: auto
layer: XCUITest
feature: "02. Запасы"
issue: CLNR-16
status: passed
last_run: 2026-12-26
duration: "~36 с"
test_method: "CoolinarSmokeUITests.test05_PantrySwitchingWeightedAndPieceProductsResetsState"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A16 · Сброс состояния карточки при смене товара

## Сценарий проверки
Регрессия `CLNR-16`: переключение между весовым («Абрикос», `500 г`) и штучным («Ананасы консервированные», `1 шт`) продуктом и обратно сбрасывает `@State` карточки (единицы и остаток).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=BE874239-AAD3-46CF-A9A5-2D7D554720CC'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarSmokeUITests.test05_PantrySwitchingWeightedAndPieceProductsResetsState`
- Время: `~36 с`
