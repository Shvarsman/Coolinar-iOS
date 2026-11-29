# План реализации — Этап 1: Фундамент, Supabase и доменное ядро

**Дата:** 2026-11-27  
**Таргет:** iOS 26+ (SwiftUI, Liquid Glass, SwiftData) + Supabase (PostgreSQL, Auth, Storage)

---

## Шаг 1. Настройка Supabase (облачная БД и схема)
- [ ] Создать SQL-миграцию `supabase/migrations/0001_initial_schema.sql` со всеми таблицами (`profiles`, `households`, `household_members`, `planner_settings`, `products`, `fridge_items`, `recipes`, `recipe_ingredients`, `meal_slots`, `prepared_dishes`, `shopping_list_items`, `purchase_records`).
- [ ] Добавить триггер автосоздания `profile` + личного `household` + `household_members` при регистрации нового пользователя в `auth.users`.
- [ ] Настроить RLS-политики для изоляции данных по `household_id`.
- [ ] Подготовить seed-файл `supabase/seed.sql` с базовым каталогом продуктов (категории, базовые единицы `g`/`ml`/`pcs`).

## Шаг 2. Инициализация iOS-проекта (iOS 26+)
- [ ] Создать модульную структуру проекта:
  - `CoolinarDomain` (Swift Package без зависимостей от UI/БД): чистые модели, конвертер единиц, калькулятор дефицита/покупок, калькулятор себестоимости, логика `PreparedDish`.
  - `CoolinarData`: SwiftData-модели, репозитории, `SupabaseClient` и `SyncEngine`.
  - `CoolinarApp`: SwiftUI-экраны с Liquid Glass навигацией (`TabView` из 4 вкладок: Сегодня и Меню, Запасы, Покупки, Рецепты + Профиль/Бюджет) и фирменной палитрой Coolinar.

## Шаг 3. Доменная математика и юнит-тесты (`Swift Testing`)
- [ ] **Конвертер единиц (`UnitConverter`):**
  - Точные конвертации: `kg ↔ g`, `l ↔ ml`, `pcs ↔ pcs`.
  - Неконвертируемые/оценочные единицы (`pinch`, `to_taste`, `tbsp`, `tsp`): не блокируют готовку и не ломают расчёт цены.
- [ ] **Калькулятор списка покупок (`ShoppingListCalculator`):**
  - Чистая функция от `(mealSlots, preparedDishes, fridgeItems, manualItems)`.
  - Учёт уже готовых порций в `PreparedDish` (если блюдо уже готово в холодильнике, продукты на него повторно не закупаются).
- [ ] **Калькулятор себестоимости и списаний (`CostAndDeductionEngine`):**
  - Расчёт цены рецепта и 1 порции на основе `pricePerBaseUnit`.
  - Атомарное списание ингредиентов при готовке партии (`cookedServings`) и создание `PreparedDish`.
- [ ] Покрыть все расчёты юнит-тестами (`Swift Testing`).
