---
id: TC-A27
type: auto
layer: Unit
feature: "04. Главная и Меню"
issue: CLNR-13
status: passed
last_run: 2026-12-26
test_method: "CoolinarDomainTests.menuTemplateRepeatAndCopyPreviousWeek"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A27 · Повторение слота на дни и копирование прошлой недели

## Сценарий проверки
1. `MenuTemplateEngine.weekDates(for: [1,2,3,4,5], around: wednesday)` возвращает даты Пн–Пт внутри текущей недели.
2. `repeatSlot` для рецепта создаёт `4` новых слота (пропуская дубликат среды), назначает новые `UUID`, сбрасывает `status` в `.planned` и очищает `preparedDishID`.
3. `repeatSlot` для продуктового слота сохраняет `productID` и `productQuantityInBaseUnit`, пропуская дубликат и сбрасывая `.consumed` → `.planned`.
4. `copyPreviousWeek` сдвигает активные слоты прошлой недели на `+7` дней, игнорирует soft-deleted и уже существующие дубликаты, сбрасывает статус в `.planned` и идемпотентно возвращает пустой массив при повторном вызове.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.menuTemplateRepeatAndCopyPreviousWeek`
- Время: `0.001 с` (весь пакет `18/18` — `0.003 с`)
