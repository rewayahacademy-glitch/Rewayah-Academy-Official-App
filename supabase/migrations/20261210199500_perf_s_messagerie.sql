-- PERF-S (29/11/2026, directeur, 22 h 50 : "il faut penser performance [...] il faut que tu le fasses maintenant").
-- Premiere des trois migrations du lot (messagerie, listes, moteurs) ; chacune s'installe seule.
--
-- MESURE (production, lecture seule, pg_stat_statements depuis le 15/11) : com_lister_fils = 36 594 s sur 35 377 appels,
-- la premiere charge de la base. Le releve du lot PERSONNES-PERF (20/11 : 32 895 s sur 19 351 appels) montre que, depuis
-- le 20/11, l'appel coute en moyenne 230 ms (3 699 s sur 16 026 appels) : la moyenne de 1 s est surtout l'historique.
-- Au volume d'ouverture (base jetable : 5 000 eleves, 3 000 familles, 600 classes, 3 000 candidatures, 5 000 fils,
-- 50 000 messages ; supabase/tests/fixtures/perf_s_volume.sql), avant ce lot :
--   * com_lister_fils pour la direction : 8,8 s et 18 Mo de JSON ; pour un enseignant, un candidat, un tuteur : 40 ms ;
--   * com_non_lus_par_objet pour la direction : 2,9 s ; pour un tuteur : 41 ms.
-- CAUSES (temps par fonction, track_functions) :
--   1. private.com_paires : sa requete depend de p_type ; le plan garde ne peut ecarter les branches des autres types,
--      Postgres la replanifiait a chaque appel : 0,45 ms par fil, 4 500 fils pour la direction (2,3 s).
--   2. private.com_participant appele pour CHAQUE message (l'auteur), 54 000 appels pour la direction (3 s).
--   3. Le filtre "l'appelant est partie" appelait private.com_est_partie deux fois par fil de toute l'ecole (10 000
--      appels), sans index possible : l'essentiel des 40 ms d'un enseignant, d'un candidat ou d'un tuteur.
--   4. com_non_lus_par_objet : une fonction par fil (com_fil_non_lus) et, dedans, com_paires lue meme quand elle ne
--      decide rien (fil avec l'equipe).
--   5. com_conversations_pour_objet construisait tout un fil, messages compris, pour n'en lire que le nombre de non-lus.
--
-- CE QUI CHANGE (memes reponses : memes cles, memes types, meme ordre ; chaque corps remplace est celui de production
-- du 29/11, controle par md5(prosrc) avant ; attributs et droits controles apres) :
--   a. private.com_paires : candidature et dossier en requetes propres a leur type (la requete commune ou p_type vaut
--      sa valeur, branches mortes retirees) ; les autres types gardent la requete commune.
--   b. private.com_fil_json : l'auteur d'un message calcule une fois par auteur du fil, plus une fois par message.
--   c. private.com_fil_non_lus : la paire autorisee n'est lue que si elle decide.
--   d. public.com_lister_fils et public.com_non_lus_par_objet : la regle de com_est_partie ecrite en ligne (les index
--      des parties servent) ; com_non_lus_par_objet en une seule requete pour tous les fils.
--   e. public.com_conversations_pour_objet : le compte des non-lus par private.com_fil_non_lus (meme compte, memes
--      conditions) au lieu de tout le fil.
--   f. NOUVEAU, lu par aucun ecran pour l'instant : public.com_lister_fils_resume(p_limite, p_avant_activite, p_avant_id),
--      la liste des fils par pages, chaque fil avec son seul dernier message (l'ecran de la liste ne lit que lui,
--      lib/features/com_messages/messages_metier_supabase.dart, resumeFilJson). Memes droits que com_lister_fils.
--      Index additif com_fils_activite_idx pour lire une page dans l'ordre. A brancher cote application (PERF-C).
-- APRES, meme base : com_lister_fils direction 3,9 s (contrat inchange : tous les messages de tous les fils),
-- enseignant 7 ms, candidat 3,5 ms ; com_non_lus_par_objet direction 85 ms, tuteur 1,5 ms ;
-- com_lister_fils_resume(50) direction 55 ms. Reponses comparees avant et apres (supabase/tests/perf/perf_s_avant_apres.sh).
--
-- MOTS D'EFFACEMENT : zero. Aucune donnee ecrite. Sans BEGIN ni COMMIT de premier niveau. Rejouable (CREATE OR REPLACE,
-- IF NOT EXISTS ; le preflight accepte l'ancien ou le nouveau corps).

-- Avant tout : chaque fonction retouchee porte le corps de production lu le
-- 29/11/2026 (ou deja le nouveau, si la migration est rejouee).
DO $preflight$
DECLARE
  v record;
  v_md5 text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('private.com_paires(text,uuid)', '9840c1e9f692fad0d4f39916e6727362', 'f5411f3b52c482365475cb62357743bc'),
      ('private.com_fil_non_lus(uuid,uuid,text,uuid)', 'e89f37b4d6658d6f39a4bf749e7e7725', '1a107801730e50a491d7a8325700fcad'),
      ('private.com_fil_json(uuid,uuid,text,uuid)', '3002018f5fa3b207660bf515d959e92f', 'ec290049b4ef74a36f6d55db602d43a1'),
      ('public.com_lister_fils()', 'cb9c456dc1de9b02e1676b6a9259971d', 'dc8f96e5013d6335be0f48f52cc5dcd9'),
      ('public.com_non_lus_par_objet()', 'f5c996d376bd321c281d639d3e3fc127', '846f0c018b55b8e8689437dd6b7a6c00'),
      ('public.com_conversations_pour_objet(text,uuid)', '5a1fa7eede5d48214705b2aaa82dc281', '976443de3774f012610850c4c683548a')
    ) AS t(sig, ancien, nouveau) LOOP
    IF pg_catalog.to_regprocedure(v.sig) IS NULL THEN
      RAISE EXCEPTION 'PERF-S : fonction absente : %', v.sig;
    END IF;
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v.sig);
    IF v_md5 IS DISTINCT FROM v.ancien AND v_md5 IS DISTINCT FROM v.nouveau THEN
      RAISE EXCEPTION 'PERF-S : corps inattendu de % (md5 %) : la fonction a change depuis le depot', v.sig, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.com_paires(p_type text, p_objet_id uuid)
 RETURNS TABLE(a_nature text, a_id uuid, b_nature text, b_id uuid)
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
#variable_conflict use_column
BEGIN
  -- PERF-S (29/11/2026) : la requete commune ci-dessous depend de p_type ;
  -- son plan garde ne pouvant ecarter les branches des autres types, Postgres
  -- la replanifiait a chaque appel (0,45 ms par fil, 3 000 fils de
  -- candidature a l'ouverture). Pour les deux types les plus nombreux, la
  -- meme requete ou p_type est remplace par sa valeur, branches mortes
  -- retirees : un fil de candidature ne lit que sa candidature, un dossier
  -- que son titulaire ; le filtre final se reduit a ce qu'il valait pour ce
  -- type. Memes lignes (une au plus : identifiant unique), memes types. Les
  -- autres types gardent la requete commune, inchangee.
  IF p_type = 'candidature' THEN
    RETURN QUERY
    SELECT 'profil'::text, cd.profile_id, 'equipe'::text, NULL::uuid
      FROM public.candidatures cd
      WHERE cd.id = p_objet_id
        AND cd.type_code IN ('enseignant', 'famille', 'eleve_adulte') AND cd.profile_id IS NOT NULL
        AND cd.etape <> 'confirmee'
        AND ((cd.type_code = 'enseignant' AND cd.issue = 'en_cours' AND NOT cd.en_pause)
             OR (cd.type_code <> 'enseignant' AND cd.issue IN ('en_cours', 'refusee')))
        AND private.com_candidature_lisible(cd.id, auth.uid());
    RETURN;
  END IF;
  IF p_type = 'dossier' THEN
    RETURN QUERY
    SELECT c.a_nature, c.a_id, c.b_nature, c.b_id
    FROM (
      SELECT CASE p.role WHEN 'teacher' THEN 'profil' ELSE 'foyer' END AS a_nature,
             CASE p.role WHEN 'teacher' THEN p.id ELSE p.household_id END AS a_id,
             'equipe'::text AS b_nature, NULL::uuid AS b_id
        FROM public.profiles p
       WHERE p.id = p_objet_id AND p.deleted_at IS NULL
         AND p.role IN ('teacher', 'guardian')
    ) c
    WHERE c.a_id IS NOT NULL
      AND CASE c.a_nature
            WHEN 'foyer' THEN private.com_foyer_valide(c.a_id)
            ELSE private.com_profil_valide(c.a_id, NULL) AND NOT private.com_est_mineur(c.a_id)
          END;
    RETURN;
  END IF;
  RETURN QUERY
  WITH membres AS (
    -- Eleves actifs d'une Classe active, avec leur enseignant valide.
    SELECT g.id AS groupe_id, g.teacher_id, s.id AS eleve_id, s.household_id,
           private.com_est_mineur(s.id) AS mineur
    FROM public.groupes g
    JOIN public.groupe_membres m ON m.groupe_id = g.id AND m.left_at IS NULL
    JOIN public.profiles s ON s.id = m.student_id AND s.deleted_at IS NULL
    WHERE g.ended_at IS NULL
      -- Economie (15/11/2026) : les branches ci-dessous ne lisent que les
      -- membres de la Classe demandee (type classe) ou l'eleve demande (type
      -- eleve) ; les autres types n'en lisent aucun. Calculer com_est_mineur
      -- pour chaque membre de chaque Classe, a chaque appel, coutait environ
      -- 15 ms par fil. Meme resultat.
      AND ((p_type = 'classe' AND g.id = p_objet_id)
           OR (p_type = 'eleve' AND s.id = p_objet_id))
  ), cibles AS (
    -- Classe : chaque foyer d'un eleve mineur, chaque eleve adulte, avec
    -- l'enseignant ; foyer et Administration ; enseignant et Administration.
    SELECT 'foyer' AS a_nature, mb.household_id AS a_id, 'profil' AS b_nature, mb.teacher_id AS b_id
      FROM membres mb WHERE p_type = 'classe' AND mb.groupe_id = p_objet_id AND mb.mineur
    UNION
    SELECT 'foyer', mb.household_id, 'equipe', NULL
      FROM membres mb WHERE p_type = 'classe' AND mb.groupe_id = p_objet_id AND mb.mineur
    UNION
    SELECT 'profil', mb.eleve_id, 'profil', mb.teacher_id
      FROM membres mb WHERE p_type = 'classe' AND mb.groupe_id = p_objet_id AND NOT mb.mineur
    UNION
    SELECT 'profil', g.teacher_id, 'equipe', NULL
      FROM public.groupes g WHERE p_type = 'classe' AND g.id = p_objet_id AND g.ended_at IS NULL
    -- Eleve : mineur, son foyer avec son enseignant et avec l'Administration ;
    -- adulte, lui-meme avec son enseignant.
    UNION
    SELECT 'foyer', mb.household_id, 'profil', mb.teacher_id
      FROM membres mb WHERE p_type = 'eleve' AND mb.eleve_id = p_objet_id AND mb.mineur
    UNION
    SELECT 'foyer', mb.household_id, 'equipe', NULL
      FROM membres mb WHERE p_type = 'eleve' AND mb.eleve_id = p_objet_id AND mb.mineur
    UNION
    SELECT 'profil', mb.eleve_id, 'profil', mb.teacher_id
      FROM membres mb WHERE p_type = 'eleve' AND mb.eleve_id = p_objet_id AND NOT mb.mineur
    -- Dossier (identifiant = profil du titulaire du dossier) : enseignant
    -- ou foyer du tuteur, avec l'Administration.
    UNION
    SELECT CASE p.role WHEN 'teacher' THEN 'profil' ELSE 'foyer' END,
           CASE p.role WHEN 'teacher' THEN p.id ELSE p.household_id END,
           'equipe', NULL
      FROM public.profiles p
      WHERE p_type = 'dossier' AND p.id = p_objet_id AND p.deleted_at IS NULL
        AND p.role IN ('teacher', 'guardian')
    -- Remplacement : titulaire et remplacant, chacun avec l'Administration.
    UNION
    SELECT 'profil', x.enseignant_id, 'equipe', NULL
      FROM public.remplacements_seance r
      CROSS JOIN LATERAL (VALUES (r.enseignant_titulaire_id), (r.enseignant_remplacant_id))
        AS x(enseignant_id)
      WHERE p_type = 'remplacement' AND r.id = p_objet_id AND x.enseignant_id IS NOT NULL
    -- Profil de paiement (CPT-BR-11) : le beneficiaire enseignant et l'equipe.
    UNION
    SELECT 'profil', p.id, 'equipe', NULL
      FROM public.profiles p
      WHERE p_type = 'profilPaiement' AND p.id = p_objet_id AND p.role = 'teacher'
    -- Candidature (MESSAGES-CANDIDAT) : le candidat enseignant et l'equipe,
    -- tant que la candidature est en cours, hors pause, avant la salle des
    -- prets ; lisible par le candidat ou par la direction de son cote.
    UNION
    SELECT 'profil', cd.profile_id, 'equipe', NULL
      FROM public.candidatures cd
      WHERE p_type = 'candidature' AND cd.id = p_objet_id
        AND cd.type_code IN ('enseignant', 'famille', 'eleve_adulte') AND cd.profile_id IS NOT NULL
        AND cd.etape <> 'confirmee'
        AND ((cd.type_code = 'enseignant' AND cd.issue = 'en_cours' AND NOT cd.en_pause)
             OR (cd.type_code <> 'enseignant' AND cd.issue IN ('en_cours', 'refusee')))
        AND private.com_candidature_lisible(cd.id, auth.uid())
  )
  SELECT c.a_nature, c.a_id, c.b_nature, c.b_id
  FROM cibles c
  WHERE c.a_id IS NOT NULL
    AND (p_type = 'candidature' OR (CASE c.a_nature
          WHEN 'foyer' THEN private.com_foyer_valide(c.a_id)
          ELSE private.com_profil_valide(c.a_id, NULL) AND NOT private.com_est_mineur(c.a_id)
        END
    AND (c.b_nature = 'equipe'
         OR (private.com_profil_valide(c.b_id, 'teacher') AND c.b_id <> c.a_id))
    -- Lot (B), 02/11/2026 : avec l'enseignant, seulement si un eleve concerne
    -- (l'adulte lui-meme, ou un eleve du foyer dans cette Classe ou cet eleve)
    -- a un acces paye.
    AND (c.b_nature = 'equipe'
         OR (c.a_nature = 'profil' AND private.acces_paye(c.a_id))
         OR (c.a_nature = 'foyer' AND EXISTS (
               SELECT 1 FROM membres mb
                WHERE mb.household_id = c.a_id
                  AND ((p_type = 'classe' AND mb.groupe_id = p_objet_id)
                       OR (p_type = 'eleve' AND mb.eleve_id = p_objet_id))
                  AND private.acces_paye(mb.eleve_id))))));
END;
$function$;

CREATE OR REPLACE FUNCTION private.com_fil_non_lus(p_fil_id uuid, p_moi uuid, p_role text, p_foyer uuid)
 RETURNS integer
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
DECLARE
  f public.com_fils%ROWTYPE;
  v_soi_a boolean;
  v_soi_b boolean;
  v_autorisee boolean;
  v_lu timestamptz;
BEGIN
  SELECT * INTO f FROM public.com_fils x WHERE x.id = p_fil_id;
  IF NOT FOUND THEN RETURN NULL; END IF;
  v_soi_a := private.com_est_partie(p_moi, p_role, p_foyer, f.type_objet, f.partie_a_nature, f.partie_a_id);
  v_soi_b := private.com_est_partie(p_moi, p_role, p_foyer, f.type_objet, f.partie_b_nature, f.partie_b_id);
  IF NOT (v_soi_a OR v_soi_b) THEN RETURN NULL; END IF;
  IF f.type_objet <> 'candidature' AND NOT private.com_profil_valide(p_moi, NULL) THEN
    RETURN NULL;
  END IF;
  IF f.type_objet = 'candidature' AND NOT private.com_candidature_lisible(f.objet_id, p_moi) THEN
    RETURN NULL;
  END IF;
  -- PERF-S (29/11/2026) : ici, la paire autorisee ne sert qu'a ce controle ;
  -- elle n'est lue que si elle decide (ni partie A, ni fil avec l'equipe). Les
  -- deux autres termes ne sont jamais nuls (coalesce, colonne NOT NULL) : meme
  -- reponse.
  IF NOT (v_soi_a OR f.partie_b_nature = 'equipe') THEN
    v_autorisee := EXISTS (
      SELECT 1 FROM private.com_paires(f.type_objet, f.objet_id) q
      WHERE q.a_nature = f.partie_a_nature AND q.a_id = f.partie_a_id
        AND q.b_nature = f.partie_b_nature AND q.b_id IS NOT DISTINCT FROM f.partie_b_id);
    IF NOT v_autorisee THEN RETURN NULL; END IF;
  END IF;
  SELECT l.lu_jusqu_au INTO v_lu FROM public.com_lectures l
    WHERE l.fil_id = f.id AND l.profile_id = p_moi;
  RETURN (SELECT pg_catalog.count(*) FROM public.com_messages m
                 WHERE m.fil_id = f.id AND m.auteur_id <> p_moi AND NOT EXISTS (SELECT 1 FROM public.com_message_images ix WHERE ix.message_id = m.id AND ((ix.etat = 'en_attente' AND ix.auteur <> p_moi) OR (ix.etat = 'supprimee' AND ix.confirmee_le IS NULL))) AND NOT (pg_catalog.btrim(m.texte) = '[image]' AND NOT EXISTS (SELECT 1 FROM public.com_message_images iy WHERE iy.message_id = m.id))
                   AND m.envoye_le > coalesce(v_lu, '-infinity'::timestamptz))::integer;
