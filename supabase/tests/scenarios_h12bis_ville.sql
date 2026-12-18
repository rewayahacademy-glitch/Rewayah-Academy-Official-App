-- H12-BIS « une seule facon de changer de ville » (directeur, 18/12/2026 :
-- « S'il y a des fonctionnalites doubles […] tu les supprimes »).
--
-- Aucune migration : ce scenario prouve que la SEULE porte restante, la page
-- de la ville (`enregistrer_ma_ville`), ecrit le fuseau que lisent l'emploi du
-- temps de l'enseignant et celui du tuteur (`mon_horloge`, `mon_fuseau`), au
-- premier choix comme a un changement de ville. L'ancienne feuille du fuseau
-- (supprimee) n'ecrivait que `teacher_profiles.timezone_iana` : ni la ville, ni
-- le lieu de priere.
--
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations.
-- Fixtures sans donnee personnelle ; tout est annule a la fin. Chaque controle
-- reussi ecrit une ligne « H12BIS OK » ; un echec leve 'H12BIS ROUGE : ...'.
BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('d1200000-0000-4000-8000-0000000000e1', 'h12bis-e1@example.test'),
  ('d1200000-0000-4000-8000-000000000b01', 'h12bis-g1@example.test');
INSERT INTO public.households (id, timezone) VALUES
  ('d1200000-0000-4000-8000-0000000000f1', 'Europe/Paris');
INSERT INTO public.profiles
  (id, immutable_id, role, first_name, last_name, account_status, gender, household_id, access_until)
VALUES
  ('d1200000-0000-4000-8000-0000000000e1', 'H12BISTEACHER0E1', 'teacher', 'Fixture', 'Enseignante', 'provisional_active', 'female', NULL, NULL),
  ('d1200000-0000-4000-8000-000000000b01', 'H12BISGUARD00B01', 'guardian', 'Fixture', 'Tuteur', 'active', 'male', 'd1200000-0000-4000-8000-0000000000f1', NULL);
UPDATE public.households SET primary_guardian_id = 'd1200000-0000-4000-8000-000000000b01'
 WHERE id = 'd1200000-0000-4000-8000-0000000000f1';
-- L'enseignante a un fuseau pose a la main (l'ancienne feuille), sans ville.
INSERT INTO public.teacher_profiles (profile_id, country, languages, weekly_hours_cap, kyc_status, timezone_iana, deleted_at)
VALUES ('d1200000-0000-4000-8000-0000000000e1', 'France', ARRAY['francais'], 40, 'approved', 'Europe/Paris', NULL);

CREATE FUNCTION pg_temp.en_tant(p_uid uuid, p_role text, p_foyer uuid DEFAULT NULL) RETURNS void
LANGUAGE sql AS $f$
  SELECT set_config('request.jwt.claim.sub', p_uid::text, true),
         set_config('test.uid', p_uid::text, true),
         set_config('request.jwt.claims', pg_catalog.json_build_object('app_metadata',
           pg_catalog.json_build_object('role', p_role) ::jsonb || coalesce(pg_catalog.jsonb_build_object('household_id', p_foyer), '{}'::jsonb))::text, true),
         set_config('test.jwt', pg_catalog.json_build_object('app_metadata',
           pg_catalog.json_build_object('role', p_role) ::jsonb || coalesce(pg_catalog.jsonb_build_object('household_id', p_foyer), '{}'::jsonb))::text, true);
$f$;

-- Les deux villes de la liste.
DO $v$
DECLARE
  v_conakry bigint;
  v_lyon bigint;
BEGIN
  SELECT id INTO v_conakry FROM public.villes_ref WHERE nom_recherche = 'conakry' AND pays_code = 'GN' ORDER BY milliers DESC LIMIT 1;
  SELECT id INTO v_lyon FROM public.villes_ref WHERE nom_recherche = 'lyon' AND pays_code = 'FR' ORDER BY milliers DESC LIMIT 1;
  IF v_conakry IS NULL OR v_lyon IS NULL THEN
    RAISE EXCEPTION 'H12BIS ROUGE : Conakry ou Lyon manque a la liste des villes';
  END IF;
  PERFORM set_config('h12bis.conakry', v_conakry::text, true);
  PERFORM set_config('h12bis.lyon', v_lyon::text, true);
END
$v$;

-- =====================================================================
-- (1) L'enseignante : premier choix, puis changement de ville
-- =====================================================================
SELECT pg_temp.en_tant('d1200000-0000-4000-8000-0000000000e1', 'teacher');
SET LOCAL ROLE authenticated;
DO $e$
DECLARE
  v jsonb;
