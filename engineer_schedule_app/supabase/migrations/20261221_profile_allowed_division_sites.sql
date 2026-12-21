-- Add per-user specific maintenance site assignments for Division Leads & Zonal Heads.
-- Effective access for non-admin users is the UNION of allowed_divisions and allowed_division_sites.
-- Admin users (role = 'admin') always have access to all 8 divisions and all sites.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS allowed_division_sites TEXT[] NOT NULL DEFAULT '{}'::text[];

COMMENT ON COLUMN public.profiles.allowed_division_sites IS
  'Specific maintenance sites assigned to non-admin users (e.g., Zonal Heads or Division Leads) in addition to allowed_divisions.';

CREATE INDEX IF NOT EXISTS idx_profiles_allowed_division_sites
  ON public.profiles USING gin (allowed_division_sites);
