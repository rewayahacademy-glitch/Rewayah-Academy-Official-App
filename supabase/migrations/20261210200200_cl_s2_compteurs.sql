-- GESTION-CLASSES CL-S2 LECTURES (3/4) : les compteurs de la barre pour le domaine Classes (ETUDE-DOMAINE §4.1).
-- Retouche PAR ANCRAGE de `public.compteurs_gestion_eleves()` (corps lu en production le 30/11/2026, identique a celui de
-- 20261210130000) : seule la ligne qui rendait `aOuvrir` et `seancesReportees` a NULL change. Aucune autre ligne, aucun
-- droit, aucun nom de colonne existant ne change ; quatre cles s'ajoutent a `classes`.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--  1. `aOuvrir` compte les eleves qui attendent une classe pour une demande d'horaire envoyee (etat `envoyee`, eleve sans
--     classe aujourd'hui). Les propositions PRETES du moteur `regroupements_conseilles` ne sont PAS comptees : ce moteur
--     est trop couteux pour une barre latérale lue a chaque page. Elles se lisent dans la page « A ouvrir ».
--  2. `seancesReportees` = les seances non tenues sans nouvelle date, classes ouvertes (meme definition que
--     `lister_seances_reportees`). `remplacementsNonPourvus` = seances a venir dont l'absence est declaree sans
--     remplacement pris.
--  3. `aSurveiller` = classes ouvertes portant au moins un signal qui demande une action (cf. 20261210200000).
-- Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.cl_etat(date,uuid[])') IS NULL
     OR pg_catalog.to_regprocedure('public.compteurs_gestion_eleves()') IS NULL
     OR pg_catalog.to_regclass('public.offres_horaires') IS NULL THEN
    RAISE EXCEPTION 'CL-S2 : une dependance manque (20261210200000 d''abord)';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.compteurs_gestion_eleves()'::pg_catalog.regprocedure),
                       'aSurveiller') > 0 THEN
    RAISE EXCEPTION 'CL-S2 : compteurs deja retouches';
  END IF;
END
$preflight$;

CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'CL-S2 : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

DO $retouche$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef('public.compteurs_gestion_eleves()'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
$a$    v_cla := pg_catalog.jsonb_build_object('aOuvrir', NULL, 'seancesReportees', NULL);$a$,
$b$    v_cla := pg_catalog.jsonb_build_object(
      'aOuvrir', (SELECT pg_catalog.count(DISTINCT d.eleve_id)::integer
                    FROM public.demandes_horaires_famille d
                   WHERE d.etat = 'envoyee'
                     AND NOT EXISTS (SELECT 1 FROM public.groupe_membres gm
                                      WHERE gm.student_id = d.eleve_id AND gm.left_at IS NULL)),
      'seancesReportees', (SELECT pg_catalog.count(*)::integer
                             FROM public.seances_reportees sr
                             JOIN public.groupes g ON g.id = sr.groupe_id AND g.ended_at IS NULL
                            WHERE sr.seance_nouvelle_id IS NULL),
      'remplacementsNonPourvus', (SELECT pg_catalog.count(*)::integer
                                    FROM public.sessions s
                                   WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight')
                                     AND s.started_at > pg_catalog.now()
                                     AND EXISTS (SELECT 1 FROM public.remplacements_seance r
                                                  WHERE r.session_id = s.id AND r.evenement = 'absence_declaree')
                                     AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r
                                                      WHERE r.session_id = s.id AND r.evenement = 'remplacement_pris')),
      'aSurveiller', (SELECT pg_catalog.count(*)::integer FROM private.cl_etat(v_jour) e WHERE e.a_surveiller),
      'creneauxBrouillon', (SELECT pg_catalog.count(*)::integer FROM public.offres_horaires o WHERE o.etat = 'brouillon'));$b$,
    'classes');
  EXECUTE v_def;
END
$retouche$;

DO $postflight$
DECLARE
  v_oid pg_catalog.regprocedure := 'public.compteurs_gestion_eleves()'::pg_catalog.regprocedure;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef AND p.provolatile = 's'
                   AND p.proowner = 'postgres'::pg_catalog.regrole AND p.proconfig @> ARRAY['search_path=""'])
     OR pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', v_oid, 'EXECUTE') THEN
    RAISE EXCEPTION 'CL-S2 : droits ou attributs de compteurs_gestion_eleves() alteres';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_oid), 'aSurveiller') = 0 THEN
    RAISE EXCEPTION 'CL-S2 : la retouche des compteurs n''est pas en place';
  END IF;
END
$postflight$;
