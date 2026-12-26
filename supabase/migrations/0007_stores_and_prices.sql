-- Stores and store product prices for Belarus chains (CLNR-19)

CREATE TABLE IF NOT EXISTS public.stores (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug TEXT NOT NULL UNIQUE,
    name TEXT NOT NULL,
    chain TEXT NOT NULL,
    city TEXT NOT NULL DEFAULT 'Минск',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_stores_updated_at ON public.stores;
CREATE TRIGGER trg_stores_updated_at
    BEFORE UPDATE ON public.stores
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.stores ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.stores TO authenticated;

DROP POLICY IF EXISTS "stores_select" ON public.stores;
CREATE POLICY "stores_select" ON public.stores
    FOR SELECT TO authenticated
    USING (true);

INSERT INTO public.stores (id, slug, name, chain, city, is_active) VALUES
    ('50000000-0000-4000-8000-000000000001', 'edostavka', 'Едоставка (Евроопт)', 'Евроопт', 'Минск', TRUE),
    ('50000000-0000-4000-8000-000000000002', 'green', 'Green', 'Green', 'Минск', TRUE),
    ('50000000-0000-4000-8000-000000000003', 'sosedi', 'Соседи', 'Соседи', 'Минск', TRUE),
    ('50000000-0000-4000-8000-000000000004', 'gippo', 'Гиппо', 'Гиппо', 'Минск', TRUE),
    ('50000000-0000-4000-8000-000000000005', 'korona', 'Корона', 'Корона', 'Минск', TRUE),
    ('50000000-0000-4000-8000-000000000006', 'santa', 'Санта', 'Санта', 'Минск', TRUE),
    ('50000000-0000-4000-8000-000000000007', 'hit', 'Хит!', 'Хит!', 'Минск', TRUE)
ON CONFLICT (slug) DO UPDATE SET
    name = EXCLUDED.name,
    chain = EXCLUDED.chain,
    city = EXCLUDED.city,
    is_active = EXCLUDED.is_active;

CREATE TABLE IF NOT EXISTS public.store_product_prices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID REFERENCES public.households(id) ON DELETE CASCADE,
    store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
    variant_id UUID REFERENCES public.product_variants(id) ON DELETE SET NULL,
    price_per_base_unit NUMERIC(12, 6) NOT NULL CHECK (price_per_base_unit >= 0),
    sample_sku_name TEXT,
    sample_pack_price NUMERIC(12, 2) CHECK (sample_pack_price >= 0),
    sample_pack_qty_base NUMERIC(12, 3) CHECK (sample_pack_qty_base > 0),
    is_promo BOOLEAN NOT NULL DEFAULT FALSE,
    source TEXT NOT NULL DEFAULT 'seed',
    fetched_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_store_product_prices_active
    ON public.store_product_prices(
        COALESCE(household_id, '00000000-0000-0000-0000-000000000000'::uuid),
        store_id,
        product_id,
        COALESCE(variant_id, '00000000-0000-0000-0000-000000000000'::uuid)
    )
    WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_store_product_prices_product
    ON public.store_product_prices(product_id, variant_id)
    WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_store_product_prices_store
    ON public.store_product_prices(store_id)
    WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_store_product_prices_household
    ON public.store_product_prices(household_id)
    WHERE household_id IS NOT NULL AND deleted_at IS NULL;

DROP TRIGGER IF EXISTS trg_store_product_prices_updated_at ON public.store_product_prices;
CREATE TRIGGER trg_store_product_prices_updated_at
    BEFORE UPDATE ON public.store_product_prices
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.store_product_prices ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.store_product_prices TO authenticated;

DROP POLICY IF EXISTS "store_product_prices_select" ON public.store_product_prices;
CREATE POLICY "store_product_prices_select" ON public.store_product_prices
    FOR SELECT TO authenticated
    USING (household_id IS NULL OR private.is_household_member(household_id));

DROP POLICY IF EXISTS "store_product_prices_insert" ON public.store_product_prices;
CREATE POLICY "store_product_prices_insert" ON public.store_product_prices
    FOR INSERT TO authenticated
    WITH CHECK (household_id IS NOT NULL AND private.is_household_member(household_id));

DROP POLICY IF EXISTS "store_product_prices_update" ON public.store_product_prices;
CREATE POLICY "store_product_prices_update" ON public.store_product_prices
    FOR UPDATE TO authenticated
    USING (household_id IS NOT NULL AND private.is_household_member(household_id))
    WITH CHECK (household_id IS NOT NULL AND private.is_household_member(household_id));

DROP POLICY IF EXISTS "store_product_prices_delete" ON public.store_product_prices;
CREATE POLICY "store_product_prices_delete" ON public.store_product_prices
    FOR DELETE TO authenticated
    USING (household_id IS NOT NULL AND private.is_household_member(household_id));

ALTER TABLE public.planner_settings
    ADD COLUMN IF NOT EXISTS preferred_store_id UUID REFERENCES public.stores(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_planner_settings_preferred_store
    ON public.planner_settings(preferred_store_id)
    WHERE preferred_store_id IS NOT NULL;
