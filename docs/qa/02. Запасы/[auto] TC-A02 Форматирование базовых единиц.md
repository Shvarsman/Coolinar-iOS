---
id: TC-A02
type: auto
layer: Unit
feature: "02. Запасы"
issue: CLNR-5
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.unitFormatting"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A02 · Форматирование базовых единиц

## Сценарий проверки
Форматирование базовых единиц в читаемый вид (`1.5 кг`, `450 г`, `2 л`, `4 шт`).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.unitFormatting`
- Время: `<0.01 с`
