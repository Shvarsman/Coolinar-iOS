-- Seed 16 default system product_variants matching CatalogSeeder.swift deterministic UUIDs

INSERT INTO public.product_variants (
    id, household_id, product_id, name,
    calories_per_100, protein_per_100, fat_per_100, carbs_per_100,
    is_default_choice, aliases, updated_at
) VALUES
    ('19b13081-036e-4a2a-ae15-78b2b6264371', NULL, 'f0f21d84-1453-4e02-91b1-5b3413a76ebf', '1.5%', 45, 3.0, 1.5, 4.8, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('fa86021f-8d32-4abb-97df-81865ca8112d', NULL, 'f0f21d84-1453-4e02-91b1-5b3413a76ebf', '2.5%', 54, 2.9, 2.5, 4.8, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('3491b6b1-a4fb-4545-ab06-511b64129e1b', NULL, 'f0f21d84-1453-4e02-91b1-5b3413a76ebf', '3.2%', 60, 3.0, 3.2, 4.7, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('0546bdcb-0891-4ff8-8160-5b3f9b5156bc', NULL, 'f0f21d84-1453-4e02-91b1-5b3413a76ebf', 'Безлактозное', 55, 2.9, 2.5, 4.8, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('b666fa7b-f813-4eca-ba78-ca055e71c45e', NULL, 'cf75670a-5c1a-49ad-b9fa-3b17759d4ef5', '0%', 79, 18.0, 0.2, 1.5, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('bdcf3172-ae58-4059-830a-8184e4f51de9', NULL, 'cf75670a-5c1a-49ad-b9fa-3b17759d4ef5', '5%', 121, 17.0, 5.0, 1.8, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('e259e3cf-ec4e-4ace-8ba2-f8f6c0abdfe7', NULL, 'cf75670a-5c1a-49ad-b9fa-3b17759d4ef5', '9%', 159, 16.0, 9.0, 2.0, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('e2d7fd0d-3ef2-41cd-ba49-962556b8afb8', NULL, '6a00132c-527f-4f7d-838a-ede0930fae58', '10%', 119, 3.0, 10.0, 3.4, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('87d41959-10c4-4f22-b779-15305bf0b4be', NULL, '6a00132c-527f-4f7d-838a-ede0930fae58', '15%', 162, 2.9, 15.0, 3.3, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('b449925b-a5a8-46d1-a1a5-71161eac4019', NULL, '6a00132c-527f-4f7d-838a-ede0930fae58', '20%', 206, 2.8, 20.0, 3.2, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('64b54f67-cd6a-4aa7-8b26-34a8796234e3', NULL, '45a0b305-556f-412a-a64a-3b5b63c50df6', '1%', 40, 3.0, 1.0, 4.0, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('6cc4169a-318e-4d13-a312-8225b23aba77', NULL, '45a0b305-556f-412a-a64a-3b5b63c50df6', '2.5%', 53, 3.0, 2.5, 4.0, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('ca136caa-b621-4e5e-b3d4-0a9726fa4bcb', NULL, '45a0b305-556f-412a-a64a-3b5b63c50df6', '3.2%', 59, 2.9, 3.2, 4.0, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('cb18f443-f415-47bf-b84a-17918425a69c', NULL, 'e2c05185-fc0a-44b8-8268-add06fabec37', '10%', 118, 2.7, 10.0, 4.0, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('ac914129-3d09-40d6-b081-e985d0d1b665', NULL, 'e2c05185-fc0a-44b8-8268-add06fabec37', '20%', 207, 2.5, 20.0, 3.7, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z'),
    ('1d149919-d9d7-4f20-9e4f-a73ad7aed7a1', NULL, 'e2c05185-fc0a-44b8-8268-add06fabec37', '33%', 322, 2.2, 33.0, 3.2, FALSE, ARRAY[]::text[], '1970-01-01T00:00:00Z')
ON CONFLICT (id) DO UPDATE SET
    name = EXCLUDED.name,
    calories_per_100 = EXCLUDED.calories_per_100,
    protein_per_100 = EXCLUDED.protein_per_100,
    fat_per_100 = EXCLUDED.fat_per_100,
    carbs_per_100 = EXCLUDED.carbs_per_100;
