-- LOT 1-B (13/12/2026) : le moteur des classes (private.moteur_classer, lu par classes_conseillees et par la vitrine).
-- Inventaire des actions lignes 27 et 28. On CORRIGE le moteur existant ; aucun second moteur.
--
-- Ligne 27, creneaux en formation comptes. Un creneau publie (offre) n'avait jamais d'eleves pour le moteur : effectif
-- 0, aucune tranche, aucun foyer, capacite 1. Or des demandes d'horaire ENVOYEES y attendent deja (la classe n'est pas
-- encore creee). Le moteur les compte maintenant, pour chaque creneau : effectif (sans l'eleve qu'on place lui-meme),
-- tranches d'age, niveaux, foyers des enfants, capacite reelle (groupe.capacite_enfant / groupe.capacite_adulte).
-- Consequences, pour la DIRECTION seulement : un enfant d'un foyer qui attend deja ce creneau y est bloque
-- (FRATRIE_MEME_CLASSE) ; une tranche d'age trop eloignee y est bloquee (TRANCHE_AGE_TROP_ELOIGNEE). Cote famille,
-- ces deux blocages ne s'appliquent pas a un creneau : il peut donner N classes (DECISION-CLASSES-SIMULTANEES), la
-- fratrie interdit la meme classe et non le meme horaire ; la carte reste dans la vitrine, et la famille ne lit pas
-- du tout l'effectif en formation (le creneau lui parait comme avant le lot). Le critere age
-- et le critere remplissage (code CRENEAU_EN_FORMATION, effectif et minimum dans les valeurs) s'y appliquent pour la
-- direction seulement : l'ordre des cartes de la vitrine (famille) reste celui des regles CY (un creneau qui ne peut pas
-- ouvrir ne passe pas devant un autre : scenarios_vt_demande_rang, cas H). Un creneau reste « hors » :
-- jamais conseille devant une classe (inchange).
-- La direction peut demander les creneaux dans classes_conseillees par l'option {"creneaux": true} (la famille les
-- recoit toujours) ; sans l'option, la reponse de la direction ne change pas de forme.
--
-- Ligne 28, langue de secours (M3) : une classe dans la langue de SECOURS de l'eleve n'est plus une simple « langue
-- differente » : critere langue a la note moteur.classes.note_langue_secours (0,5), code LANGUE_DE_SECOURS, et une
-- reserve LANGUE_DE_SECOURS : choisissable, jamais conseillee. Cote famille, la vitrine ne la montre que si le reglage
-- moteur.classes.langue_secours_famille est allume (eteint par defaut : rien ne change pour la famille).
--
-- Retouche PAR ANCRAGE de private.moteur_classer (corps relu en production le 13/12/2026, empreinte verifiee).
-- Additive, sans effacement, sans BEGIN ni COMMIT.

DO $preflight$
BEGIN
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = pg_catalog.to_regprocedure('private.moteur_classer(uuid,uuid,text,jsonb)'))
     IS DISTINCT FROM '8bd9b84be82694e00498efb21dd781ce' THEN
    RAISE EXCEPTION 'LOT1B : private.moteur_classer a change depuis la relecture du 13/12, relire';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                  WHERE a.attrelid = 'private.moteur_sujet_t'::pg_catalog.regclass AND a.attname = 'langue_secours') THEN
    RAISE EXCEPTION 'LOT1B : installer d''abord 20261213352000 (langue de secours du sujet)';
  END IF;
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

-- Les eleves qui attendent deja un creneau publie (demandes envoyees, pas encore en classe), sans un eleve donne.
CREATE OR REPLACE FUNCTION private.moteur_creneau_en_formation(p_offre uuid, p_sauf uuid)
RETURNS TABLE (effectif integer, cohortes integer[], niveaux integer[], foyers_enfants uuid[])
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.count(DISTINCT d.eleve_id)::integer,
         coalesce(pg_catalog.array_agg(DISTINCT ca.ordre::integer) FILTER (WHERE ca.ordre IS NOT NULL), '{}'::integer[]),
         coalesce(pg_catalog.array_agg(DISTINCT private.moteur_niveau_n(coalesce(d.niveau_declare, sp.niveau_declare)))
                    FILTER (WHERE private.moteur_niveau_n(coalesce(d.niveau_declare, sp.niveau_declare)) IS NOT NULL), '{}'::integer[]),
         coalesce(pg_catalog.array_agg(DISTINCT p.household_id)
                    FILTER (WHERE sp.student_type = 'minor' AND p.household_id IS NOT NULL), '{}'::uuid[])
    FROM public.demandes_horaires_famille d
    JOIN public.profiles p ON p.id = d.eleve_id AND p.deleted_at IS NULL
    LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
    LEFT JOIN public.cohortes_age ca ON ca.code = sp.cohorte
   WHERE d.offre_id = p_offre AND d.etat = 'envoyee' AND d.groupe_id IS NULL
     AND d.eleve_id IS DISTINCT FROM p_sauf
     AND NOT (d.eleve_id = ANY ((SELECT private.moteur_comptes_test())::uuid[]));
$function$;
REVOKE ALL ON FUNCTION private.moteur_creneau_en_formation(uuid, uuid) FROM PUBLIC, anon, authenticated;

