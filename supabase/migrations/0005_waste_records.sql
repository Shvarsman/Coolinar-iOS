-- Track wasted / spoiled products for budget loss analytics

CREATE TABLE IF NOT EXISTS public.waste_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
    item_name TEXT NOT NULL,
    category TEXT NOT NULL DEFAULT 'other',
    base_unit TEXT NOT NULL CHECK (base_unit IN ('g', 'ml', 'pcs')) DEFAULT 'g',
    quantity_in_base_unit NUMERIC(12, 3) NOT NULL CHECK (quantity_in_base_unit >= 0),
    estimated_loss NUMERIC(12, 2) NOT NULL CHECK (estimated_loss >= 0) DEFAULT 0,
    reason TEXT NOT NULL CHECK (reason IN ('expired', 'spoiled', 'other')) DEFAULT 'spoiled',
    wasted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    recorded_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_waste_records_household_date
    ON public.waste_records(household_id, wasted_at DESC)
    WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_waste_records_product ON public.waste_records(product_id);
CREATE INDEX IF NOT EXISTS idx_waste_records_recorded_by ON public.waste_records(recorded_by);

DROP TRIGGER IF EXISTS trg_waste_records_updated_at ON public.waste_records;
CREATE TRIGGER trg_waste_records_updated_at
    BEFORE UPDATE ON public.waste_records
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.waste_records ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.waste_records TO authenticated;

DROP POLICY IF EXISTS "waste_records_member_all" ON public.waste_records;
CREATE POLICY "waste_records_member_all" ON public.waste_records
    FOR ALL TO authenticated
    USING (private.is_household_member(household_id))
    WITH CHECK (private.is_household_member(household_id));
