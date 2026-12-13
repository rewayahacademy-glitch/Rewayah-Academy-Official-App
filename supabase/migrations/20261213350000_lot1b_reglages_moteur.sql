-- LOT 1-B (13/12/2026) : reglages du moteur ajoutes, et le point d'appel des comptes de test.
-- Inventaire des actions (docs/current/GESTION-ELEVES/INVENTAIRE-ACTIONS-2026-12-13.md) lignes 3, 26, 28.
--
-- 1. Trois reglages nouveaux, lus par les migrations suivantes du lot (modifiables sans migration, journalises
--    comme les autres reglages, controles par private.moteur_reglages_valider) :
--      moteur.classes.note_langue_secours   0.5   note du critere langue quand la classe est dans la langue de
--                                                  secours de l'eleve (M3 : en reserve, jamais conseillee)
--      moteur.classes.langue_secours_famille false la famille voit-elle, dans sa vitrine, les classes de sa langue de
--                                                  secours ? Eteint par defaut : la vitrine ne change pas tant que la
--                                                  direction ne l'allume pas
--      moteur.enseignants.candidats          true  le moteur des enseignants lit les candidats de « Nos enseignants »
--                                                  (avec leur etat de dossier) en plus des enseignants admis
-- 2. private.moteur_est_compte_test(profil) : le POINT D'APPEL unique par lequel le moteur ecarte un compte de test.
--    Le marquage des comptes de test est le travail du lot 1-A ; il n'existe pas sur main au 13/12/2026. Cette
--    fonction rend donc FAUX pour tout le monde : elle n'invente aucune marque. Le lot 1-A la remplace (CREATE OR
--    REPLACE, meme signature) quand sa marque existe ; tous les moteurs la lisent deja.
--
-- Retouche PAR ANCRAGE de private.moteur_defauts et private.moteur_reglages_valider (corps relus en production le
-- 13/12/2026, empreintes ci-dessous). Additive : aucun effacement, aucune donnee de personne. Sans BEGIN ni COMMIT.

DO $preflight$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('private.moteur_defauts()', '1e8fc0f9f2b96c4a3d9554262be5e290'),
    ('private.moteur_reglages_valider()', 'ce2b6172932e6fe3bcea68ed99e60418')) t(signature, empreinte)
  LOOP
    IF pg_catalog.to_regprocedure(v.signature) IS NULL THEN
      RAISE EXCEPTION 'LOT1B : % est absente', v.signature;
    END IF;
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.signature))
       IS DISTINCT FROM v.empreinte THEN
      RAISE EXCEPTION 'LOT1B : % a change depuis la relecture du 13/12 (attendu md5 %), relire', v.signature, v.empreinte;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'LOT1B : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

DO $patch$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef('private.moteur_defauts()'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '"moteur.selection_max": 200',
    '"moteur.selection_max": 200,
    "moteur.classes.note_langue_secours": 0.5,
    "moteur.classes.langue_secours_famille": false,
    "moteur.enseignants.candidats": true', 1, 'defauts');
  EXECUTE v_def;

  v_def := pg_catalog.pg_get_functiondef('private.moteur_reglages_valider()'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '''moteur.semblables.seuil_semblable'', ''moteur.regroupement.seuil_voisin'') THEN',
    '''moteur.semblables.seuil_semblable'', ''moteur.regroupement.seuil_voisin'',
                 ''moteur.classes.note_langue_secours'') THEN', 1, 'valider bornes');
  EXECUTE v_def;
END
$patch$;

INSERT INTO public.app_config (key, value) VALUES
  ('moteur.classes.note_langue_secours', '0.5'::jsonb),
  ('moteur.classes.langue_secours_famille', 'false'::jsonb),
  ('moteur.enseignants.candidats', 'true'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- Les comptes de test, en une liste lue UNE fois par appel du moteur (jamais une fonction par ligne : 500 classes ou
-- 5 000 eleves). Point d'appel : vide ici ; 20261213358000 le branche sur la marque du lot 1-A.
CREATE OR REPLACE FUNCTION private.moteur_comptes_test()
RETURNS uuid[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT '{}'::uuid[];
$function$;
REVOKE ALL ON FUNCTION private.moteur_comptes_test() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.moteur_est_compte_test(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- LOT 1-B : point d'appel pour un compte seul ; lit la meme liste que les moteurs.
  SELECT p_profil IS NOT NULL AND p_profil = ANY (private.moteur_comptes_test());
$function$;
REVOKE ALL ON FUNCTION private.moteur_est_compte_test(uuid) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.moteur_est_compte_test(uuid) IS
  'LOT1B : point d''appel unique de l''exclusion des comptes de test dans les moteurs. Rend faux tant que la marque du lot 1-A n''existe pas.';
