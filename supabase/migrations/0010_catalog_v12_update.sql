-- Coolinar iOS v1.2 (CLNR-24): Обновление системного каталога продуктов и разновидностей
-- 1) Обновление переименованных/перенесённых продуктов и исправление битых/пустых иконок
-- 2) Добавление 23 базовых продуктов Беларуси
-- 3) Добавление 28 системных разновидностей для объединённых позиций
-- 4) Перенос ссылок recipe_ingredients с Iodized salt -> Table salt (вариант «Йодированная»)
-- 5) Мягкое удаление (deleted_at) исключённой экзотики и дублей только при отсутствии ссылок

INSERT INTO public.products (
  id, household_id, name, name_en, category, base_unit, default_display_unit,
  icon_name, is_default_to_taste, is_always_available,
  calories_per_100, protein_per_100, fat_per_100, carbs_per_100, grams_per_piece,
  updated_at, deleted_at
) VALUES
  ('da1fe00a-81eb-41bc-85a7-6c493ad48230'::uuid, NULL, 'Апельсин', 'Orange', 'citrus', 'g', 'g', 'orange', false, false, 47, 0.9, 0.1, 11.8, NULL, now(), NULL),
  ('12aa3358-91cf-4a6a-b87a-7dd2b0334045'::uuid, NULL, 'Мандарин', 'Tangerine', 'citrus', 'g', 'g', 'mandarin', false, false, 53, 0.8, 0.3, 13.3, NULL, now(), NULL),
  ('cfcecf7c-cbf9-442e-904c-b7dfcf763e28'::uuid, NULL, 'Лимон', 'Lemon', 'citrus', 'g', 'g', 'lemon', false, false, 29, 1.1, 0.3, 9.3, NULL, now(), NULL),
  ('2c67b542-0053-491b-b68a-7e8ad63a61e6'::uuid, NULL, 'Лайм', 'Lime', 'citrus', 'g', 'g', 'lime', false, false, 30, 0.7, 0.2, 10.5, NULL, now(), NULL),
  ('9691ebd1-66f3-4d6c-9bdc-ad801092ef48'::uuid, NULL, 'Грейпфрут', 'Grapefruit', 'citrus', 'g', 'g', 'grapefruit', false, false, 42, 0.8, 0.1, 10.7, NULL, now(), NULL),
  ('dff5bc9b-e8ca-43c5-88d7-4ab0149eb5fc'::uuid, NULL, 'Печень куриная', 'Chicken liver', 'offal', 'g', 'g', 'chicken_liver', false, false, 137, 19, 6.3, 0.7, NULL, now(), NULL),
  ('61e68e15-cbdc-4ab9-91c7-9f64bedc338a'::uuid, NULL, 'Печень говяжья', 'Beef liver', 'offal', 'g', 'g', 'beef_liver', false, false, 127, 17.9, 3.7, 5.3, NULL, now(), NULL),
  ('ba49e457-83f9-42d8-8abb-d2b62c98fe35'::uuid, NULL, 'Язык говяжий', 'Beef tongue', 'offal', 'g', 'g', 'beef_tongue', false, false, 173, 16, 12.1, 2.2, NULL, now(), NULL),
  ('c3379fa9-12c7-4738-a81f-12567b79916a'::uuid, NULL, 'Язык свиной', 'Pork tongue', 'offal', 'g', 'g', 'pork_tongue', false, false, 208, 15.9, 16, 0, NULL, now(), NULL),
  ('2856de71-9a39-4736-a52c-4a8cbad33dd3'::uuid, NULL, 'Сердце', 'Heart', 'offal', 'g', 'g', 'heart_offal', false, false, 112, 17.7, 4, 0.1, NULL, now(), NULL),
  ('10cdf1aa-c548-4d4e-92f2-b69ca691e4ce'::uuid, NULL, 'Креветки', 'King prawns', 'seafood', 'g', 'g', 'king_prawns', false, false, 97, 20, 1.5, 0.2, NULL, now(), NULL),
  ('57c3dbb5-768b-49e8-ba53-bc30e6beeacd'::uuid, NULL, 'Персики консервированные', 'Canned peaches', 'canned', 'pcs', 'pcs', 'canned_peaches', false, false, 54, 0.5, 0.1, 14.5, 420, now(), NULL),
  ('7e511ae4-6ee2-4196-9037-c4aabac0b721'::uuid, NULL, 'Сыр твёрдый', 'Gouda', 'cheese', 'g', 'g', 'gouda', false, false, 356, 24.9, 27.4, 2.2, NULL, now(), NULL),
  ('b26400f3-b17d-4df9-88ce-b471a6a5ce79'::uuid, NULL, 'Рис', 'Long-grain rice', 'grains', 'g', 'g', 'long_grain_rice', false, false, 344, 6.7, 0.7, 78.9, NULL, now(), NULL),
  ('96aa3510-8722-4852-93f3-1cba6e40d7ab'::uuid, NULL, 'Соль', 'Table salt', 'spices', 'g', 'g', 'table_salt', true, false, 0, 0, 0, 0, NULL, now(), NULL),
  ('29dac345-2a3c-49bd-b44e-5de4167a61a8'::uuid, NULL, 'Вода питьевая', 'Still drinking water', 'softDrinks', 'ml', 'ml', 'still_drinking_water', false, false, 0, 0, 0, 0, NULL, now(), NULL),
  ('23bb9273-3820-4579-aa4b-4748793b7cd3'::uuid, NULL, 'Мёд', 'Flower honey', 'sweets', 'g', 'g', 'flower_honey', false, false, 304, 0.3, 0, 82.4, NULL, now(), NULL),
  ('68a3cae9-c17d-49bc-bdc4-21ebf130c34d'::uuid, NULL, 'Шоколадный батончик', 'Chocolate bar', 'snacks', 'pcs', 'pcs', 'chocolate_bar', false, false, 488, 6, 24, 62, 50, now(), NULL),
  ('78dc71cb-f70b-41ba-b64b-f2b9dd602047'::uuid, NULL, 'Печенье', 'Cookies', 'snacks', 'pcs', 'pcs', 'cookie', false, false, 450, 7, 18, 65, 200, now(), NULL),
  ('70a7c51f-6165-4ff0-964c-0da8b4624738'::uuid, NULL, 'Перец чили', 'Chili pepper', 'vegetables', 'g', 'g', 'chili_pepper', false, false, 40, 1.9, 0.4, 8.8, NULL, now(), NULL),
  ('3c911fc2-d6f0-4334-8d43-135373a3619f'::uuid, NULL, 'Помидоры черри', 'Cherry tomatoes', 'vegetables', 'g', 'g', 'cherry_tomatoes', false, false, 18, 0.9, 0.2, 3.9, NULL, now(), NULL),
  ('3dd87db4-4722-4e28-987a-b96da348bea5'::uuid, NULL, 'Итальянские травы', 'Italian herbs', 'spices', 'g', 'g', 'italian_herbs', true, false, 270, 10.0, 4.0, 48.0, NULL, now(), NULL),
  ('56d972cf-17ed-4c53-9b29-ccd3bc94b85a'::uuid, NULL, 'Копчёная паприка', 'Smoked paprika', 'spices', 'g', 'g', 'smoked_paprika', true, false, 282, 14.1, 12.9, 53.9, NULL, now(), NULL),
  ('04da9bb8-789d-45a6-802b-ce16968059b1'::uuid, NULL, 'Лимонная кислота', 'Citric acid', 'spices', 'g', 'g', 'citric_acid', true, false, 0, 0, 0, 0, NULL, now(), NULL),
  ('0b3f717b-ebdc-4a06-bf6f-bd590dc31230'::uuid, NULL, 'Фарш свино-говяжий (домашний)', 'Mixed ground meat', 'meat', 'g', 'g', 'mixed_ground_meat', false, false, 265, 16.5, 22.0, 0.0, NULL, now(), NULL),
  ('f670d58d-c137-44fe-85da-ffabf4dddcf3'::uuid, NULL, 'Тушёнка', 'Canned meat stew', 'canned', 'pcs', 'pcs', 'canned_stew', false, false, 213, 16.8, 17.0, 0.0, 338, now(), NULL),
  ('65aafbd8-f580-43ac-892c-167bb67c43bc'::uuid, NULL, 'Скумбрия консервированная', 'Canned mackerel', 'canned', 'pcs', 'pcs', 'canned_mackerel', false, false, 205, 18.5, 14.5, 0.0, 250, now(), NULL),
  ('ccdabe99-89f5-4948-99ff-a7cee925cfe7'::uuid, NULL, 'Квашеная капуста', 'Sauerkraut', 'canned', 'g', 'g', 'sauerkraut', false, false, 19, 1.8, 0.1, 4.3, NULL, now(), NULL),
  ('7437f27f-d4cc-4d41-9364-f28c4f9a801a'::uuid, NULL, 'Морская капуста', 'Seaweed salad', 'canned', 'g', 'g', 'seaweed_salad', false, false, 25, 0.9, 0.2, 3.0, NULL, now(), NULL),
  ('793e24b5-53b4-42fc-990d-100af90b8645'::uuid, NULL, 'Грибы маринованные', 'Pickled mushrooms', 'canned', 'pcs', 'pcs', 'pickled_mushrooms', false, false, 24, 1.8, 0.5, 2.6, 300, now(), NULL),
  ('4907ade9-b666-4a7d-a351-d92a28c615b2'::uuid, NULL, 'Кабачковая икра', 'Zucchini caviar', 'canned', 'pcs', 'pcs', 'zucchini_caviar', false, false, 97, 1.2, 7.0, 7.4, 450, now(), NULL),
  ('033df6d2-8a14-496b-89d0-a42539eb4e31'::uuid, NULL, 'Глазированный сырок', 'Glazed curd bar', 'dairy', 'pcs', 'pcs', 'glazed_curd_bar', false, false, 380, 8.5, 23.0, 34.5, 45, now(), NULL),
  ('9fccb215-192d-4737-b451-c5ff400990fb'::uuid, NULL, 'Творожная масса', 'Sweet curd mass', 'dairy', 'g', 'g', 'sweet_curd_mass', false, false, 341, 7.1, 23.0, 26.5, NULL, now(), NULL),
  ('aa51d398-2897-4cb4-8e13-3fb71cdb958b'::uuid, NULL, 'Батон', 'Baton loaf', 'bakery', 'pcs', 'pcs', 'baton_loaf', false, false, 264, 7.5, 2.9, 50.9, 400, now(), NULL),
  ('cff270eb-2fd1-48fb-8305-7675f59ac429'::uuid, NULL, 'Горчица столовая', 'Table mustard', 'sauces', 'g', 'g', 'table_mustard', true, false, 162, 5.7, 6.4, 22.0, NULL, now(), NULL),
  ('3efc1148-4f48-4ff5-a3b2-4223e2bd0928'::uuid, NULL, 'Арахисовая паста', 'Peanut butter', 'sweets', 'g', 'g', 'peanut_butter', false, false, 588, 25.0, 50.0, 20.0, NULL, now(), NULL),
  ('175f202f-e041-4b9a-bf68-13862d2b31ec'::uuid, NULL, 'Ржаная мука', 'Rye flour', 'grocery', 'g', 'g', 'rye_flour', false, false, 298, 8.9, 1.7, 61.8, NULL, now(), NULL),
  ('d498a96e-8441-41b2-b191-aa251280b7bf'::uuid, NULL, 'Овсяная мука', 'Oat flour', 'grocery', 'g', 'g', 'oat_flour', false, false, 369, 13.0, 6.8, 64.9, NULL, now(), NULL),
  ('c4c6d2ad-e893-4a83-b83c-b9e6edf58f23'::uuid, NULL, 'Рисовая мука', 'Rice flour', 'grocery', 'g', 'g', 'rice_flour', false, false, 366, 6.0, 1.4, 80.0, NULL, now(), NULL),
  ('46114885-3847-4bb8-aad7-46b79c701c9a'::uuid, NULL, 'Томатный соус (пассата)', 'Tomato passata', 'sauces', 'g', 'g', 'tomato_passata', false, false, 32, 1.5, 0.2, 6.0, NULL, now(), NULL),
  ('c5de6d07-c611-4eb8-b5cf-3960edf6c18b'::uuid, NULL, 'Чесночный соус', 'Garlic sauce', 'sauces', 'g', 'g', 'garlic_sauce', false, false, 350, 1.5, 36.0, 5.5, NULL, now(), NULL),
  ('7c7e33b3-d87d-4867-bcd2-580b5e8cc7b1'::uuid, NULL, 'Сырный соус', 'Cheese sauce', 'sauces', 'g', 'g', 'cheese_sauce', false, false, 320, 3.0, 32.0, 5.0, NULL, now(), NULL)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name,
  name_en = EXCLUDED.name_en,
  category = EXCLUDED.category,
  base_unit = EXCLUDED.base_unit,
  default_display_unit = EXCLUDED.default_display_unit,
  icon_name = EXCLUDED.icon_name,
  is_default_to_taste = EXCLUDED.is_default_to_taste,
  is_always_available = EXCLUDED.is_always_available,
  calories_per_100 = EXCLUDED.calories_per_100,
  protein_per_100 = EXCLUDED.protein_per_100,
  fat_per_100 = EXCLUDED.fat_per_100,
  carbs_per_100 = EXCLUDED.carbs_per_100,
  grams_per_piece = EXCLUDED.grams_per_piece,
  deleted_at = NULL,
  updated_at = now();

