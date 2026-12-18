-- PAIE OCTOBRE (18/12/2026) : les seances d'octobre de la file de paie sont
-- fermees « rien n'est du ».
--
-- DECISION DU DIRECTEUR (18/12/2026, mot pour mot) : « oui c'est mon compte,
-- mais pas pour les tests, c'est sont des cours reels mais que j'utilise pour
-- tester en vrai l'app et ses fonctionnalites, ferme-les. Tu peux faire le
-- necessaire sans impacter son fonctionnement reel. »
--
-- ===========================================================================
-- A LIRE AVANT D'INSTALLER (pilote, 18/12) :
--   UPDATE 18 attendus en production (10 seances), DROP 0, DELETE 0,
--   TRUNCATE 0. INSERT : 1 ligne d'audit_logs par ligne fermee (18).
--   Sur une base vide (CI) : 0 ligne, rien n'est fait.
--   Ce qui est ferme : dans public.tresorerie_a_reprendre, les lignes de paie
--   (source « prestation ») encore ouvertes des seances d'OCTOBRE 2026, c'est-
--   a-dire celles dont la date comptable tombe avant le 01/11/2026 (politique
--   v1.0.0, sans tarif par eleve). Releve du 18/12 en production : 18 lignes,
--   10 seances du 24/10 au 30/10, un seul enseignant (le compte enseignant du
--   directeur, qu'il a confirme le 18/12).
--   Gardes : plus de 10 seances ou plus de 18 lignes, ou plus d'un enseignant
--   parmi elles => RAISE EXCEPTION, rien n'est ferme. Le nombre est dit par
--   RAISE NOTICE.
--   Ce qui ne change pas : le compte enseignant du directeur (son role, ses
--   classes, ses seances a venir, leur paie calculee comme pour tout
--   enseignant), les seances elles-memes, la presence des eleves, les
--   factures des familles, l'argent : aucun mouvement n'est ecrit ni retire.
--   Trace sur chaque ligne (verite du geste sur l'objet) : traite_le,
--   traite_systeme, traite_motif ; et une ligne d'audit_logs (qui, quoi,
--   pourquoi). Rejouable : une seconde passe ne trouve plus rien.
-- ===========================================================================

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.tresorerie_a_reprendre') IS NULL
     OR pg_catalog.to_regprocedure('private.bf1_fuseau_comptable()') IS NULL
     OR pg_catalog.to_regprocedure('private.c29_enseignant_effectif_session(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.log_sensitive_access(text,text,text,jsonb)') IS NULL THEN
    RAISE EXCEPTION 'PAIE OCTOBRE : dependance absente';
  END IF;
  -- Les colonnes de trace viennent de H1-SUITE (20261218100000).
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                  WHERE table_schema = 'public' AND table_name = 'tresorerie_a_reprendre'
                    AND column_name = 'traite_systeme') THEN
    RAISE EXCEPTION 'PAIE OCTOBRE : installer d''abord 20261218100000_h1_suite_paie_file.sql';
  END IF;
END;
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.paie_octobre_fermer()
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
  r record;
  v_lignes integer;
  v_seances integer;
  v_enseignants integer;
  v_n integer := 0;
  c_systeme constant text := 'migration paie octobre (decision du directeur du 18/12/2026)';
  c_motif constant text := 'Rien n''est dû : séance donnée par la direction avec son propre compte enseignant, '
    || 'pour essayer l''application en conditions réelles. Décision du directeur du 18/12/2026.';
BEGIN
  -- Ce qui serait ferme, compte avant d'ecrire.
  SELECT count(*)::integer, count(DISTINCT q.source_id)::integer,
         count(DISTINCT coalesce(private.c29_enseignant_effectif_session(s.id), s.teacher_id))::integer
    INTO v_lignes, v_seances, v_enseignants
    FROM public.tresorerie_a_reprendre q
    JOIN public.sessions s ON s.id::text = q.source_id
   WHERE q.source_type = 'prestation' AND q.traite_le IS NULL
     AND (coalesce(s.finance_started_at, s.started_at) AT TIME ZONE private.bf1_fuseau_comptable())::date
         < DATE '2026-11-01';
  RAISE NOTICE 'PAIE OCTOBRE : % ligne(s), % seance(s), % enseignant(s) a fermer',
    v_lignes, v_seances, v_enseignants;
  IF v_lignes > 18 OR v_seances > 10 OR v_enseignants > 1 THEN
    RAISE EXCEPTION 'PAIE OCTOBRE : % lignes, % seances, % enseignants : 18, 10 et 1 au plus attendus ; relire la production avant d''installer',
      v_lignes, v_seances, v_enseignants;
  END IF;

  FOR r IN
    UPDATE public.tresorerie_a_reprendre q
       SET traite_le = pg_catalog.now(), traite_par = NULL,
           traite_systeme = c_systeme, traite_motif = c_motif
      FROM public.sessions s
     WHERE s.id::text = q.source_id
       AND q.source_type = 'prestation' AND q.traite_le IS NULL
       AND (coalesce(s.finance_started_at, s.started_at) AT TIME ZONE private.bf1_fuseau_comptable())::date
           < DATE '2026-11-01'
    RETURNING q.id, q.source_id, q.raison, s.started_at
  LOOP
    v_n := v_n + 1;
    PERFORM public.log_sensitive_access('tresorerie_ligne_fermee_decision_directeur', 'tresorerie_a_reprendre',
      r.id::text, pg_catalog.jsonb_build_object(
        'par', 'systeme : ' || c_systeme,
        'seance', r.source_id,
        'seance_debut', r.started_at,
        'raison', r.raison,
        'quoi', 'ligne de paie fermee sans paie ecrite',
        'pourquoi', 'seance donnee par la direction avec son propre compte enseignant : rien n''est du'));
  END LOOP;
  RAISE NOTICE 'PAIE OCTOBRE : % ligne(s) fermee(s)', v_n;
  RETURN v_n;
END;
$$;

DO $fermeture$
BEGIN
  PERFORM pg_temp.paie_octobre_fermer();
END;
$fermeture$;

-- Postflight : plus aucune ligne ouverte d'octobre.
DO $postflight$
BEGIN
  IF EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q
               JOIN public.sessions s ON s.id::text = q.source_id
              WHERE q.source_type = 'prestation' AND q.traite_le IS NULL
                AND (coalesce(s.finance_started_at, s.started_at) AT TIME ZONE private.bf1_fuseau_comptable())::date
                    < DATE '2026-11-01') THEN
    RAISE EXCEPTION 'PAIE OCTOBRE : une ligne d''octobre reste ouverte';
  END IF;
END;
$postflight$;
