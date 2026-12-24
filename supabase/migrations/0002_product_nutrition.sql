-- Add KBJU nutrition fields (per 100 g / 100 ml) and average piece weight to public.products

ALTER TABLE public.products
    ADD COLUMN IF NOT EXISTS calories_per_100 NUMERIC(7, 2) CHECK (calories_per_100 >= 0),
    ADD COLUMN IF NOT EXISTS protein_per_100 NUMERIC(6, 2) CHECK (protein_per_100 >= 0),
    ADD COLUMN IF NOT EXISTS fat_per_100 NUMERIC(6, 2) CHECK (fat_per_100 >= 0),
    ADD COLUMN IF NOT EXISTS carbs_per_100 NUMERIC(6, 2) CHECK (carbs_per_100 >= 0),
    ADD COLUMN IF NOT EXISTS grams_per_piece NUMERIC(8, 2) CHECK (grams_per_piece > 0);
