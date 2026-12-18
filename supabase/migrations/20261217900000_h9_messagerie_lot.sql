-- H9 BASE (harmonisation du 17/12/2026, directeur : « la base de donnees […] tres efficace, tres performante, rapide
-- et surtout econome » ; « Les pages se chargent tres difficilement »). Premiere migration du lot H9 : la liste des
-- conversations.
--
-- MESURE (production, lecture seule, extensions.pg_stat_statements depuis le 15/11/2026) : public.com_lister_fils =
-- 35 510 appels, 1 032 ms en moyenne, 8 s au plus (36 630 s, deuxieme charge de la base). Le corps installe en
-- production est celui du depot (md5 de pg_get_functiondef identiques le 17/12/2026, pour chaque fonction de la
-- messagerie). Cause : la liste construit chaque fil par private.com_fil_json, une fonction par fil qui en appelle
-- une vingtaine d'autres (partie, compte valide, candidature lisible, paire autorisee, objet, deux participants,
-- lectures, puis, pour chaque message, image, coeurs et auteur) : environ 0,9 ms par fil sur une base locale, plus
-- en production ; la direction lit tous les fils de l'ecole (616 aujourd'hui).
-- public.com_lister_fils_resume (la liste par pages que lit l'application depuis PERF-C) appelle la meme fonction
-- fil par fil jusqu'a remplir sa page.
--
-- CE QUI CHANGE (memes reponses : memes fils, meme ordre, memes cles, memes valeurs ; preuve :
-- supabase/tests/scenarios_h9_equivalence.sql, qui compare l'ancien corps, recopie dans le scenario, et le nouveau,
-- pour la direction, un comptable, un enseignant, un candidat, un tuteur, un eleve adulte) :
--   a. NOUVEAU private.com_fils_lot(...) : les fils d'une personne en deux temps, et non plus fil par fil.
--      Le choix des fils : une seule requete, lue dans l'ordre de la liste, ou chaque terme de private.com_fil_json
--      est ecrit en ligne :
--        1. l'appelant est partie (regle de private.com_est_partie) ;
--        2. hors candidature, son compte est valide (private.com_profil_valide, lu une fois) ; candidature :
--           lisible par lui (corps de private.com_candidature_lisible ; entretien_cote_permis lu une fois par genre,
--           et seulement pour une direction active, la seule a qui il sert) ;
--        3. paire autorisee, lue une fois par fil examine, comme com_fil_json : pour une candidature, le corps de la
--           branche candidature de private.com_paires, lu avec la candidature ; pour les autres types,
--           private.com_paires elle-meme ; le fil est garde si l'appelant est partie A, si le fil est avec
--           l'equipe, ou si la paire est autorisee ;
--      la page s'arrete a p_limite fils gardes, comme l'ancienne boucle de la liste par pages.
--      Puis, pour les fils gardes seuls, le reste en une seule requete : l'objet (private.com_objet pour classe,
--      eleve, remplacement ; type et identifiant pour les autres, ce que rend private.com_objet), les deux
--      participants (profil ecrit en ligne, foyer par private.com_participant), les non-lus, la derniere lecture
--      des autres, « nouveau », les messages (image, coeurs, auteur).
--      L'identifiant de l'appelant est celui de auth.uid() (private.com_appelant_msg ne rend que lui) : la branche
--      candidature de com_paires, qui lit auth.uid(), et com_fil_json, qui lit p_moi, voient la meme personne.
--   b. public.com_lister_fils : la liste par private.com_fils_lot (tous les fils, tous les messages, comme avant).
--   c. public.com_lister_fils_resume : la page par private.com_fils_lot (les p_limite premiers fils visibles apres le
--      curseur, chacun avec son seul dernier message, comme avant).
-- private.com_fil_json reste en place, inchange (lu par d'autres fonctions de la messagerie).
--
-- MOTS D'EFFACEMENT : DROP 0, DELETE 0, TRUNCATE 0. Aucune donnee ecrite. Sans BEGIN ni COMMIT de premier niveau.
-- Rejouable (CREATE OR REPLACE ; le preflight accepte l'ancien ou le nouveau corps).

-- Avant tout : chaque fonction retouchee porte le corps de production lu le 17/12/2026 (md5 de prosrc), ou deja le
-- nouveau si la migration est rejouee.
DO $preflight$
DECLARE
  v record;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('private.com_fil_json(uuid,uuid,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.com_paires(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.com_participant(text,uuid,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.com_objet(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.com_profil_valide(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.entretien_cote_permis(uuid,public.gender)') IS NULL THEN
    RAISE EXCEPTION 'H9 : une fonction de la messagerie est absente';
  END IF;
  FOR v IN SELECT * FROM (VALUES
      ('public.com_lister_fils()', 'dc8f96e5013d6335be0f48f52cc5dcd9'),
      ('public.com_lister_fils_resume(integer,timestamp with time zone,uuid)', '216f630dae759b77d5fd4baac42deb0a')
    ) AS t(sig, ancien) LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v.sig);
    IF v_md5 IS NULL THEN
      RAISE EXCEPTION 'H9 : fonction absente : %', v.sig;
    END IF;
    IF v_md5 IS DISTINCT FROM v.ancien AND pg_catalog.strpos(
         (SELECT p.prosrc FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.sig)),
         'private.com_fils_lot(') = 0 THEN
      RAISE EXCEPTION 'H9 : corps inattendu de % (md5 %) : la fonction a change depuis le depot', v.sig, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

