-- Unified Site Master table serving Schedule, Cash Checking, and Maintenance Tracker.
-- Every site carries Division Name (8 divisions) and Zonal Name (7 TN zones + KA zones).
-- Admins can add/edit/soft-delete sites; all authenticated users can read the catalog.

CREATE TABLE IF NOT EXISTS public.site_master (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  s_no INTEGER,
  site_code TEXT NOT NULL,
  name TEXT NOT NULL,
  schedule_name TEXT NOT NULL,
  region TEXT NOT NULL DEFAULT 'Tamil Nadu',
  division_name TEXT NOT NULL DEFAULT '',
  zonal_name TEXT NOT NULL DEFAULT '',
  in_charge TEXT NOT NULL DEFAULT '',
  area TEXT NOT NULL DEFAULT '',
  is_schedule BOOLEAN NOT NULL DEFAULT true,
  is_cash_checking BOOLEAN NOT NULL DEFAULT true,
  is_maintenance BOOLEAN NOT NULL DEFAULT true,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_site_master_code
  ON public.site_master (upper(site_code));

CREATE UNIQUE INDEX IF NOT EXISTS idx_site_master_lower_name
  ON public.site_master (lower(name));

CREATE INDEX IF NOT EXISTS idx_site_master_division
  ON public.site_master (division_name);

CREATE INDEX IF NOT EXISTS idx_site_master_zonal
  ON public.site_master (zonal_name);

CREATE INDEX IF NOT EXISTS idx_site_master_active
  ON public.site_master (is_active);

CREATE OR REPLACE FUNCTION public.touch_site_master_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_site_master_updated_at ON public.site_master;
CREATE TRIGGER trg_site_master_updated_at
  BEFORE UPDATE ON public.site_master
  FOR EACH ROW
  EXECUTE FUNCTION public.touch_site_master_updated_at();

ALTER TABLE public.site_master ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS site_master_select_authenticated ON public.site_master;
CREATE POLICY site_master_select_authenticated
  ON public.site_master
  FOR SELECT
  TO authenticated
  USING (true);

DROP POLICY IF EXISTS site_master_insert_admin ON public.site_master;
CREATE POLICY site_master_insert_admin
  ON public.site_master
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT private.is_admin()));

DROP POLICY IF EXISTS site_master_update_admin ON public.site_master;
CREATE POLICY site_master_update_admin
  ON public.site_master
  FOR UPDATE
  TO authenticated
  USING ((SELECT private.is_admin()))
  WITH CHECK ((SELECT private.is_admin()));

DROP POLICY IF EXISTS site_master_delete_admin ON public.site_master;
CREATE POLICY site_master_delete_admin
  ON public.site_master
  FOR DELETE
  TO authenticated
  USING ((SELECT private.is_admin()));

