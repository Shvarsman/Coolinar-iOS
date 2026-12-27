---
id: TC-A30
type: auto
layer: XCUITest
feature: "03. Рецепты"
issue: CLNR-14
status: passed
last_run: 2026-12-26
duration: "30.1 с"
test_method: "CoolinarSmokeUITests.test11_ImportRecipeFromTextAndSave"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A30 · Импорт рецепта из текста в редакторе и сохранение

## Сценарий проверки
1. Открыть вкладку «Рецепты» → «Новый рецепт» → нажать «Вставить из текста» (`recipeEditor.importTextButton`).
2. Ввести текст рецепта `Apple Smoothie` с `Apple - 200 g`, `Banana - 150 g` и двумя шагами в `recipeImport.textEditor`.
3. Нажать «Распознать рецепт» (`recipeImport.parseButton`) и убедиться, что продукты сопоставлены с каталогом (`Яблоко`, `Банан`).
4. Нажать «Заполнить рецепт» (`recipeImport.applyButton`), проверить заполненное название и ингредиенты в `RecipeEditorView`, сохранить и убедиться, что `Apple Smoothie` появился в списке рецептов.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=C725D036-A644-4737-B70E-4667AA8005AF'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`, симулятор `iPhone 15`, `iOS 27.2`)
- Метод: `CoolinarSmokeUITests.test11_ImportRecipeFromTextAndSave`
- Время: `30.093 с`
