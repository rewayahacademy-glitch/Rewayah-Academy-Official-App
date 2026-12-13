-- LOT 1-B (13/12/2026) : l'etat d'un eleve en une phrase, calcule par le serveur, le meme partout (inventaire ligne 16 ;
-- CONTRAT-COMPORTEMENT-2026-12-13 §4 : « tout objet a son etat metier ecrit en une phrase (qui, quoi, depuis quand), et
-- cette phrase est la meme sur la ligne, le volet, le dossier et la notification »).
--
-- Existant reutilise, jamais double : la phase vient de private.ge_phase (parti, suspendu, en_pause, en_classe,
-- accepte_sans_classe), deja lue par le dossier, la liste Eleves et la famille. Ce lot ajoute UNE fonction,
-- private.ge_etat_eleve(eleve, jour), qui rend la phase et ce qui fait la phrase : depuis quand, jusqu'a quand, la
-- classe, un depart prevu. Les ecrans ne calculent rien : ils traduisent le code `phase` et posent les dates.
--   {"phase": "en_classe", "depuis": "2026-12-03", "jusqua": null,
--    "classe": {"id": "...", "libelle": "..."}, "departPrevu": null}
-- La cle `etat` est ajoutee, a cote de `phase`, dans public.dossier_eleve, public.lister_eleves (chaque ligne) et
-- public.lire_famille (chaque enfant et chaque adulte qui apprend). Rien n'est retire.
--
-- Retouches PAR ANCRAGE (corps relus en production le 13/12/2026, empreintes verifiees). Additive, sans effacement,
-- sans BEGIN ni COMMIT.

DO $preflight$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('public.dossier_eleve(uuid)', '280cf8e54dda1f5011d487496166bf40'),
    ('public.lister_eleves(text,text,jsonb,text,text,integer)', 'a0d607b896d9dbc83f94a8a90b4651a7'),
    ('public.lire_famille(uuid)', '276f59df4e79199b757dfe4542b30bec')) t(signature, empreinte)
  LOOP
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

CREATE OR REPLACE FUNCTION private.ge_etat_eleve(p_eleve uuid, p_jour date)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- La phase : private.ge_phase, seule definition. Les dates : la ligne qui a fait entrer dans cette phase.
  WITH ph AS (SELECT private.ge_phase(p_eleve, p_jour) AS phase),
  cl AS (SELECT g.id, g.libelle, gm.joined_at
           FROM public.groupe_membres gm JOIN public.groupes g ON g.id = gm.groupe_id AND g.ended_at IS NULL
          WHERE gm.student_id = p_eleve AND gm.left_at IS NULL
          ORDER BY gm.joined_at DESC LIMIT 1),
  pa AS (SELECT x.debut, x.fin FROM public.pauses_eleve x
          WHERE x.student_id = p_eleve AND x.statut = 'acceptee' AND p_jour BETWEEN x.debut AND x.fin
          ORDER BY x.debut DESC LIMIT 1),
  dp AS (SELECT d.date_effet FROM public.eleve_departs d
          WHERE d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NULL
          ORDER BY d.date_effet DESC LIMIT 1),
  su AS (SELECT s.suspendu_le FROM public.acces_suspensions_paiement s
          WHERE s.profile_id = p_eleve AND s.retabli_le IS NULL LIMIT 1),
  sc AS (SELECT greatest((SELECT sp.created_at FROM public.student_profiles sp WHERE sp.profile_id = p_eleve),
                         (SELECT pg_catalog.max(gm.left_at) FROM public.groupe_membres gm WHERE gm.student_id = p_eleve)) AS le)
  SELECT CASE WHEN ph.phase IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object(
    'phase', ph.phase,
    'depuis', CASE ph.phase
                WHEN 'parti' THEN (SELECT dp.date_effet FROM dp)
                WHEN 'en_pause' THEN (SELECT pa.debut FROM pa)
                WHEN 'suspendu' THEN (SELECT (su.suspendu_le AT TIME ZONE 'UTC')::date FROM su)
                WHEN 'en_classe' THEN (SELECT (cl.joined_at AT TIME ZONE 'UTC')::date FROM cl)
                ELSE (SELECT (sc.le AT TIME ZONE 'UTC')::date FROM sc) END,
    'jusqua', CASE ph.phase WHEN 'en_pause' THEN (SELECT pa.fin FROM pa) END,
    'classe', (SELECT pg_catalog.jsonb_build_object('id', cl.id, 'libelle', cl.libelle) FROM cl),
    'departPrevu', CASE WHEN ph.phase <> 'parti' THEN (SELECT dp.date_effet FROM dp WHERE dp.date_effet > p_jour) END) END
    FROM ph;
$function$;
REVOKE ALL ON FUNCTION private.ge_etat_eleve(uuid, date) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.ge_etat_eleve(uuid, date) IS
  'LOT1B : l''etat d''un eleve pour la phrase d''etat (phase de private.ge_phase, depuis, jusqu''a, classe, depart prevu). Lue par le dossier, la liste Eleves et la famille.';

DO $patch$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef('public.dossier_eleve(uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '    ''phase'', CASE WHEN v_officiel THEN private.ge_phase(p_eleve, v_jour) END,',
    '    ''phase'', CASE WHEN v_officiel THEN private.ge_phase(p_eleve, v_jour) END,
    ''etat'', CASE WHEN v_officiel THEN private.ge_etat_eleve(p_eleve, v_jour) END,', 1, 'dossier');
  EXECUTE v_def;

  v_def := pg_catalog.pg_get_functiondef('public.lister_eleves(text,text,jsonb,text,text,integer)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '               ''phase'', x.phase,',
    '               ''phase'', x.phase,
               ''etat'', CASE WHEN x.phase IS NOT NULL THEN private.ge_etat_eleve(x.id, v_jour) END,', 1, 'liste');
  EXECUTE v_def;

  v_def := pg_catalog.pg_get_functiondef('public.lire_famille(uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '''phase'', CASE WHEN private.ge_est_officiel(m.id) THEN private.ge_phase(m.id, v_jour) END,',
    '''phase'', CASE WHEN private.ge_est_officiel(m.id) THEN private.ge_phase(m.id, v_jour) END,
           ''etat'', CASE WHEN private.ge_est_officiel(m.id) THEN private.ge_etat_eleve(m.id, v_jour) END,', 2, 'famille');
  EXECUTE v_def;
END
$patch$;