END;
$function$;

CREATE OR REPLACE FUNCTION private.com_fil_json(p_fil_id uuid, p_moi uuid, p_role text, p_foyer uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
DECLARE
  f public.com_fils%ROWTYPE;
  v_soi_a boolean;
  v_soi_b boolean;
  v_autorisee boolean;
  v_lu timestamptz;
BEGIN
  SELECT * INTO f FROM public.com_fils x WHERE x.id = p_fil_id;
  IF NOT FOUND THEN RETURN NULL; END IF;
  v_soi_a := private.com_est_partie(p_moi, p_role, p_foyer, f.type_objet, f.partie_a_nature, f.partie_a_id);
  v_soi_b := private.com_est_partie(p_moi, p_role, p_foyer, f.type_objet, f.partie_b_nature, f.partie_b_id);
  IF NOT (v_soi_a OR v_soi_b) THEN RETURN NULL; END IF;
  IF f.type_objet <> 'candidature' AND NOT private.com_profil_valide(p_moi, NULL) THEN
    RETURN NULL;
  END IF;
  IF f.type_objet = 'candidature' AND NOT private.com_candidature_lisible(f.objet_id, p_moi) THEN
    RETURN NULL;
  END IF;
  v_autorisee := EXISTS (
    SELECT 1 FROM private.com_paires(f.type_objet, f.objet_id) q
    WHERE q.a_nature = f.partie_a_nature AND q.a_id = f.partie_a_id
      AND q.b_nature = f.partie_b_nature AND q.b_id IS NOT DISTINCT FROM f.partie_b_id);
  IF NOT (v_autorisee OR v_soi_a OR f.partie_b_nature = 'equipe') THEN RETURN NULL; END IF;
  SELECT l.lu_jusqu_au INTO v_lu FROM public.com_lectures l
    WHERE l.fil_id = f.id AND l.profile_id = p_moi;
  RETURN pg_catalog.jsonb_build_object(
    'id', f.id,
    'objet', private.com_objet(f.type_objet, f.objet_id),
    'accessible', v_autorisee,
    'peut_ecrire', v_autorisee,
    'cree_le', f.cree_le,
    'dernier_message_le', f.dernier_message_le,
    'parties', pg_catalog.jsonb_build_array(
      private.com_participant(f.partie_a_nature, f.partie_a_id, f.type_objet, f.objet_id)
        || pg_catalog.jsonb_build_object('est_soi', v_soi_a),
      private.com_participant(f.partie_b_nature, f.partie_b_id, f.type_objet, f.objet_id)
        || pg_catalog.jsonb_build_object('est_soi', v_soi_b)),
    'non_lus', (SELECT count(*) FROM public.com_messages m
                 WHERE m.fil_id = f.id AND m.auteur_id <> p_moi AND NOT EXISTS (SELECT 1 FROM public.com_message_images ix WHERE ix.message_id = m.id AND ((ix.etat = 'en_attente' AND ix.auteur <> p_moi) OR (ix.etat = 'supprimee' AND ix.confirmee_le IS NULL))) AND NOT (pg_catalog.btrim(m.texte) = '[image]' AND NOT EXISTS (SELECT 1 FROM public.com_message_images iy WHERE iy.message_id = m.id))
                   AND m.envoye_le > coalesce(v_lu, '-infinity'::timestamptz)),
    'lu_par_autres_le', (
      SELECT pg_catalog.max(l.lu_jusqu_au)
        FROM public.com_lectures l
        JOIN public.profiles r ON r.id = l.profile_id
       WHERE l.fil_id = f.id AND l.profile_id <> p_moi
         AND CASE WHEN v_soi_a
               THEN private.com_est_partie(r.id, r.role::text, r.household_id, f.type_objet, f.partie_b_nature, f.partie_b_id)
               ELSE private.com_est_partie(r.id, r.role::text, r.household_id, f.type_objet, f.partie_a_nature, f.partie_a_id)
             END),
    'nouveau', (
      private.com_est_partie(p_moi, p_role, p_foyer, f.type_objet, 'equipe', NULL)
      AND f.cree_le > pg_catalog.now() - pg_catalog.make_interval(days => 7)
      AND NOT EXISTS (
        SELECT 1 FROM public.com_lectures l
          JOIN public.profiles r ON r.id = l.profile_id
         WHERE l.fil_id = f.id
           AND private.com_est_partie(r.id, r.role::text, r.household_id, f.type_objet, 'equipe', NULL))),
    'messages', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
        'id', m.id,
        'texte', m.texte,
        'image', (SELECT pg_catalog.jsonb_build_object(
            'id', i.id, 'largeur', i.largeur, 'hauteur', i.hauteur,
            'couleur_moyenne', i.couleur_moyenne,
            'etat', CASE WHEN i.etat = 'confirmee' AND i.expire_le <= pg_catalog.clock_timestamp()
                         THEN 'supprimee' ELSE i.etat END)
          FROM public.com_message_images i
          WHERE i.message_id = m.id AND (i.etat <> 'en_attente' OR i.auteur = p_moi)),
        'coeurs', (SELECT pg_catalog.count(*) FROM public.com_message_coeurs c
                      WHERE c.message_id = m.id AND c.retire_le IS NULL),
        'aime_par_moi', EXISTS (SELECT 1 FROM public.com_message_coeurs c
                                 WHERE c.message_id = m.id AND c.auteur = p_moi AND c.retire_le IS NULL),
        'envoye_le', m.envoye_le,
        'auteur', a.auteur || pg_catalog.jsonb_build_object('est_soi', m.auteur_id = p_moi)
          || a.officiel)
        ORDER BY m.envoye_le, m.id)
      FROM public.com_messages m
      -- PERF-S (29/11/2026) : l'auteur d'un message ne depend que de la personne
      -- et du fil. Il est calcule une fois par auteur du fil (OFFSET 0 : la
      -- sous-requete n'est pas fondue dans la requete du dessus), plus une fois
      -- par message : memes expressions, meme ordre de concatenation.
      JOIN (
        SELECT a.id,
               CASE
                 WHEN f.partie_b_nature = 'equipe' AND NOT private.com_est_partie(
                        a.id, a.role::text, a.household_id, f.type_objet,
                        f.partie_a_nature, f.partie_a_id)
                   THEN private.com_participant('equipe', NULL, f.type_objet, f.objet_id)
                 ELSE private.com_participant('profil', a.id, f.type_objet, f.objet_id)
               END AS auteur,
               coalesce((SELECT pg_catalog.jsonb_build_object('compte_officiel', o.code) FROM private.comptes_officiels o WHERE o.profile_id = a.id), '{}'::jsonb) AS officiel
          FROM public.profiles a
         WHERE a.id IN (SELECT m2.auteur_id FROM public.com_messages m2 WHERE m2.fil_id = f.id)
        OFFSET 0) a ON a.id = m.auteur_id
      WHERE m.fil_id = f.id AND NOT EXISTS (SELECT 1 FROM public.com_message_images ix WHERE ix.message_id = m.id AND ((ix.etat = 'en_attente' AND ix.auteur <> p_moi) OR (ix.etat = 'supprimee' AND ix.confirmee_le IS NULL))) AND NOT (pg_catalog.btrim(m.texte) = '[image]' AND NOT EXISTS (SELECT 1 FROM public.com_message_images iy WHERE iy.message_id = m.id))), '[]'::jsonb));
