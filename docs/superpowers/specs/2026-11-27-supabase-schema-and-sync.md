# Единая схема данных (Supabase PostgreSQL + SwiftData) и стратегия синхронизации

**Дата:** 2026-11-27  
**Связанный документ:** [2026-11-27-ios-menu-planner-design.md](file:///Users/shvarsman/developer/Coolinar%20iOS/docs/superpowers/specs/2026-11-27-ios-menu-planner-design.md)

---

## 1. Ключевые принципы модели данных

1. **Мульти-устройства и Web-ready:** все первичные ключи — `UUID` (генерируются на клиенте для мгновенного offline-first создания).
2. **Семейный доступ (`household_id`):** все рабочие сущности (запасы, рецепты, меню, покупки, готовые блюда, история цен) принадлежат не напрямую `user_id`, а `household_id`. При регистрации пользователя автоматически создаётся его личный `household` и запись в `household_members` с ролью `owner`. Позже можно пригласить второго участника без миграции схемы.
3. **Offline-first и синхронизация:** каждая синхронизируемая таблица содержит `created_at`, `updated_at` и `deleted_at` (soft delete для корректного удаления на других устройствах).
4. **Базовые единицы измерения и цены:**
   - Точные единицы (`g`, `kg`, `ml`, `l`, `pcs`) приводятся к базовой единице продукта (`g`, `ml`, `pcs`).
   - Цена хранится как `price_per_base_unit` (цена за 1 г / 1 мл / 1 шт), чтобы себестоимость рецепта в граммах считалась точно, даже если товар покупался в килограммах.
   - Оценочные единицы (`tbsp`, `tsp`, `pinch`, `to_taste`) не участвуют в строгом списании и не блокируют приготовление блюда.

---

## 2. Таблицы PostgreSQL (Supabase)

### 2.1. Пользователи и дома (Auth & Households)
- `profiles`
  - `id` (`uuid`, PK, FK → `auth.users.id`)
  - `display_name` (`text`)
  - `avatar_url` (`text?`)
  - `default_household_id` (`uuid?`, FK → `households.id`)
  - `created_at`, `updated_at` (`timestamptz`)
- `households`
  - `id` (`uuid`, PK)
  - `name` (`text`, по умолчанию «Мой дом»)
  - `created_by` (`uuid`, FK → `auth.users.id`)
  - `created_at`, `updated_at` (`timestamptz`)
- `household_members`
  - `household_id` (`uuid`, FK → `households.id`)
  - `user_id` (`uuid`, FK → `auth.users.id`)
  - `role` (`text`: `'owner' | 'member'`)
  - `joined_at` (`timestamptz`)
  - PK: `(household_id, user_id)`

### 2.2. Настройки планировщика
- `planner_settings`
  - `household_id` (`uuid`, PK, FK → `households.id`)
  - `default_servings` (`int`, по умолчанию `2`)
  - `cooking_weekdays` (`int[]`, например `[1, 3, 6]`)
  - `enabled_meal_types` (`text[]`, например `['breakfast', 'lunch', 'dinner']`)
  - `currency` (`text`, по умолчанию `'RUB'`)
  - `updated_at` (`timestamptz`)

### 2.3. Продукты и домашние запасы
- `products` (каталог продуктов — системный `household_id IS NULL` + пользовательские `household_id IS NOT NULL`)
  - `id` (`uuid`, PK)
  - `household_id` (`uuid?`, FK → `households.id`)
  - `name` (`text`)
  - `category` (`text`: `'vegetables' | 'meat' | 'dairy' | 'grains' | 'spices' | 'other' | ...`)
  - `base_unit` (`text`: `'g' | 'ml' | 'pcs'`)
  - `default_display_unit` (`text`: `'g' | 'kg' | 'ml' | 'l' | 'pcs'`)
  - `created_at`, `updated_at`, `deleted_at` (`timestamptz`)
- `fridge_items` (остатки продуктов дома)
  - `id` (`uuid`, PK)
  - `household_id` (`uuid`, FK → `households.id`)
  - `product_id` (`uuid`, FK → `products.id`)
  - `quantity_in_base_unit` (`numeric(12, 3)`)
  - `last_price_per_base_unit` (`numeric(12, 6)?`)
  - `updated_at`, `deleted_at` (`timestamptz`)
  - Unique: `(household_id, product_id)` где `deleted_at IS NULL`

### 2.4. Рецепты
- `recipes`
  - `id` (`uuid`, PK)
  - `household_id` (`uuid`, FK → `households.id`)
  - `title` (`text`)
  - `category` (`text`: `'breakfast' | 'soup' | 'main' | 'salad' | 'dessert' | 'snack'`)
  - `prep_time_minutes` (`int?`)
  - `base_servings` (`int`, по умолчанию `2`)
  - `steps` (`jsonb` — массив шагов `{order, text, timer_seconds?}`)
  - `image_path` (`text?` — путь в Supabase Storage)
  - `created_at`, `updated_at`, `deleted_at` (`timestamptz`)
- `recipe_ingredients`
  - `id` (`uuid`, PK)
  - `recipe_id` (`uuid`, FK → `recipes.id` ON DELETE CASCADE)
  - `product_id` (`uuid`, FK → `products.id`)
  - `quantity` (`numeric(12, 3)`)
  - `unit` (`text`: `'g' | 'kg' | 'ml' | 'l' | 'pcs' | 'tbsp' | 'tsp' | 'pinch' | 'to_taste'`)
  - `is_optional` (`boolean`, по умолчанию `false`)
  - `sort_order` (`int`)

### 2.5. Меню и готовые блюда (готовка впрок)
- `meal_slots` (что запланировано съесть)
  - `id` (`uuid`, PK)
  - `household_id` (`uuid`, FK → `households.id`)
  - `date` (`date`)
  - `meal_type` (`text`: `'breakfast' | 'lunch' | 'dinner' | 'snack'`)
  - `recipe_id` (`uuid`, FK → `recipes.id`)
  - `servings` (`int`)
  - `status` (`text`: `'planned' | 'covered_by_prepared' | 'consumed' | 'skipped'`)
  - `prepared_dish_id` (`uuid?`, FK → `prepared_dishes.id`)
  - `created_at`, `updated_at`, `deleted_at` (`timestamptz`)
- `prepared_dishes` (готовые блюда, которые уже стоят в холодильнике)
  - `id` (`uuid`, PK)
  - `household_id` (`uuid`, FK → `households.id`)
  - `recipe_id` (`uuid`, FK → `recipes.id`)
  - `cooked_servings` (`int`)
  - `remaining_servings` (`int`)
  - `cooked_at` (`timestamptz`)
  - `expires_at` (`timestamptz?`)
  - `updated_at`, `deleted_at` (`timestamptz`)

### 2.6. Список покупок и история цен
- `shopping_list_items` (ручные позиции и состояние покупок)
  - `id` (`uuid`, PK)
  - `household_id` (`uuid`, FK → `households.id`)
  - `product_id` (`uuid?`, FK → `products.id` — `NULL` для произвольных ручных позиций)
  - `custom_name` (`text?`)
  - `quantity_in_base_unit` (`numeric(12, 3)?`)
  - `display_unit` (`text?`)
  - `is_manual` (`boolean`)
  - `is_purchased` (`boolean`)
  - `purchased_price_total` (`numeric(12, 2)?`)
  - `period_start_date` (`date`)
  - `updated_at`, `deleted_at` (`timestamptz`)
- `purchase_records` (журнал фактических покупок и бюджета)
  - `id` (`uuid`, PK)
  - `household_id` (`uuid`, FK → `households.id`)
  - `product_id` (`uuid?`, FK → `products.id`)
  - `item_name` (`text`)
  - `quantity_in_base_unit` (`numeric(12, 3)`)
  - `total_price` (`numeric(12, 2)`)
  - `price_per_base_unit` (`numeric(12, 6)`)
  - `purchased_at` (`timestamptz`)
  - `purchased_by` (`uuid?`, FK → `auth.users.id`)

---

## 3. Безопасность (RLS) и Storage

- **Row Level Security (RLS):** включён на всех таблицах. Пользователь имеет доступ (`SELECT/INSERT/UPDATE/DELETE`) только к строкам, где `household_id IN (SELECT household_id FROM household_members WHERE user_id = auth.uid())` (и к системным продуктам с `household_id IS NULL` на чтение).
- **Storage Buckets:**
  - `avatars/{user_id}/avatar.jpg`
  - `recipes/{household_id}/{recipe_id}.jpg`

---

## 4. Стратегия Offline-First синхронизации (iOS SwiftData ↔ Supabase)

1. **Источник правды для UI:** локальная база **SwiftData** — интерфейс работает мгновенно и без интернета (особенно важно в магазине).
2. **Расчёт списка покупок:** вычисляется **чистой функцией** в `Domain` на основе активных `meal_slots`, `prepared_dishes` и `fridge_items` — без мутируемых счётчиков «зарезервировано».
3. **Фоновый SyncEngine:**
   - При изменении на клиенте запись помечается `syncStatus = .pending` и `updatedAt = Date()`.
   - При наличии сети изменения отправляются в Supabase (upsert по `id`), затем подтягиваются дельты (`updated_at > lastSyncAt`).
   - Конфликты разрешаются по правилу *Last-Write-Wins* (`updated_at`), а списание остатков и перенос покупок в холодильник выполняются в локальной транзакции + RPC-функции в Postgres при необходимости.
