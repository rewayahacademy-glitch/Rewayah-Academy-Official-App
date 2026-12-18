-- H10-BIS (harmonisation du 17/12/2026 ; directeur, 18/12/2026 : « Pour mon tableau de bord tu le simplifies car il
-- affiche des doublons (une donnee mais de deux manieres differentes j'ai l'impression) »). Le cote serveur de H10
-- (#1000, ecran seul). Cahier : docs/current/HARMONISATION-2026-12-17/H10-TABLEAU.md, paragraphe 7.
--
-- MESURE (production, lecture seule, 18/12/2026, nombres agreges, aucune donnee de personne) :
--   la file public.dossiers_en_attente(), lue par la case « Dossiers a valider », rend 404 lignes, toutes des comptes
--   enseignants qui portent une candidature :
--     388 candidats sans aucune piece, en « Entretien a planifier » : la tuile du parcours les compte deja ;
--       6 pieces de candidatures en cours : « Piece d'identite a valider » (attentes_recrutement) les compte deja ;
--      10 pieces de candidatures refusees ou retirees : plus rien a decider.
--   Ce que le parcours des candidats ne compte pas deja : 0. Un seul compte enseignant n'a aucune candidature (sa
--   piece est approuvee depuis octobre) ; toutes les pieces jamais deposees l'ont ete par des candidats, sauf deux.
--
-- DECISION DU PILOTE (registre, ligne H10) : la case « Dossiers a valider » ne compte que ce que le parcours des
-- candidats ne compte pas deja : ni les candidats sans piece, ni leurs pieces d'identite, ni les candidatures closes.
-- Regle ecrite ici, une seule fois (private.h10bis_pieces_hors_parcours) : une piece en attente, visible du lecteur
-- (meme regle de genre que read_kyc_documents), deposee par un compte enseignant qui n'a aucune candidature. Une
-- candidature en cours a son dossier dans Candidatures (la piece s'y decide) ; une candidature close n'a plus rien a
-- decider.
--
-- CE QUI EST CREE (additif, aucun objet existant n'est retouche) :
--   private.h10bis_pieces_hors_parcours(boolean, gender) : la regle, lue par les deux fonctions suivantes ;
--   public.dossiers_a_valider() : la file de la case et de la page « Dossiers a valider », memes colonnes que
--     dossiers_en_attente() ; une ligne par piece (la page en fait une par personne) ;
--   public.indicateurs_direction() : les compteurs de la grille du tableau de bord encore lus : les dossiers a valider
--     (meme regle, une personne comptee une fois), et les trois compteurs d'indicateurs_admin() recopies mot pour mot
--     (cahiers manquants, incidents des 24 heures, acces echus).
--
-- POURQUOI DES FONCTIONS NEUVES, ET PAS UNE RETOUCHE DE dossiers_en_attente() ET D'indicateurs_admin() :
--   1. La revue d'une piece sur le dossier d'un candidat (PieceSurPlace puis RevueDossier : visionneuse, trois
--      verifications, Valider ou Refuser) retrouve la piece dans la file dossiers_en_attente(). Retirer les candidats
--      de cette file enleverait cette revue a la fiche du candidat. dossiers_en_attente() reste donc la source de la
--      revue d'une piece ; depuis H10-BIS, elle ne compte plus rien sur le tableau de bord.
--   2. L'ordre du rejeu : cette migration passe avant 20261218900000 (H9-BIS), qui reecrit ces deux fonctions et refuse
--      tout autre corps. Une retouche ici serait ecrasee par H9-BIS sur une base neuve (CI), et pas en production.
--   3. Retirer les deux colonnes d'avant les classes d'indicateurs_admin() (demandes_en_attente : matching_requests ;
--      foyers_sans_enseignant : affectations individuelles) demande d'effacer la fonction, interdit ici.
--      L'application ne lit plus indicateurs_admin() (elle lit indicateurs_direction(), et se replie sur l'ancienne
--      tant que celle-ci n'est pas installee) : ses six colonnes ne sont plus affichees nulle part. La retirer est une
--      decision du directeur.
--
-- MOTS D'EFFACEMENT : aucun ordre d'effacement de donnees ni d'objet. Aucune donnee ecrite. Sans BEGIN ni COMMIT de
-- premier niveau. Rejouable : CREATE OR REPLACE, droits poses a l'identique, le controle d'avant accepte ce corps.

DO $preflight$
DECLARE
  v record;
  v_src text;
  v_md5 text;
BEGIN
  -- 1. Les noms neufs sont libres, ou portent deja ce corps (rejeu).
  FOR v IN SELECT * FROM (VALUES
      ('private.h10bis_pieces_hors_parcours(boolean,public.gender)'),
      ('public.dossiers_a_valider()'),
      ('public.indicateurs_direction()')
    ) AS t(sig) LOOP
    SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.sig);
    IF v_src IS NOT NULL AND pg_catalog.strpos(v_src, 'H10-BIS') = 0 THEN
      RAISE EXCEPTION 'H10-BIS : % existe deja avec un autre corps', v.sig;
    END IF;
  END LOOP;

  -- 2. Les fonctions dont la regle ou les compteurs sont recopies, dans l'etat lu (md5 de prosrc) : la production du
  --    18/12/2026, ou, sur une base neuve, l'etat d'avant H9-BIS (memes compteurs recopies, meme regle de genre).
  --    Un autre corps : la recopie ne serait plus fidele, on s'arrete.
  FOR v IN SELECT * FROM (VALUES
      ('public.indicateurs_admin()', '5371317164e8a3a49e5e8de7592efaa7', '9cc044ebb22fd42a7169ce6b43a80eb7'),
      ('public.read_kyc_documents()', '3cb899d0effdce4ff10256db9b5e576c', '3cb899d0effdce4ff10256db9b5e576c')
    ) AS t(sig, production, base_neuve) LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v.sig);
    IF v_md5 IS NULL THEN
      RAISE EXCEPTION 'H10-BIS : fonction absente : %', v.sig;
    END IF;
    IF v_md5 NOT IN (v.production, v.base_neuve) THEN
      RAISE EXCEPTION 'H10-BIS : corps inattendu de % (md5 de prosrc %) : la recopie ne serait plus fidele', v.sig, v_md5;
    END IF;
  END LOOP;

  -- 3. Ce que les nouvelles fonctions lisent existe.
  IF pg_catalog.to_regprocedure('public.dossiers_en_attente()') IS NULL
     OR pg_catalog.to_regprocedure('public.kyc_super_admin_exception_active()') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_familles_etats(date)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_jour()') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_acces_echu(uuid)') IS NULL
     OR pg_catalog.to_regclass('private.comptes_officiels') IS NULL
     OR pg_catalog.to_regclass('public.candidatures') IS NULL
     OR pg_catalog.to_regclass('public.kyc_documents') IS NULL THEN
    RAISE EXCEPTION 'H10-BIS : une dependance manque';
  END IF;
