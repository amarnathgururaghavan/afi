-- Add per-user maintenance division assignments (Division 1..Division 8).
-- Admin users (role = 'admin') always have access to all 8 divisions.
-- Non-admin users can only view, edit, and delete complaints/data in their assigned divisions.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS allowed_divisions TEXT[] NOT NULL DEFAULT '{}'::text[];

COMMENT ON COLUMN public.profiles.allowed_divisions IS
  'Maintenance divisions (Division 1..Division 8) assigned to non-admin users. Admins always have access to all 8 divisions.';

CREATE INDEX IF NOT EXISTS idx_profiles_allowed_divisions
  ON public.profiles USING gin (allowed_divisions);