-- a. Les fils d'une personne, en une requete. Lue seulement par les deux listes ci-dessous (SECURITY DEFINER, qui
--    ont deja verifie l'appelant) ; ouverte a personne.
CREATE OR REPLACE FUNCTION private.com_fils_lot(
  p_moi uuid,
  p_role text,
  p_foyer uuid,
  p_limite integer,
  p_avant_activite timestamptz,
  p_avant_id uuid,
  p_dernier_seul boolean)
RETURNS TABLE(id uuid, activite timestamptz, fil jsonb)
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $lot$
DECLARE
  -- Lus une fois par appel (com_fil_json les relisait pour chaque fil).
  v_valide boolean := private.com_profil_valide(p_moi, NULL);
  v_admin_actif boolean := EXISTS (SELECT 1 FROM public.profiles a
                                    WHERE a.id = p_moi AND a.role = 'admin'
                                      AND a.account_status = 'active' AND a.deleted_at IS NULL);
  v_cote_homme boolean := false;
  v_cote_femme boolean := false;
  v_f record;
  v_aut boolean;
  v_ids uuid[] := '{}';
  v_auts boolean[] := '{}';
  v_soi_as boolean[] := '{}';
  v_soi_bs boolean[] := '{}';
BEGIN
  -- Le cote d'entretien ne sert qu'a une direction active (private.com_candidature_lisible).
  IF v_admin_actif THEN
    v_cote_homme := private.entretien_cote_permis(p_moi, 'male'::public.gender);
    v_cote_femme := private.entretien_cote_permis(p_moi, 'female'::public.gender);
  END IF;

  -- Le choix des fils, dans l'ordre de la liste, comme com_fil_json le faisait fil par fil :
  --   1. l'appelant est partie (regle de private.com_est_partie, pour chaque cote) ;
  --   2. hors candidature, compte valide ; candidature lisible par l'appelant (private.com_candidature_lisible) ;
  --   3. paire autorisee, lue une fois par fil examine (private.com_paires ; pour une candidature, le corps de sa
  --      branche, lu ici avec la candidature), puis partie A, fil avec l'equipe, ou paire autorisee.
  -- La page s'arrete a p_limite fils retenus (NULL : tous), comme l'ancienne boucle de la liste par pages.
  FOR v_f IN
    SELECT f.id AS fil_id, f.type_objet, f.objet_id, f.partie_a_nature, f.partie_a_id,
           f.partie_b_nature, f.partie_b_id,
           coalesce(CASE f.partie_a_nature
             WHEN 'profil' THEN f.partie_a_id = p_moi
             WHEN 'foyer' THEN p_role = 'guardian' AND p_foyer IS NOT NULL AND f.partie_a_id = p_foyer
             WHEN 'equipe' THEN p_role = 'admin' OR (p_role = 'accountant' AND f.type_objet = 'profilPaiement')
             ELSE false END, false) AS soi_a,
           coalesce(CASE f.partie_b_nature
             WHEN 'profil' THEN f.partie_b_id = p_moi
             WHEN 'foyer' THEN p_role = 'guardian' AND p_foyer IS NOT NULL AND f.partie_b_id = p_foyer
             WHEN 'equipe' THEN p_role = 'admin' OR (p_role = 'accountant' AND f.type_objet = 'profilPaiement')
             ELSE false END, false) AS soi_b,
           (f.partie_a_nature = 'profil' AND f.partie_b_nature = 'equipe' AND f.partie_b_id IS NULL
            AND cd.type_code IN ('enseignant', 'famille', 'eleve_adulte') AND cd.profile_id IS NOT NULL
            AND cd.etape <> 'confirmee'
            AND ((cd.type_code = 'enseignant' AND cd.issue = 'en_cours' AND NOT cd.en_pause)
                 OR (cd.type_code <> 'enseignant' AND cd.issue IN ('en_cours', 'refusee')))
            AND cd.profile_id = f.partie_a_id) IS TRUE AS aut_candidature
      FROM public.com_fils f
      LEFT JOIN public.candidatures cd ON f.type_objet = 'candidature' AND cd.id = f.objet_id
     WHERE ((f.partie_a_nature = 'profil' AND f.partie_a_id = p_moi)
            OR (f.partie_a_nature = 'foyer' AND p_role = 'guardian' AND p_foyer IS NOT NULL
                AND f.partie_a_id = p_foyer)
            OR (f.partie_a_nature = 'equipe' AND (p_role = 'admin'
                OR (p_role = 'accountant' AND f.type_objet = 'profilPaiement')))
            OR (f.partie_b_nature = 'profil' AND f.partie_b_id = p_moi)
            OR (f.partie_b_nature = 'foyer' AND p_role = 'guardian' AND p_foyer IS NOT NULL
                AND f.partie_b_id = p_foyer)
            OR (f.partie_b_nature = 'equipe' AND (p_role = 'admin'
                OR (p_role = 'accountant' AND f.type_objet = 'profilPaiement'))))
       AND (p_avant_activite IS NULL
            OR (coalesce(f.dernier_message_le, f.cree_le), f.id) < (p_avant_activite, p_avant_id))
       AND CASE WHEN f.type_objet = 'candidature' THEN
                  cd.id IS NOT NULL
                  AND cd.type_code IN ('enseignant', 'famille', 'eleve_adulte')
                  AND coalesce(cd.profile_id = p_moi
                               OR (v_admin_actif
                                   AND (cd.type_code <> 'enseignant'
                                        OR CASE cd.genre WHEN 'male'::public.gender THEN v_cote_homme
                                                         WHEN 'female'::public.gender THEN v_cote_femme END)), false)
                ELSE v_valide END
     ORDER BY coalesce(f.dernier_message_le, f.cree_le) DESC, f.id DESC
  LOOP
    IF v_f.type_objet = 'candidature' THEN
      v_aut := v_f.aut_candidature;
    ELSE
      v_aut := EXISTS (
        SELECT 1 FROM private.com_paires(v_f.type_objet, v_f.objet_id) q
         WHERE q.a_nature = v_f.partie_a_nature AND q.a_id = v_f.partie_a_id
           AND q.b_nature = v_f.partie_b_nature AND q.b_id IS NOT DISTINCT FROM v_f.partie_b_id);
    END IF;
    CONTINUE WHEN NOT (v_aut OR v_f.soi_a OR v_f.partie_b_nature = 'equipe');
    v_ids := v_ids || v_f.fil_id;
    v_auts := v_auts || v_aut;
    v_soi_as := v_soi_as || v_f.soi_a;
    v_soi_bs := v_soi_bs || v_f.soi_b;
    EXIT WHEN p_limite IS NOT NULL AND pg_catalog.cardinality(v_ids) >= p_limite;
  END LOOP;

  IF pg_catalog.cardinality(v_ids) = 0 THEN
    RETURN;
  END IF;

  -- Puis, pour les fils retenus seuls, tout le reste en une requete.
  RETURN QUERY
  WITH sel AS MATERIALIZED (
    SELECT f.id AS fil_id, f.type_objet, f.objet_id, f.partie_a_nature, f.partie_a_id,
           f.partie_b_nature, f.partie_b_id, f.cree_le, f.dernier_message_le,
           coalesce(f.dernier_message_le, f.cree_le) AS act,
           u.soi_a, u.soi_b, u.aut AS autorisee, l.lu_jusqu_au AS lu
      FROM ROWS FROM (pg_catalog.unnest(v_ids), pg_catalog.unnest(v_auts), pg_catalog.unnest(v_soi_as),
                     pg_catalog.unnest(v_soi_bs)) AS u(fil_id, aut, soi_a, soi_b)
      JOIN public.com_fils f ON f.id = u.fil_id
      LEFT JOIN public.com_lectures l ON l.fil_id = f.id AND l.profile_id = p_moi
  ),
  msgs AS MATERIALIZED (
    -- Les messages visibles par l'appelant : hors image en attente (d'un autre, ou abandonnee) ou retiree sans
    -- confirmation, hors texte « [image] » sans image (meme predicat que com_fil_json ; une image par message).
    SELECT m.id AS message_id, m.fil_id, m.auteur_id, m.texte, m.envoye_le,
           i.id AS image_id, i.etat AS image_etat, i.auteur AS image_auteur, i.largeur, i.hauteur,
           i.couleur_moyenne, i.expire_le
      FROM sel s
      JOIN public.com_messages m ON m.fil_id = s.fil_id
      LEFT JOIN public.com_message_images i ON i.message_id = m.id
     WHERE NOT coalesce(i.id IS NOT NULL
                        AND ((i.etat = 'en_attente' AND (i.auteur <> p_moi OR i.abandon_demande_le IS NOT NULL))
                             OR (i.etat = 'supprimee' AND i.confirmee_le IS NULL)), false)
       AND NOT (pg_catalog.btrim(m.texte) = '[image]' AND i.id IS NULL)
  ),
  non_lus AS MATERIALIZED (
    SELECT x.fil_id, pg_catalog.count(*) AS n
      FROM msgs x JOIN sel s ON s.fil_id = x.fil_id
     WHERE x.auteur_id <> p_moi
       AND x.envoye_le > coalesce(s.lu, '-infinity'::timestamptz)
     GROUP BY x.fil_id
  ),
  gardes AS MATERIALIZED (
    -- Tous les messages, ou le seul dernier de chaque fil (la page du resume).
    SELECT x.* FROM msgs x WHERE NOT p_dernier_seul
    UNION ALL
    SELECT y.* FROM (
      SELECT DISTINCT ON (x.fil_id) x.*
        FROM msgs x
       WHERE p_dernier_seul
       ORDER BY x.fil_id, x.envoye_le DESC, x.message_id DESC) y
  ),
  coeurs AS MATERIALIZED (
    SELECT c.message_id,
           pg_catalog.count(*) FILTER (WHERE c.retire_le IS NULL) AS n,
           pg_catalog.bool_or(c.auteur = p_moi AND c.retire_le IS NULL) AS moi
      FROM public.com_message_coeurs c
     WHERE c.message_id IN (SELECT g.message_id FROM gardes g)
     GROUP BY c.message_id
  ),
  messages_json AS MATERIALIZED (
    SELECT g.fil_id,
           pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', g.message_id,
             'texte', g.texte,
             'image', CASE WHEN g.image_id IS NOT NULL AND (g.image_etat <> 'en_attente' OR g.image_auteur = p_moi)
                           THEN pg_catalog.jsonb_build_object(
                             'id', g.image_id, 'largeur', g.largeur, 'hauteur', g.hauteur,
                             'couleur_moyenne', g.couleur_moyenne,
                             'etat', CASE WHEN g.image_etat = 'confirmee' AND g.expire_le <= pg_catalog.clock_timestamp()
                                          THEN 'supprimee' ELSE g.image_etat END) END,
             'coeurs', coalesce(c.n, 0),
             'aime_par_moi', coalesce(c.moi, false),
             'envoye_le', g.envoye_le,
             -- L'auteur : l'equipe quand le fil est avec l'equipe et que l'auteur n'est pas de la partie A, sinon
             -- son participant « profil » (private.com_participant) ; puis est_soi ; puis son compte officiel.
             'auteur', CASE
                         WHEN s.partie_b_nature = 'equipe' AND NOT coalesce(CASE s.partie_a_nature
                                WHEN 'profil' THEN s.partie_a_id = pe.id
                                WHEN 'foyer' THEN pe.role::text = 'guardian' AND pe.household_id IS NOT NULL
                                                  AND s.partie_a_id = pe.household_id
                                WHEN 'equipe' THEN pe.role::text = 'admin'
                                                   OR (pe.role::text = 'accountant' AND s.type_objet = 'profilPaiement')
                                ELSE false END, false)
                           THEN '{"id": "administration", "nature": "equipe", "fonction": "administration"}'::jsonb
                         ELSE pg_catalog.jsonb_build_object(
                           'id', pe.id::text, 'nature', 'profil',
                           'fonction', CASE pe.role WHEN 'teacher' THEN 'enseignant'
                                                    WHEN 'guardian' THEN 'famille'
                                                    WHEN 'student' THEN 'eleve'
                                                    ELSE 'personne' END,
                           'officiel', po.profile_id IS NOT NULL,
                           'compte_officiel', po.code,
                           'prenom', pe.first_name,
                           'nom', CASE WHEN pe.role = 'teacher' THEN pe.last_name END,
                           'titre', CASE WHEN pe.role = 'teacher' THEN
                                      CASE pe.gender WHEN 'female' THEN 'sayyida' WHEN 'male' THEN 'sayid' END END)
                       END
                       || pg_catalog.jsonb_build_object('est_soi', g.auteur_id = p_moi)
                       || CASE WHEN po.profile_id IS NOT NULL
                               THEN pg_catalog.jsonb_build_object('compte_officiel', po.code)
                               ELSE '{}'::jsonb END)
             ORDER BY g.envoye_le, g.message_id) AS liste
      FROM gardes g
      JOIN sel s ON s.fil_id = g.fil_id
      JOIN public.profiles pe ON pe.id = g.auteur_id
      LEFT JOIN private.comptes_officiels po ON po.profile_id = g.auteur_id
      LEFT JOIN coeurs c ON c.message_id = g.message_id
     GROUP BY g.fil_id
  )
  SELECT s.fil_id, s.act,
         pg_catalog.jsonb_build_object(
           'id', s.fil_id,
           'objet', CASE WHEN s.type_objet IN ('classe', 'eleve', 'remplacement')
                         THEN private.com_objet(s.type_objet, s.objet_id)
                         ELSE pg_catalog.jsonb_build_object('type', s.type_objet, 'id', s.objet_id::text) END,
           'accessible', s.autorisee,
           'peut_ecrire', s.autorisee,
           'cree_le', s.cree_le,
           'dernier_message_le', s.dernier_message_le,
           -- Les deux participants (private.com_participant : equipe, foyer, sinon le profil) et est_soi.
           'parties', pg_catalog.jsonb_build_array(
             CASE s.partie_a_nature
               WHEN 'equipe' THEN '{"id": "administration", "nature": "equipe", "fonction": "administration"}'::jsonb
               WHEN 'foyer' THEN private.com_participant('foyer', s.partie_a_id, s.type_objet, s.objet_id)
               ELSE CASE WHEN pa.id IS NOT NULL THEN pg_catalog.jsonb_build_object(
                      'id', pa.id::text, 'nature', 'profil',
                      'fonction', CASE pa.role WHEN 'teacher' THEN 'enseignant'
                                               WHEN 'guardian' THEN 'famille'
                                               WHEN 'student' THEN 'eleve'
                                               ELSE 'personne' END,
                      'officiel', oa.profile_id IS NOT NULL,
                      'compte_officiel', oa.code,
                      'prenom', pa.first_name,
                      'nom', CASE WHEN pa.role = 'teacher' THEN pa.last_name END,
                      'titre', CASE WHEN pa.role = 'teacher' THEN
                                 CASE pa.gender WHEN 'female' THEN 'sayyida' WHEN 'male' THEN 'sayid' END END) END
             END || pg_catalog.jsonb_build_object('est_soi', s.soi_a),
             CASE s.partie_b_nature
               WHEN 'equipe' THEN '{"id": "administration", "nature": "equipe", "fonction": "administration"}'::jsonb
               WHEN 'foyer' THEN private.com_participant('foyer', s.partie_b_id, s.type_objet, s.objet_id)
               ELSE CASE WHEN pb.id IS NOT NULL THEN pg_catalog.jsonb_build_object(
                      'id', pb.id::text, 'nature', 'profil',
                      'fonction', CASE pb.role WHEN 'teacher' THEN 'enseignant'
                                               WHEN 'guardian' THEN 'famille'
                                               WHEN 'student' THEN 'eleve'
                                               ELSE 'personne' END,
                      'officiel', ob.profile_id IS NOT NULL,
                      'compte_officiel', ob.code,
                      'prenom', pb.first_name,
                      'nom', CASE WHEN pb.role = 'teacher' THEN pb.last_name END,
                      'titre', CASE WHEN pb.role = 'teacher' THEN
                                 CASE pb.gender WHEN 'female' THEN 'sayyida' WHEN 'male' THEN 'sayid' END END) END
             END || pg_catalog.jsonb_build_object('est_soi', s.soi_b)),
           'non_lus', coalesce(nl.n, 0),
           'lu_par_autres_le', (
             SELECT pg_catalog.max(l.lu_jusqu_au)
               FROM public.com_lectures l
               JOIN public.profiles r ON r.id = l.profile_id
              WHERE l.fil_id = s.fil_id AND l.profile_id <> p_moi
                AND CASE WHEN s.soi_a
                      THEN coalesce(CASE s.partie_b_nature
                             WHEN 'profil' THEN s.partie_b_id = r.id
                             WHEN 'foyer' THEN r.role::text = 'guardian' AND r.household_id IS NOT NULL
                                               AND s.partie_b_id = r.household_id
                             WHEN 'equipe' THEN r.role::text = 'admin'
                                                OR (r.role::text = 'accountant' AND s.type_objet = 'profilPaiement')
                             ELSE false END, false)
                      ELSE coalesce(CASE s.partie_a_nature
                             WHEN 'profil' THEN s.partie_a_id = r.id
                             WHEN 'foyer' THEN r.role::text = 'guardian' AND r.household_id IS NOT NULL
                                               AND s.partie_a_id = r.household_id
                             WHEN 'equipe' THEN r.role::text = 'admin'
                                                OR (r.role::text = 'accountant' AND s.type_objet = 'profilPaiement')
                             ELSE false END, false)
                    END),
           'nouveau', CASE
             WHEN coalesce(p_role = 'admin' OR (p_role = 'accountant' AND s.type_objet = 'profilPaiement'), false)
                  AND s.cree_le > pg_catalog.now() - pg_catalog.make_interval(days => 7)
             THEN NOT EXISTS (
               SELECT 1 FROM public.com_lectures l
                 JOIN public.profiles r ON r.id = l.profile_id
                WHERE l.fil_id = s.fil_id
                  AND (r.role::text = 'admin' OR (r.role::text = 'accountant' AND s.type_objet = 'profilPaiement')))
             ELSE false END,
           'messages', coalesce(mj.liste, '[]'::jsonb))
    FROM sel s
    LEFT JOIN non_lus nl ON nl.fil_id = s.fil_id
    LEFT JOIN messages_json mj ON mj.fil_id = s.fil_id
    LEFT JOIN public.profiles pa ON pa.id = s.partie_a_id AND s.partie_a_nature NOT IN ('equipe', 'foyer')
    LEFT JOIN private.comptes_officiels oa ON oa.profile_id = pa.id
    LEFT JOIN public.profiles pb ON pb.id = s.partie_b_id AND s.partie_b_nature NOT IN ('equipe', 'foyer')
    LEFT JOIN private.comptes_officiels ob ON ob.profile_id = pb.id;
