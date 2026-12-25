-- Add weekly/monthly budget limits and active budget period to public.planner_settings

ALTER TABLE public.planner_settings
    ADD COLUMN IF NOT EXISTS budget_period TEXT NOT NULL DEFAULT 'week' CHECK (budget_period IN ('week', 'month')),
    ADD COLUMN IF NOT EXISTS weekly_budget_limit NUMERIC(12, 2) CHECK (weekly_budget_limit IS NULL OR weekly_budget_limit > 0),
    ADD COLUMN IF NOT EXISTS monthly_budget_limit NUMERIC(12, 2) CHECK (monthly_budget_limit IS NULL OR monthly_budget_limit > 0);