INSERT INTO public.site_master (
  s_no, site_code, name, schedule_name, region, division_name, zonal_name, in_charge, area,
  is_schedule, is_cash_checking, is_maintenance, is_active
) VALUES
  (1,  'AVD',  'Avadi',             'AVADI',             'Tamil Nadu', 'Division 1', 'TN-II',  'Amarnath Guru',          'Chennai',         true, true,  true,  true),
  (2,  'TNV',  'Thirunindravur',    'THIRUNINDRAVUR',    'Tamil Nadu', 'Division 1', 'TN-II',  'Amarnath Guru',          'Chennai',         true, true,  true,  true),
  (3,  'TVR',  'Thiruvallur',       'THIRUVALLUR',       'Tamil Nadu', 'Division 1', 'TN-II',  'Amarnath Guru',          'Chennai',         true, true,  true,  true),
  (4,  'WTBM', 'West Tambaram',     'WEST TAMBARAM',     'Tamil Nadu', 'Division 1', 'TN-I',   'Amarnath Guru',          'Chennai',         true, true,  true,  true),
  (5,  'POT',  'Potheri',           'POTHERI',           'Tamil Nadu', 'Division 1', 'TN-I',   'Amarnath Guru',          'Chennai',         true, true,  true,  true),
  (6,  'KPM',  'Kancheepuram',      'KANCHEEPURAM',      'Tamil Nadu', 'Division 1', 'TN-II',  'Amarnath Guru',          'Chennai',         true, true,  true,  true),
  (7,  'VYS',  'Vyasarpadi',        'VYASARPADI',        'Tamil Nadu', 'Division 2', 'TN-III', 'Nandakumar',             'Chennai',         true, true,  true,  true),
  (8,  'SMB',  'Sembium',           'SEMBIUM',           'Tamil Nadu', 'Division 2', 'TN-III', 'Nandakumar',             'Chennai',         true, true,  true,  true),
  (9,  'TPT',  'Tondiarpet',        'TONDAIRPET',        'Tamil Nadu', 'Division 2', 'TN-V',   'Nandakumar',             'Chennai',         true, true,  true,  true),
  (10, 'OWP',  'Old Washermanpet',  'OLD WASHERMANPET',  'Tamil Nadu', 'Division 2', 'TN-V',   'Nandakumar',             'Chennai',         true, true,  true,  true),
  (11, 'WIM',  'Wimco Nagar',       'WIMCO NAGAR',       'Tamil Nadu', 'Division 2', 'TN-V',   'Nandakumar',             'Chennai',         true, true,  true,  true),
  (12, 'HTP',  'High Temp Furnace', 'HIGH TEMP',         'Tamil Nadu', 'Division 2', '',       'Nandakumar',             'Chennai',         true, true,  true,  true),
  (13, 'EGM',  'Egmore',            'EGMORE',            'Tamil Nadu', 'Division 3', 'TN-III', 'Venkatesh',              'Chennai',         true, true,  true,  true),
  (14, 'PDP',  'Pudupet',           'PUDUPET',           'Tamil Nadu', 'Division 3', 'TN-III', 'Venkatesh',              'Chennai',         true, true,  true,  true),
  (15, 'VLS',  'Valasaravakkam',    'VALASARAVAKKAM',    'Tamil Nadu', 'Division 3', 'TN-IV',  'Venkatesh',              'Chennai',         true, true,  true,  true),
  (16, 'MDV',  'Maduravoyal',       'MADURAVOYAL',       'Tamil Nadu', 'Division 3', 'TN-IV',  'Venkatesh',              'Chennai',         true, true,  true,  true),
  (17, 'ISU',  'Isuzu',             'ISUZU',             'Tamil Nadu', 'Division 3', '',       'Venkatesh',              'Chennai',         true, true,  true,  true),
  (18, 'RDH',  'Redhills',          'REDHILLS',          'Tamil Nadu', 'Division 3', '',       'Venkatesh',              'Chennai',         true, true,  true,  true),
  (19, 'SHL',  'Sholinganallur',    'SHOLINGANALLUR',    'Tamil Nadu', 'Division 3', 'TN-I',   'Venkatesh',              'Chennai',         true, true,  true,  true),
  (20, 'DGL',  'Dindigul',          'DINDIGUL',          'Tamil Nadu', 'Division 4', 'TN-VI',  'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (21, 'KGY',  'Kangeyam',          'KANGEYAM',          'Tamil Nadu', 'Division 4', '',       'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (22, 'PLD',  'Palladam',          'PALLADAM',          'Tamil Nadu', 'Division 4', '',       'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (23, 'JDP',  'Jedarpalayam',      'JEDARPALAYAM',      'Tamil Nadu', 'Division 4', 'TN-VII', 'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (24, 'NMK',  'Namakkal',          'NAMAKKAL',          'Tamil Nadu', 'Division 4', 'TN-VII', 'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (25, 'MDK',  'Madathukulam',      'MADATHUKULAM',      'Tamil Nadu', 'Division 4', '',       'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (26, 'MGL',  'Mangalam',          'MANGALAM',          'Tamil Nadu', 'Division 4', '',       'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (27, 'NBY',  'Nambiyur',          'NAMBIYUR',          'Tamil Nadu', 'Division 4', '',       'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (28, 'KNT',  'Kunnathur',         'KUNNATHUR',         'Tamil Nadu', 'Division 4', '',       'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (29, 'KDM',  'Kodumudi',          'KODUMUDI',          'Tamil Nadu', 'Division 4', '',       'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (30, 'ARV',  'Aravakurichi',      'ARAVAKURICHI',      'Tamil Nadu', 'Division 4', '',       'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (31, 'PRD',  'Perundurai',        'PERUNDURAI',        'Tamil Nadu', 'Division 4', 'TN-VI',  'Praveen Kumar',          'TN Outstation',   true, true,  true,  true),
  (32, 'NGS',  'Nagasandra',        'NAGASANDRA',        'Karnataka',  'Division 5', 'KA-III', 'Team Rotation (Vendor)', 'Bangalore',       true, true,  true,  true),
  (33, 'RJN',  'Rajaji Nagar',      'RAJAJI NAGAR',      'Karnataka',  'Division 5', 'KA-III', 'Team Rotation (Vendor)', 'Bangalore',       true, true,  true,  true),
  (34, 'RTN',  'RT Nagar',          'RT NAGAR',          'Karnataka',  'Division 5', 'KA-I',   'Team Rotation (Vendor)', 'Bangalore',       true, true,  true,  true),
  (35, 'NGW',  'Nagawara',          'NAGAWARA',          'Karnataka',  'Division 5', 'KA-I',   'Team Rotation (Vendor)', 'Bangalore',       true, true,  true,  true),
  (36, 'KGP',  'Kaggadaspura',      'KAGGADASPURA',      'Karnataka',  'Division 5', 'KA-I',   'Team Rotation (Vendor)', 'Bangalore',       true, true,  true,  true),
  (37, 'TCP',  'TC Palya',          'TC PALYA',          'Karnataka',  'Division 5', 'KA-II',  'Team Rotation (Vendor)', 'Bangalore',       true, true,  true,  true),
  (38, 'MYS',  'Mysore',            'MYSORE',            'Karnataka',  'Division 6', 'KA-IV',  'Team Rotation (Vendor)', 'Mysore & Coast',  true, true,  true,  true),
  (39, 'KSN',  'Kushal Nagara',     'KUSHAL NAGARA',     'Karnataka',  'Division 6', 'KA-IV',  'Team Rotation (Vendor)', 'Mysore & Coast',  true, true,  true,  true),
  (40, 'KDK',  'Kadaba',            'KADABA KA',         'Karnataka',  'Division 6', 'KA-II',  'Team Rotation (Vendor)', 'Mysore & Coast',  true, true,  true,  true),
  (41, 'MLK',  'Melkar',            'MELKAR',            'Karnataka',  'Division 6', 'KA-II',  'Team Rotation (Vendor)', 'Mysore & Coast',  true, true,  true,  true),
  (42, 'TTR',  'Tiptur',            'TIPTUR',            'Karnataka',  'Division 7', 'KA-I',   'Team Rotation (Vendor)', 'Central & North', true, true,  true,  true),
  (43, 'SHR',  'Sahara',            'SAHARA',            'Karnataka',  'Division 7', 'KA-II',  'Team Rotation (Vendor)', 'Central & North', true, true,  true,  true),
  (44, 'DVG',  'Davanagere',        'DAVANAGERE',        'Karnataka',  'Division 7', 'KA-I',   'Team Rotation (Vendor)', 'Central & North', true, true,  true,  true),
  (45, 'KPL',  'Koppal',            'KOPPAL',            'Karnataka',  'Division 7', '',       'Team Rotation (Vendor)', 'Central & North', true, true,  true,  true),
  (46, 'BGM',  'Belgaum',           'BELGAUM',           'Karnataka',  'Division 7', '',       'Team Rotation (Vendor)', 'Central & North', true, true,  true,  true),
  (47, 'NEM',  'Nemam',             'NEMAM',             'Tamil Nadu', '',           '',       '',                       'Chennai',         true, true,  true,  true),
  (48, 'KA',   'Karnataka',         'KARNATAKA',         'Karnataka',  '',           '',       '',                       '',                true, false, false, true),
  (49, 'LEAVE','LEAVE',             'LEAVE',             'Tamil Nadu', '',           '',       '',                       '',                true, false, false, true)
ON CONFLICT DO NOTHING;
