-- Coolinar Initial Schema (PostgreSQL / Supabase)
-- Includes: Auth & Households, Planner Settings, Products & Fridge,
-- Recipes, Prepared Dishes, Meal Slots, Shopping List, Purchase Records, RLS & Storage.

-- 1. Extensions
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 2. Utility triggers & helper functions
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

-- 3. Auth & Households
CREATE TABLE public.households (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL DEFAULT 'Мой дом',
    invite_code TEXT NOT NULL UNIQUE DEFAULT UPPER(SUBSTR(REPLACE(gen_random_uuid()::text, '-', ''), 1, 8)),
    created_by UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_households_created_by ON public.households(created_by);

CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    display_name TEXT NOT NULL DEFAULT '',
    avatar_url TEXT,
    default_household_id UUID REFERENCES public.households(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_profiles_default_household ON public.profiles(default_household_id);

CREATE TABLE public.household_members (
    household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    role TEXT NOT NULL CHECK (role IN ('owner', 'member')) DEFAULT 'owner',
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (household_id, user_id)
);

CREATE INDEX idx_household_members_user ON public.household_members(user_id);

-- Helper schema & function for RLS policies (not exposed via Data API)
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC;
GRANT USAGE ON SCHEMA private TO authenticated;

CREATE OR REPLACE FUNCTION private.is_household_member(hid UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.household_members hm
        WHERE hm.household_id = hid
          AND hm.user_id = (SELECT auth.uid())
    );
$$;

REVOKE ALL ON FUNCTION private.is_household_member(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION private.is_household_member(UUID) TO authenticated;

-- 4. Planner Settings
CREATE TABLE public.planner_settings (
    household_id UUID PRIMARY KEY REFERENCES public.households(id) ON DELETE CASCADE,
    default_servings INT NOT NULL CHECK (default_servings > 0) DEFAULT 2,
    cooking_weekdays INT[] NOT NULL DEFAULT ARRAY[1, 3, 6],
    enabled_meal_types TEXT[] NOT NULL DEFAULT ARRAY['breakfast', 'lunch', 'dinner'],
    currency TEXT NOT NULL DEFAULT 'BYN',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. Products & Fridge Items
CREATE TABLE public.products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID REFERENCES public.households(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    name_en TEXT,
    category TEXT NOT NULL DEFAULT 'other',
    base_unit TEXT NOT NULL CHECK (base_unit IN ('g', 'ml', 'pcs')),
    default_display_unit TEXT NOT NULL CHECK (default_display_unit IN ('g', 'kg', 'ml', 'l', 'pcs')),
    icon_name TEXT,
    is_default_to_taste BOOLEAN NOT NULL DEFAULT FALSE,
    is_always_available BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_products_household ON public.products(household_id);

CREATE TABLE public.fridge_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
    quantity_in_base_unit NUMERIC(12, 3) NOT NULL CHECK (quantity_in_base_unit >= 0) DEFAULT 0,
    last_price_per_base_unit NUMERIC(12, 6) CHECK (last_price_per_base_unit >= 0),
    expires_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ
);

CREATE UNIQUE INDEX uq_fridge_items_active
    ON public.fridge_items(household_id, product_id)
    WHERE deleted_at IS NULL;
CREATE INDEX idx_fridge_items_product ON public.fridge_items(product_id);

-- 6. Recipes & Ingredients
CREATE TABLE public.recipes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description_text TEXT NOT NULL DEFAULT '',
    category TEXT NOT NULL DEFAULT 'main',
    difficulty TEXT NOT NULL DEFAULT 'easy',
    cooking_method TEXT,
    prep_time_minutes INT CHECK (prep_time_minutes >= 0),
    base_servings INT NOT NULL CHECK (base_servings > 0) DEFAULT 2,
    is_favorite BOOLEAN NOT NULL DEFAULT FALSE,
    steps JSONB NOT NULL DEFAULT '[]'::jsonb,
    image_path TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_recipes_household ON public.recipes(household_id);

CREATE TABLE public.recipe_ingredients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    recipe_id UUID NOT NULL REFERENCES public.recipes(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE RESTRICT,
    quantity NUMERIC(12, 3) NOT NULL CHECK (quantity >= 0),
    unit TEXT NOT NULL CHECK (unit IN ('g', 'kg', 'ml', 'l', 'pcs', 'tbsp', 'tsp', 'pinch', 'to_taste')),
    is_optional BOOLEAN NOT NULL DEFAULT FALSE,
    sort_order INT NOT NULL DEFAULT 0
);

CREATE INDEX idx_recipe_ingredients_recipe ON public.recipe_ingredients(recipe_id);
CREATE INDEX idx_recipe_ingredients_product ON public.recipe_ingredients(product_id);

-- 7. Prepared Dishes & Meal Slots
CREATE TABLE public.prepared_dishes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    recipe_id UUID NOT NULL REFERENCES public.recipes(id) ON DELETE CASCADE,
    cooked_servings INT NOT NULL CHECK (cooked_servings > 0),
    remaining_servings INT NOT NULL CHECK (remaining_servings >= 0),
    cooked_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_prepared_dishes_household ON public.prepared_dishes(household_id);
CREATE INDEX idx_prepared_dishes_recipe ON public.prepared_dishes(recipe_id);

CREATE TABLE public.meal_slots (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    date DATE NOT NULL,
    meal_type TEXT NOT NULL CHECK (meal_type IN ('breakfast', 'lunch', 'dinner', 'snack')),
    recipe_id UUID NOT NULL REFERENCES public.recipes(id) ON DELETE CASCADE,
    servings INT NOT NULL CHECK (servings > 0) DEFAULT 2,
    status TEXT NOT NULL CHECK (status IN ('planned', 'cooked', 'covered_by_prepared', 'consumed', 'skipped')) DEFAULT 'planned',
    prepared_dish_id UUID REFERENCES public.prepared_dishes(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_meal_slots_household_date ON public.meal_slots(household_id, date);
CREATE INDEX idx_meal_slots_recipe ON public.meal_slots(recipe_id);
CREATE INDEX idx_meal_slots_prepared_dish ON public.meal_slots(prepared_dish_id);

-- 8. Shopping List & Purchase History
CREATE TABLE public.shopping_list_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
    custom_name TEXT,
    quantity_in_base_unit NUMERIC(12, 3) CHECK (quantity_in_base_unit >= 0),
    display_unit TEXT CHECK (display_unit IN ('g', 'kg', 'ml', 'l', 'pcs')),
    is_manual BOOLEAN NOT NULL DEFAULT FALSE,
    is_purchased BOOLEAN NOT NULL DEFAULT FALSE,
    purchased_price_total NUMERIC(12, 2) CHECK (purchased_price_total >= 0),
    period_start_date DATE NOT NULL DEFAULT CURRENT_DATE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_shopping_list_household ON public.shopping_list_items(household_id);
CREATE INDEX idx_shopping_list_items_product ON public.shopping_list_items(product_id);

CREATE TABLE public.purchase_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
    item_name TEXT NOT NULL,
    quantity_in_base_unit NUMERIC(12, 3) NOT NULL CHECK (quantity_in_base_unit >= 0),
    total_price NUMERIC(12, 2) NOT NULL CHECK (total_price >= 0),
    price_per_base_unit NUMERIC(12, 6) NOT NULL CHECK (price_per_base_unit >= 0),
    purchased_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    purchased_by UUID REFERENCES auth.users(id) ON DELETE SET NULL
);

CREATE INDEX idx_purchase_records_household_date ON public.purchase_records(household_id, purchased_at DESC);
CREATE INDEX idx_purchase_records_product ON public.purchase_records(product_id);
CREATE INDEX idx_purchase_records_purchased_by ON public.purchase_records(purchased_by);

-- 9. Updated-at triggers
CREATE TRIGGER trg_households_updated_at BEFORE UPDATE ON public.households FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_planner_settings_updated_at BEFORE UPDATE ON public.planner_settings FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_products_updated_at BEFORE UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_fridge_items_updated_at BEFORE UPDATE ON public.fridge_items FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_recipes_updated_at BEFORE UPDATE ON public.recipes FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_prepared_dishes_updated_at BEFORE UPDATE ON public.prepared_dishes FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_meal_slots_updated_at BEFORE UPDATE ON public.meal_slots FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_shopping_list_items_updated_at BEFORE UPDATE ON public.shopping_list_items FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 10. Auto-provision profile & personal household on user signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    new_household_id UUID;
BEGIN
    INSERT INTO public.households (name, created_by)
    VALUES ('Мой дом', NEW.id)
    RETURNING id INTO new_household_id;

    INSERT INTO public.profiles (id, display_name, default_household_id)
    VALUES (
        NEW.id,
        COALESCE(NULLIF(TRIM(NEW.raw_user_meta_data->>'full_name'), ''), split_part(COALESCE(NEW.email, ''), '@', 1), 'Пользователь'),
        new_household_id
    );

    INSERT INTO public.household_members (household_id, user_id, role)
    VALUES (new_household_id, NEW.id, 'owner');

    INSERT INTO public.planner_settings (household_id)
    VALUES (new_household_id);

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC;

CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 10b. RPC to join another household by invite code
CREATE OR REPLACE FUNCTION public.join_household_by_code(p_code TEXT)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := (SELECT auth.uid());
    v_household_id UUID;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    SELECT id INTO v_household_id
    FROM public.households
    WHERE invite_code = UPPER(TRIM(p_code))
    LIMIT 1;

    IF v_household_id IS NULL THEN
        RAISE EXCEPTION 'Код приглашения не найден';
    END IF;

    INSERT INTO public.household_members (household_id, user_id, role)
    VALUES (v_household_id, v_user_id, 'member')
    ON CONFLICT (household_id, user_id) DO NOTHING;

    UPDATE public.profiles
    SET default_household_id = v_household_id
    WHERE id = v_user_id;

    RETURN v_household_id;
END;
$$;

REVOKE ALL ON FUNCTION public.join_household_by_code(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.join_household_by_code(TEXT) TO authenticated;

-- 11. Row Level Security (RLS)
ALTER TABLE public.households ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.household_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.planner_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fridge_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.recipes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.recipe_ingredients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prepared_dishes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.meal_slots ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shopping_list_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.purchase_records ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
GRANT USAGE ON SCHEMA public TO authenticated;

GRANT SELECT, UPDATE ON public.profiles TO authenticated;
GRANT SELECT, UPDATE ON public.households TO authenticated;
GRANT SELECT ON public.household_members TO authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE ON
    public.planner_settings,
    public.products,
    public.fridge_items,
    public.recipes,
    public.recipe_ingredients,
    public.prepared_dishes,
    public.meal_slots,
    public.shopping_list_items,
    public.purchase_records
TO authenticated;

-- Profiles: user can read/update own profile
CREATE POLICY "profiles_select_own" ON public.profiles
    FOR SELECT TO authenticated
    USING (id = (SELECT auth.uid()));
CREATE POLICY "profiles_update_own" ON public.profiles
    FOR UPDATE TO authenticated
    USING (id = (SELECT auth.uid()))
    WITH CHECK (id = (SELECT auth.uid()));

-- Households & members
CREATE POLICY "households_member_select" ON public.households
    FOR SELECT TO authenticated
    USING (private.is_household_member(id));
CREATE POLICY "households_owner_update" ON public.households
    FOR UPDATE TO authenticated
    USING (created_by = (SELECT auth.uid()))
    WITH CHECK (created_by = (SELECT auth.uid()));

CREATE POLICY "household_members_select" ON public.household_members
    FOR SELECT TO authenticated
    USING (private.is_household_member(household_id));

-- Planner settings
CREATE POLICY "planner_settings_member_all" ON public.planner_settings
    FOR ALL TO authenticated
    USING (private.is_household_member(household_id))
    WITH CHECK (private.is_household_member(household_id));

-- Products: system products (household_id IS NULL) are readable by all authenticated users; custom products scoped by household
CREATE POLICY "products_select" ON public.products
    FOR SELECT TO authenticated
    USING (household_id IS NULL OR private.is_household_member(household_id));
CREATE POLICY "products_insert_custom" ON public.products
    FOR INSERT TO authenticated
    WITH CHECK (household_id IS NOT NULL AND private.is_household_member(household_id));
CREATE POLICY "products_update_custom" ON public.products
    FOR UPDATE TO authenticated
    USING (household_id IS NOT NULL AND private.is_household_member(household_id))
    WITH CHECK (household_id IS NOT NULL AND private.is_household_member(household_id));
CREATE POLICY "products_delete_custom" ON public.products
    FOR DELETE TO authenticated
    USING (household_id IS NOT NULL AND private.is_household_member(household_id));

-- Household-scoped tables
CREATE POLICY "fridge_items_member_all" ON public.fridge_items
    FOR ALL TO authenticated
    USING (private.is_household_member(household_id))
    WITH CHECK (private.is_household_member(household_id));

CREATE POLICY "recipes_member_all" ON public.recipes
    FOR ALL TO authenticated
    USING (private.is_household_member(household_id))
    WITH CHECK (private.is_household_member(household_id));

CREATE POLICY "recipe_ingredients_member_all" ON public.recipe_ingredients
    FOR ALL TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.recipes r
            WHERE r.id = recipe_id AND private.is_household_member(r.household_id)
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.recipes r
            WHERE r.id = recipe_id AND private.is_household_member(r.household_id)
        )
    );

CREATE POLICY "prepared_dishes_member_all" ON public.prepared_dishes
    FOR ALL TO authenticated
    USING (private.is_household_member(household_id))
    WITH CHECK (private.is_household_member(household_id));

CREATE POLICY "meal_slots_member_all" ON public.meal_slots
    FOR ALL TO authenticated
    USING (private.is_household_member(household_id))
    WITH CHECK (private.is_household_member(household_id));

CREATE POLICY "shopping_list_items_member_all" ON public.shopping_list_items
    FOR ALL TO authenticated
    USING (private.is_household_member(household_id))
    WITH CHECK (private.is_household_member(household_id));

CREATE POLICY "purchase_records_member_all" ON public.purchase_records
    FOR ALL TO authenticated
    USING (private.is_household_member(household_id))
    WITH CHECK (private.is_household_member(household_id));

-- 12. Storage Buckets
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
    ('avatars', 'avatars', FALSE, NULL, NULL),
    ('recipes', 'recipes', FALSE, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp'])
ON CONFLICT (id) DO UPDATE SET
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

CREATE POLICY "avatars_own_all" ON storage.objects
    FOR ALL TO authenticated
    USING (
        bucket_id = 'avatars' AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    )
    WITH CHECK (
        bucket_id = 'avatars' AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    );

CREATE POLICY "recipes_household_all" ON storage.objects
    FOR ALL TO authenticated
    USING (
        bucket_id = 'recipes'
        AND (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
        AND private.is_household_member(((storage.foldername(name))[1])::uuid)
    )
    WITH CHECK (
        bucket_id = 'recipes'
        AND (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
        AND private.is_household_member(((storage.foldername(name))[1])::uuid)
    );
