# Реализованные экраны, шторки и алерты Coolinar (iOS)

**Актуально на:** 2026-12-19  
**Корневые вкладки:** `Главная` · `Запасы` · `Покупки` · `Рецепты`

---

## 0. Корневая навигация и Онбординг

### 1. `OnboardingView`
- **Файл:** [OnboardingView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Onboarding/OnboardingView.swift)
- **Что делает:** 3-шаговый онбординг при первом запуске (приветствие в едином flat-стиле с кнопкой входа в существующий аккаунт «Уже есть аккаунт? Войти», настройка порций по умолчанию, валюты, активных приёмов пищи и привычных дней готовки с сохранением в `PlannerSettings`).

### 2. `MainTabView`
- **Файл:** [MainTabView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Navigation/MainTabView.swift)
- **Тип:** Плавающий Liquid Glass `TabView` (iOS 27+) с 4 основными вкладками и реактивным скрытием дока на дочерних экранах (`isAtRoot`).

---

## 1. Раздел «Главная» (Меню и Календарь)

### 3. `TodayAndMenuView`
- **Файл:** [TodayAndMenuView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/TodayAndMenu/TodayAndMenuView.swift)
- **Что делает:**
  - Топбар без лишнего крупного заголовка: **Профиль** слева, кликабельный **«Месяц Год ⌄»** по центру (раскрывает/сворачивает сетку месяца), кнопка **«Сегодня»** (если выбрана не сегодняшняя дата) и **Умный помощник (`✨`)** справа.
  - Компактная полоса календаря с переключением недель/месяцев горизонтальным свайпом и цветными индикаторами (`olive` — продукты есть / всё готово, `warmAmber` — есть дефицит продуктов).
  - Информационная строка дня (`4 дек. · Готово X из Y`) и кнопка **`🔥 Готовить`**.
  - Единая компактная карточка меню дня (`Завтрак`, `Обед`, `Ужин`, `Перекус` из `PlannerSettings.enabledMealTypes`): пустые слоты открывают добавление рецепта, заполненные строки показывают миниатюру, порции, цену и статус (`✓` / `Есть` / `−N`), тап по строке открывает `RecipeDetailView`, а меню действий — смену статуса, порций, замену блюда и удаление.
  - Компактная лента **«Скоро истекает срок»** (показывается только при наличии скоропортящихся продуктов ≤ 3 дней).

### 4. `SmartPlannerSheet`, `AddMealSlotSheet` и `EditSlotServingsSheet`
- **Файлы:** [SmartPlannerSheet.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/TodayAndMenu/SmartPlannerSheet.swift), [TodayAndMenuView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/TodayAndMenu/TodayAndMenuView.swift)
- **Что делают:** автоподбор меню (с учётом активных приёмов пищи из профиля, предпросмотром с миниатюрами и быстрой заменой любого слота), добавление/замена блюда с поиском и фильтрами (`Могу сейчас`, `Избранное`), изменение числа порций слота.

---

## 2. Отдельный модуль «Готовка»

### 5. `CookingSetupView`
- **Файл:** [CookingSetupView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Cooking/CookingSetupView.swift)
- **Что делает:** выбор одного или нескольких блюд из меню (или «Можно приготовить сейчас») с настройкой количества порций перед стартом готовки.

### 6. `MultiRecipeCookingView`
- **Файл:** [MultiRecipeCookingView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Cooking/MultiRecipeCookingView.swift)
- **Что делает:** параллельная готовка 1+ блюд с верхними вкладками-переключателями (таймеры `StepTimerCard` не сбрасываются при переключении вкладок), сворачиваемым списком ингредиентов, фото шагов и финальным списанием использованных продуктов из «Запасов» + отметкой слотов меню как `cooked`.

---

## 3. Раздел «Запасы»

### 7. `PantryView`, `ProductDetailSheet` и `ProductPickerSheet`
- **Файлы:** [PantryView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/PantryView.swift), [ProductPickerSheet.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/ProductPickerSheet.swift), [ProductCardEditorView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/ProductCardEditorView.swift)
- **Что делает:** список продуктов дома с парящими SVG-иконками, умными чипами категорий и «Скоро испортится», свайп-удалением с Undo-тостом, карточкой редактирования количества/цены/срока и каталогом добавления с нижним Liquid Glass поиском.

---

## 4. Раздел «Покупки»

### 8. `ShoppingListView`, `ShoppingProductPickerSheet` и `PurchasePriceSheet`
- **Файлы:** [ShoppingListView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Shopping/ShoppingListView.swift), [PurchasePriceSheet.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Shopping/PurchasePriceSheet.swift)
- **Что делает:** авторасчёт дефицита по меню, ручное добавление продуктов из каталога (или текстом), ввод суммы по чеку, автоматический перенос отмеченных позиций в нижнюю секцию **«Куплено»** и кнопка-капсула **«В запасы»** прямо в её заголовке.

---

## 5. Раздел «Рецепты»

### 9. `RecipesView`, `RecipeDetailView` и `RecipeEditorView`
- **Файлы:** [RecipesView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Recipes/RecipesView.swift), [RecipeDetailView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Recipes/RecipeDetailView.swift), [RecipeEditorView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Recipes/RecipeEditorView.swift)
- **Что делают:** список рецептов с переключением **Список / Плитка**, избранным и фильтром «Могу сейчас»; просмотр рецепта в Bento-стиле (обложка, категория, прибор готовки, время, порции, звёзды сложности, интерактивные `StepTimerCard` и фото шагов с автообновлением из Supabase Storage); полноэкранный Bento-редактор с интерактивной flat-кухней ([KitchenCookingMethodPickerSheet.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Recipes/KitchenCookingMethodPickerSheet.swift)) и интерактивным flat-столом ([DiningTableCategoryPickerSheet.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Recipes/DiningTableCategoryPickerSheet.swift)). Фотографии обложек и шагов автоматически синхронизируются с приватным бакетом `recipes` в Supabase Storage.

---

## 6. Раздел «Профиль и Бюджет»

### 10. `ProfileSettingsView` и `BudgetAnalyticsView`
- **Файлы:** [ProfileSettingsView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Profile/ProfileSettingsView.swift), [BudgetAnalyticsView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Profile/BudgetAnalyticsView.swift)
- **Что делает:** секция «Аккаунт и облако» (вход в Supabase, статус и кнопка ручной синхронизации `SyncEngine`, управление названием дома, код приглашения для семьи, присоединение к дому по коду, выход в офлайн-режим), настройка порций, дней готовки, глобальной валюты, активных приёмов пищи, повторный запуск онбординга, а также аналитика бюджета (неделя, месяц с динамикой к прошлому месяцу, траты по категориям и история покупок).

### 11. `AuthView`
- **Файл:** [AuthView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Auth/AuthView.swift)
- **Тип:** Модальная шторка авторизации Supabase Auth
- **Что делает:** вход по Email + паролю, регистрация с именем, восстановление пароля и кнопка **«Продолжить офлайн»** для работы без аккаунта. Сессия хранится в iOS Keychain.
