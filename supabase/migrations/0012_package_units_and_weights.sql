-- Coolinar iOS v1.2 (CLNR-33): Разделение единиц «штуки» и «тара» (бан. / уп. / пуч.)
-- 1) Добавляем колонки grams_per_package и package_unit в public.products
-- 2) Расширяем CHECK-констрейнты для единиц can / pack / bunch
-- 3) Пересчитываем существующие записи fridge_items / shopping_list_items / store_product_prices для pcs -> g
-- 4) Обновляем 49 системных продуктов (23 банки, 18 упаковок, 8 пучков зелени)

ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS grams_per_package NUMERIC(8, 2) CHECK (grams_per_package > 0),
  ADD COLUMN IF NOT EXISTS package_unit TEXT CHECK (package_unit IN ('can', 'pack', 'bunch'));

ALTER TABLE public.products
  DROP CONSTRAINT IF EXISTS products_default_display_unit_check,
  ADD CONSTRAINT products_default_display_unit_check
    CHECK (default_display_unit IN ('g', 'kg', 'ml', 'l', 'pcs', 'can', 'pack', 'bunch'));

ALTER TABLE public.recipe_ingredients
  DROP CONSTRAINT IF EXISTS recipe_ingredients_unit_check,
  ADD CONSTRAINT recipe_ingredients_unit_check
    CHECK (unit IN ('g', 'kg', 'ml', 'l', 'pcs', 'can', 'pack', 'bunch', 'tbsp', 'tsp', 'pinch', 'to_taste'));

ALTER TABLE public.shopping_list_items
  DROP CONSTRAINT IF EXISTS shopping_list_items_display_unit_check,
  ADD CONSTRAINT shopping_list_items_display_unit_check
    CHECK (display_unit IN ('g', 'kg', 'ml', 'l', 'pcs', 'can', 'pack', 'bunch'));

