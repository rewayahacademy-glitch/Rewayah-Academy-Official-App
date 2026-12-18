-- H19-D AVIS VERITE (18/12/2026) : les avis et les courriels de la direction disent la verite et ouvrent la page de
-- l'objet, cote serveur. Releve : docs/current/HARMONISATION-2026-12-17/H19-PARCOURS-DIRECTION.md (branche
-- claude/h19-direction), points S1-3, S2-2, S2-3, S2-4, S2-14. Carte et preuves :
-- docs/current/HARMONISATION-2026-12-17/H19D-AVIS.md.
--
-- ===========================================================================
-- A LIRE AVANT D'INSTALLER (pilote) :
--   Aucune suppression de ligne ni vidage. Une seule reecriture de CHECK (seule exception admise ; le mot interdit
--   y figure une fois, section 1) : public.notifications_destination_check admet deux pages de plus,
--   '/tuteur/compte/paiements' (les paiements du foyer, PaiementsComptePage) et '/eleve/finances/mouvements' (les
--   mouvements de l'eleve adulte, MesMouvementsPage), deux pages deja routees dans l'application.
--   Aucune ligne existante n'est modifiee ; aucune donnee de personne n'est ecrite par l'installation.
--   Une fonction privee nouvelle (aucun droit hors postgres). Sept fonctions existantes retouchees en place
--   (remplacement d'ancres dans leur definition installee, comme 20261219100000) ; le preflight verifie
--   l'empreinte md5(pg_get_functiondef) de chacune, celle du rejeu sur Postgres nu de main (475ab3ff77) ; le
--   pilote la relit en production avant d'installer (requete dans H19D-AVIS.md, section 6). Le commentaire de
--   public.affecter_enseignant_classe_c11bis porte l'empreinte de sa definition (F86) : il est remis a jour (6 bis).
-- ===========================================================================
--
-- Ce qui change, et rien d'autre :
--   S1-3. « Accepter et placer » (public.accepter_et_placer) accepte d'abord la demande (public.accepter_admission,
--     qui met en file le courriel « admission_acceptee » : « Choisissez un horaire ; nous vous prevenons des que votre
--     classe est prete »), puis place les eleves. Quand au moins un eleve est place, le meme courriel, encore en
--     attente dans la meme transaction, recoit ce qui vient d'etre fait (private.h19d_admission_placee) : pour chaque
--     eleve place, son prenom (ou « vous » pour le titulaire), le nom de sa classe, si elle a son enseignant et sa
--     premiere seance a l'heure du foyer ; les eleves qui restent a placer ; la page a ouvrir. Le modele
--     (supabase/functions/_shared/courriel, cinq langues) dit alors la classe au lieu de « Choisissez un horaire ».
--     Un seul courriel part, comme avant ; la cloche dit deja la classe (« eleve_inscrit », declencheur des membres).
--     Une acceptation sans placement ne change pas.
--   S2-2. Les avis de remboursement de la direction (demande, echec, remboursement fait, litiges) ouvrent l'onglet
--     Paiements de la Finance (/admin/finance/paiements), ou se font les remboursements, et non plus /admin/finance,
--     que l'application renvoie a « Politiques commerciales » tant que la vue globale est fermee.
--     private.push1_depuis_remboursement, public.remboursement_echec_stripe, private.fac_notifier_remboursement.
--   S2-3. La famille dont le remboursement est fait (ou dont un litige s'ouvre ou se clot) ouvre ses paiements, ou la
--     ligne du paiement dit ou en est le remboursement (H1-SUITE), et non plus la recharge (la page qui sert a payer) :
--     le tuteur, /tuteur/compte/paiements ; l'eleve adulte, /eleve/finances/mouvements. Le paiement echoue, qui passe
--     par la meme fonction, garde la recharge (le geste attendu est de payer de nouveau).
--     private.fac_notifier_remboursement.
--   S2-4. « Nouvelle demande d'inscription » (admission_recue) ouvre le dossier de la demande
--     (/admin/inscriptions/<reference>, deja admis par la contrainte et par l'application), et non plus toutes les
--     arrivees. private.push1_depuis_candidature.
--   S2-14. « Enseignant affecte » et « classe validee » ouvrent la meme page pour tous les tuteurs du foyer : celle
--     que pose deja le declencheur des classes (private.notifier_classe) aux autres tuteurs, la classe quand elle a
--     son enseignant, l'accueil sinon ; l'eleve adulte, son accueil. Avant : « Mes demandes » pour le tuteur
--     principal, la classe pour les autres. public.affecter_enseignant_classe_c11bis,
--     public.creer_classe_depuis_demandes.
-- Hors de ce fichier : S2-7 (le lien des courriels de la direction sur un candidat ouvre le dossier) est dans
-- supabase/functions/_shared/courriel/outils.ts ; S1-1, S1-2 (avis d'un collaborateur) sont cote application (H19-E) ;
-- S2-5, S2-6 et la demande de suppression d'un compte attendent une page de l'objet que l'application n'a pas.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v record;
  v_def text;
BEGIN
  IF pg_catalog.to_regclass('public.notifications') IS NULL
     OR pg_catalog.to_regclass('public.courriels_sortants') IS NULL
     OR pg_catalog.to_regclass('public.candidature_apprenants') IS NULL THEN
    RAISE EXCEPTION 'H19-D : tables des notifications, des courriels ou des demandes absentes';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                    AND c.conname = 'notifications_destination_check') THEN
    RAISE EXCEPTION 'H19-D : notifications_destination_check absente';
  END IF;
  -- La cle du courriel d'acceptation, que private.h19d_admission_placee relit : celle de public.accepter_admission.
  v_def := pg_catalog.pg_get_functiondef('public.accepter_admission(uuid,integer,text)'::pg_catalog.regprocedure);
  IF pg_catalog.strpos(v_def, '''admission_acceptee:'' || v_c.id::text || '':'' || p_cle_idempotence') = 0 THEN
    RAISE EXCEPTION 'H19-D : la cle du courriel admission_acceptee a change dans accepter_admission, relire';
  END IF;
  -- Chaque fonction retouchee est celle du rejeu sur Postgres nu (main 475ab3ff77), ou porte deja la marque H19-D
  -- (rejeu de ce fichier).
  FOR v IN SELECT * FROM (VALUES
      ('public.accepter_et_placer(uuid,integer,jsonb,text,uuid)', '9b19bf59101f553bf9266f69b2cce00a'),
      ('private.push1_depuis_remboursement()', '9c399382ccab7aaff7ed37dc5da59504'),
      ('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
       'ebe8ac9633b4e8ce10b2a629b6d5c22c'),
      ('private.fac_notifier_remboursement(uuid,text,jsonb)', '611cbc99e87a1670cc8a5b12ed8d5247'),
      ('private.push1_depuis_candidature()', '48625702581e1ea61bd441abb966f9a2'),
      ('public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)', '6ddf6eebf73e7a32e3ced57402c181e8'),
      ('public.affecter_enseignant_classe_c11bis(uuid,uuid)', 'bddac5086a00fc6eac52e19d1003fcd5')) AS t(f, m)
  LOOP
    IF pg_catalog.to_regprocedure(v.f) IS NULL THEN
      RAISE EXCEPTION 'H19-D : % absente', v.f;
    END IF;
    v_def := pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v.f));
    IF pg_catalog.md5(v_def) <> v.m AND pg_catalog.strpos(v_def, 'H19-D') = 0 THEN
      RAISE EXCEPTION 'H19-D : % a change (md5 %), relire avant de remplacer', v.f, pg_catalog.md5(v_def);
    END IF;
  END LOOP;
END;
$preflight$;

-- Outil de la migration (detruit avec la session), celui de 20261219100000 avec un nombre attendu : remplace une ancre
-- dans la definition installee, quand elle y figure exactement p_attendu fois ; rien si le texte neuf y est deja.
CREATE OR REPLACE FUNCTION pg_temp.h19d_remplacer(p_fonction regprocedure, p_ancre text, p_neuf text,
                                                  p_attendu integer DEFAULT 1)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> p_attendu THEN
    RAISE EXCEPTION 'H19-D : ancre trouvee % fois dans % (% attendue) : %',
      v_n, p_fonction, p_attendu, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
END;
$$;

-- ---------------------------------------------------------------------------
-- 1. Deux pages de plus pour les avis : les paiements de la famille (reecriture du CHECK, seule exception admise)
-- ---------------------------------------------------------------------------
DO $destinations$
DECLARE
  v_dest text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                   WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                     AND c.conname = 'notifications_destination_check');
BEGIN
  IF v_dest !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'H19-D : forme inattendue de notifications_destination_check';
  END IF;
  IF pg_catalog.strpos(v_dest, '''/tuteur/compte/paiements''') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_destination_check, '
      'ADD CONSTRAINT notifications_destination_check CHECK (%s OR (destination = ANY (ARRAY[%L, %L]))) NOT VALID',
      pg_catalog.substr(v_dest, 7), '/tuteur/compte/paiements', '/eleve/finances/mouvements');
  END IF;
END
$destinations$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_destination_check;

-- ---------------------------------------------------------------------------
-- 2. S1-3 : le courriel d'acceptation dit les classes quand des eleves sont places dans le meme geste
-- ---------------------------------------------------------------------------
-- p_lignes : les lignes de placement de public.accepter_et_placer ({rang, apprenant, eleve, classe, ok, code}).
-- Complete la ligne « admission_acceptee » de ce geste (sa cle : celle de public.accepter_admission), si elle attend
-- encore d'etre envoyee ; rend le nombre de lignes completees (0 ou 1). Ce qui est ajoute aux donnees du courriel :
--   places       : pour chaque eleve place, dans l'ordre du geste : prenom (absent pour le titulaire), soi, classe
--                  (son nom), enseignant (la classe a son enseignant), prochaine_local et fuseau (sa premiere seance
--                  prevue, a l'heure du foyer, sinon de la classe ; seulement si la classe a son enseignant) ;
--   classes      : le nombre de classes differentes ;
--   a_placer     : les prenoms des eleves de la demande qui n'ont encore aucune classe (absent s'il n'y en a pas) ;
--   a_placer_soi : le titulaire apprend aussi et n'a encore aucune classe ;
--   destination  : la page a ouvrir quand tout le monde est place (la classe s'il n'y en a qu'une, avec son
--                  enseignant, pour un tuteur ; sinon l'accueil) ; absente s'il reste quelqu'un a placer (le bouton
--                  garde « Choisir un horaire »).
-- Une erreur ici n'arrete jamais le geste : le courriel garde son texte d'avant (avertissement dans le journal).
CREATE OR REPLACE FUNCTION private.h19d_admission_placee(p_demande uuid, p_cle text, p_lignes jsonb)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_c public.candidatures;
  v_role text;
  v_fuseau text;
  v_places jsonb;
  v_classes uuid[];
  v_avec_soi boolean;
  v_a_placer jsonb;
  v_a_placer_soi boolean;
  v_dest text;
  v_n integer := 0;
BEGIN
  BEGIN
    SELECT c.* INTO v_c FROM public.candidatures c WHERE c.id = p_demande;
    IF NOT FOUND OR v_c.profile_id IS NULL OR p_cle IS NULL THEN
      RETURN 0;
    END IF;
    SELECT p.role::text, h.timezone INTO v_role, v_fuseau
      FROM public.profiles p
      LEFT JOIN public.households h ON h.id = p.household_id
     WHERE p.id = v_c.profile_id;

    WITH l AS (
      SELECT (x ->> 'eleve')::uuid AS eleve, (x ->> 'classe')::uuid AS classe,
             (x ->> 'apprenant')::uuid AS apprenant, (x ->> 'rang')::integer AS rang
        FROM pg_catalog.jsonb_array_elements(coalesce(p_lignes, '[]'::jsonb)) AS x
       WHERE pg_catalog.jsonb_typeof(x) = 'object' AND x ->> 'ok' = 'true' AND x ->> 'eleve' IS NOT NULL
    ), r AS (
      SELECT l.rang, l.classe,
             (l.eleve = v_c.profile_id OR coalesce(a.est_titulaire, false)) AS soi,
             coalesce(nullif(pg_catalog.btrim(pe.first_name), ''), nullif(pg_catalog.btrim(a.prenom), '')) AS prenom,
             nullif(pg_catalog.btrim(g.libelle), '') AS libelle,
             g.teacher_id IS NOT NULL AS enseignant,
             coalesce(v_fuseau, g.timezone_iana, 'UTC') AS fuseau,
             CASE WHEN g.teacher_id IS NULL THEN NULL ELSE (
               SELECT pg_catalog.min(s.started_at) FROM public.sessions s
                WHERE s.groupe_id = l.classe AND s.deleted_at IS NULL AND s.status = 'planned'
                  AND s.started_at > pg_catalog.now()) END AS prochaine
        FROM l
        JOIN public.groupes g ON g.id = l.classe
        LEFT JOIN public.profiles pe ON pe.id = l.eleve
        LEFT JOIN public.candidature_apprenants a ON a.id = l.apprenant
    )
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
             'prenom', CASE WHEN r.soi THEN NULL ELSE r.prenom END,
             'soi', r.soi,
             'classe', r.libelle,
             'enseignant', r.enseignant,
             'prochaine_local', CASE WHEN r.prochaine IS NULL THEN NULL
                                     ELSE pg_catalog.to_char(r.prochaine AT TIME ZONE r.fuseau,
                                                             'YYYY-MM-DD"T"HH24:MI:SS') END,
             'fuseau', CASE WHEN r.prochaine IS NULL THEN NULL ELSE r.fuseau END)) ORDER BY r.rang),
           pg_catalog.array_agg(DISTINCT r.classe),
           coalesce(pg_catalog.bool_or(r.soi), false)
      INTO v_places, v_classes, v_avec_soi
      FROM r;
    IF v_places IS NULL THEN
      RETURN 0;
    END IF;

    -- Ceux de la demande qui n'ont encore aucune classe : ils choisissent un horaire, comme avant.
    SELECT pg_catalog.jsonb_agg(pg_catalog.btrim(a.prenom) ORDER BY a.rang)
             FILTER (WHERE NOT (a.est_titulaire OR coalesce(a.profil_eleve_id = v_c.profile_id, false))
                       AND pg_catalog.btrim(a.prenom) <> ''),
           coalesce(pg_catalog.bool_or(a.est_titulaire OR coalesce(a.profil_eleve_id = v_c.profile_id, false)), false)
      INTO v_a_placer, v_a_placer_soi
      FROM public.candidature_apprenants a
     WHERE a.candidature_id = p_demande AND a.retire_le IS NULL
       AND (a.profil_eleve_id IS NULL
            OR NOT EXISTS (SELECT 1 FROM public.groupe_membres gm
                            WHERE gm.student_id = a.profil_eleve_id AND gm.left_at IS NULL));

    -- La page a ouvrir, la meme regle que private.notifier_classe : l'eleve adulte, son accueil ; un tuteur, la classe
    -- quand elle a son enseignant (une classe sans enseignant n'a pas encore de page pour la famille), sinon l'accueil.
    IF v_a_placer IS NULL AND NOT v_a_placer_soi THEN
      v_dest := CASE
        WHEN v_role = 'student' THEN '/eleve'
        WHEN pg_catalog.cardinality(v_classes) = 1 AND NOT v_avec_soi
             AND EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = v_classes[1] AND g.teacher_id IS NOT NULL)
          THEN '/tuteur/classes/' || v_classes[1]::text
        ELSE '/tuteur'
      END;
    END IF;

    UPDATE public.courriels_sortants s
       SET donnees = s.donnees || pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
             'places', v_places,
             'classes', pg_catalog.cardinality(v_classes),
             'a_placer', v_a_placer,
             'a_placer_soi', v_a_placer_soi,
             'destination', v_dest))
     WHERE s.cle_idempotence = 'admission_acceptee:' || p_demande::text || ':' || p_cle
       AND s.modele = 'admission_acceptee'
       AND s.statut = 'en_attente';
    GET DIAGNOSTICS v_n = ROW_COUNT;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'H19-D : courriel d''acceptation laisse tel quel (%) : %', SQLSTATE, pg_catalog.left(SQLERRM, 200);
    RETURN 0;
  END;
  RETURN v_n;
END;
$$;

COMMENT ON FUNCTION private.h19d_admission_placee(uuid, text, jsonb) IS
  'H19-D (S1-3) : apres « Accepter et placer », le courriel admission_acceptee de ce geste, encore en attente, recoit les classes des eleves places ; le modele dit la classe au lieu de « Choisissez un horaire ».';

ALTER FUNCTION private.h19d_admission_placee(uuid, text, jsonb) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h19d_admission_placee(uuid, text, jsonb)
  FROM PUBLIC, anon, authenticated, service_role;

SELECT pg_temp.h19d_remplacer('public.accepter_et_placer(uuid,integer,jsonb,text,uuid)'::regprocedure,
$a$  RETURN private.ge_conclure('accepter_et_placer', p_cle, v_o,$a$,
$n$  -- H19-D (S1-3) : des eleves places dans ce geste, le courriel d'acceptation (encore en attente) dit leurs classes.
  IF v_places > 0 THEN
    PERFORM private.h19d_admission_placee(p_demande, p_cle::text, v_lignes);
  END IF;
  RETURN private.ge_conclure('accepter_et_placer', p_cle, v_o,$n$);

-- ---------------------------------------------------------------------------
-- 3. S2-2 : les avis de remboursement de la direction ouvrent l'onglet Paiements de la Finance
-- ---------------------------------------------------------------------------
SELECT pg_temp.h19d_remplacer('private.push1_depuis_remboursement()'::regprocedure,
  $a$'/admin/finance', '/comptable/tresorerie/paiements-familles'$a$,
  $n$'/admin/finance/paiements' /* H19-D */, '/comptable/tresorerie/paiements-familles'$n$, 2);

SELECT pg_temp.h19d_remplacer(
  'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)'::regprocedure,
  $a$'/admin/finance', '/comptable/tresorerie/paiements-familles'$a$,
  $n$'/admin/finance/paiements' /* H19-D */, '/comptable/tresorerie/paiements-familles'$n$);

SELECT pg_temp.h19d_remplacer('private.fac_notifier_remboursement(uuid,text,jsonb)'::regprocedure,
  $a$'/admin/finance'$a$,
  $n$'/admin/finance/paiements' /* H19-D */$n$);

-- ---------------------------------------------------------------------------
-- 4. S2-3 : la famille remboursee ouvre ses paiements, pas la recharge
-- ---------------------------------------------------------------------------
-- private.fac_notifier_remboursement sert aussi au paiement echoue (private.push1_depuis_commande) : la, le geste
-- attendu est de payer de nouveau (« Recharger ») ; la recharge reste sa page. Remboursement fait, litige ouvert ou
-- clos : les paiements du tuteur, les mouvements de l'eleve adulte.
SELECT pg_temp.h19d_remplacer('private.fac_notifier_remboursement(uuid,text,jsonb)'::regprocedure,
  $a$'/tuteur/foyer/recharge'$a$,
  $n$CASE WHEN p_evenement = 'paiement_echoue' THEN '/tuteur/foyer/recharge'
              WHEN (SELECT r.role::text FROM public.profiles r WHERE r.id = d.destinataire) = 'student'
              THEN '/eleve/finances/mouvements' ELSE '/tuteur/compte/paiements' END /* H19-D */$n$);

-- ---------------------------------------------------------------------------
-- 5. S2-4 : « nouvelle demande d'inscription » ouvre le dossier de la demande
-- ---------------------------------------------------------------------------
SELECT pg_temp.h19d_remplacer('private.push1_depuis_candidature()'::regprocedure,
  $a$'/admin/personnes/demandes', NULL, v.id::text);$a$,
  $n$CASE WHEN v.reference ~ '^[A-Za-z0-9_-]{1,64}$' THEN '/admin/inscriptions/' || v.reference
               ELSE '/admin/personnes/demandes' END /* H19-D */, NULL, v.id::text);$n$);

-- ---------------------------------------------------------------------------
-- 6. S2-14 : la meme nouvelle de classe ouvre la meme page pour tous les tuteurs du foyer
-- ---------------------------------------------------------------------------
-- « Enseignant affecte » au tuteur principal : la classe (elle a son enseignant), comme le declencheur des classes
-- pour les autres tuteurs ; l'eleve adulte titulaire, son accueil.
SELECT pg_temp.h19d_remplacer('public.affecter_enseignant_classe_c11bis(uuid,uuid)'::regprocedure,
  $a$'/tuteur/demandes'$a$,
  $n$CASE WHEN (SELECT r.role::text FROM public.profiles r WHERE r.id = h.primary_guardian_id) = 'student'
              THEN '/eleve' ELSE '/tuteur/classes/' || p_groupe_id::text END /* H19-D */$n$);

-- « Classe validee » au titulaire : la classe si elle a deja son enseignant, l'accueil sinon (la regle de
-- private.notifier_classe pour l'avis « classe creee » des autres tuteurs) ; l'eleve adulte titulaire, son accueil.
SELECT pg_temp.h19d_remplacer('public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)'::regprocedure,
  $a$'/tuteur/demandes'$a$,
  $n$CASE WHEN (SELECT r.role::text FROM public.profiles r WHERE r.id = h.primary_guardian_id) = 'student'
              THEN '/eleve'
              WHEN EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = v_classe AND g.teacher_id IS NOT NULL)
              THEN '/tuteur/classes/' || v_classe::text
              ELSE '/tuteur' END /* H19-D */$n$);

-- ---------------------------------------------------------------------------
-- 6 bis. Les empreintes : une fonction dont le commentaire porte « md5_functiondef=… » (relu par les scenarios, F86 ;
-- ici affecter_enseignant_classe_c11bis) recoit l'empreinte de sa nouvelle definition, comme RESTES-CL et H9-BIS.
-- ---------------------------------------------------------------------------
DO $empreintes$
DECLARE
  v_f pg_catalog.regprocedure;
  v_com text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'public.accepter_et_placer(uuid,integer,jsonb,text,uuid)', 'private.push1_depuis_remboursement()',
      'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
      'private.fac_notifier_remboursement(uuid,text,jsonb)', 'private.push1_depuis_candidature()',
      'public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)',
      'public.affecter_enseignant_classe_c11bis(uuid,uuid)']::pg_catalog.regprocedure[] LOOP
    v_com := pg_catalog.obj_description(v_f, 'pg_proc');
    IF v_com IS NOT NULL AND pg_catalog.strpos(v_com, 'md5_functiondef=') > 0 THEN
      v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9a-f]{32}',
                                         'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f)));
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f, v_com);
    END IF;
  END LOOP;
END
$empreintes$;

-- ---------------------------------------------------------------------------
-- 7. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
  v_def text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'public.accepter_et_placer(uuid,integer,jsonb,text,uuid)', 'private.push1_depuis_remboursement()',
      'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
      'private.fac_notifier_remboursement(uuid,text,jsonb)', 'private.push1_depuis_candidature()',
      'public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)',
      'public.affecter_enseignant_classe_c11bis(uuid,uuid)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v_f)), 'H19-D') = 0 THEN
      RAISE EXCEPTION 'H19-D postflight : % sans la marque H19-D', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.strpos(coalesce(pg_catalog.obj_description(
       'public.affecter_enseignant_classe_c11bis(uuid,uuid)'::pg_catalog.regprocedure, 'pg_proc'), ''),
       'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(
         'public.affecter_enseignant_classe_c11bis(uuid,uuid)'::pg_catalog.regprocedure)) || ';') = 0 THEN
    RAISE EXCEPTION 'H19-D postflight : empreinte de affecter_enseignant_classe_c11bis pas a jour';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.accepter_et_placer(uuid,integer,jsonb,text,uuid)'::pg_catalog.regprocedure),
       'private.h19d_admission_placee(p_demande, p_cle::text, v_lignes)') = 0 THEN
    RAISE EXCEPTION 'H19-D postflight : accepter_et_placer ne complete pas le courriel';
  END IF;
  -- Plus aucun avis de remboursement vers /admin/finance seul ; la famille remboursee ne va plus a la recharge (le
  -- paiement echoue, seul, y mene encore).
  FOREACH v_f IN ARRAY ARRAY[
      'private.push1_depuis_remboursement()',
      'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
      'private.fac_notifier_remboursement(uuid,text,jsonb)'] LOOP
    v_def := pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v_f));
    IF pg_catalog.strpos(v_def, '''/admin/finance''') > 0 THEN
      RAISE EXCEPTION 'H19-D postflight : % vise encore /admin/finance', v_f;
    END IF;
  END LOOP;
  v_def := pg_catalog.pg_get_functiondef('private.fac_notifier_remboursement(uuid,text,jsonb)'::pg_catalog.regprocedure);
  IF pg_catalog.strpos(v_def, 'CASE WHEN p_evenement = ''paiement_echoue'' THEN ''/tuteur/foyer/recharge''') = 0
     OR pg_catalog.strpos(v_def, '''/tuteur/compte/paiements''') = 0
     OR (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, '''/tuteur/foyer/recharge''', '')))
          / pg_catalog.length('''/tuteur/foyer/recharge''') <> 1 THEN
    RAISE EXCEPTION 'H19-D postflight : fac_notifier_remboursement, pages de la famille inattendues';
  END IF;
  FOREACH v_f IN ARRAY ARRAY[
      'public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)',
      'public.affecter_enseignant_classe_c11bis(uuid,uuid)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v_f)), '''/tuteur/demandes''') > 0 THEN
      RAISE EXCEPTION 'H19-D postflight : % vise encore « Mes demandes »', v_f;
    END IF;
  END LOOP;
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_destination_check';
  IF v_def IS NULL OR pg_catalog.strpos(v_def, '/tuteur/compte/paiements') = 0
     OR pg_catalog.strpos(v_def, '/eleve/finances/mouvements') = 0
     OR pg_catalog.strpos(v_def, '/admin/finance/paie') = 0 OR pg_catalog.strpos(v_def, '/attente') = 0
     OR pg_catalog.strpos(v_def, '^/admin/inscriptions/[A-Za-z0-9_-]{1,64}$') = 0 THEN
    RAISE EXCEPTION 'H19-D postflight : notifications_destination_check incomplete';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'public.notifications'::pg_catalog.regclass)
     OR NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
              WHERE c.oid = 'public.courriels_sortants'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'H19-D postflight : RLS inactive sur notifications ou courriels_sortants';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'private.h19d_admission_placee(uuid,text,jsonb)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.h19d_admission_placee(uuid,text,jsonb)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', 'private.h19d_admission_placee(uuid,text,jsonb)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H19-D postflight : private.h19d_admission_placee executable hors postgres';
  END IF;
  -- Les gestes publics gardent leurs droits : anon jamais.
  FOREACH v_f IN ARRAY ARRAY[
      'public.accepter_et_placer(uuid,integer,jsonb,text,uuid)',
      'public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)',
      'public.affecter_enseignant_classe_c11bis(uuid,uuid)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H19-D postflight : droits de % changes', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('anon',
       'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated',
       'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H19-D postflight : droits de remboursement_echec_stripe changes';
  END IF;
END;
$postflight$;
