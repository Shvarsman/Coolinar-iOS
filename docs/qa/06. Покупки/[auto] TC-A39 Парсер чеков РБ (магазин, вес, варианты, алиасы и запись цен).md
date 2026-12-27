---
id: TC-A39
type: auto
layer: Unit
feature: "06. Покупки"
issue: CLNR-20
status: passed
last_run: 2026-12-26
test_method: "CoolinarDomainTests.receiptTextParserMatchesStoresProductsVariantsAndAliases"
tags:
  - qa
  - auto
  - unit
---

# [auto] TC-A39 · Парсер чеков РБ (магазин, вес, варианты, алиасы и запись цен)

## Сценарий проверки
1. Разбор многострочного чека `ООО «САНТА РИТЕЙЛ»` с фильтрацией служебных строк (`ИТОГО К ОПЛАТЕ`, `СПАСИБО ЗА ПОКУПКУ`), автоопределением магазина `Санта`, даты и итоговой суммы `7.15`.
2. Двухстрочные позиции СККО: `МОЛОКО САВУШКИН 2,5% 900МЛ` + `2 x 2.15 = 4.30` → `1800 мл`, `4.30 BYN`, точный `variantID = 2.5%`; `ЯБЛ. ГОЛДЕН ВЕС.` + `0.750 кг x 3.80 = 2.85` → `750 г`, `2.85 BYN`.
3. `buildCommitPlan`: формирует `FridgeItem` (2), `PurchaseRecord` (2), `StoreProductPrice` (`source == .receipt`, привязано к `householdID` и `storeID`), и добавляет алиас в `updatedVariants`.
4. Повторный парсинг сокращённой строки с обученным алиасом → 100% автоузнавание (`confidence == 1.0`).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --package-path Packages/CoolinarDomain
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`)
- Метод: `CoolinarDomainTests.receiptTextParserMatchesStoresProductsVariantsAndAliases`
- Время: `0.004 с` (весь пакет `24/24` — `0.007 с`)
