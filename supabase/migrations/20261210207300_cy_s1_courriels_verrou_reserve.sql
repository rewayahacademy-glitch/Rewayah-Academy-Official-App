-- CY-S1 (4/4, 01/12/2026) : amendement de la PR #792, demande du pilote du 01/12/2026.
-- Directeur, 01/12/2026 : « garder l'e-mail pour le plus important : l'affectation et le debut des cours ».
--
-- Ce que pose ce fichier (retouches PAR ANCRAGE seulement, chaque ancre trouvee une seule fois, sinon arret) :
--   1. Les courriels de la famille sur tout le parcours d'une demande : EXACTEMENT deux.
--        a. l'affectation : tout_est_pret (la classe, l'enseignant confirme et la date du premier cours, emis une fois par
--           eleve et par classe, seulement quand la classe a son enseignant et une premiere seance a venir) garde son
--           courriel ; enseignant_affecte (pour la famille : ni date ni nom), eleve_inscrit et classe_creee (portees foyer et
--           soi) passent a « application seulement ». Le courriel de l'enseignant (enseignant_affecte, portee classe) ne
--           change pas : ce n'est pas la famille ;
--        b. le debut des cours : un evenement nouveau premier_cours_demain (application ET courriel), une fois par eleve et
--           par classe, la veille de la premiere seance (dans les 24 heures qui la precedent), par
--           private.cy_rappel_premier_cours, planifiee chaque heure a la minute 12 si pg_cron existe. Le CHECK des
--           evenements de public.notifications est reecrit en sur-ensemble (1 DROP CONSTRAINT, seule exception admise).
--   2. La derniere place : public.choisir_carte_vitrine prend un verrou transactionnel par carte (jeton = md5 de
--      type | langue | signature de l'horaire) APRES les verrous du foyer et de l'eleve et AVANT de recalculer les places :
--      deux familles a la meme seconde passent l'une apres l'autre ; la seconde recoit le refus existant carte_perimee
--      quand la cellule est pleine (supabase/tests/concurrence_cy_s1.sh le prouve avec deux vraies sessions).
--   3. Un enseignant pose sur une classe qui attend (etat en_attente_enseignant, teacher_id renseigne) occupe ce creneau
--      dans le compte des enseignants, comme une classe active (CTE occ du calcul d'OF-S4a ; candidat ou recrute). La
--      retouche vise private.of_nombres_profil si la PR #790 est installee, sinon private.of_nombres_cartes : si #790
--      s'installe apres, elle deplace le bloc retouche tel quel.
--   4. Les demandes anciennes de public.demandes_creneau_personnalise (file du quota, avant la vitrine) : dans
--      public.demandes_creneaux_direction comme celles de matching_requests (origine avant_vitrine, source creneau_quota,
--      leur date, l'enfant, la famille, leur creneau) ; inviter_vitrine et fermer_demande les traitent (etat retiree, motif
--      au journal, jamais effacees) ; leur notification de la direction (creneau_personnalise_demande) pointe vers
--      /admin/operations/demandes-creneaux, y compris celles deja posees (UPDATE de la seule colonne destination).
--
-- MOTS D'EFFACEMENT : 1, le DROP CONSTRAINT de la reecriture du CHECK des evenements. Sans BEGIN ni COMMIT de premier
-- niveau. Aucun caractere non ASCII dans le code executable.

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'public.demandes_creneaux_direction(text,text,integer)',
    'public.fermer_demande(uuid,text,uuid)',
    'public.inviter_vitrine(uuid,text,uuid)',
    'public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)',
    'private.cy_base()',
    'private.push1_depuis_creneau_personnalise()',
    'private.of_nombres_cartes(uuid,jsonb)'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'CY-S1 amendement : % est absente (installer d''abord 20261210207200)', v_attendu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('private.cy_rappel_premier_cours()') IS NOT NULL THEN
    RAISE EXCEPTION 'CY-S1 amendement : deja installe';
  END IF;
END
$preflight$;

CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'CY-S1 : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

CREATE FUNCTION pg_temp.empreinte(p_f pg_catalog.regprocedure)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_com text := coalesce(pg_catalog.obj_description(p_f, 'pg_proc'), '');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_f)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, v_com);
  END IF;
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. Les deux courriels de la famille
-- ---------------------------------------------------------------------------
DO $notifications$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'CY-S1 : forme inattendue du CHECK des evenements';
  END IF;
  EXECUTE pg_catalog.format(
    'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
    'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = %L)) NOT VALID',
    pg_catalog.substr(v_ev, 7), 'premier_cours_demain');