DO $patch$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef('private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '  v_off integer[]; v_ord jsonb; v_fz text;',
    '  v_off integer[]; v_ord jsonb; v_fz text;
  -- LOT 1-B : langue de secours (M3) et creneaux en formation.
  v_note_secours numeric := coalesce((private.moteur_reglage(''moteur.classes.note_langue_secours'') #>> ''{}'')::numeric, 0.5);
  v_secours_famille boolean := coalesce((private.moteur_reglage(''moteur.classes.langue_secours_famille'') #>> ''{}'')::boolean, false);
  v_creneaux boolean := coalesce((p_options ->> ''creneaux'')::boolean, false);
  v_form record;', 1, 'declarations');
  v_def := pg_temp.remplacer(v_def,
    'FOR v_c IN SELECT * FROM private.moteur_candidats(v_famille) c WHERE c.id IS DISTINCT FROM v_s.classe_actuelle LOOP
    v_crit := ''[]''::jsonb; v_bloc := ''[]''::jsonb; v_resv := ''[]''::jsonb;',
    'FOR v_c IN SELECT * FROM private.moteur_candidats(v_famille OR v_creneaux) c WHERE c.id IS DISTINCT FROM v_s.classe_actuelle LOOP
    v_crit := ''[]''::jsonb; v_bloc := ''[]''::jsonb; v_resv := ''[]''::jsonb;
    -- LOT 1-B (ligne 27) : un creneau publie compte les eleves qui l''attendent deja (sans l''eleve qu''on place),
    -- pour la DIRECTION seulement. Un creneau peut donner N classes (DECISION-CLASSES-SIMULTANEES) ; la fratrie
    -- interdit la meme CLASSE, pas le meme horaire : cote famille, rien n''est lu ici et la vitrine garde la carte
    -- (ni fratrie, ni tranche, ni effectif : la famille voit le creneau comme avant le lot).
    IF v_c.sorte = ''creneau'' AND NOT v_famille THEN
      SELECT * INTO v_form FROM private.moteur_creneau_en_formation(v_c.id, v_s.id);
      v_c.effectif := v_form.effectif;
      v_c.niveaux_membres := v_form.niveaux;
      v_c.cohortes_membres := v_form.cohortes;
      v_c.foyers_enfants := v_form.foyers_enfants;
      v_c.seuil_max := greatest(public.app_config_int(''groupe.capacite_'' || v_c.type_public,
                                  CASE WHEN v_c.type_public = ''adulte'' THEN 6 ELSE 5 END), 1);
    END IF;', 1, 'boucle');
  v_def := pg_temp.remplacer(v_def,
    '    IF v_s.type_public = ''enfant'' AND v_c.sorte = ''classe'' THEN',
    '    IF v_s.type_public = ''enfant'' AND (v_c.sorte = ''classe''
       OR (NOT v_famille AND pg_catalog.cardinality(v_c.cohortes_membres) > 0)) THEN', 1, 'age');
  v_def := pg_temp.remplacer(v_def,
    '    IF v_c.sorte = ''classe'' THEN
    v_crit := v_crit || pg_catalog.jsonb_build_object(''critere'', ''remplissage'',',
    '    IF v_c.sorte = ''classe'' OR (NOT v_famille AND v_c.sorte = ''creneau'' AND v_c.effectif > 0) THEN
    v_crit := v_crit || pg_catalog.jsonb_build_object(''critere'', ''remplissage'',', 1, 'remplissage');
  v_def := pg_temp.remplacer(v_def,
    '''code'', CASE WHEN v_places = 1 THEN ''PLACE_DERNIERE''',
    '''code'', CASE WHEN v_c.sorte = ''creneau'' THEN ''CRENEAU_EN_FORMATION'' WHEN v_places = 1 THEN ''PLACE_DERNIERE''', 1, 'code remplissage');
  v_def := pg_temp.remplacer(v_def,
    '''note'', CASE WHEN v_s.langue = v_c.langue_code THEN 1 ELSE 0 END, ''poids'', v_w,
        ''code'', CASE WHEN v_s.langue = v_c.langue_code THEN ''LANGUE_IDENTIQUE'' ELSE ''LANGUE_DIFFERENTE'' END,',
    '''note'', CASE WHEN v_s.langue = v_c.langue_code THEN 1
                     WHEN v_c.langue_code = v_s.langue_secours THEN v_note_secours ELSE 0 END, ''poids'', v_w,
        ''code'', CASE WHEN v_s.langue = v_c.langue_code THEN ''LANGUE_IDENTIQUE''
                     WHEN v_c.langue_code = v_s.langue_secours THEN ''LANGUE_DE_SECOURS'' ELSE ''LANGUE_DIFFERENTE'' END,', 1, 'langue note');
  v_def := pg_temp.remplacer(v_def,
    'v_resv := v_resv || pg_catalog.jsonb_build_object(''code'', ''LANGUE_DIFFERENTE'');',
    'v_resv := v_resv || pg_catalog.jsonb_build_object(''code'',
          CASE WHEN v_c.langue_code = v_s.langue_secours THEN ''LANGUE_DE_SECOURS'' ELSE ''LANGUE_DIFFERENTE'' END);', 1, 'langue reserve');
  v_def := pg_temp.remplacer(v_def,
    'IF v_s.langue IS NOT NULL AND v_c.langue_code IS NOT NULL AND v_s.langue <> v_c.langue_code THEN',
    'IF v_s.langue IS NOT NULL AND v_c.langue_code IS NOT NULL AND v_s.langue <> v_c.langue_code
         AND NOT (v_secours_famille AND v_c.langue_code IS NOT DISTINCT FROM v_s.langue_secours) THEN', 1, 'famille');
  EXECUTE v_def;
END
$patch$;
