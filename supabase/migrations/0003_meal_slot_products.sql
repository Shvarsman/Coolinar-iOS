-- Allow meal_slots to reference either a recipe OR a standalone product with quantity in base unit

ALTER TABLE public.meal_slots
    ALTER COLUMN recipe_id DROP NOT NULL;

ALTER TABLE public.meal_slots
    ADD COLUMN IF NOT EXISTS product_id UUID REFERENCES public.products(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS product_quantity_in_base_unit NUMERIC(12, 3) CHECK (product_quantity_in_base_unit IS NULL OR product_quantity_in_base_unit > 0);

ALTER TABLE public.meal_slots
    DROP CONSTRAINT IF EXISTS chk_meal_slots_target;

ALTER TABLE public.meal_slots
    ADD CONSTRAINT chk_meal_slots_target CHECK (
        (recipe_id IS NOT NULL AND product_id IS NULL AND product_quantity_in_base_unit IS NULL)
        OR
        (recipe_id IS NULL AND product_id IS NOT NULL AND product_quantity_in_base_unit IS NOT NULL AND product_quantity_in_base_unit > 0)
    );

CREATE INDEX IF NOT EXISTS idx_meal_slots_product
    ON public.meal_slots(product_id)
    WHERE product_id IS NOT NULL;