END
$notifications$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;

INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES
  ('enseignant_affecte', '*', false),
  ('enseignant_affecte', 'foyer', false),
  ('enseignant_affecte', 'soi', false),
  ('eleve_inscrit', 'foyer', false),
  ('eleve_inscrit', 'soi', false),
  ('classe_creee', 'foyer', false),
  ('classe_creee', 'soi', false),
  ('premier_cours_demain', 'foyer', true),
  ('premier_cours_demain', 'soi', true),
  ('premier_cours_demain', '*', false)
ON CONFLICT (evenement, portee) DO UPDATE SET courriel = excluded.courriel;

-- La veille du premier cours : une notification (et son courriel) par eleve et par classe, une seule fois, dans les 24
-- heures qui precedent la premiere seance de l'eleve (apres son entree dans la classe, ni annulee ni supprimee). Memes
-- destinataires que tout_est_pret : l'eleve adulte lui-meme ; les tuteurs du foyer d'un mineur, jamais l'enfant.
CREATE FUNCTION private.cy_rappel_premier_cours()
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  v_n integer := 0;
BEGIN
  WITH eleves AS (
    SELECT DISTINCT ON (d.groupe_id, d.eleve_id)
           d.groupe_id, d.eleve_id, d.type_public, p.household_id, p.first_name, h.timezone AS tz, h.primary_guardian_id,
           nullif(pg_catalog.btrim(g.libelle), '') AS classe,
           (SELECT pg_catalog.min(s.started_at)
              FROM public.sessions s
             WHERE s.groupe_id = d.groupe_id AND s.deleted_at IS NULL
               AND s.status NOT IN ('canceled', 'canceled_late')
               AND s.started_at > (SELECT pg_catalog.min(gm.joined_at) FROM public.groupe_membres gm
                                    WHERE gm.groupe_id = d.groupe_id AND gm.student_id = d.eleve_id AND gm.left_at IS NULL)) AS premier
      FROM public.demandes_horaires_famille d
      JOIN public.groupes g ON g.id = d.groupe_id AND g.ended_at IS NULL AND g.etat = 'active' AND g.teacher_id IS NOT NULL
      JOIN public.profiles p ON p.id = d.eleve_id AND p.deleted_at IS NULL
      JOIN public.households h ON h.id = p.household_id AND h.deleted_at IS NULL AND h.status = 'active'
     WHERE d.etat IN ('classe_validee', 'enseignant_affecte')
       AND EXISTS (SELECT 1 FROM public.groupe_membres gm
                    WHERE gm.groupe_id = d.groupe_id AND gm.student_id = d.eleve_id AND gm.left_at IS NULL)
       AND NOT EXISTS (SELECT 1 FROM public.notifications n
                        WHERE n.evenement = 'premier_cours_demain'
                          AND n.params ->> 'groupe_id' = d.groupe_id::text AND n.params ->> 'eleve_id' = d.eleve_id::text)
     ORDER BY d.groupe_id, d.eleve_id, d.created_at DESC
  ),
  proches AS (
    SELECT e.* FROM eleves e
     WHERE e.premier > pg_catalog.now() AND e.premier <= pg_catalog.now() + interval '24 hours'
  ),
  dest AS (
    SELECT e.eleve_id AS destinataire, e.household_id AS foyer, 'soi'::text AS portee, e.tz, e.eleve_id, e.groupe_id,
           e.classe, NULL::text AS prenom, e.premier
      FROM proches e
     WHERE e.type_public = 'adulte'
    UNION ALL
    SELECT t.id, e.household_id, 'foyer', e.tz, e.eleve_id, e.groupe_id, e.classe, e.first_name, e.premier
      FROM proches e
      JOIN public.profiles t ON t.deleted_at IS NULL AND t.role = 'guardian'
                            AND t.account_status IN ('active', 'provisional_active')
                            AND (t.id = e.primary_guardian_id OR t.household_id = e.household_id)
     WHERE e.type_public <> 'adulte'
  )
  INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
  SELECT DISTINCT ON (x.destinataire, x.eleve_id, x.groupe_id)
         x.destinataire, x.foyer, 'premier_cours_demain',
         pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'groupe_id', x.groupe_id, 'eleve_id', x.eleve_id, 'portee', x.portee, 'classe', x.classe, 'fuseau', x.tz,
           'prochaine_local', pg_catalog.to_char(x.premier AT TIME ZONE coalesce(x.tz, 'Europe/Paris'), 'YYYY-MM-DD"T"HH24:MI:SS'),
           'eleves', CASE WHEN x.prenom IS NULL THEN NULL ELSE pg_catalog.jsonb_build_array(x.prenom) END)),
         CASE WHEN x.portee = 'soi' THEN '/eleve' ELSE '/tuteur/classes/' || x.groupe_id::text END
    FROM dest x
   ORDER BY x.destinataire, x.eleve_id, x.groupe_id;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n;
