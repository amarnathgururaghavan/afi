-- Admin-managed integration configs (such as Google Apps Script Web App URL)
CREATE TABLE IF NOT EXISTS public.app_integrations (
  key TEXT PRIMARY KEY,
  config JSONB NOT NULL DEFAULT '{}'::jsonb,
  updated_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.app_integrations IS 'Admin-managed integration configurations such as Maintenance Tracker Google Sheet Web App URL.';

REVOKE ALL ON public.app_integrations FROM anon;
REVOKE ALL ON public.app_integrations FROM PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.app_integrations TO authenticated;

ALTER TABLE public.app_integrations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS app_integrations_admin_select ON public.app_integrations;
DROP POLICY IF EXISTS app_integrations_admin_insert ON public.app_integrations;
DROP POLICY IF EXISTS app_integrations_admin_update ON public.app_integrations;
DROP POLICY IF EXISTS app_integrations_admin_delete ON public.app_integrations;

CREATE POLICY app_integrations_admin_select
  ON public.app_integrations FOR SELECT TO authenticated
  USING ((SELECT private.is_admin()));

CREATE POLICY app_integrations_admin_insert
  ON public.app_integrations FOR INSERT TO authenticated
  WITH CHECK ((SELECT private.is_admin()));

CREATE POLICY app_integrations_admin_update
  ON public.app_integrations FOR UPDATE TO authenticated
  USING ((SELECT private.is_admin()))
  WITH CHECK ((SELECT private.is_admin()));

CREATE POLICY app_integrations_admin_delete
  ON public.app_integrations FOR DELETE TO authenticated
  USING ((SELECT private.is_admin()));

INSERT INTO public.app_integrations (key, config)
VALUES (
  'maintenance_gsheet',
  jsonb_build_object(
    'spreadsheet_id', '1BmqLjvGAGvNZz5BmorwIE_J_WUcpQ_SXU9h-K7oFZww',
    'spreadsheet_name', 'Thenpandian Group - Maintenance Complaint Tracker'
  )
)
ON CONFLICT (key) DO NOTHING;

-- Remove legacy in-app Division rows while keeping all Zonal sites intact
DELETE FROM public.managed_sites
WHERE is_division = true AND is_zonal = false;

UPDATE public.managed_sites
SET is_division = false
WHERE is_division = true;

DELETE FROM public.division_sites;

-- Sync managed_sites exclusively to Zonal sites
CREATE OR REPLACE FUNCTION public.sync_managed_sites_targets()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF (TG_OP = 'INSERT' OR TG_OP = 'UPDATE') THEN
    IF (NEW.is_zonal = true) THEN
      INSERT INTO public.sites (user_id, id, name, state, zone, is_active)
      VALUES (NEW.user_id, NEW.site_code, NEW.name, NEW.state, NEW.zone, true)
      ON CONFLICT (user_id, id) DO UPDATE
        SET name = EXCLUDED.name,
            state = EXCLUDED.state,
            zone = EXCLUDED.zone,
            is_active = true;
    ELSE
      UPDATE public.sites
      SET name = NEW.name,
          state = NEW.state,
          zone = NEW.zone,
          is_active = false
      WHERE user_id = NEW.user_id AND id = NEW.site_code;
    END IF;

    RETURN NEW;
  ELSIF (TG_OP = 'DELETE') THEN
    DELETE FROM public.sites WHERE user_id = OLD.user_id AND id = OLD.site_code;
    RETURN OLD;
  END IF;

  RETURN NULL;
END;
$$;
