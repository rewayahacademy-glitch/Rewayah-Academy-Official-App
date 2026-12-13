-- LOT 1-A (13/12/2026), lignes 2, 36, 37, 71 et 75 de docs/current/GESTION-ELEVES/INVENTAIRE-ACTIONS-2026-12-13.md :
-- la vitrine de la famille (private.vitrine_cartes, lue par vitrine_pour, vitrine_pour_eleve, apercu_vitrine_eleve,
-- vitrine_profil_direction ET recalculee par choisir_carte_vitrine, qui n'accepte qu'une carte de ce calcul).
--
-- Ce que le moteur (private.moteur_classer, NON touche : un autre lot y travaille) fait deja, et qu'on ne double pas :
-- public d'age (PUBLIC_DIFFERENT), genre d'une classe d'un seul genre (GENRE_INCOMPATIBLE), mixite des enfants selon le
-- reglage classes.mixite_enfants (MIXITE_ENFANTS_FERMEE) et la limite des 13 ans (MIXITE_ENFANTS_TRANCHE), ecart de deux
-- tranches (TRANCHE_AGE_TROP_ELOIGNEE), langue de cours (LANGUE_NON_SUIVIE). La migration 20261213200100 (age et genre
-- par classe) ne porte que des vues de lecture : rien n'y est repris ici.
--
-- Ce qui manquait, ajoute ici sur les cartes que le moteur rend (retouches par ancrage de la definition en vigueur) :
--   1. Classes de test (lignes 2, 71) : une classe de test (private.est_classe_test, 20261213300000) n'est jamais une
--      carte, sauf pour un compte de test (la direction peut essayer le parcours avec un compte de test).
--   2. Jamais d'adolescents avec des enfants (ligne 75) : une classe d'enfants dont un membre est d'un cote de la limite
--      des 13 ans (private.mix_tranche_hors_limite, la regle de MIX-S1, la meme que la porte) et l'eleve de l'autre n'est
--      pas une carte. Le moteur ne bloquait qu'a deux tranches d'ecart (10-13 ans avec 14-17 ans passait).
--   3. Adultes separes (ligne 75) : deja tenu par le moteur, jamais un adulte dans une classe d'enfants ni l'inverse
--      (PUBLIC_DIFFERENT). La classe d'adultes mixte reste montree (regle de la vitrine, scenarios_vitrine_regles 2c) :
--      rien n'est change ici.
--   4. Langue de secours (ligne 37, regle M3 de DECISIONS-ARBITREES : « reserve », choisissable mais jamais
--      conseillee) : si la candidature de l'eleve porte une langue de secours active differente de sa langue de cours, le
--      moteur est appele une seconde fois avec le meme profil dans cette langue (comme la vitrine de la direction le fait
--      deja avec un profil, VT-ADMIN) ; ses cartes s'ajoutent, jamais « conseillee », marquees langue_secours = true,
--      apres les autres a score egal. Une carte choisie porte sa langue (choisir_carte_vitrine lit carte.langue).
--   5. Repli du minimum d'ouverture : 4 (valeur du reglage groupe.minimum_lancement en production) au lieu de 3.
-- Tranche d'age et genre des CRENEAUX publies (ligne 36) : public.offres_horaires ne porte ni genre ni tranche ; la
-- demande qui en nait est regroupee par cote et tranche (private.cy_cle). Rien n'est invente ici : voir la PR.
--
-- MOTS D'EFFACEMENT : 0. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code executable.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.est_classe_test(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.est_compte_test(uuid)') IS NULL THEN
    RAISE EXCEPTION 'LOT1A-VITRINE : installer d''abord 20261213300000';
  END IF;
  IF pg_catalog.to_regprocedure('private.mix_tranche_hors_limite(text)') IS NULL THEN
    RAISE EXCEPTION 'LOT1A-VITRINE : private.mix_tranche_hors_limite (MIX-S1) est absente';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure)
     IS DISTINCT FROM '2946f4b8db07e213b9acc37b049a333b' THEN
    RAISE EXCEPTION 'LOT1A-VITRINE : private.vitrine_cartes n''est plus celle relue le 13/12, relire avant d''installer';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.lot1a_remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'LOT1A-VITRINE : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