END;
$function$;

DO $planification$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    EXECUTE $cron$SELECT cron.schedule('cy-premier-cours', '12 * * * *', 'SELECT private.cy_rappel_premier_cours()')$cron$;
  ELSE
    RAISE NOTICE 'CY-S1 : pg_cron absente, rien n''est planifie (private.cy_rappel_premier_cours reste appelable par postgres)';
  END IF;
END
$planification$;

-- ---------------------------------------------------------------------------
-- 2. Le verrou de la derniere place
-- ---------------------------------------------------------------------------
DO $choisir$
DECLARE
  v_f pg_catalog.regprocedure := 'public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'  PERFORM private.ge_verrouiller(''eleve'', p_eleve_id);\n\n  -- Le recalcul : les cartes d''aujourd''hui pour cet eleve',
    E'  PERFORM private.ge_verrouiller(''eleve'', p_eleve_id);\n' ||
    E'  -- CY-S1 (01/12/2026) : un verrou par carte (jeton = type | langue | horaire) avant de recalculer les places : deux\n' ||
    E'  -- familles a la meme seconde passent l''une apres l''autre, la seconde voit la demande de la premiere.\n' ||
    E'  IF NOT v_perso THEN\n' ||
    E'    PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(''vitrine:carte:'' || p_carte, 0));\n' ||
    E'  END IF;\n\n  -- Le recalcul : les cartes d''aujourd''hui pour cet eleve',
    'choisir:verrou');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$choisir$;

-- ---------------------------------------------------------------------------
-- 3. Un enseignant pose sur une classe qui attend occupe son creneau
-- ---------------------------------------------------------------------------
DO $reserve$
DECLARE
  v_f pg_catalog.regprocedure := coalesce(pg_catalog.to_regprocedure('private.of_nombres_profil(text,text,jsonb)'),
                                          'private.of_nombres_cartes(uuid,jsonb)'::pg_catalog.regprocedure);
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'      FROM public.groupes g\n      JOIN rec_ok o ON o.pid = g.teacher_id\n',
    E'      FROM public.groupes g\n',
    'occ:jointure');
  v_def := pg_temp.remplacer(v_def,
    E'     WHERE g.ended_at IS NULL AND g.etat = ''active'' AND private.moteur_fuseau_valide(g.timezone_iana) IS NOT NULL\n',
    E'     -- CY-S1 (01/12/2026) : une classe active d''un recrute, ou une classe qui attend et porte deja son enseignant\n' ||
    E'     -- (candidat ou recrute), occupe le creneau.\n' ||
    E'     WHERE g.ended_at IS NULL AND g.teacher_id IS NOT NULL\n' ||
    E'       AND ((g.etat = ''active'' AND EXISTS (SELECT 1 FROM rec_ok o WHERE o.pid = g.teacher_id))\n' ||
    E'            OR g.etat = ''en_attente_enseignant'')\n' ||
    E'       AND private.moteur_fuseau_valide(g.timezone_iana) IS NOT NULL\n',
    'occ:filtre');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$reserve$;