END;
$lot$;

REVOKE ALL ON FUNCTION private.com_fils_lot(uuid, text, uuid, integer, timestamptz, uuid, boolean) FROM PUBLIC;
REVOKE ALL ON FUNCTION private.com_fils_lot(uuid, text, uuid, integer, timestamptz, uuid, boolean) FROM anon;
REVOKE ALL ON FUNCTION private.com_fils_lot(uuid, text, uuid, integer, timestamptz, uuid, boolean)
  FROM authenticated, service_role;

COMMENT ON FUNCTION private.com_fils_lot(uuid, text, uuid, integer, timestamptz, uuid, boolean) IS
  'H9 (17/12/2026) : les fils de l''appelant (deja verifie par la fonction qui appelle), construits en une requete ; '
  'chaque fil vaut private.com_fil_json(fil, p_moi, p_role, p_foyer). p_limite NULL : tous ; p_dernier_seul : le seul '
  'dernier message de chaque fil (resume). p_moi doit etre auth.uid() (la paire autorisee d''une candidature le lit).';

-- b. La liste entiere (contrat inchange : tous les fils, tous les messages).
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
  -- H9 (17/12/2026) : les fils construits en une requete (private.com_fils_lot), et non plus un appel de
  -- private.com_fil_json par fil. Memes fils, meme ordre, memes objets.
  SELECT coalesce(pg_catalog.jsonb_agg(x.fil ORDER BY x.activite DESC, x.id DESC), '[]'::jsonb)
    INTO v_resultat
    FROM private.com_fils_lot(moi.id, moi.role, moi.foyer, NULL, NULL, NULL, false) x;
  RETURN v_resultat;
