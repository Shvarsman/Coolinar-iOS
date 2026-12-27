---
id: TC-A01
type: auto
layer: Unit
feature: "02. Запасы"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.unitConversion"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A01 · Конвертация единиц измерения

## Сценарий проверки
Точность конвертации кг↔г, л↔мл, шт; отказ для несовместимых размерностей и оценочных единиц (`pinch`, `toTaste`).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.unitConversion`
- Время: `<0.01 с`