WITH pkg(id, package_unit, grams_per_package, grams_per_piece) AS (
VALUES
  ('2b4878f0-f651-494d-a083-b091a596aa73'::uuid, 'bunch', 30::numeric, 5), -- Петрушка (Parsley)
  ('b0224b5a-0a08-47d5-86bc-b744ea8f6374'::uuid, 'bunch', 30::numeric, 5), -- Укроп (Dill)
  ('ad7314ba-963e-40af-b2db-6f5979bd66e8'::uuid, 'bunch', 30::numeric, 5), -- Кинза (Cilantro)
  ('a98fcac9-d546-4998-9f48-3aa15cb8167a'::uuid, 'bunch', 30::numeric, 5), -- Базилик (Basil)
  ('16c1da4f-0106-48d2-97bc-d61b2fe860de'::uuid, 'bunch', 25::numeric, 3), -- Мята (Mint)
  ('ee145c7e-956d-446e-a958-356653ec211a'::uuid, 'bunch', 20::numeric, 2), -- Тимьян (Thyme)
  ('f7b57ca6-bb20-40c7-99ec-42244761142f'::uuid, 'bunch', 20::numeric, 3), -- Розмарин (Rosemary)
  ('895a64e2-4357-4005-ae2a-cfe4c367cd1b'::uuid, 'bunch', 20::numeric, 2), -- Орегано (Oregano)
  ('1207dddd-d4b1-4b88-8ef5-87aa00db10da'::uuid, 'pack', 450::numeric, 50), -- Сосиски (Sausages)
  ('20a53ee6-3204-4a1a-8769-99f59a5c1d42'::uuid, 'pack', 500::numeric, 100), -- Сардельки (Thick sausages)
  ('da5991ca-e8f7-45cf-b496-4557858bc42a'::uuid, 'can', 160::numeric, 12), -- Шпроты (Sprats)
  ('eb2d9749-14d2-4a73-b434-a7f623d35abc'::uuid, 'can', 185::numeric, NULL::numeric), -- Тунец консервированный (Canned tuna)
  ('9c6ed866-abd8-4903-a39a-8ec9daf2373f'::uuid, 'can', 240::numeric, 45), -- Сардины (Canned sardines)
  ('fd998247-808c-499b-ace4-1c4ab82371a1'::uuid, 'can', 190::numeric, NULL::numeric), -- Печень трески (Cod liver)
  ('afdd96d8-baf8-4333-911a-9ce4e4ef2950'::uuid, 'can', 130::numeric, NULL::numeric), -- Икра трески (Cod roe)
  ('7ff409c0-1d1e-4d0d-b621-b505a2446ba6'::uuid, 'can', 180::numeric, NULL::numeric), -- Икра мойвы (Capelin caviar)
  ('48a58f2c-88d2-402b-a0b9-ac7fe05a2b79'::uuid, 'can', 140::numeric, NULL::numeric), -- Икра красная (Red caviar)
  ('d3fac084-7443-4ada-a3c9-d15f249b2fe5'::uuid, 'can', 340::numeric, NULL::numeric), -- Кукуруза консервированная (Canned corn)
  ('16e23b11-0c5a-4413-8a2b-0ad92c10dd22'::uuid, 'can', 400::numeric, NULL::numeric), -- Горошек консервированный (Canned peas)
  ('2999eef2-7ec5-47dc-b4d4-aa30afd8881e'::uuid, 'can', 300::numeric, 4), -- Оливки консервированные (Canned green olives)
  ('b6a0f360-bd43-4b9e-b721-e0e340263fb8'::uuid, 'can', 300::numeric, 4), -- Маслины консервированные (Canned black olives)
  ('2738a727-aa56-490f-89d5-0d5abd1d6c8d'::uuid, 'can', 500::numeric, 45), -- Огурцы маринованные (Pickled cucumbers)
  ('d2e2924a-e7ab-48cd-aea7-a036e4083d03'::uuid, 'can', 500::numeric, 60), -- Помидоры маринованные (Pickled tomatoes)
  ('33fb1f9a-4aa4-4d4a-a429-0e19bcf64759'::uuid, 'can', 400::numeric, 60), -- Томаты в собственном соку (Tomatoes in their own juice)
  ('1c649c57-be02-43f5-87b6-40b667c4f791'::uuid, 'can', 565::numeric, 40), -- Ананасы консервированные (Canned pineapple)
  ('57c3dbb5-768b-49e8-ba53-bc30e6beeacd'::uuid, 'can', 420::numeric, 70), -- Персики консервированные (Canned peaches)
  ('e525bb4d-0b48-46b2-84f6-caa4b053fe7d'::uuid, 'can', 380::numeric, NULL::numeric), -- Сгущенное молоко (Condensed milk)
  ('e8589f23-3435-4fc7-917f-35965e386716'::uuid, 'pack', 250::numeric, 62), -- Тортилья пшеничная (Wheat tortilla)
  ('e8e7c4b3-69d3-417c-99e1-154cb2710a73'::uuid, 'pack', 300::numeric, 75), -- Булочки для бургеров (Burger buns)
  ('68fa34a0-5c0d-4c7a-9564-f8d368b224a7'::uuid, 'pack', 250::numeric, 62), -- Булочки для хот-догов (Hot dog buns)
  ('dcd389f9-7b28-4025-8408-e33eb896a819'::uuid, 'pack', 400::numeric, 35), -- Тосты (хлеб для тостов) (Toast bread)
  ('61e7bdec-f7f8-4ae6-b6f2-7aa1868a986c'::uuid, 'pack', 100::numeric, 10), -- Хлебцы (Crispbread)
  ('c90552c5-e38f-4bca-87ce-b18d06af770c'::uuid, 'pack', 180::numeric, 5), -- Крекеры (Crackers)
  ('6c246584-c4c8-4ab1-8833-6b6c3503a473'::uuid, 'pack', 200::numeric, 25), -- Вафли (Waffles)
  ('7a21eb05-5847-4ccb-bcbf-07e6bbaeecf3'::uuid, 'pack', 300::numeric, 35), -- Пряники (Gingerbread cookies)
  ('a587d53c-a7e4-4da5-8c86-5e5f4fe87c0b'::uuid, 'can', 400::numeric, NULL::numeric), -- Фасоль консервированная (Canned beans)
  ('4c9f5302-3781-4f2c-af3d-8c6d6dc4cba2'::uuid, 'pack', 55::numeric, 5.5), -- Кофе в капсулах (Coffee capsules)
  ('e77b1a19-f322-4c9e-be25-60f4a4e8f5f5'::uuid, 'pack', 40::numeric, 2), -- Чай в пакетиках (Tea bags)
  ('246bc4b7-3a4b-4498-b549-7e7903304d65'::uuid, 'can', 380::numeric, NULL::numeric), -- Сгущенка вареная (Boiled condensed milk)
  ('5340ffdd-54d5-449f-9371-2f2da0a6bd9b'::uuid, 'pack', 150::numeric, NULL::numeric), -- Чипсы картофельные (Potato chips)
  ('2f6ca64b-1783-4994-85d0-3fd21ee527a4'::uuid, 'pack', 150::numeric, NULL::numeric), -- Чипсы кукурузные (начос) (Corn chips (nachos))
  ('458598ed-60f6-41cf-8446-2f0361b1f556'::uuid, 'pack', 100::numeric, NULL::numeric), -- Попкорн (Popcorn)
  ('2c397a53-4e07-48f4-a0b0-7bb8ae0e9833'::uuid, 'pack', 100::numeric, NULL::numeric), -- Сухарики (Croutons)
  ('78dc71cb-f70b-41ba-b64b-f2b9dd602047'::uuid, 'pack', 200::numeric, 15), -- Печенье (Cookies)
  ('da27a0c6-215a-4e14-a7ba-31bee0a7e3f4'::uuid, 'pack', 250::numeric, 20), -- Баранки (Bagel rings)
  ('f670d58d-c137-44fe-85da-ffabf4dddcf3'::uuid, 'can', 338::numeric, NULL::numeric), -- Тушёнка (Canned meat stew)
  ('65aafbd8-f580-43ac-892c-167bb67c43bc'::uuid, 'can', 250::numeric, 50), -- Скумбрия консервированная (Canned mackerel)
  ('793e24b5-53b4-42fc-990d-100af90b8645'::uuid, 'can', 300::numeric, 15), -- Грибы маринованные (Pickled mushrooms)
  ('4907ade9-b666-4a7d-a351-d92a28c615b2'::uuid, 'can', 450::numeric, NULL::numeric) -- Кабачковая икра (Zucchini caviar)
),
to_migrate AS (
  SELECT p.id, pkg.package_unit, pkg.grams_per_package, pkg.grams_per_piece
  FROM public.products p
  JOIN pkg ON pkg.id = p.id
  WHERE p.household_id IS NULL
    AND p.base_unit = 'pcs'
),
mig_fridge AS (
  UPDATE public.fridge_items f
  SET
    quantity_in_base_unit = f.quantity_in_base_unit * tm.grams_per_package,
    last_price_per_base_unit = CASE
      WHEN f.last_price_per_base_unit IS NOT NULL THEN f.last_price_per_base_unit / tm.grams_per_package
      ELSE NULL
    END,
    updated_at = now()
  FROM to_migrate tm
  WHERE f.product_id = tm.id
),
mig_shopping AS (
  UPDATE public.shopping_list_items s
  SET
    quantity_in_base_unit = CASE
      WHEN s.quantity_in_base_unit IS NOT NULL THEN s.quantity_in_base_unit * tm.grams_per_package
      ELSE NULL
    END,
    display_unit = CASE
      WHEN s.display_unit = 'pcs' THEN tm.package_unit
      ELSE s.display_unit
    END,
    updated_at = now()
  FROM to_migrate tm
  WHERE s.product_id = tm.id
),
mig_prices AS (
  UPDATE public.store_product_prices sp
  SET
    price_per_base_unit = sp.price_per_base_unit / tm.grams_per_package,
    sample_pack_qty_base = CASE
      WHEN sp.sample_pack_qty_base IS NOT NULL THEN sp.sample_pack_qty_base * tm.grams_per_package
      ELSE NULL
    END,
    updated_at = now()
  FROM to_migrate tm
  WHERE sp.product_id = tm.id
)
UPDATE public.products p
SET
  base_unit = 'g',
  default_display_unit = pkg.package_unit,
  package_unit = pkg.package_unit,
  grams_per_package = pkg.grams_per_package,
  grams_per_piece = pkg.grams_per_piece,
  updated_at = now()
FROM pkg
WHERE p.id = pkg.id
  AND p.household_id IS NULL;
