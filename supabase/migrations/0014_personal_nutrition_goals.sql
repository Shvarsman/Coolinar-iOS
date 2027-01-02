-- Add personal nutrition goals (body profile, presets, manual targets) to public.profiles

ALTER TABLE public.profiles
    ADD COLUMN IF NOT EXISTS nutrition_goal JSONB,
    ADD COLUMN IF NOT EXISTS nutrition_goal_updated_at TIMESTAMPTZ;
