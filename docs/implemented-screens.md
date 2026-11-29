# Реализованные экраны, шторки и алерты Coolinar (iOS)

**Актуально на:** 2026-11-30  
**Всего UI-единиц в коде:** 22 (1 корневой TabView + 6 основных экранов + 12 шторок/подэкранов + 3 алерта/тоста)

---

## 0. Корневая навигация

### 1. `MainTabView`
- **Файл:** [MainTabView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Navigation/MainTabView.swift)
- **Тип:** Системный плавающий Liquid Glass `TabView` (iOS 27+)
- **Вкладки:** `Сегодня` · `Запасы` · `Покупки` · `Рецепты`

---

## 1. Раздел «Сегодня и Меню»

![Главный экран Сегодня и Меню в симуляторе](screenshots/today_and_menu.png)

### 2. `TodayAndMenuView` (Главный экран)
- **Файл:** [TodayAndMenuView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/TodayAndMenu/TodayAndMenuView.swift)
- **Что делает:**
  - Показывает блок **«Уже готово в холодильнике»** (активные `PreparedDish` с кнопкой `Съел 1 порц.`).
  - Календарь с переключателем **«Неделя» / «Месяц»** и точками-индикаторами на днях с запланированными блюдами.
  - Список блюд на выбранный день с цветовой индикацией статуса (`Готово в холодильнике`, `Можно приготовить сейчас`, `Не хватает продуктов: N`).
  - Кнопки в тулбаре: **Профиль** (слева), **Умный помощник (`✨`)** и **Добавить блюдо (`+`)** (справа).

### 3. `SmartPlannerSheet` (Шторка)
- **Файл:** [SmartPlannerSheet.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/TodayAndMenu/SmartPlannerSheet.swift)
- **Что делает:**
  - Шаг 1: выбор горизонта (`3 / 7 / 14 дней`), приёмов пищи, числа порций и режима подбора (`Максимум из остатков`, `Минимальный бюджет`, `Разнообразие`).
  - Шаг 2: предпросмотр сгенерированного меню по дням, кнопка быстрой замены (`↻`) для любого слота и кнопка **«Применить к меню (N)»**.

### 4. `AddMealSlotSheet` (Шторка)
- **Файл:** [TodayAndMenuView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/TodayAndMenu/TodayAndMenuView.swift)
- **Что делает:** ручное добавление рецепта в выбранный день с выбором приёма пищи (`Завтрак`, `Обед`, `Ужин`, `Перекус`) и числа порций.

---

## 2. Раздел «Запасы»

![Макеты Запасов, шторок и алерта в Figma](screenshots/figma_pantry_kit.png)

### 5. `PantryView` — вкладка «Продукты»
- **Файл:** [PantryView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/PantryView.swift)
- **Что делает:**
  - Компактный сгруппированный список продуктов дома: парящая SVG-иконка (`32×32`) + название + бейдж срока годности (если истекает/истёк) + количество.
  - Поиск по названию и умные фильтр-чипы: показываются **только категории, которые реально есть дома** + чип `Скоро испортится (N)`.
  - Свайп влево для удаления.

### 6. `PantryView` — вкладка «Готовые блюда»
- **Файл:** [PantryView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/PantryView.swift)
- **Что делает:** карточки приготовленных впрок блюд с датой готовки, остатком (`N из M порц.`), кнопкой `Съел 1 порцию`, `+1` и «Доели».

### 7. `ProductDetailSheet` (Шторка карточки товара)
- **Файл:** [PantryView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/PantryView.swift)
- **Что делает:** открывается по тапу на продукт. Большая парящая SVG-иконка (`96×96`), категория, крупный степпер **`−` / `+`** + ручной ввод числа, переключатель единиц (`г ↔ кг`, `мл ↔ л`), переключатель и выбор **срока годности**, поле **цены за 1 единицу**, кнопки **«Сохранить»** и **«Убрать из запасов»**.

### 8. Алерт подтверждения удаления продукта
- **Файл:** [PantryView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/PantryView.swift)
- **Что делает:** в `ProductDetailSheet` перед удалением запрашивает подтверждение: `«Убрать "<название>"?»` (`Отмена` / `Убрать`).

### 9. Undo-плашка удаления (Toast)
- **Файл:** [PantryView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/PantryView.swift)
- **Что делает:** появляется внизу экрана при удалении продукта свайпом (`«Удалено: <название> [Отменить]»`) и позволяет мгновенно вернуть остаток.