-- Новые системные разновидности для объединённых продуктов
INSERT INTO public.product_variants (
  id, household_id, product_id, name, calories_per_100, protein_per_100, fat_per_100, carbs_per_100,
  is_default_choice, aliases, updated_at, deleted_at
) VALUES
  ('bfd3ac1c-10d0-44cf-a50a-8ab35385b95e'::uuid, NULL, '96aa3510-8722-4852-93f3-1cba6e40d7ab'::uuid, 'Поваренная', 0, 0, 0, 0, false, '{}'::text[], now(), NULL),
  ('11a66917-d287-4d4b-b9f2-11ce7fbde3c0'::uuid, NULL, '96aa3510-8722-4852-93f3-1cba6e40d7ab'::uuid, 'Морская', 0, 0, 0, 0, false, '{}'::text[], now(), NULL),
  ('6363d221-cc53-455b-9c39-5ac9c903165c'::uuid, NULL, '96aa3510-8722-4852-93f3-1cba6e40d7ab'::uuid, 'Йодированная', 0, 0, 0, 0, false, '{}'::text[], now(), NULL),
  ('dcc57f72-6682-4c98-8ccd-09307141ef48'::uuid, NULL, 'b26400f3-b17d-4df9-88ce-b471a6a5ce79'::uuid, 'Длиннозерный', 365, 7.1, 0.7, 79.9, false, '{}'::text[], now(), NULL),
  ('3af73c4e-578c-480d-aaa8-60f496ed2d7b'::uuid, NULL, 'b26400f3-b17d-4df9-88ce-b471a6a5ce79'::uuid, 'Круглозерный', 358, 6.5, 0.5, 79.1, false, '{}'::text[], now(), NULL),
  ('c3fff16c-71b1-4a18-9fed-0f4a047e1794'::uuid, NULL, 'b26400f3-b17d-4df9-88ce-b471a6a5ce79'::uuid, 'Басмати', 356, 7.5, 0.6, 78.0, false, '{}'::text[], now(), NULL),
  ('f59e25b7-5e7c-48be-acbc-89abcab2a1af'::uuid, NULL, 'b26400f3-b17d-4df9-88ce-b471a6a5ce79'::uuid, 'Жасмин', 352, 7.2, 0.5, 79.0, false, '{}'::text[], now(), NULL),
  ('54030061-dc35-43c6-89f4-854f5bd08d2c'::uuid, NULL, 'b26400f3-b17d-4df9-88ce-b471a6a5ce79'::uuid, 'Бурый', 362, 7.5, 2.7, 76.2, false, '{}'::text[], now(), NULL),
  ('42dcd404-6dd9-4394-9efc-cca842266779'::uuid, NULL, 'b26400f3-b17d-4df9-88ce-b471a6a5ce79'::uuid, 'Арборио', 354, 6.8, 0.6, 79.5, false, '{}'::text[], now(), NULL),
  ('12924335-17fb-4e38-9d0c-6c51c484247e'::uuid, NULL, '23bb9273-3820-4579-aa4b-4748793b7cd3'::uuid, 'Цветочный', 304, 0.3, 0, 82.4, false, '{}'::text[], now(), NULL),
  ('d6e7aaff-1b47-478a-be06-c452b2bc8020'::uuid, NULL, '23bb9273-3820-4579-aa4b-4748793b7cd3'::uuid, 'Гречишный', 309, 0.5, 0, 81.3, false, '{}'::text[], now(), NULL),
  ('58db49eb-9798-4629-a5d4-cde705e9b6e6'::uuid, NULL, '23bb9273-3820-4579-aa4b-4748793b7cd3'::uuid, 'Липовый', 323, 0.4, 0, 81.5, false, '{}'::text[], now(), NULL),
  ('70ea88e1-65b4-49cc-9d34-e15c3b1a2a3a'::uuid, NULL, '29dac345-2a3c-49bd-b44e-5de4167a61a8'::uuid, 'Негазированная', 0, 0, 0, 0, false, '{}'::text[], now(), NULL),
  ('85c3b111-a2d9-43d8-8f48-35103ed21446'::uuid, NULL, '29dac345-2a3c-49bd-b44e-5de4167a61a8'::uuid, 'Газированная', 0, 0, 0, 0, false, '{}'::text[], now(), NULL),
  ('ab9b3f6f-d7dc-4fad-91fd-bb02275bb355'::uuid, NULL, '29dac345-2a3c-49bd-b44e-5de4167a61a8'::uuid, 'Минеральная', 0, 0, 0, 0, false, '{}'::text[], now(), NULL),
  ('d5aefb2a-b5f9-427f-b70b-96d7a3456a50'::uuid, NULL, '10cdf1aa-c548-4d4e-92f2-b69ca691e4ce'::uuid, 'Мелкие', 85, 18.0, 1.0, 0.2, false, '{}'::text[], now(), NULL),
  ('0790ea31-e914-4758-934e-5fa018c627ba'::uuid, NULL, '10cdf1aa-c548-4d4e-92f2-b69ca691e4ce'::uuid, 'Королевские', 87, 18.3, 1.1, 0.2, false, '{}'::text[], now(), NULL),
  ('272b3190-f659-4eef-a150-dfd05a33156e'::uuid, NULL, '10cdf1aa-c548-4d4e-92f2-b69ca691e4ce'::uuid, 'Тигровые', 89, 19.2, 1.0, 0.2, false, '{}'::text[], now(), NULL),
  ('d1221aaf-137a-4c25-bee0-d2e90e5c17a7'::uuid, NULL, '10cdf1aa-c548-4d4e-92f2-b69ca691e4ce'::uuid, 'Замороженные', 83, 17.5, 1.0, 0.2, false, '{}'::text[], now(), NULL),
  ('3939a622-8038-41a1-9b8e-cfb4881663d3'::uuid, NULL, 'c3865ced-56b1-4fc9-a3a1-6eb98a9ff665'::uuid, 'Рожки', 350, 12.0, 1.5, 71.0, false, '{}'::text[], now(), NULL),
  ('2f176a52-c1f7-4739-a2b4-cdf984746c59'::uuid, NULL, 'c3865ced-56b1-4fc9-a3a1-6eb98a9ff665'::uuid, 'Перья (Пенне)', 350, 12.0, 1.5, 71.0, false, '{}'::text[], now(), NULL),
  ('ddbed23a-d838-4546-a7f2-abb468bd8878'::uuid, NULL, 'c3865ced-56b1-4fc9-a3a1-6eb98a9ff665'::uuid, 'Спиральки (Фузилли)', 350, 12.0, 1.5, 71.0, false, '{}'::text[], now(), NULL),
  ('92ece9c1-b3a5-419c-a9e5-d08c54dbaaa1'::uuid, NULL, 'c3865ced-56b1-4fc9-a3a1-6eb98a9ff665'::uuid, 'Бантики (Фарфалле)', 350, 12.0, 1.5, 71.0, false, '{}'::text[], now(), NULL),
  ('50231dfb-447d-4ca1-92fd-44ed74907515'::uuid, NULL, '7e511ae4-6ee2-4196-9037-c4aabac0b721'::uuid, 'Российский', 364, 23.2, 29.5, 0, false, '{}'::text[], now(), NULL),
  ('e191efd9-ad3e-4452-854f-ecc837cba09d'::uuid, NULL, '7e511ae4-6ee2-4196-9037-c4aabac0b721'::uuid, 'Гауда', 356, 24.9, 27.4, 2.2, false, '{}'::text[], now(), NULL),
  ('56b214ee-4545-4b53-b532-5b004f659fca'::uuid, NULL, '7e511ae4-6ee2-4196-9037-c4aabac0b721'::uuid, 'Тильзитер', 340, 24.4, 26.0, 0, false, '{}'::text[], now(), NULL),
  ('73910cac-a292-413d-a956-445dda092bb8'::uuid, NULL, '7e511ae4-6ee2-4196-9037-c4aabac0b721'::uuid, 'Чеддер', 403, 24.9, 33.1, 1.3, false, '{}'::text[], now(), NULL),
  ('c3a85b82-ec5e-48cb-91fb-30a3ffd91911'::uuid, NULL, '7e511ae4-6ee2-4196-9037-c4aabac0b721'::uuid, 'Сливочный', 352, 23.0, 28.5, 0, false, '{}'::text[], now(), NULL)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name,
  calories_per_100 = EXCLUDED.calories_per_100,
  protein_per_100 = EXCLUDED.protein_per_100,
  fat_per_100 = EXCLUDED.fat_per_100,
  carbs_per_100 = EXCLUDED.carbs_per_100,
  deleted_at = NULL,
  updated_at = now();

