---
id: TC-A25
type: auto
layer: Unit
feature: "10. Уведомления"
issue: CLNR-12
status: passed
last_run: 2026-12-26
duration: "<0.01 с"
test_method: "CoolinarDomainTests.expirationNotificationsGroupingAndFallback"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A25 · Планирование, группировка и fallback уведомлений о сроках

## Сценарий проверки
Проверяет `ExpirationNotificationPlanner.buildNotifications`:
- при выключенных уведомлениях возвращает `[]`;
- группирует несколько продуктов с одной датой срабатывания в одно уведомление;
- при `leadDays = 2` делает fallback на утро дня истечения для продукта на завтра;
- игнорирует просроченные, нулевые и удалённые позиции;
- соблюдает лимит `maxNotifications`.

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.expirationNotificationsGroupingAndFallback`
- Время: `<0.01 с`