### 10. `ProductPickerSheet` — каталог (Шторка)
- **Файл:** [ProductPickerSheet.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/ProductPickerSheet.swift)
- **Что делает:** поиск по 466 продуктам с SVG-иконками, фильтр по категориям, кнопка **«Создать свой продукт»**.

### 11. `ProductPickerSheet` — ввод количества и срока (Подэкран шторки)
- **Файл:** [ProductPickerSheet.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/ProductPickerSheet.swift)
- **Что делает:** ввод количества и единицы, необязательной суммы покупки (`₽`) и срока годности.

### 12. `ProductPickerSheet` — создание своего продукта (Подэкран шторки)
- **Файл:** [ProductPickerSheet.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/ProductPickerSheet.swift)
- **Что делает:** создание пользовательского продукта (название, категория, базовая единица `г / мл / шт`).

### 13. Алерт ошибки в `PantryView`
- **Файл:** [PantryView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Pantry/PantryView.swift)
- **Что делает:** системный алерт при ошибке чтения/сохранения данных.

---

## 3. Раздел «Покупки»

### 14. `ShoppingListView`
- **Файл:** [ShoppingListView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Shopping/ShoppingListView.swift)
- **Что делает:**
  - Секция **«Нужно купить»** (авторассчитанный дефицит по меню с вычетом холодильника и уже готовых блюд + плановая сумма).
  - Секция **«Добавлено вручную»** (чекбокс + свайп-удаление).
  - Секция **«Проверить дома (по вкусу)»** для специй и оценочных единиц.
  - Нижняя панель **«Перенести купленное в холодильник (N)»**.

### 15. `PurchasePriceSheet` (Шторка ввода цены)
- **Файл:** [PurchasePriceSheet.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Shopping/PurchasePriceSheet.swift)
- **Что делает:** открывается при отметке товара в списке покупок; позволяет скорректировать купленный вес/количество, ввести сумму по чеку (`₽`) и сразу увидеть расчётную цену за `кг / л / шт`.

### 16. Алерт «Добавить в список»
- **Файл:** [ShoppingListView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Shopping/ShoppingListView.swift)
- **Что делает:** диалог с текстовым полем для быстрого добавления произвольной ручной позиции вне меню.

---

## 4. Раздел «Рецепты»

### 17. `RecipesView`
- **Файл:** [RecipesView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Recipes/RecipesView.swift)
- **Что делает:** список рецептов с поиском, фильтром **«Могу сейчас»**, категориями, временем готовки, ценой за 1 порцию и индикацией наличия продуктов.

### 18. `RecipeDetailView`
- **Файл:** [RecipeDetailView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Recipes/RecipeDetailView.swift)
- **Что делает:** просмотр рецепта, степпер порций (`− / +`) с живым пересчётом ингредиентов и себестоимости, индикация нехватки продуктов, пошаговая инструкция, кнопка **«Приготовить»** и кнопка **«Изменить»**.

### 19. `CookBatchSheet` (Шторка готовки партии)
- **Файл:** [CookBatchSheet.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Recipes/CookBatchSheet.swift)
- **Что делает:** выбор количества порций для готовки впрок, превью списываемых продуктов и атомарный перенос: списание остатков из холодильника + создание `PreparedDish`.

### 20. `RecipeEditorView` и `IngredientPickerSheet` (Шторки)
- **Файл:** [RecipeEditorView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Recipes/RecipeEditorView.swift)
- **Что делает:** создание/редактирование рецепта (название, категория, время, базовые порции, ингредиенты с точными и оценочными единицами, шаги приготовления).

---

## 5. Раздел «Профиль и Бюджет»

### 21. `ProfileSettingsView` (Шторка)
- **Файл:** [ProfileSettingsView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Profile/ProfileSettingsView.swift)
- **Что делает:** статус аккаунта, переход к бюджету, настройки планировщика (порции по умолчанию, дни готовки `Пн–Вс`, валюта `RUB/USD/EUR`, активные приёмы пищи).

### 22. `BudgetAnalyticsView`
- **Файл:** [BudgetAnalyticsView.swift](file:///Users/shvarsman/developer/Coolinar%20iOS/Coolinar/Coolinar/Presentation/Profile/BudgetAnalyticsView.swift)
- **Что делает:** сравнение «План на неделю vs Факт за 7 дней», «Текущий месяц vs Прошлый месяц», шкалы расходов по категориям продуктов и журнал покупок (`PurchaseRecord`).
