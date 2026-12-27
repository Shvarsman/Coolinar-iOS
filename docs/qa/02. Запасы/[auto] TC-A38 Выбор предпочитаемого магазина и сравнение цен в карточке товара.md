---
id: TC-A38
type: auto
layer: XCUITest
feature: "02. Запасы"
issue: CLNR-19
status: passed
last_run: 2026-12-26
duration: "57.3 с"
test_method: "CoolinarSmokeUITests.test15_PreferredStoreAndProductCardStorePricesSummary"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A38 · Выбор предпочитаемого магазина и сравнение цен в карточке товара

## Сценарий проверки
1. В «Профиле» выбрать предпочитаемый магазин `Green` через `profile.preferredStorePicker`, закрыть и снова открыть «Профиль» — убедиться, что выбор сохранился.
2. В «Запасах» открыть «Добавить» → найти `Cow's milk` → открыть карточку «Молоко коровье» → выбрать разновидность `2.5%`.
3. Проверить наличие средней цены `productCard.avgStorePriceLabel` (`2.37 BYN/л`).
4. Раскрыть `productCard.storePricesDisclosure` → убедиться, что отображаются бейдж `productCard.cheapestStoreBadge` («Выгоднее») и самый дешёвый магазин `Хит!`.
5. Переключиться на `Безлактозное` → убедиться, что средняя цена изменилась (варианты не смешиваются).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=C725D036-A644-4737-B70E-4667AA8005AF'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`, симулятор `iPhone 15`, `iOS 27.2`)
- Метод: `CoolinarSmokeUITests.test15_PreferredStoreAndProductCardStorePricesSummary`
- Время: `57.313 с` (остальные `test01`–`test14` прошли на той же сборке приложения с `0 failures`)
