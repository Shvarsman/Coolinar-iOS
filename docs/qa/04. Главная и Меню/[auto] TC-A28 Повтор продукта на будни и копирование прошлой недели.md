---
id: TC-A28
type: auto
layer: XCUITest
feature: "04. Главная и Меню"
issue: CLNR-13
status: passed
last_run: 2026-12-26
duration: "40.8 с"
test_method: "CoolinarSmokeUITests.test10_RepeatSlotOnWeekdaysAndCopyPreviousWeek"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A28 · Повтор продукта на будни и копирование прошлой недели

## Сценарий проверки
1. На вкладке «Главная» добавить «Абрикос» (`100 г`) из каталога на завтрак.
2. Открыть меню слота `menu.slotMenu.Абрикос` → «Повторить на дни…» → подтвердить пресет «Будни (Пн–Пт)» (`menu.repeat.confirmButton`).
3. Проверить появление тоста `Добавлено в меню: ...`.
4. Через меню `menu.moreActionsButton` перейти на «Следующая неделя» и нажать «Скопировать прошлую неделю».
5. Проверить появление тоста `Скопировано с прошлой недели: ...`.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=BE874239-AAD3-46CF-A9A5-2D7D554720CC' \
  -parallel-testing-enabled YES \
  -maximum-concurrent-test-simulator-destinations 3
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarSmokeUITests.test10_RepeatSlotOnWeekdaysAndCopyPreviousWeek`
- Время: `40.785 с` (весь набор `10/10`: `test01`–`test09` в общем прогоне, `test10` повторён точечно после фикса времени тоста и атомарного предиката ожидания)