END;
$function$;

CREATE OR REPLACE FUNCTION public.com_lister_fils()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  moi record;
  v_resultat jsonb;
BEGIN
  SELECT * INTO moi FROM private.com_appelant_msg();
  IF moi.id IS NULL THEN
    RAISE EXCEPTION 'COM-BACK-1 non autorise' USING ERRCODE = '42501';
  END IF;
  SELECT coalesce(pg_catalog.jsonb_agg(x.fil ORDER BY x.activite DESC, x.id DESC), '[]'::jsonb)
    INTO v_resultat
  FROM (
    SELECT f.id, coalesce(f.dernier_message_le, f.cree_le) AS activite,
           private.com_fil_json(f.id, moi.id, moi.role, moi.foyer) AS fil
    FROM public.com_fils f
    -- PERF-S (29/11/2026) : la regle de private.com_est_partie, ecrite en ligne
    -- pour les deux parties, cas par cas (profil, foyer, equipe ; tout autre cas
    -- est faux) : plus deux appels de fonction par fil de toute l'ecole, et les
    -- index des parties servent. Memes fils.
    WHERE (f.partie_a_nature = 'profil' AND f.partie_a_id = moi.id)
       OR (f.partie_a_nature = 'foyer' AND moi.role = 'guardian' AND moi.foyer IS NOT NULL
           AND f.partie_a_id = moi.foyer)
       OR (f.partie_a_nature = 'equipe' AND (moi.role = 'admin'
           OR (moi.role = 'accountant' AND f.type_objet = 'profilPaiement')))
       OR (f.partie_b_nature = 'profil' AND f.partie_b_id = moi.id)
       OR (f.partie_b_nature = 'foyer' AND moi.role = 'guardian' AND moi.foyer IS NOT NULL
           AND f.partie_b_id = moi.foyer)
       OR (f.partie_b_nature = 'equipe' AND (moi.role = 'admin'
           OR (moi.role = 'accountant' AND f.type_objet = 'profilPaiement')))
    OFFSET 0
  ) x
  WHERE x.fil IS NOT NULL;
  RETURN v_resultat;
