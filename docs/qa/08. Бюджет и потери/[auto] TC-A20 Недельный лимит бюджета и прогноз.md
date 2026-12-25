---
id: TC-A20
type: auto
layer: Unit
feature: "08. Бюджет и потери"
issue: CLNR-10
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.weeklyBudgetProgressAndForecast"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A20 · Недельный лимит бюджета и прогноз

## Сценарий проверки
Границы недели Пн–Вс, отсечение трат прошлой недели, `remainingTotal`, `remainingPerDay`, `paceProjection`, `planProjection`, состояния `.onTrack` / `.warning` / `.exceeded`.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.weeklyBudgetProgressAndForecast`
- Время: `<0.01 с`