END
$preflight$;

-- La regle, une seule fois : les pieces d'identite en attente, visibles du lecteur, de comptes enseignants sans aucune
-- candidature. Le lecteur est passe par l'appelant (lu une fois par appel, apres sa garde).
CREATE OR REPLACE FUNCTION private.h10bis_pieces_hors_parcours(p_super boolean, p_genre public.gender)
 RETURNS TABLE(document_id uuid, profile_id uuid)
 LANGUAGE sql
 STABLE
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- H10-BIS : ce que le parcours des candidats ne compte pas deja. Un compte qui porte une candidature, en cours (son
  -- dossier dans Candidatures, ou « Piece d'identite a valider » la compte) ou close (rien a decider), n'y est pas.
  -- La visibilite est celle de public.read_kyc_documents() : l'exception du super-administrateur, sinon le genre du
  -- lecteur ; un lecteur sans genre ne voit rien.
  SELECT k.id, k.profile_id
    FROM public.kyc_documents k
    JOIN public.profiles p ON p.id = k.profile_id AND p.deleted_at IS NULL AND p.role = 'teacher'
   WHERE k.status = 'pending'
     AND k.deleted_at IS NULL
     AND (p_super OR k.gender = p_genre)
     AND NOT EXISTS (SELECT 1 FROM public.candidatures c WHERE c.profile_id = k.profile_id);
$function$;

-- La file de la case et de la page « Dossiers a valider ».
CREATE OR REPLACE FUNCTION public.dossiers_a_valider()
 RETURNS TABLE(profile_id uuid, immutable_id text, first_name text, last_name text, role public.app_role, account_status public.account_status, inscrit_le timestamp with time zone, document_id uuid, doc_type text, document_gender public.gender, object_key text, depose_le timestamp with time zone, etat_piece text)
 LANGUAGE plpgsql
 VOLATILE
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_super boolean;
  v_genre public.gender;
BEGIN
  -- H10-BIS : la garde de public.dossiers_en_attente(), au mot pres.
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'validation des dossiers reservee a l''administration';
  END IF;

  -- Rien en attente hors du parcours, pour aucun lecteur : aucune piece n'est lue, aucune ligne de journal n'est ecrite.
  IF NOT EXISTS (SELECT 1 FROM private.h10bis_pieces_hors_parcours(true, NULL::public.gender)) THEN
    RETURN;
  END IF;

  v_super := public.kyc_super_admin_exception_active();
  v_genre := (SELECT r.gender FROM public.profiles r WHERE r.id = auth.uid() AND r.deleted_at IS NULL);

  -- Le refus de read_kyc_documents() (et donc de dossiers_en_attente()), dit ici sans attendre que le plan l'appelle.
  IF NOT v_super AND v_genre IS NULL THEN
    RAISE EXCEPTION 'genre du lecteur inconnu : renseignez-le avant de consulter un dossier' USING ERRCODE = '42501';
  END IF;

  -- Rien de visible pour ce lecteur : aucune piece n'est lue, aucune ligne de journal n'est ecrite.
  IF NOT EXISTS (SELECT 1 FROM private.h10bis_pieces_hors_parcours(v_super, v_genre)) THEN
    RETURN;
  END IF;

  -- La lecture des pieces passe par read_kyc_documents(), qui la journalise ; la regle garde les seules pieces
  -- hors du parcours.
  RETURN QUERY
    SELECT p.id, p.immutable_id, p.first_name, p.last_name, p.role, p.account_status, p.created_at,
           k.id, k.doc_type, k.gender, k.object_key, k.created_at,
           'a_verifier'::text
      FROM public.read_kyc_documents() k
      JOIN public.profiles p ON p.id = k.profile_id
     WHERE k.id IN (SELECT h.document_id FROM private.h10bis_pieces_hors_parcours(v_super, v_genre) h)
     ORDER BY k.created_at ASC, k.id ASC;
END;
$function$;

-- Les compteurs de la grille du tableau de bord encore lus.
CREATE OR REPLACE FUNCTION public.indicateurs_direction()
 RETURNS TABLE(dossiers_a_valider integer, rapports_manquants integer, incidents_24h integer, comptes_echus integer)
 LANGUAGE plpgsql
 STABLE
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_super boolean;
  v_genre public.gender;
BEGIN
  -- H10-BIS : la garde de public.indicateurs_admin(), au mot pres.
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'centre de commande reserve a l''administration';
  END IF;

  v_super := public.kyc_super_admin_exception_active();
  v_genre := (SELECT r.gender FROM public.profiles r WHERE r.id = auth.uid() AND r.deleted_at IS NULL);

  RETURN QUERY
  SELECT
    -- Les personnes de la file public.dossiers_a_valider() (la page en montre une ligne par personne).
    (SELECT pg_catalog.count(DISTINCT h.profile_id)::integer
       FROM private.h10bis_pieces_hors_parcours(v_super, v_genre) h),
    -- Les trois compteurs suivants : public.indicateurs_admin() (H9-BIS), mot pour mot.
    (SELECT pg_catalog.count(*)::integer FROM public.sessions s
      WHERE s.status = 'ended' AND s.deleted_at IS NULL
        AND NOT EXISTS (
          SELECT 1 FROM public.lesson_reports r
          WHERE r.session_id = s.id AND r.deleted_at IS NULL)),
    (SELECT pg_catalog.count(*)::integer FROM public.sessions s
      WHERE s.deleted_at IS NULL
        AND s.status IN ('tech_failure', 'teacher_absent', 'student_absent')
        AND s.updated_at > pg_catalog.now() - interval '24 hours'),
    (SELECT pg_catalog.count(*)::integer
       FROM public.households hh
       JOIN private.ge_familles_etats(private.ge_jour()) e ON e.foyer_id = hh.id
       JOIN public.profiles t ON t.id = e.titulaire_id AND t.deleted_at IS NULL
      WHERE hh.deleted_at IS NULL
        AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = t.id)
        AND private.ge_acces_echu(t.id));