END;
$function$;

CREATE OR REPLACE FUNCTION public.com_non_lus_par_objet()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  moi record;
  v_resultat jsonb;
  v_valide boolean;
  v_admin_actif boolean;
  v_cote_homme boolean;
  v_cote_femme boolean;
BEGIN
  SELECT * INTO moi FROM private.com_appelant_msg();
  IF moi.id IS NULL THEN
    RAISE EXCEPTION 'COM-BACK-1 non autorise' USING ERRCODE = '42501';
  END IF;
  -- PERF-S (29/11/2026) : une seule requete pour tous les fils, au lieu d'un
  -- appel de private.com_fil_non_lus par fil (4 500 fils pour la direction a
  -- l'ouverture, 0,1 ms chacun). Chaque terme est celui de com_fil_non_lus,
  -- dans le meme ordre :
  --   1. l'appelant est partie (regle de com_est_partie, ecrite en ligne) ;
  --   2. hors candidature, son compte est valide (com_profil_valide, lu une
  --      fois par appel au lieu d'une fois par fil) ;
  --   3. candidature : lisible par lui (corps de com_candidature_lisible ; les
  --      deux reponses possibles de entretien_cote_permis, une par genre, lues
  --      une fois par appel) ;
  --   4. partie A, fil avec l'equipe, ou paire autorisee (com_paires, lue
  --      seulement quand elle decide) ;
  --   5. les messages des autres, apres sa lecture, hors images en attente ou
  --      retirees et hors texte d'image sans image (meme predicat).
  -- Un fil sans message non lu n'a pas de ligne, comme avant (x.n > 0).
  v_valide := private.com_profil_valide(moi.id, NULL);
  v_admin_actif := EXISTS (SELECT 1 FROM public.profiles a
                            WHERE a.id = moi.id AND a.role = 'admin'
                              AND a.account_status = 'active' AND a.deleted_at IS NULL);
  v_cote_homme := private.entretien_cote_permis(moi.id, 'male'::public.gender);
  v_cote_femme := private.entretien_cote_permis(moi.id, 'female'::public.gender);
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'fil', x.id, 'type', x.type_objet, 'objet', x.objet_id, 'non_lus', x.n)
           ORDER BY x.activite DESC, x.id DESC), '[]'::jsonb)
    INTO v_resultat
  FROM (
    SELECT v.id, v.type_objet, v.objet_id, v.activite, pg_catalog.count(*)::integer AS n
    FROM (
      SELECT f.id, f.type_objet, f.objet_id, coalesce(f.dernier_message_le, f.cree_le) AS activite,
             coalesce(l.lu_jusqu_au, '-infinity'::timestamptz) AS lu
      FROM public.com_fils f
      LEFT JOIN public.com_lectures l ON l.fil_id = f.id AND l.profile_id = moi.id
      WHERE ((f.partie_a_nature = 'profil' AND f.partie_a_id = moi.id)
             OR (f.partie_a_nature = 'foyer' AND moi.role = 'guardian' AND moi.foyer IS NOT NULL
                 AND f.partie_a_id = moi.foyer)
             OR (f.partie_a_nature = 'equipe' AND (moi.role = 'admin'
                 OR (moi.role = 'accountant' AND f.type_objet = 'profilPaiement')))
             OR (f.partie_b_nature = 'profil' AND f.partie_b_id = moi.id)
             OR (f.partie_b_nature = 'foyer' AND moi.role = 'guardian' AND moi.foyer IS NOT NULL
                 AND f.partie_b_id = moi.foyer)
             OR (f.partie_b_nature = 'equipe' AND (moi.role = 'admin'
                 OR (moi.role = 'accountant' AND f.type_objet = 'profilPaiement'))))
        AND (f.type_objet = 'candidature' OR v_valide)
        AND (f.type_objet <> 'candidature' OR EXISTS (
              SELECT 1 FROM public.candidatures c
               WHERE c.id = f.objet_id
                 AND c.type_code IN ('enseignant', 'famille', 'eleve_adulte')
                 AND (c.profile_id = moi.id
                      OR (v_admin_actif
                          AND (c.type_code <> 'enseignant'
                               OR CASE c.genre WHEN 'male'::public.gender THEN v_cote_homme
                                               WHEN 'female'::public.gender THEN v_cote_femme END)))))
        AND ((f.partie_a_nature = 'profil' AND f.partie_a_id = moi.id)
             OR (f.partie_a_nature = 'foyer' AND moi.role = 'guardian' AND moi.foyer IS NOT NULL
                 AND f.partie_a_id = moi.foyer)
             OR (f.partie_a_nature = 'equipe' AND (moi.role = 'admin'
                 OR (moi.role = 'accountant' AND f.type_objet = 'profilPaiement')))
             OR f.partie_b_nature = 'equipe'
             OR EXISTS (
               SELECT 1 FROM private.com_paires(f.type_objet, f.objet_id) q
               WHERE q.a_nature = f.partie_a_nature AND q.a_id = f.partie_a_id
                 AND q.b_nature = f.partie_b_nature AND q.b_id IS NOT DISTINCT FROM f.partie_b_id))
      OFFSET 0
    ) v
    JOIN public.com_messages m ON m.fil_id = v.id
    WHERE m.auteur_id <> moi.id
      AND m.envoye_le > v.lu
      AND NOT EXISTS (SELECT 1 FROM public.com_message_images ix WHERE ix.message_id = m.id AND ((ix.etat = 'en_attente' AND ix.auteur <> moi.id) OR (ix.etat = 'supprimee' AND ix.confirmee_le IS NULL)))
      AND NOT (pg_catalog.btrim(m.texte) = '[image]' AND NOT EXISTS (SELECT 1 FROM public.com_message_images iy WHERE iy.message_id = m.id))
    GROUP BY v.id, v.type_objet, v.objet_id, v.activite
  ) x;
  RETURN v_resultat;