END;
$function$;

-- c. La liste par pages, chaque fil avec son seul dernier message.
CREATE OR REPLACE FUNCTION public.com_lister_fils_resume(p_limite integer DEFAULT 50, p_avant_activite timestamp with time zone DEFAULT NULL::timestamp with time zone, p_avant_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  moi record;
  v_resultat jsonb;
BEGIN
  -- PERF-S (29/11/2026) : le resume de la liste des fils, par pages. Memes
  -- droits que public.com_lister_fils : meme appelant (com_appelant_msg),
  -- memes fils (l'appelant est partie), meme objet par fil, meme ordre
  -- (activite la plus recente, puis identifiant). Seule difference :
  -- "messages" ne garde que le dernier message visible. Page suivante :
  -- p_avant_activite et p_avant_id = l'activite (dernier_message_le, sinon
  -- cree_le) et l'identifiant du dernier fil recu.
  -- H9 (17/12/2026) : la page construite en une requete (private.com_fils_lot)
  -- au lieu d'un appel de private.com_fil_json par fil. Memes reponses.
  SELECT * INTO moi FROM private.com_appelant_msg();
  IF moi.id IS NULL THEN
    RAISE EXCEPTION 'COM-BACK-1 non autorise' USING ERRCODE = '42501';
  END IF;
  IF p_limite IS NULL OR p_limite < 1 OR p_limite > 200
     OR (p_avant_activite IS NULL) <> (p_avant_id IS NULL) THEN
    RAISE EXCEPTION 'COM-BACK-1 page invalide' USING ERRCODE = '22023';
  END IF;
  SELECT coalesce(pg_catalog.jsonb_agg(x.fil ORDER BY x.activite DESC, x.id DESC), '[]'::jsonb)
    INTO v_resultat
    FROM private.com_fils_lot(moi.id, moi.role, moi.foyer, p_limite, p_avant_activite, p_avant_id, true) x;
  RETURN v_resultat;
END;
$function$;

-- Apres : proprietaire, SECURITY DEFINER, volatilite, search_path et droits sont ceux de la production du 17/12/2026
-- (CREATE OR REPLACE les conserve ; ceci le prouve) ; l'empreinte F86 de com_lister_fils suit le nouveau corps.
DO $postflight$
DECLARE
  v record;
  p pg_catalog.pg_proc%ROWTYPE;
  v_com text;
  v_md5_def text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('public.com_lister_fils()', true, '{postgres=X/postgres,authenticated=X/postgres}'),
      ('public.com_lister_fils_resume(integer,timestamp with time zone,uuid)', true,
       '{postgres=X/postgres,authenticated=X/postgres}'),
      ('private.com_fils_lot(uuid,text,uuid,integer,timestamp with time zone,uuid,boolean)', false,
       '{postgres=X/postgres}')
    ) AS t(sig, secdef, acl) LOOP
    SELECT * INTO p FROM pg_catalog.pg_proc x WHERE x.oid = pg_catalog.to_regprocedure(v.sig);
    IF p.oid IS NULL OR (v.sig LIKE 'public.%' AND pg_catalog.strpos(p.prosrc, 'private.com_fils_lot(') = 0) THEN
      RAISE EXCEPTION 'H9 : nouveau corps absent : %', v.sig;
    END IF;
    IF p.proowner IS DISTINCT FROM 'postgres'::regrole
       OR p.prosecdef IS DISTINCT FROM v.secdef
       OR p.provolatile IS DISTINCT FROM 's'
       OR p.proconfig IS DISTINCT FROM ARRAY['search_path=""']::text[]
       OR p.proacl::text IS DISTINCT FROM v.acl
       OR pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'H9 : attributs ou droits modifies : % (%, %, %, %)', v.sig, p.prosecdef, p.provolatile,
        p.proconfig, p.proacl;
    END IF;
  END LOOP;
  -- L'empreinte F86 (md5_functiondef du commentaire) suit le nouveau corps.
  v_com := pg_catalog.obj_description('public.com_lister_fils()'::regprocedure, 'pg_proc');
  v_md5_def := pg_catalog.md5(pg_catalog.pg_get_functiondef('public.com_lister_fils()'::regprocedure));
  IF pg_catalog.strpos(coalesce(v_com, ''), 'md5_functiondef=' || v_md5_def) = 0 THEN
    IF v_com IS NULL OR pg_catalog.strpos(v_com, 'md5_functiondef=bc1e500a4b15e9f2b4b8f761446dd581') = 0 THEN
      RAISE EXCEPTION 'H9 : empreinte F86 absente ou perimee : public.com_lister_fils()';
    END IF;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION public.com_lister_fils() IS %L',
      pg_catalog.replace(v_com, 'md5_functiondef=bc1e500a4b15e9f2b4b8f761446dd581',
                         'md5_functiondef=' || v_md5_def));
  END IF;
END
$postflight$;