-- ---------------------------------------------------------------------------
-- 4. Les demandes anciennes du quota (public.demandes_creneau_personnalise)
-- ---------------------------------------------------------------------------
DO $notif_quota$
DECLARE
  v_f pg_catalog.regprocedure := 'private.push1_depuis_creneau_personnalise()'::pg_catalog.regprocedure;
BEGIN
  EXECUTE pg_temp.remplacer(pg_catalog.pg_get_functiondef(v_f),
    E'      ''/admin/operations/demandes'', NULL, NEW.id::text);\n',
    E'      ''/admin/operations/demandes-creneaux'', NULL, NEW.id::text);\n',
    'quota:destination');
END
$notif_quota$;

UPDATE public.notifications
   SET destination = '/admin/operations/demandes-creneaux'
 WHERE evenement = 'creneau_personnalise_demande' AND destination = '/admin/operations/demandes';

DO $base$
DECLARE
  v_f pg_catalog.regprocedure := 'private.cy_base()'::pg_catalog.regprocedure;
BEGIN
  EXECUTE pg_temp.remplacer(pg_catalog.pg_get_functiondef(v_f),
    E'   WHERE m.kind = ''horaire_insatisfait'';\n',
    E'   WHERE m.kind = ''horaire_insatisfait''\n' ||
    E'  UNION ALL\n' ||
    E'  -- CY-S1 (amendement) : la file du quota, avant la vitrine.\n' ||
    E'  SELECT q.id, ''avant_vitrine''::text, q.created_at,\n' ||
    E'         CASE q.etat WHEN ''en_attente_quota'' THEN ''a_traiter'' ELSE ''fermee'' END, NULL\n' ||
    E'    FROM public.demandes_creneau_personnalise q;\n',
    'base:quota');
END
$base$;

DO $file$
DECLARE
  v_f pg_catalog.regprocedure := 'public.demandes_creneaux_direction(text,text,integer)'::pg_catalog.regprocedure;