-- Перенос ссылок recipe_ingredients с Iodized salt -> Table salt (вариант «Йодированная»)
UPDATE public.recipe_ingredients
SET product_id = '96aa3510-8722-4852-93f3-1cba6e40d7ab'::uuid,
    variant_id = '6363d221-cc53-455b-9c39-5ac9c903165c'::uuid
WHERE product_id = 'e20c12c6-1976-411d-992c-8363da7c6abe'::uuid;

-- Мягкое удаление исключённой экзотики и дублей, если они нигде не используются
UPDATE public.products p
SET deleted_at = now(), updated_at = now()
WHERE p.household_id IS NULL
  AND p.deleted_at IS NULL
  AND p.id IN (
    '9a1ca8e6-eb31-4cae-9cd2-bf00ae785d44'::uuid, -- Папайя
    '9a7c64d5-fbce-4f14-8aaf-c0f16e467bcf'::uuid, -- Маракуйя
    'ea789d61-798e-46a0-9ff9-a7ccec352ead'::uuid, -- Инжир
    '167c68f6-7c8d-46ae-b088-86f8c2f9aa0f'::uuid, -- Цедра лимона
    '2773f19a-dca9-4c20-9f21-43f166dcc968'::uuid, -- Цедра апельсина
    '752fa81c-aa25-4972-b586-dc55d206eb59'::uuid, -- Редька
    'b2f8132b-5de0-41a4-a375-314e738c1ca7'::uuid, -- Дайкон
    '1e2fbbf4-498e-47ef-a7d1-cbeaf7d1bae9'::uuid, -- Пастернак
    '0dbbe25b-f037-418f-941a-ed69f3b442bc'::uuid, -- Кольраби
    'f73a9cb1-ee44-476e-bab1-9ab20cc4319b'::uuid, -- Мангольд
    '266be3c4-aa0c-48cb-bc0a-a31e7262e220'::uuid, -- Шалот
    'ce53b911-da5f-495e-9b07-1c2dc9f6080e'::uuid, -- Артишок
    '906377b2-80d7-4a58-b054-2bfd8b1fe548'::uuid, -- Фенхель
    'd45cb976-c1bc-44fd-8de6-1a82d0aacc14'::uuid, -- Ревень
    'b0d5554d-21a2-4af8-aa69-8ac74ca50d7b'::uuid, -- Тархун (эстрагон)
    'cc5af44e-f50a-4fca-b1a9-0e378188fd90'::uuid, -- Шалфей
    '3a137db1-e9aa-4730-a12e-fe816aaaa502'::uuid, -- Шиитаке
    '906ec5cb-5b72-4538-8114-346a2eaa8b4e'::uuid, -- Трюфель
    '296bc7bc-07ce-4dca-abb7-8edfec19e59f'::uuid, -- Баранья нога
    '2cc65a7c-8217-4f62-a244-7170b9881f62'::uuid, -- Фарш бараний
    'e84382bb-c91b-4510-bf95-c8df09ecfabd'::uuid, -- Бараньи ребрышки
    'ccf9e6fe-b265-4a73-9575-667af66d1e92'::uuid, -- Баранья лопатка
    'af0c8764-a03b-4ff9-b5c3-11d1d67ae561'::uuid, -- Хамон
    '556a89e5-1bf3-45a5-a729-dee338c35a7c'::uuid, -- Пикша
    '46ff055b-c765-47e2-9f5c-65e6f3e97c6a'::uuid, -- Дорадо
    '346157ee-6e11-4646-be89-c9fb61e4d1cf'::uuid, -- Сибас
    'ecd64406-3bfc-432a-aac5-0eed7a5b3f7c'::uuid, -- Пангасиус
    'e6328b7a-84ea-48de-a3f2-f1a4e61b1499'::uuid, -- Креветки тигровые
    '549286c7-a63c-4337-afa6-798ca2fed785'::uuid, -- Креветки мелкие
    'a062cde8-bd01-4b86-9ab8-5f9efdc6090c'::uuid, -- Осьминоги
    '112a754e-d05a-44fb-83da-a0136da99902'::uuid, -- Гребешки
    'c8b86bf4-da92-44e0-b556-2b65292cab46'::uuid, -- Устрицы
    '76dc5e0d-f780-40c8-b048-c0e7faf00583'::uuid, -- Крабы
    '6f7a3e43-9279-4279-b64b-a381d557eee0'::uuid, -- Лангустины
    '715f2d04-a3e1-483f-bc73-071744ea7897'::uuid, -- Икра черная
    '8cb29a03-60a6-408a-97ca-241c920558f2'::uuid, -- Мацони
    '458c1000-3d2f-48a6-8eec-eb004b8637fa'::uuid, -- Топленое масло (гхи)
    'c3ea186c-18b2-4268-9279-253b3d6cfb18'::uuid, -- Российский сыр
    '2ce53dc4-3f46-47e5-b370-668b92e8896d'::uuid, -- Питта
    'fad2b8b6-1a65-4623-b99f-17eaec614a51'::uuid, -- Тортилья кукурузная
    'e48cb22b-f6d1-472b-9e18-4866daf8a257'::uuid, -- Багель
    'fb4099b2-55ca-480f-9efa-8eedf5329297'::uuid, -- Блины готовые
    '10def663-a0a3-4c1e-ba81-a63b15f973bc'::uuid, -- Оладьи готовые
    '9082bcac-20af-43b0-8bc2-67a605d67bd7'::uuid, -- Пирог готовый
    '42c02647-b42a-4a5e-97ac-21b943d0672e'::uuid, -- Масло виноградной косточки
    '15987deb-d83d-4314-9ec2-50a63026a103'::uuid, -- Агар-агар
    'be92a8df-6709-40c6-b1ab-38aea336386d'::uuid, -- Рыбный соус
    'bf5e87ef-901a-4b8f-9476-0190075c749a'::uuid, -- Соус Хойсин
    'f016153e-7c2c-4b70-b861-a14c17ff0cca'::uuid, -- Кимчи-база
    '5be51f37-6735-4cdb-a934-15710dee27d3'::uuid, -- Наршараб
    '65ab4a1c-bca7-4cd3-a5b1-78bf7875cab3'::uuid, -- Рис круглозерный
    'a3e07ffb-ac6b-4f9d-91bb-981fd906ed02'::uuid, -- Рис бурый
    '79e963c1-db26-4d1b-b3fd-a97695ee61b5'::uuid, -- Рис дикий
    'cca472bf-8b9a-46e2-b5da-d0ba4cddf7a9'::uuid, -- Рис арборио
    '3326f7fc-f69e-46d4-937d-7938f7f419a1'::uuid, -- Рис жасмин
    'f4c0a1fb-9630-4259-ba2d-9ab0e1b47aa2'::uuid, -- Рис басмати
    'ddec5726-3499-4656-b796-1c5af4965189'::uuid, -- Полба
    'd5bc09b1-ddc5-4d17-8820-65b27c8a8376'::uuid, -- Маш
    '1dfb091e-8f4b-4640-a04f-d69cf2921ca5'::uuid, -- Пенне
    'e9d280e0-af47-4007-90c5-f02e9fcd72a7'::uuid, -- Фузилли
    '50db9065-b482-48fa-b145-8f6070de409d'::uuid, -- Фарфалле
    'c378ca82-1d82-475e-8943-3b8e93e76c84'::uuid, -- Папарделле
    '0f46bef0-0d1a-4964-8afd-0d0e9e26be47'::uuid, -- Ротэле
    '6ee93de3-b24d-4465-bf0b-107874e0636e'::uuid, -- Соль морская
    'e20c12c6-1976-411d-992c-8363da7c6abe'::uuid, -- Соль йодированная
    'fff630a2-5dd4-452c-a454-81c6ac874dd3'::uuid, -- Замороженные креветки
    'f4c3aef4-9565-40f1-854b-c032a1449883'::uuid, -- Матча
    '404536f5-9081-4612-b945-b0645a9ed517'::uuid, -- Какао порошок для напитков
    'fd647d54-c4a2-40da-9875-4b8e230314a9'::uuid, -- Вода питьевая газированная
    'f40d1179-9920-4501-80ff-9f834dc43895'::uuid, -- Вода минеральная
    'd70e952b-b3a9-4e2a-b084-852b979099e9'::uuid, -- Вино розовое
    '870e3113-32d0-4961-9642-4a0f72e17f99'::uuid, -- Водка
    'a578827e-8054-49b8-b77d-186e240753e0'::uuid, -- Виски
    'c3d36468-e955-4015-9b7e-88b408fe558e'::uuid, -- Ром
    'b30cf796-cd6c-4625-9334-9d71db79fa3d'::uuid, -- Джин
    '2f0cbf36-15f2-4a6a-86cf-bfbb8c616dcd'::uuid, -- Текила
    '46489547-3ccf-4c22-ba25-24f3b2b482b1'::uuid, -- Коньяк
    '7988a944-dda1-41dc-8fa0-c841a88c98d9'::uuid, -- Ликер
    'd67fda4b-087b-46f5-9a43-eafe41176a66'::uuid, -- Сидр
    '1cec60e5-292c-4f3d-b429-eb3e913e4b08'::uuid, -- Вермут
    '5d4c40fb-8488-46ac-adf2-9207bb42d95a'::uuid, -- Мёд гречишный
    '8dedab25-2ad4-4b15-80d9-59baa0d39b73'::uuid, -- Мёд липовый
    '2122f625-c22a-4a9d-97ee-f554613d5b8a'::uuid, -- Ирис
    'fe390a6f-4a26-45ee-a6c9-d9dc664d0e3b'::uuid, -- Кленовый сироп
    'ab1e252f-1ee9-4348-8652-1357a5f818a9'::uuid -- Сироп агавы
  )
  AND NOT EXISTS (SELECT 1 FROM public.fridge_items fi WHERE fi.product_id = p.id)
  AND NOT EXISTS (SELECT 1 FROM public.recipe_ingredients ri WHERE ri.product_id = p.id)
  AND NOT EXISTS (SELECT 1 FROM public.meal_slots ms WHERE ms.product_id = p.id)
  AND NOT EXISTS (SELECT 1 FROM public.purchase_records pr WHERE pr.product_id = p.id)
  AND NOT EXISTS (SELECT 1 FROM public.store_product_prices sp WHERE sp.product_id = p.id);