BEGIN
  -- Premier choix : Conakry.
  v := public.enregistrer_ma_ville(current_setting('h12bis.conakry')::bigint);
  IF v ->> 'fuseau_iana' <> 'Africa/Conakry' THEN
    RAISE EXCEPTION 'H12BIS ROUGE : reponse de l''enseignante : %', v;
  END IF;
  -- Ce que lit son emploi du temps : le fuseau de la ville, tout de suite.
  IF public.mon_horloge() -> 'moi' ->> 'fuseau' <> 'Africa/Conakry'
     OR NOT (public.mon_horloge() ->> 'lieu_choisi')::boolean
     OR public.mon_fuseau() <> 'Africa/Conakry' THEN
    RAISE EXCEPTION 'H12BIS ROUGE : l''horloge de l''enseignante apres le premier choix : % / %',
      public.mon_horloge(), public.mon_fuseau();
  END IF;
  -- Changer de ville (la porte « Changer de ville » du Compte).
  v := public.enregistrer_ma_ville(current_setting('h12bis.lyon')::bigint);
  IF v ->> 'ville' <> 'Lyon' OR v ->> 'fuseau_iana' <> 'Europe/Paris' THEN
    RAISE EXCEPTION 'H12BIS ROUGE : changement de ville de l''enseignante : %', v;
  END IF;
  IF public.mon_horloge() -> 'moi' ->> 'fuseau' <> 'Europe/Paris'
     OR public.mon_fuseau() <> 'Europe/Paris'
     OR public.mon_lieu() ->> 'ville' <> 'Lyon' THEN
    RAISE EXCEPTION 'H12BIS ROUGE : l''horloge de l''enseignante apres le changement : % / % / %',
      public.mon_horloge(), public.mon_fuseau(), public.mon_lieu();
  END IF;
  RESET ROLE;
  -- Une seule ligne de ville, le fuseau du profil et le lieu de priere ont suivi.
  IF (SELECT pg_catalog.count(*) FROM public.lieux WHERE profil_id = 'd1200000-0000-4000-8000-0000000000e1') <> 1
     OR (SELECT tp.timezone_iana FROM public.teacher_profiles tp
          WHERE tp.profile_id = 'd1200000-0000-4000-8000-0000000000e1') <> 'Europe/Paris' THEN
    RAISE EXCEPTION 'H12BIS ROUGE : la ville ou le fuseau du profil de l''enseignante';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.prayer_settings ps
                  WHERE ps.teacher_id = 'd1200000-0000-4000-8000-0000000000e1'
                    AND ps.timezone_iana = 'Europe/Paris' AND ps.lieu_source = 'auto') THEN
    RAISE EXCEPTION 'H12BIS ROUGE : le lieu de priere n''a pas suivi la ville de l''enseignante';
  END IF;
  -- Constat (pas un controle) : la ville recopie le pays en code ; la ligne
  -- « Pays » de l'Identite professionnelle, hors de ce lot, ecrit un nom.
  RAISE NOTICE 'H12BIS constat : pays du profil apres la ville = %',
    (SELECT tp.country FROM public.teacher_profiles tp WHERE tp.profile_id = 'd1200000-0000-4000-8000-0000000000e1');
  RAISE NOTICE 'H12BIS OK : la ville de l''enseignante (premier choix puis changement) ecrit le fuseau que lit son emploi du temps (mon_horloge, mon_fuseau), une seule ligne de ville, et le lieu de priere suit';
END
$e$;
RESET ROLE;

-- =====================================================================
-- (2) Le tuteur : premier choix, puis changement de ville
-- =====================================================================
SELECT pg_temp.en_tant('d1200000-0000-4000-8000-000000000b01', 'guardian', 'd1200000-0000-4000-8000-0000000000f1');
SET LOCAL ROLE authenticated;
DO $g$
DECLARE
  v jsonb;
BEGIN
  v := public.enregistrer_ma_ville(current_setting('h12bis.conakry')::bigint);
  IF v ->> 'fuseau_iana' <> 'Africa/Conakry' OR (v ->> 'disponibilites_a_relire')::boolean THEN
    RAISE EXCEPTION 'H12BIS ROUGE : reponse du tuteur : %', v;
  END IF;
  IF public.mon_horloge() -> 'moi' ->> 'fuseau' <> 'Africa/Conakry'
     OR public.mon_fuseau() <> 'Africa/Conakry' THEN
    RAISE EXCEPTION 'H12BIS ROUGE : l''horloge du tuteur apres le premier choix : % / %',
      public.mon_horloge(), public.mon_fuseau();
  END IF;
  v := public.enregistrer_ma_ville(current_setting('h12bis.lyon')::bigint);
  IF public.mon_horloge() -> 'moi' ->> 'fuseau' <> 'Europe/Paris'
     OR public.mon_fuseau() <> 'Europe/Paris'
     OR public.mon_lieu() ->> 'ville' <> 'Lyon' THEN
    RAISE EXCEPTION 'H12BIS ROUGE : l''horloge du tuteur apres le changement : % / % / %',
      public.mon_horloge(), public.mon_fuseau(), public.mon_lieu();
  END IF;
  RESET ROLE;
  IF (SELECT pg_catalog.count(*) FROM public.lieux WHERE foyer_id = 'd1200000-0000-4000-8000-0000000000f1') <> 1
     OR (SELECT h.timezone FROM public.households h WHERE h.id = 'd1200000-0000-4000-8000-0000000000f1') <> 'Europe/Paris' THEN
    RAISE EXCEPTION 'H12BIS ROUGE : la ville ou le fuseau du foyer';
  END IF;
  RAISE NOTICE 'H12BIS OK : la ville du tuteur (premier choix puis changement) ecrit le fuseau du foyer que lit son emploi du temps (mon_horloge, mon_fuseau), une seule ligne de ville';
END
$g$;
RESET ROLE;

ROLLBACK;
