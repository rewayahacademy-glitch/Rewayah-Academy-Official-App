-- H9 (17/12/2026) : base rapide, sure et econome. Troisieme migration du lot : les avis de
-- performance de Supabase (get_advisors, 17/12/2026 22 h) sur les tables que l'application lit.
--
-- CE QUI CHANGE
--   a. Neuf index sur des cles etrangeres sans index (avis « unindexed_foreign_keys », 311 en
--      tout). On ne prend que les tables de la messagerie, des candidatures, des lieux et des
--      pieces d'identite, d'au moins 300 lignes en production le 17/12. Ces index servent
--      d'abord la verification des cles quand un profil, une ville ou un responsable change
--      ou disparait (aujourd'hui un parcours complet de la table a chaque fois), et toute
--      lecture « par auteur » :
--        com_messages(auteur_id)                     1 709 lignes
--        com_lectures(profile_id)                    1 086 lignes
--        com_message_coeurs(auteur)                    101 lignes
--        candidature_evenements(auteur_id)           4 959 lignes
--        candidature_gestes(auteur_id)               1 919 lignes
--        candidatures(responsable_id)                  770 lignes
--        candidatures(ouverte_par_equipe_par)          (meme table)
--        lieux(ville_id)                               659 lignes
--        kyc_documents(verified_by)                    578 lignes
--      Gain modeste et honnete : ces colonnes ne sont pas des filtres des RPC lentes mesurees
--      (les parcours complets nombreux de com_message_coeurs, candidatures et kyc_documents
--      viennent d'autres requetes sur de petites tables, ou le parcours complet est le bon
--      plan) ; l'avis passe de 311 a 302.
--      Laisses de cote, parce qu'ils sont dans la zone d'un autre lot du 17/12 :
--      notifications(foyer_id) (H3, 9 660 parcours complets : a lui proposer),
--      com_annonce_lectures(profile_id) (H3), courriels_sortants et courriel_jetons (H3),
--      session_events(profile_id) et video_token_grants(profile_id) (H2, salle et presence),
--      recharges_recap* (H1, paiement), candidatures(versement_debloque_par) (versement, H1).
--   b. La politique de lecture de public.vus_une_fois (avis « auth_rls_initplan », le seul du
--      projet) : auth.uid() est enveloppe dans un SELECT, evalue une fois par requete au lieu
--      d'une fois par ligne. Meme regle, memes lignes visibles : « profile_id = l'appelant ».
--      ALTER POLICY, la politique n'est pas recreee.
--
-- CE QUI NE CHANGE PAS
--   Aucune donnee, aucune fonction, aucun droit. Un index ne change aucun resultat.
--   Les 16 vues SECURITY DEFINER signalees par l'avis de securite restent telles quelles : les
--   passer en security_invoker change les lignes qu'elles rendent (la RLS des tables lues
--   s'appliquerait a l'appelant), ce qui n'est pas prouve sans danger. Liste dans la PR.
--
-- VERROUS : CREATE INDEX (sans CONCURRENTLY, interdit dans une transaction de migration) bloque
--   les ecritures sur la table le temps de la construction ; les tables font moins de
--   5 000 lignes, quelques millisecondes.
--
-- Mots d'effacement (les trois mots, comptes dans tout le fichier) : DROP 0, DELETE 0, TRUNCATE 0.
-- Rejouable : CREATE INDEX IF NOT EXISTS ; ALTER POLICY ne fait rien de plus a la seconde
-- passe ; contrôles avant et apres. Pas de BEGIN ni de COMMIT.

-- 1. Avant : les tables, colonnes et la politique attendues existent.
DO $avant$
DECLARE
  v_manque text;
  v_qual text;
BEGIN
  SELECT string_agg(format('%s.%s', t, c), ', ') INTO v_manque
  FROM (VALUES ('com_messages', 'auteur_id'), ('com_lectures', 'profile_id'),
               ('com_message_coeurs', 'auteur'), ('candidature_evenements', 'auteur_id'),
               ('candidature_gestes', 'auteur_id'), ('candidatures', 'responsable_id'),
               ('candidatures', 'ouverte_par_equipe_par'), ('lieux', 'ville_id'),
               ('kyc_documents', 'verified_by'), ('vus_une_fois', 'profile_id')) AS v(t, c)
  WHERE NOT EXISTS (
    SELECT 1 FROM information_schema.columns k
    WHERE k.table_schema = 'public' AND k.table_name = v.t AND k.column_name = v.c);
  IF v_manque IS NOT NULL THEN
    RAISE EXCEPTION 'H9 index : colonnes absentes : %', v_manque;
  END IF;

  SELECT pg_catalog.pg_get_expr(p.polqual, p.polrelid) INTO v_qual
  FROM pg_catalog.pg_policy p
  WHERE p.polrelid = 'public.vus_une_fois'::regclass AND p.polname = 'vus_une_fois_lecture';
  IF v_qual IS NULL THEN
    RAISE EXCEPTION 'H9 index : politique vus_une_fois_lecture absente';
  END IF;
  IF v_qual NOT IN ('(profile_id = auth.uid())', '(profile_id = ( SELECT auth.uid() AS uid))') THEN
    RAISE EXCEPTION 'H9 index : politique vus_une_fois_lecture inattendue : %', v_qual;
  END IF;
