---
id: TC-A36
type: auto
layer: XCUITest
feature: "03. Рецепты"
issue: CLNR-22
status: passed
last_run: 2026-12-26
duration: "55.3 с"
test_method: "CoolinarSmokeUITests.test14_ProductVariantsStrictVsAnyInRecipeAndShopping"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A36 · Строгая разновидность в рецепте формирует дефицит при другом варианте дома

## Сценарий проверки
1. В «Запасах» найти `Cow's milk` («Молоко коровье»), выбрать разновидность `3.2%` и сохранить → проверить строку `Молоко коровье · 3.2%`.
2. Создать рецепт `Strict Milk` с ингредиентом «Молоко коровье» и разновидностью `2.5%`.
3. Добавить рецепт в завтрак на «Главной».
4. Открыть «Покупки» и убедиться, что появился дефицит именно `Молоко коровье (2.5%)`.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=C725D036-A644-4737-B70E-4667AA8005AF'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`, симулятор `iPhone 15`, `iOS 27.2`)
- Метод: `CoolinarSmokeUITests.test14_ProductVariantsStrictVsAnyInRecipeAndShopping`
- Время: `55.331 с` (весь набор `14/14` — `525.721 с`, `0 failures`)