BEGIN
  EXECUTE pg_temp.remplacer(pg_catalog.pg_get_functiondef(v_f),
    E'        LEFT JOIN public.profiles t ON t.id = h.primary_guardian_id\n    ) l;\n',
    E'        LEFT JOIN public.profiles t ON t.id = h.primary_guardian_id\n' ||
    E'      UNION ALL\n' ||
    E'      -- CY-S1 (amendement) : les demandes de la file du quota, avant la vitrine (public.demandes_creneau_personnalise).\n' ||
    E'      SELECT u.o, pg_catalog.jsonb_build_object(\n' ||
    E'               ''id'', q.id,\n' ||
    E'               ''origine'', ''avant_vitrine'',\n' ||
    E'               ''source'', ''creneau_quota'',\n' ||
    E'               ''source_mots'', U&''Cr\\00E9neau demand\\00E9, avant la vitrine'',\n' ||
    E'               ''etat'', CASE q.etat WHEN ''en_attente_quota'' THEN ''a_traiter'' ELSE ''fermee'' END,\n' ||
    E'               ''etat_base'', q.etat,\n' ||
    E'               ''cree_le'', private.cy_iso(q.created_at),\n' ||
    E'               ''attente_minutes'', (extract(epoch FROM (pg_catalog.now() - q.created_at)) / 60)::bigint,\n' ||
    E'               ''attente_depassee'', q.etat = ''en_attente_quota''\n' ||
    E'                                   AND q.created_at < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte),\n' ||
    E'               ''eleve'', pg_catalog.jsonb_build_object(''id'', q.eleve_id,\n' ||
    E'                  ''prenom'', CASE WHEN v_masque THEN NULL ELSE p.first_name END,\n' ||
    E'                  ''nom'', CASE WHEN v_masque THEN NULL ELSE p.last_name END,\n' ||
    E'                  ''matricule'', p.immutable_id, ''genre'', p.gender::text,\n' ||
    E'                  ''cohorte'', sp.cohorte, ''niveau'', sp.niveau_declare),\n' ||
    E'               ''famille'', pg_catalog.jsonb_build_object(''id'', p.household_id,\n' ||
    E'                  ''titulaire'', CASE WHEN t.id IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object(''id'', t.id,\n' ||
    E'                     ''prenom'', CASE WHEN v_masque THEN NULL ELSE t.first_name END,\n' ||
    E'                     ''nom'', CASE WHEN v_masque THEN NULL ELSE t.last_name END) END),\n' ||
    E'               ''public'', pg_catalog.jsonb_build_object(''type_public'', q.type_public,\n' ||
    E'                  ''cote'', private.of_cote(p.gender::text, q.type_public), ''tranche'', sp.cohorte),\n' ||
    E'               ''langue'', q.langue_code,\n' ||
    E'               ''creneau_famille'', pg_catalog.jsonb_build_object(''fuseau'', q.fuseau_iana,\n' ||
    E'                  ''duree'', app_private.duree_seance_minutes(NULL, q.type_public),\n' ||
    E'                  ''creneaux'', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(\n' ||
    E'                                 ''jour'', j, ''heure'', q.heure_locale) ORDER BY j), ''[]''::jsonb)\n' ||
    E'                                 FROM pg_catalog.unnest(q.jours) j)),\n' ||
    E'               ''creneau_paris'', private.cy_creneau_paris(q.jours::integer[],\n' ||
    E'                  pg_catalog.array_fill(q.heure_locale::integer, ARRAY[pg_catalog.cardinality(q.jours)]), q.fuseau_iana),\n' ||
    E'               ''pris_en_charge'', NULL,\n' ||
    E'               ''contre_proposition'', NULL,\n' ||
    E'               ''fermeture'', CASE WHEN q.etat = ''en_attente_quota'' THEN NULL\n' ||
    E'                  WHEN jq.geste IS NULL THEN pg_catalog.jsonb_build_object(''qui'', ''famille'', ''motif'', q.etat,\n' ||
    E'                     ''raison'', NULL, ''par'', NULL, ''le'', private.cy_iso(q.retiree_at))\n' ||
    E'                  ELSE pg_catalog.jsonb_build_object(''qui'', ''direction'',\n' ||
    E'                     ''motif'', CASE jq.geste WHEN ''inviter_vitrine'' THEN ''invitee_vitrine'' ELSE ''refus_direction'' END,\n' ||
    E'                     ''raison'', jq.motif, ''par'', private.cy_personne(jq.acteur_id), ''le'', private.cy_iso(jq.cree_le)) END,\n' ||
    E'               ''classe'', NULL,\n' ||
    E'               ''enseignants_disponibles'', NULL,\n' ||
    E'               ''taille_classe'', NULL,\n' ||
    E'               ''demandes_meme_creneau'', NULL,\n' ||
    E'               ''places_restantes'', NULL,\n' ||
    E'               ''raison'', NULL,\n' ||
    E'               ''gestes'', CASE WHEN q.etat = ''en_attente_quota'' THEN ''["inviter_vitrine", "fermer_demande"]''::jsonb\n' ||
    E'                              ELSE ''[]''::jsonb END) AS x\n' ||
    E'        FROM ROWS FROM (pg_catalog.unnest(v_ids), pg_catalog.unnest(v_origines)) WITH ORDINALITY u(id, origine, o)\n' ||
    E'        JOIN public.demandes_creneau_personnalise q ON q.id = u.id AND u.origine = ''avant_vitrine''\n' ||
    E'        JOIN public.profiles p ON p.id = q.eleve_id\n' ||
    E'        LEFT JOIN public.student_profiles sp ON sp.profile_id = q.eleve_id AND sp.deleted_at IS NULL\n' ||
    E'        LEFT JOIN public.households h ON h.id = p.household_id\n' ||
    E'        LEFT JOIN public.profiles t ON t.id = h.primary_guardian_id\n' ||
    E'        LEFT JOIN LATERAL (SELECT j.geste, j.motif, j.acteur_id, j.cree_le FROM private.ge_journal j\n' ||
    E'                            WHERE j.cible_type = ''demande'' AND j.cible_id = q.id AND j.issue = ''fait''\n' ||
    E'                              AND j.geste IN (''inviter_vitrine'', ''fermer_demande'')\n' ||
    E'                            ORDER BY j.id DESC LIMIT 1) jq ON true\n' ||
    E'    ) l;\n',
    'file:quota');