END
$avant$;

-- 2. Index des cles etrangeres.
CREATE INDEX IF NOT EXISTS com_messages_auteur_idx ON public.com_messages (auteur_id);
CREATE INDEX IF NOT EXISTS com_lectures_profile_idx ON public.com_lectures (profile_id);
CREATE INDEX IF NOT EXISTS com_message_coeurs_auteur_idx ON public.com_message_coeurs (auteur);
CREATE INDEX IF NOT EXISTS candidature_evenements_auteur_idx
  ON public.candidature_evenements (auteur_id);
CREATE INDEX IF NOT EXISTS candidature_gestes_auteur_idx ON public.candidature_gestes (auteur_id);
CREATE INDEX IF NOT EXISTS candidatures_responsable_idx ON public.candidatures (responsable_id);
CREATE INDEX IF NOT EXISTS candidatures_ouverte_par_equipe_par_idx
  ON public.candidatures (ouverte_par_equipe_par);
CREATE INDEX IF NOT EXISTS lieux_ville_idx ON public.lieux (ville_id);
CREATE INDEX IF NOT EXISTS kyc_documents_verified_by_idx ON public.kyc_documents (verified_by);

-- 3. Politique de lecture de vus_une_fois : la meme regle, auth.uid() lu une fois.
ALTER POLICY vus_une_fois_lecture ON public.vus_une_fois
  USING (profile_id = (SELECT auth.uid()));

-- 4. Apres : les neuf index existent et servent leur colonne en tete ; la politique est la
--    seule de la table, en lecture, pour authenticated, avec la regle enveloppee.
DO $apres$
DECLARE
  v_manque text;
  v_pol record;
  v_n integer;
BEGIN
  SELECT string_agg(v.i, ', ') INTO v_manque
  FROM (VALUES ('com_messages', 'com_messages_auteur_idx', 'auteur_id'),
               ('com_lectures', 'com_lectures_profile_idx', 'profile_id'),
               ('com_message_coeurs', 'com_message_coeurs_auteur_idx', 'auteur'),
               ('candidature_evenements', 'candidature_evenements_auteur_idx', 'auteur_id'),
               ('candidature_gestes', 'candidature_gestes_auteur_idx', 'auteur_id'),
               ('candidatures', 'candidatures_responsable_idx', 'responsable_id'),
               ('candidatures', 'candidatures_ouverte_par_equipe_par_idx', 'ouverte_par_equipe_par'),
               ('lieux', 'lieux_ville_idx', 'ville_id'),
               ('kyc_documents', 'kyc_documents_verified_by_idx', 'verified_by')) AS v(t, i, c)
  WHERE NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_index x
    JOIN pg_catalog.pg_class ci ON ci.oid = x.indexrelid
    JOIN pg_catalog.pg_attribute a ON a.attrelid = x.indrelid AND a.attnum = x.indkey[0]
    WHERE x.indrelid = pg_catalog.to_regclass('public.' || v.t)
      AND ci.relname = v.i AND a.attname = v.c AND x.indisvalid AND x.indpred IS NULL);
  IF v_manque IS NOT NULL THEN
    RAISE EXCEPTION 'H9 index : index absents ou invalides : %', v_manque;
  END IF;

  SELECT pg_catalog.count(*) INTO v_n FROM pg_catalog.pg_policy p
  WHERE p.polrelid = 'public.vus_une_fois'::regclass;
  SELECT p.polcmd, p.polpermissive, p.polroles::regrole[]::text AS roles,
         pg_catalog.pg_get_expr(p.polqual, p.polrelid) AS qual, p.polwithcheck
    INTO v_pol
  FROM pg_catalog.pg_policy p
  WHERE p.polrelid = 'public.vus_une_fois'::regclass AND p.polname = 'vus_une_fois_lecture';
  IF v_n <> 1 OR v_pol.polcmd <> 'r' OR NOT v_pol.polpermissive OR v_pol.roles <> '{authenticated}'
     OR v_pol.qual <> '(profile_id = ( SELECT auth.uid() AS uid))' OR v_pol.polwithcheck IS NOT NULL THEN
    RAISE EXCEPTION 'H9 index : politique vus_une_fois_lecture inattendue apres : % % % % (% politiques)',
      v_pol.polcmd, v_pol.roles, v_pol.qual, v_pol.polwithcheck, v_n;
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'public.vus_une_fois'::regclass) THEN
    RAISE EXCEPTION 'H9 index : RLS desactivee sur vus_une_fois';
  END IF;
END
$apres$;