DO $vitrine$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure);
BEGIN
  -- 5. Le repli du minimum.
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'v_minimum integer := public.app_config_int(''groupe.minimum_lancement'', 3);',
    E'v_minimum integer := public.app_config_int(''groupe.minimum_lancement'', 4);', 'minimum');
  -- Les variables.
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'  v_poids integer := greatest(coalesce(public.app_config_int(''vitrine.poids_demandes'', 1), 1), 0);\n',
    E'  v_poids integer := greatest(coalesce(public.app_config_int(''vitrine.poids_demandes'', 1), 1), 0);\n'
    || E'  -- LOT1-A (13/12/2026) : compte de test, cote de la limite des 13 ans, langue de secours.\n'
    || E'  v_test boolean := p_eleve IS NOT NULL AND private.est_compte_test(p_eleve);\n'
    || E'  v_ado boolean;\n'
    || E'  v_secours text;\n'
    || E'  v_s2 private.moteur_sujet_t;\n'
    || E'  v_core2 jsonb;\n', 'declarations');
  -- 2. Le cote de l'eleve par rapport a la limite des 13 ans (enfant de tranche connue seulement).
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'  v_fz := coalesce(private.moteur_fuseau_valide(p_fuseau), v_s.fuseau);\n',
    E'  v_fz := coalesce(private.moteur_fuseau_valide(p_fuseau), v_s.fuseau);\n'
    || E'  v_ado := CASE WHEN v_s.type_public = ''enfant'' AND v_s.cohorte IS NOT NULL\n'
    || E'                THEN private.mix_tranche_hors_limite(v_s.cohorte) END;\n', 'cote ado');
  -- 4. La langue de secours : un second passage du moteur, meme profil, autre langue.
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'                               ELSE ''{}''::jsonb END);\n',
    E'                               ELSE ''{}''::jsonb END);\n'
    || E'    IF p_eleve IS NOT NULL AND v_s.langue IS NOT NULL THEN\n'
    || E'      SELECT a.langue_secours INTO v_secours\n'
    || E'        FROM public.candidature_apprenants a\n'
    || E'        JOIN public.langues_cours lc ON lc.code = a.langue_secours AND lc.actif\n'
    || E'       WHERE a.profil_eleve_id = p_eleve AND a.retire_le IS NULL AND a.langue_secours <> v_s.langue\n'
    || E'       ORDER BY a.cree_le DESC, a.id\n'
    || E'       LIMIT 1;\n'
    || E'      IF v_secours IS NOT NULL THEN\n'
    || E'        v_s2 := v_s;\n'
    || E'        v_s2.langue := v_secours;\n'
    || E'        v_core2 := private.moteur_classer(NULL, NULL, ''placement'',\n'
    || E'                     v_opts || pg_catalog.jsonb_build_object(''profil'', pg_catalog.to_jsonb(v_s2)));\n'
    || E'      END IF;\n'
    || E'    END IF;\n', 'secours');
  -- 1, 2, 3, 4 : les cartes du moteur, puis celles de la langue de secours (jamais conseillees), filtrees.
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'    WITH l AS (\n'
    || E'      SELECT e.x AS x, (e.x ->> ''rang'')::integer AS rang, e.x ->> ''_sorte'' AS sorte,\n'
    || E'             (e.x -> ''classe'' ->> ''type_public'') || ''|'' || coalesce(e.x -> ''classe'' ->> ''langue_code'', '''') || ''|'' || (e.x ->> ''_sig'') AS cle\n'
    || E'        FROM pg_catalog.jsonb_array_elements(v_core -> ''ordre'') e(x)\n'
    || E'       WHERE e.x ->> ''bande'' <> ''ne_convient_pas''\n'
    || E'    ), ',
    E'    WITH l0 AS (\n'
    || E'      SELECT e.x AS x, false AS secours FROM pg_catalog.jsonb_array_elements(v_core -> ''ordre'') e(x)\n'
    || E'      UNION ALL\n'
    || E'      SELECT e.x || CASE WHEN e.x ->> ''bande'' = ''conseille'' THEN ''{"bande": "possible"}''::jsonb ELSE ''{}''::jsonb END\n'
    || E'                 || pg_catalog.jsonb_build_object(''rang'', (e.x ->> ''rang'')::integer + 100000), true\n'
    || E'        FROM pg_catalog.jsonb_array_elements(coalesce(v_core2 -> ''ordre'', ''[]''::jsonb)) e(x)\n'
    || E'    ), l AS (\n'
    || E'      SELECT e.x AS x, (e.x ->> ''rang'')::integer AS rang, e.x ->> ''_sorte'' AS sorte, e.secours,\n'
    || E'             (e.x -> ''classe'' ->> ''type_public'') || ''|'' || coalesce(e.x -> ''classe'' ->> ''langue_code'', '''') || ''|'' || (e.x ->> ''_sig'') AS cle\n'
    || E'        FROM l0 e\n'
    || E'       WHERE e.x ->> ''bande'' <> ''ne_convient_pas''\n'
    || E'         AND NOT (e.x ->> ''_sorte'' = ''classe'' AND NOT v_test\n'
    || E'                  AND private.est_classe_test((e.x ->> ''classe_id'')::uuid))\n'
    || E'         AND NOT (e.x ->> ''_sorte'' = ''classe'' AND v_ado IS NOT NULL AND e.x -> ''classe'' ->> ''type_public'' = ''enfant''\n'
    || E'                  AND EXISTS (SELECT 1 FROM public.groupe_membres gm\n'
    || E'                                JOIN public.student_profiles sp ON sp.profile_id = gm.student_id AND sp.deleted_at IS NULL\n'
    || E'                               WHERE gm.groupe_id = (e.x ->> ''classe_id'')::uuid AND gm.left_at IS NULL\n'
    || E'                                 AND sp.cohorte IS NOT NULL\n'
    || E'                                 AND private.mix_tranche_hors_limite(sp.cohorte) <> v_ado))\n'
    || E'    ), ', 'cartes');
  -- 4. La carte dit qu'elle vient de la langue de secours.
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'''ouvre_plus_vite'', v_poids > 0 AND r.demandes > 0)',
    E'''ouvre_plus_vite'', v_poids > 0 AND r.demandes > 0,\n             ''langue_secours'', r.secours)', 'carte');
  EXECUTE v_def;
END
$vitrine$;

DO $postflight$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure);
BEGIN
  IF v_def NOT LIKE '%est_classe_test%' OR v_def NOT LIKE '%langue_secours%' OR v_def NOT LIKE '%mix_tranche_hors_limite%'
     OR v_def LIKE '%minimum_lancement'', 3)%' THEN
    RAISE EXCEPTION 'LOT1A-VITRINE : une retouche manque';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'private.vitrine_cartes(uuid,text,jsonb)', 'EXECUTE') THEN
    RAISE EXCEPTION 'LOT1A-VITRINE : droits inattendus';
  END IF;
END
$postflight$;
