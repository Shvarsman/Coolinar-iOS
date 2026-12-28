-- Add optional daily calorie limit (kcal) to public.planner_settings

ALTER TABLE public.planner_settings
    ADD COLUMN IF NOT EXISTS daily_calorie_limit NUMERIC(8, 2)
        CHECK (daily_calorie_limit IS NULL OR daily_calorie_limit > 0);