END;
$function$;

CREATE OR REPLACE FUNCTION public.com_conversations_pour_objet(p_type text, p_objet_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  moi record;
  v_resultat jsonb;
BEGIN
  SELECT * INTO moi FROM private.com_appelant_msg();
  IF moi.id IS NULL THEN
    RAISE EXCEPTION 'COM-BACK-1 non autorise' USING ERRCODE = '42501';
  END IF;
  IF p_type IS NULL OR p_objet_id IS NULL THEN RETURN '[]'::jsonb; END IF;
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
      'interlocuteur', y.interlocuteur,
      'nature', CASE y.autre_nature WHEN 'foyer' THEN 'famille'
                                    WHEN 'equipe' THEN 'administration'
                                    ELSE 'personne' END,
      'objet', private.com_objet(p_type, p_objet_id),
      'fil_id', y.fil_id,
      -- PERF-S (29/11/2026) : private.com_fil_non_lus rend le meme compte, aux
      -- memes conditions (corps recopie de com_fil_json), sans construire tout
      -- le fil et ses messages pour n'en lire qu'un nombre.
      'non_lus', coalesce(private.com_fil_non_lus(y.fil_id, moi.id, moi.role, moi.foyer), 0))
    ORDER BY y.rang, y.interlocuteur ->> 'prenom', y.autre_id), '[]'::jsonb)
    INTO v_resultat
  FROM (
    SELECT q.*, f.id AS fil_id,
           CASE WHEN q.soi_a THEN q.b_nature ELSE q.a_nature END AS autre_nature,
           CASE WHEN q.soi_a THEN q.b_id ELSE q.a_id END AS autre_id,
           private.com_participant(CASE WHEN q.soi_a THEN q.b_nature ELSE q.a_nature END,
                                   CASE WHEN q.soi_a THEN q.b_id ELSE q.a_id END,
                                   p_type, p_objet_id) AS interlocuteur,
           CASE WHEN (CASE WHEN q.soi_a THEN q.b_nature ELSE q.a_nature END) = 'equipe' THEN 1 ELSE 0 END AS rang
    FROM (
      SELECT p.*,
             private.com_est_partie(moi.id, moi.role, moi.foyer, p_type, p.a_nature, p.a_id) AS soi_a,
             private.com_est_partie(moi.id, moi.role, moi.foyer, p_type, p.b_nature, p.b_id) AS soi_b
      FROM private.com_paires(p_type, p_objet_id) p
    ) q
    LEFT JOIN public.com_fils f ON f.type_objet = p_type AND f.objet_id = p_objet_id
      AND f.partie_a_nature = q.a_nature AND f.partie_a_id = q.a_id
      AND f.partie_b_nature = q.b_nature AND f.partie_b_id IS NOT DISTINCT FROM q.b_id
    WHERE q.soi_a OR q.soi_b
  ) y;
  RETURN v_resultat;