END;
$function$;

-- Droits : la direction connectee seulement (la garde du corps fait le reste) ; la regle n'est ouverte a personne.
REVOKE ALL ON FUNCTION private.h10bis_pieces_hors_parcours(boolean, public.gender)
  FROM PUBLIC, anon, authenticated, service_role, agent_ro;
REVOKE ALL ON FUNCTION public.dossiers_a_valider() FROM PUBLIC, anon, service_role, agent_ro;
REVOKE ALL ON FUNCTION public.indicateurs_direction() FROM PUBLIC, anon, service_role, agent_ro;
GRANT EXECUTE ON FUNCTION public.dossiers_a_valider() TO authenticated;
GRANT EXECUTE ON FUNCTION public.indicateurs_direction() TO authenticated;

COMMENT ON FUNCTION private.h10bis_pieces_hors_parcours(boolean, public.gender) IS
  'H10-BIS (18/12/2026). La regle unique de « Dossiers a valider » : pieces en attente, visibles du lecteur (regle de read_kyc_documents), de comptes enseignants sans aucune candidature. Lue par dossiers_a_valider() et indicateurs_direction().';

-- Apres : attributs, droits et empreinte F86 des fonctions creees ; les fonctions recopiees n'ont pas change.
DO $postflight$
DECLARE
  v record;
  p pg_catalog.pg_proc%ROWTYPE;
  v_md5 text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('private.h10bis_pieces_hors_parcours(boolean,public.gender)', 's', '{postgres=X/postgres}', NULL::text),
      ('public.dossiers_a_valider()', 'v', '{postgres=X/postgres,authenticated=X/postgres}',
       'ADM-02 et case « Dossiers a valider » du tableau de bord : pieces en attente hors du parcours des candidats (private.h10bis_pieces_hors_parcours), une ligne par piece, colonnes de dossiers_en_attente(). VOLATILE : read_kyc_documents() journalise la lecture. Must-pass: supabase/tests/scenarios_h10bis_tableau.sql.'),
      ('public.indicateurs_direction()', 's', '{postgres=X/postgres,authenticated=X/postgres}',
       'ADM-01 : compteurs de la grille du tableau de bord (dossiers a valider, meme regle que dossiers_a_valider() ; cahiers manquants, incidents des 24 heures, acces echus, recopies d indicateurs_admin()). Remplace indicateurs_admin() dans l application. Must-pass: supabase/tests/scenarios_h10bis_tableau.sql.')
    ) AS t(sig, volatilite, acl, objet) LOOP
    SELECT * INTO p FROM pg_catalog.pg_proc x WHERE x.oid = pg_catalog.to_regprocedure(v.sig);
    IF p.oid IS NULL OR pg_catalog.strpos(p.prosrc, 'H10-BIS') = 0 THEN
      RAISE EXCEPTION 'H10-BIS : fonction absente ou corps inattendu : %', v.sig;
    END IF;
    IF p.proowner IS DISTINCT FROM 'postgres'::regrole
       OR p.prosecdef IS DISTINCT FROM true
       OR p.provolatile::text IS DISTINCT FROM v.volatilite
       OR p.proconfig IS DISTINCT FROM ARRAY['search_path=""']::text[]
       OR p.proacl::text IS DISTINCT FROM v.acl
       OR pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', p.oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'H10-BIS : attributs ou droits inattendus : % (%, %, %, %)', v.sig, p.prosecdef, p.provolatile,
        p.proconfig, p.proacl;
    END IF;
    IF v.objet IS NOT NULL THEN
      v_md5 := pg_catalog.md5(pg_catalog.pg_get_functiondef(p.oid));
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v.sig,
        'F86 candidate allowlist: signature=' || v.sig || '; md5_functiondef=' || v_md5
        || '; guard_type=ROLE_POSITIVE_TEMPLATE; owner=postgres; search_path=""; reviewer=Claude a relire; date=2026-12-18. H10-BIS. '
        || v.objet);
    END IF;
  END LOOP;

  FOR v IN SELECT * FROM (VALUES
      ('public.indicateurs_admin()', '5371317164e8a3a49e5e8de7592efaa7', '9cc044ebb22fd42a7169ce6b43a80eb7'),
      ('public.read_kyc_documents()', '3cb899d0effdce4ff10256db9b5e576c', '3cb899d0effdce4ff10256db9b5e576c')
    ) AS t(sig, production, base_neuve) LOOP
    SELECT pg_catalog.md5(x.prosrc) INTO v_md5 FROM pg_catalog.pg_proc x WHERE x.oid = pg_catalog.to_regprocedure(v.sig);
    IF v_md5 NOT IN (v.production, v.base_neuve) THEN
      RAISE EXCEPTION 'H10-BIS : % a change pendant la migration (md5 %)', v.sig, v_md5;
    END IF;
  END LOOP;
END
$postflight$;
