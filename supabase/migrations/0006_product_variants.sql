-- Product variants: optional sub-types / fat levels / brands for base products (CLNR-22)

CREATE TABLE IF NOT EXISTS public.product_variants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID REFERENCES public.households(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    brand TEXT,
    package_size_in_base_unit NUMERIC(12, 3) CHECK (package_size_in_base_unit > 0),
    calories_per_100 NUMERIC(8, 2) CHECK (calories_per_100 >= 0),
    protein_per_100 NUMERIC(8, 2) CHECK (protein_per_100 >= 0),
    fat_per_100 NUMERIC(8, 2) CHECK (fat_per_100 >= 0),
    carbs_per_100 NUMERIC(8, 2) CHECK (carbs_per_100 >= 0),
    is_default_choice BOOLEAN NOT NULL DEFAULT FALSE,
    aliases TEXT[] NOT NULL DEFAULT ARRAY[]::text[],
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_product_variants_product
    ON public.product_variants(product_id)
    WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_product_variants_household
    ON public.product_variants(household_id)
    WHERE deleted_at IS NULL;

DROP TRIGGER IF EXISTS trg_product_variants_updated_at ON public.product_variants;
CREATE TRIGGER trg_product_variants_updated_at
    BEFORE UPDATE ON public.product_variants
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.product_variants ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.product_variants TO authenticated;

DROP POLICY IF EXISTS "product_variants_select" ON public.product_variants;
CREATE POLICY "product_variants_select" ON public.product_variants
    FOR SELECT TO authenticated
    USING (household_id IS NULL OR private.is_household_member(household_id));

DROP POLICY IF EXISTS "product_variants_insert" ON public.product_variants;
CREATE POLICY "product_variants_insert" ON public.product_variants
    FOR INSERT TO authenticated
    WITH CHECK (household_id IS NOT NULL AND private.is_household_member(household_id));

DROP POLICY IF EXISTS "product_variants_update" ON public.product_variants;
CREATE POLICY "product_variants_update" ON public.product_variants
    FOR UPDATE TO authenticated
    USING (household_id IS NOT NULL AND private.is_household_member(household_id))
    WITH CHECK (household_id IS NOT NULL AND private.is_household_member(household_id));

DROP POLICY IF EXISTS "product_variants_delete" ON public.product_variants;
CREATE POLICY "product_variants_delete" ON public.product_variants
    FOR DELETE TO authenticated
    USING (household_id IS NOT NULL AND private.is_household_member(household_id));

-- Add nullable variant_id references
ALTER TABLE public.fridge_items
    ADD COLUMN IF NOT EXISTS variant_id UUID REFERENCES public.product_variants(id) ON DELETE SET NULL;

DROP INDEX IF EXISTS public.uq_fridge_items_active;
CREATE UNIQUE INDEX uq_fridge_items_active
    ON public.fridge_items(household_id, product_id, COALESCE(variant_id, '00000000-0000-0000-0000-000000000000'::uuid))
    WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_fridge_items_variant
    ON public.fridge_items(variant_id)
    WHERE variant_id IS NOT NULL;

ALTER TABLE public.recipe_ingredients
    ADD COLUMN IF NOT EXISTS variant_id UUID REFERENCES public.product_variants(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_recipe_ingredients_variant
    ON public.recipe_ingredients(variant_id)
    WHERE variant_id IS NOT NULL;

ALTER TABLE public.shopping_list_items
    ADD COLUMN IF NOT EXISTS variant_id UUID REFERENCES public.product_variants(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_shopping_list_items_variant
    ON public.shopping_list_items(variant_id)
    WHERE variant_id IS NOT NULL;

ALTER TABLE public.purchase_records
    ADD COLUMN IF NOT EXISTS variant_id UUID REFERENCES public.product_variants(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_purchase_records_variant
    ON public.purchase_records(variant_id)
    WHERE variant_id IS NOT NULL;