END;
$function$;

-- L'ordre de la liste des fils (activite la plus recente d'abord), lu par
-- public.com_lister_fils_resume : une page se lit dans l'index au lieu de
-- trier tous les fils de l'ecole. Additif.
CREATE INDEX IF NOT EXISTS com_fils_activite_idx
  ON public.com_fils ((coalesce(dernier_message_le, cree_le)) DESC, id DESC);

CREATE OR REPLACE FUNCTION public.com_lister_fils_resume(p_limite integer DEFAULT 50, p_avant_activite timestamp with time zone DEFAULT NULL::timestamp with time zone, p_avant_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  moi record;
  r record;
  v_fil jsonb;
  v_fils jsonb[] := '{}'::jsonb[];
BEGIN
  -- PERF-S (29/11/2026) : le resume de la liste des fils, par pages. Memes
  -- droits que public.com_lister_fils : meme appelant (com_appelant_msg),
  -- memes fils (l'appelant est partie), meme objet par fil
  -- (private.com_fil_json, un fil qu'il ne rend pas n'apparait pas), meme
  -- ordre (activite la plus recente, puis identifiant). Seule difference :
  -- "messages" ne garde que le dernier message visible (celui dont la
  -- liste fait son apercu), au lieu de tous les messages de tous les fils
  -- (18 Mo pour la direction au volume d'ouverture). Page suivante :
  -- p_avant_activite et p_avant_id = l'activite (dernier_message_le, sinon
  -- cree_le) et l'identifiant du dernier fil recu.
  SELECT * INTO moi FROM private.com_appelant_msg();
  IF moi.id IS NULL THEN
    RAISE EXCEPTION 'COM-BACK-1 non autorise' USING ERRCODE = '42501';
  END IF;
  IF p_limite IS NULL OR p_limite < 1 OR p_limite > 200
     OR (p_avant_activite IS NULL) <> (p_avant_id IS NULL) THEN
    RAISE EXCEPTION 'COM-BACK-1 page invalide' USING ERRCODE = '22023';
  END IF;
  FOR r IN
    SELECT f.id
      FROM public.com_fils f
     WHERE ((f.partie_a_nature = 'profil' AND f.partie_a_id = moi.id)
            OR (f.partie_a_nature = 'foyer' AND moi.role = 'guardian' AND moi.foyer IS NOT NULL
                AND f.partie_a_id = moi.foyer)
            OR (f.partie_a_nature = 'equipe' AND (moi.role = 'admin'
                OR (moi.role = 'accountant' AND f.type_objet = 'profilPaiement')))
            OR (f.partie_b_nature = 'profil' AND f.partie_b_id = moi.id)
            OR (f.partie_b_nature = 'foyer' AND moi.role = 'guardian' AND moi.foyer IS NOT NULL
                AND f.partie_b_id = moi.foyer)
            OR (f.partie_b_nature = 'equipe' AND (moi.role = 'admin'
                OR (moi.role = 'accountant' AND f.type_objet = 'profilPaiement'))))
       AND (p_avant_activite IS NULL
            OR (coalesce(f.dernier_message_le, f.cree_le), f.id) < (p_avant_activite, p_avant_id))
     ORDER BY coalesce(f.dernier_message_le, f.cree_le) DESC, f.id DESC
  LOOP
    v_fil := private.com_fil_json(r.id, moi.id, moi.role, moi.foyer);
    CONTINUE WHEN v_fil IS NULL;
    v_fils := v_fils || (v_fil || pg_catalog.jsonb_build_object('messages',
      CASE WHEN pg_catalog.jsonb_array_length(v_fil -> 'messages') > 0
           THEN pg_catalog.jsonb_build_array(v_fil -> 'messages' -> -1)
           ELSE '[]'::jsonb END));
    EXIT WHEN pg_catalog.cardinality(v_fils) >= p_limite;
  END LOOP;
  RETURN pg_catalog.to_jsonb(v_fils);
END;
$function$;

REVOKE ALL ON FUNCTION public.com_lister_fils_resume(integer, timestamp with time zone, uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.com_lister_fils_resume(integer, timestamp with time zone, uuid) FROM anon;
-- Comme public.com_lister_fils : authenticated seul (pas service_role, pas agent_ro).
REVOKE ALL ON FUNCTION public.com_lister_fils_resume(integer, timestamp with time zone, uuid) FROM service_role, agent_ro;
GRANT EXECUTE ON FUNCTION public.com_lister_fils_resume(integer, timestamp with time zone, uuid) TO authenticated;

-- Apres : le nouveau corps est en place ; proprietaire, SECURITY DEFINER,
-- volatilite, search_path et droits sont ceux de la production du 29/11/2026
-- (CREATE OR REPLACE les conserve ; ceci le prouve).
DO $postflight$
DECLARE
  v record;
  p pg_catalog.pg_proc%ROWTYPE;
  v_com text;
  v_md5_def text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('private.com_paires(text,uuid)', 'f5411f3b52c482365475cb62357743bc', false, 's', ARRAY['search_path=""']::text[], '{postgres=X/postgres}'),
      ('private.com_fil_non_lus(uuid,uuid,text,uuid)', '1a107801730e50a491d7a8325700fcad', false, 's', ARRAY['search_path=""']::text[], '{postgres=X/postgres}'),
      ('private.com_fil_json(uuid,uuid,text,uuid)', 'ec290049b4ef74a36f6d55db602d43a1', false, 's', ARRAY['search_path=""']::text[], '{postgres=X/postgres}'),
      ('public.com_lister_fils()', 'dc8f96e5013d6335be0f48f52cc5dcd9', true, 's', ARRAY['search_path=""']::text[], '{postgres=X/postgres,authenticated=X/postgres}'),
      ('public.com_non_lus_par_objet()', '846f0c018b55b8e8689437dd6b7a6c00', true, 's', ARRAY['search_path=""']::text[], '{postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres}'),
      ('public.com_conversations_pour_objet(text,uuid)', '976443de3774f012610850c4c683548a', true, 's', ARRAY['search_path=""']::text[], '{postgres=X/postgres,authenticated=X/postgres}')
    ) AS t(sig, nouveau, secdef, volatile, config, acl) LOOP
    SELECT * INTO p FROM pg_catalog.pg_proc x WHERE x.oid = pg_catalog.to_regprocedure(v.sig);
    IF pg_catalog.md5(p.prosrc) IS DISTINCT FROM v.nouveau THEN
      RAISE EXCEPTION 'PERF-S : nouveau corps absent : %', v.sig;
    END IF;
    IF p.proowner IS DISTINCT FROM 'postgres'::regrole
       OR p.prosecdef IS DISTINCT FROM v.secdef
       OR p.provolatile::text IS DISTINCT FROM v.volatile
       OR p.proconfig IS DISTINCT FROM v.config
       OR p.proacl::text IS DISTINCT FROM v.acl THEN
      RAISE EXCEPTION 'PERF-S : attributs ou droits modifies : % (%, %, %, %)', v.sig, p.prosecdef, p.provolatile, p.proconfig, p.proacl;
    END IF;
  END LOOP;
  -- L'empreinte F86 (md5_functiondef du commentaire) suit le nouveau corps.
  FOR v IN SELECT * FROM (VALUES
      ('public.com_lister_fils()', 'a29ec6374d667b5b52dab5ac889996d1'),
      ('public.com_conversations_pour_objet(text,uuid)', 'd416d05ca8983e1c2c7d519cb38a42f3')
    ) AS t(sig, ancien) LOOP
    v_com := pg_catalog.obj_description(pg_catalog.to_regprocedure(v.sig), 'pg_proc');
    v_md5_def := pg_catalog.md5(pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v.sig)));
    IF pg_catalog.strpos(v_com, 'md5_functiondef=' || v_md5_def) > 0 THEN
      CONTINUE;
    END IF;
    IF v_com IS NULL OR pg_catalog.strpos(v_com, 'md5_functiondef=' || v.ancien) = 0 THEN
      RAISE EXCEPTION 'PERF-S : empreinte F86 absente ou perimee : %', v.sig;
    END IF;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v.sig,
      pg_catalog.replace(v_com, 'md5_functiondef=' || v.ancien, 'md5_functiondef=' || v_md5_def));
  END LOOP;
  -- La lecture nouvelle : SECURITY DEFINER, search_path vide, ouverte a authenticated seul.
  SELECT * INTO p FROM pg_catalog.pg_proc x
   WHERE x.oid = 'public.com_lister_fils_resume(integer,timestamp with time zone,uuid)'::regprocedure;
  IF NOT p.prosecdef OR p.proconfig IS DISTINCT FROM ARRAY['search_path=""']::text[]
     OR NOT pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE')
     OR p.proacl::text IS DISTINCT FROM '{postgres=X/postgres,authenticated=X/postgres}' THEN
    RAISE EXCEPTION 'PERF-S : droits de com_lister_fils_resume inattendus (%)', p.proacl;
  END IF;
  IF pg_catalog.to_regclass('public.com_fils_activite_idx') IS NULL THEN
    RAISE EXCEPTION 'PERF-S : index com_fils_activite_idx absent';
  END IF;
END
$postflight$;