END
$file$;

-- inviter_vitrine et fermer_demande : une demande du quota se traite comme une demande d'avant la vitrine.
CREATE FUNCTION private.cy_traiter_quota(p_geste text, p_o jsonb, p_cle uuid, p_demande uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_q public.demandes_creneau_personnalise%ROWTYPE;
  v_foyer uuid;
  v_motif text := p_o ->> 'motif';
  v_prenom text;
  v_n integer;
BEGIN
  IF p_geste NOT IN ('inviter_vitrine', 'fermer_demande') THEN
    RAISE EXCEPTION 'geste inconnu : %', p_geste USING ERRCODE = '22023';
  END IF;
  SELECT q.* INTO v_q FROM public.demandes_creneau_personnalise q WHERE q.id = p_demande;
  IF NOT FOUND THEN
    RETURN private.ge_refuser(p_geste, p_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
  END IF;
  v_foyer := private.ge_foyer_de(v_q.eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_q.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_q.eleve_id);
  SELECT q.* INTO v_q FROM public.demandes_creneau_personnalise q WHERE q.id = p_demande FOR UPDATE;
  IF v_q.etat <> 'en_attente_quota' THEN
    RETURN private.ge_refuser(p_geste, p_o, 'demande_deja_traitee', pg_catalog.jsonb_build_object('etat', v_q.etat),
             'demande', p_demande);
  END IF;
  IF p_geste = 'inviter_vitrine' THEN
    IF EXISTS (SELECT 1 FROM public.groupe_membres gm WHERE gm.student_id = v_q.eleve_id AND gm.left_at IS NULL) THEN
      RETURN private.ge_refuser(p_geste, p_o, 'deja_en_classe', '{}'::jsonb, 'demande', p_demande);
    END IF;
    SELECT p.first_name INTO v_prenom FROM public.profiles p WHERE p.id = v_q.eleve_id;
    v_n := private.ge_notifier_famille(v_q.eleve_id, 'places_disponibles',
             pg_catalog.jsonb_build_object('demande_id', p_demande, 'eleve_id', v_q.eleve_id, 'prenom', v_prenom),
             '/tuteur/parcours/' || v_q.eleve_id::text, 'cy_invite:' || p_demande::text);
    IF coalesce(v_n, 0) = 0 THEN
      RETURN private.ge_refuser(p_geste, p_o, 'famille_injoignable', '{}'::jsonb, 'demande', p_demande);
    END IF;
  ELSE
    PERFORM private.ge_notifier_famille(v_q.eleve_id, 'demande_close',
      pg_catalog.jsonb_build_object('demande_id', p_demande, 'motif', 'refus_direction', 'raison', v_motif),
      '/tuteur/demandes', 'cy_ferme:' || p_demande::text);
  END IF;
  UPDATE public.demandes_creneau_personnalise SET etat = 'retiree', retiree_at = pg_catalog.now() WHERE id = p_demande;
  RETURN private.ge_conclure(p_geste, p_cle, p_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('demande', p_demande, 'origine', 'avant_vitrine', 'source', 'creneau_quota',
             'etat', 'fermee'),
           'demande', p_demande, v_foyer, v_motif,
           pg_catalog.jsonb_build_object('origine', 'avant_vitrine', 'source', 'creneau_quota', 'eleve', v_q.eleve_id));
END;
$function$;

DO $gestes$
DECLARE
  v_g text;
  v_f pg_catalog.regprocedure;
BEGIN
  FOREACH v_g IN ARRAY ARRAY['inviter_vitrine', 'fermer_demande'] LOOP
    v_f := pg_catalog.format('public.%s(uuid,text,uuid)', v_g)::pg_catalog.regprocedure;
    EXECUTE pg_temp.remplacer(pg_catalog.pg_get_functiondef(v_f),
      pg_catalog.format(E'  IF NOT FOUND THEN\n    RETURN private.ge_refuser(%L, v_o, ''introuvable'',\n' ||
                        E'             pg_catalog.jsonb_build_object(''cible'', ''demande''), ''demande'', p_demande);\n  END IF;\n', v_g),
      pg_catalog.format(E'  IF NOT FOUND THEN\n' ||
                        E'    -- CY-S1 (amendement) : une demande de la file du quota, ou introuvable.\n' ||
                        E'    RETURN private.cy_traiter_quota(%L, v_o, p_cle, p_demande);\n  END IF;\n', v_g),
      v_g || ':quota');
  END LOOP;
END
$gestes$;

-- ---------------------------------------------------------------------------
-- 5. Droits et postflight
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.cy_rappel_premier_cours()'::pg_catalog.regprocedure,
    'private.cy_traiter_quota(text,jsonb,uuid,uuid)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
      'CY-S1: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; aucun droit pour les roles de l''API; date=2026-12-01.');
  END LOOP;
END
$droits$;

DO $postflight$
DECLARE
  v_nombres pg_catalog.regprocedure := coalesce(pg_catalog.to_regprocedure('private.of_nombres_profil(text,text,jsonb)'),
                                                'private.of_nombres_cartes(uuid,jsonb)'::pg_catalog.regprocedure);
BEGIN
  IF NOT (SELECT c.convalidated FROM pg_catalog.pg_constraint c
           WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check')
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                     WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check'
                       AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), '''premier_cours_demain''') > 0
                       AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), '''tout_est_pret''') > 0) THEN
    RAISE EXCEPTION 'CY-S1 : le CHECK des evenements n''a pas premier_cours_demain';
  END IF;
  IF NOT private.notification_avec_courriel('tout_est_pret', 'foyer')
     OR NOT private.notification_avec_courriel('premier_cours_demain', 'foyer')
     OR NOT private.notification_avec_courriel('premier_cours_demain', 'soi')
     OR private.notification_avec_courriel('enseignant_affecte', 'foyer')
     OR private.notification_avec_courriel('enseignant_affecte', NULL)
     OR private.notification_avec_courriel('eleve_inscrit', 'foyer')
     OR private.notification_avec_courriel('classe_creee', 'soi')
     OR NOT private.notification_avec_courriel('enseignant_affecte', 'classe') THEN
    RAISE EXCEPTION 'CY-S1 : les deux courriels de la famille ne sont pas ceux attendus';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.cy_rappel_premier_cours()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.cy_traiter_quota(text,jsonb,uuid,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'CY-S1 : une aide privee est executable par authenticated';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)'::pg_catalog.regprocedure),
                       'vitrine:carte:') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_nombres), 'en_attente_enseignant') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.cy_base()'::pg_catalog.regprocedure), 'demandes_creneau_personnalise') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.demandes_creneaux_direction(text,text,integer)'::pg_catalog.regprocedure),
                          'creneau_quota') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.fermer_demande(uuid,text,uuid)'::pg_catalog.regprocedure), 'cy_traiter_quota') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.inviter_vitrine(uuid,text,uuid)'::pg_catalog.regprocedure), 'cy_traiter_quota') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.push1_depuis_creneau_personnalise()'::pg_catalog.regprocedure),
                          'demandes-creneaux') = 0 THEN
    RAISE EXCEPTION 'CY-S1 : une retouche par ancre n''a pas pris';
  END IF;
END
$postflight$;
