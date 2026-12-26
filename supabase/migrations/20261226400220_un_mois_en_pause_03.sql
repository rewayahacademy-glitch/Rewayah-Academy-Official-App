-- PAUSE ET PAIEMENT (25/12/2026), 3 sur 6 : un mois en pause ne se facture pas.
--   private.fac_emettre_facture : le passage commun a toutes les emissions. Mois en pause : aucune facture. Pause qui finit
--     avant la fin du mois : aucune facture, la direction est prevenue, les autres eleves sont factures.
--   private.fac_financer_profil : avant chaque financement, ce qui etait paye pour un mois en pause passe au mois suivant.
--   private.fac_mensualite : le mois qui suit ne coute jamais plus que le mois paye devenu une pause.
-- Un eleve sans pause : memes factures, memes montants. A installer apres 20261226400210. Aucune donnee ecrite. Rejouable : oui.
-- Must-pass : supabase/tests/scenarios_pause_paiement.sql.
SET LOCAL lock_timeout = '5s';

-- Chaque fonction est prise telle qu'elle est en service : une autre version que celle attendue arrete tout, rien n'est installe.
DO $patchs$
DECLARE
  r record;
  v_def text;
  v_src text;
  k integer;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('private.fac_emettre_facture(uuid,date,uuid)', '041df826e5b09908c0d21368c8814b28', 'aaeabf72cbb58db045a34e575ed08b24', ARRAY[
      [$a$  PERFORM private.fac_portefeuille(v_foyer, v_p.devise);
$a$,
       $a$  -- PAUSE : sous le verrou de l'argent de l'eleve, une pause acceptee au meme instant est deja lue.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || p_profil::text, 0));
  CASE private.pause_mois(p_profil, p_mois)
    WHEN 'pause' THEN RETURN false;
    WHEN 'a_trancher' THEN
      -- Retour en cours de mois : aucune regle ecrite. Rien n'est facture, la direction est prevenue, les autres continuent.
      PERFORM private.pause_signaler('pause_fin_en_cours_de_mois', p_profil::text || ':' || p_mois::text);
      RETURN false;
    ELSE NULL;
  END CASE;
  PERFORM private.fac_portefeuille(v_foyer, v_p.devise);
$a$]]),
    ('private.fac_financer_profil(uuid)', 'ea9c4b3d3d7f174d8bd618c6dbf7d595', '5ebd08ed3d371c325ad6464e007672e8', ARRAY[
      [$a$  FOR f IN SELECT * FROM public.factures_mensuelles
$a$,
       $a$  PERFORM private.pause_recaler(p_profil);  -- PAUSE
  FOR f IN SELECT * FROM public.factures_mensuelles
$a$]]),
    ('private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)', '5c9aa8927267253b350b2d057a1dccfc', '1eeb9df477d1278cd94c9d3644328627', ARRAY[
      [$a$  v_part := private.rch_plafond_montre(p_profil, p_mois, v_tarif);
$a$,
       $a$  -- PAUSE : ni plus que ce qui avait ete paye pour le mois devenu une pause.
  v_part := least(private.rch_plafond_montre(p_profil, p_mois, v_tarif), private.pause_prix_tenu(p_profil, p_mois));
$a$]])
  ) x(fonction, avant, apres, morceaux) LOOP
    SELECT p.prosrc, pg_catalog.pg_get_functiondef(p.oid) INTO v_src, v_def
      FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(r.fonction);
    CONTINUE WHEN pg_catalog.md5(v_src) = r.apres;  -- deja fait
    IF pg_catalog.md5(v_src) IS DISTINCT FROM r.avant THEN
      RAISE EXCEPTION 'PAUSE : % n''est pas la version attendue (md5 %), rien n''est installe', r.fonction, pg_catalog.md5(v_src);
    END IF;
    FOR k IN 1 .. pg_catalog.array_length(r.morceaux, 1) LOOP
      IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, r.morceaux[k][1]), 1) IS DISTINCT FROM 2 THEN
        RAISE EXCEPTION 'PAUSE : morceau % introuvable ou repete dans %', k, r.fonction;
      END IF;
      v_def := pg_catalog.replace(v_def, r.morceaux[k][1], r.morceaux[k][2]);
    END LOOP;
    EXECUTE v_def;
    SELECT pg_catalog.md5(p.prosrc) INTO v_src FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(r.fonction);
    IF v_src IS DISTINCT FROM r.apres THEN
      RAISE EXCEPTION 'PAUSE : % reecrite autrement que prevu (md5 %)', r.fonction, v_src;
    END IF;
  END LOOP;
END
$patchs$;

