---
id: TC-A40
type: auto
layer: XCUITest
feature: "06. Покупки"
issue: CLNR-20
status: passed
last_run: 2026-12-26
duration: "34.5 с"
test_method: "CoolinarSmokeUITests.test16_ReceiptScannerImportUpdatesPantryAndStorePrices"
tags:
  - qa
  - auto
  - xcuitest
---

# [auto] TC-A40 · Импорт чека пополняет Запасы и обновляет цены магазина в карточке товара

## Сценарий проверки
1. На вкладке «Покупки» нажать `shopping.scanReceiptButton`.
2. Ввести текст чека `САНТА РИТЕЙЛ` с позициями `Молоко 2.5% 1000 мл 1.85` и `Яблоко 500 г 1.90` в `receiptScanner.rawTextEditor`, нажать `receiptScanner.parseTextButton`.
3. Проверить, что магазин автоопределён как `Санта` (`receiptScanner.detectedStoreLabel`), и нажать `receiptScanner.confirmButton`.
4. Перейти в «Запасы» → убедиться, что появились `Молоко коровье · 2.5%` и `Яблоко`.
5. Открыть карточку `Молоко коровье · 2.5%` → раскрыть `productCard.storePricesDisclosure` → убедиться, что отображаются `Санта`, подпись `Из ваших чеков` и бейдж `productCard.cheapestStoreBadge` («Выгоднее»).

## Команда запуска
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -project Coolinar/Coolinar.xcodeproj \
  -scheme Coolinar \
  -destination 'platform=iOS Simulator,id=C725D036-A644-4737-B70E-4667AA8005AF'
```

## Результат последнего прогона
- Статус: ✅ **Passed** (`2026-12-26`, симулятор `iPhone 15`, `iOS 27.2`)
- Метод: `CoolinarSmokeUITests.test16_ReceiptScannerImportUpdatesPantryAndStorePrices`
- Время: `34.463 с` (полный прогон `16/16` — `601.562 с`, `0 failures`)
