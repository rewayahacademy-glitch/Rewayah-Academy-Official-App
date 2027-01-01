-- PAUSE ET PAIEMENT (25/12/2026), 5 sur 6 : ni rappel ni coupure pendant une pause (A1).
-- Une dette d'avant la pause reste due. Au retour, un nouvel avis part, puis le delai du reglage paiement.delai_jours court.
-- Un acces deja suspendu avant la pause le reste. A installer apres 20261226400230. Aucune donnee ecrite. Rejouable : oui.
-- Must-pass : supabase/tests/scenarios_pause_paiement.sql.
SET LOCAL lock_timeout = '5s';

CREATE OR REPLACE FUNCTION private.pause_rappeler(p_jour date) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  r record;
  v_dest integer;
  v_n integer := 0;
BEGIN
  FOR r IN SELECT f.profile_id, pg_catalog.array_agg(f.id ORDER BY f.mois) AS factures
             FROM public.factures_mensuelles f JOIN public.politiques_commerciales p ON p.version = f.politique_version
             CROSS JOIN LATERAL private.pause_dette(f.id, p_jour) x
            WHERE f.statut = 'a_financer' AND f.total_mineur > 0 AND f.mois <= p_jour AND p.jour_suspension IS NOT NULL
              AND NOT x.en_pause AND x.retour IS NOT NULL AND x.avis IS NULL
              AND NOT private.fac_paiement_en_attente(f.profile_id) AND NOT private.fac_eleve_suspendu(f.profile_id)
              AND NOT private.fac_bourse_couvre(f.profile_id, f.mois) AND (private.fac_adhesion(f.profile_id, f.mois)).id IS NOT NULL
              AND private.fac_manque_jusqu_a(f.profile_id, f.mois) >= private.rch_minimum_carte()
            GROUP BY f.profile_id ORDER BY f.profile_id LOOP
    INSERT INTO public.relances_paiement (facture_id, profile_id, action, jour)
    SELECT u.id, r.profile_id, 'rappel', p_jour FROM pg_catalog.unnest(r.factures) u(id);
    v_dest := private.fac_notifier_paiement(r.profile_id, 'paiement_relance', pg_catalog.jsonb_build_object('jours_avant',
      greatest((SELECT x.limite FROM private.pause_dette(r.factures[1], p_jour) x) - p_jour, 0)));
    UPDATE public.relances_paiement SET destinataires = v_dest
     WHERE facture_id = ANY (r.factures) AND action = 'rappel' AND jour = p_jour;
    PERFORM public.log_sensitive_access('paiement_relance', 'factures_mensuelles', r.factures[1]::text,
      pg_catalog.jsonb_build_object('profile_id', r.profile_id, 'destinataires', v_dest, 'retour_de_pause', true));
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$f$;
REVOKE ALL ON FUNCTION private.pause_rappeler(date) FROM public, anon, authenticated, service_role;

-- Chaque fonction est prise telle qu'elle est en service : une autre version que celle attendue arrete tout, rien n'est installe.
DO $patchs$
DECLARE
  r record;
  v_def text;
  v_src text;
  k integer;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('private.fac_traiter_relances(date)', '13896a4b32c20d1f31ce2e99fd5dcf9e', '0ef4c81ad818ec97dd53ae2b65f6da81', ARRAY[
      [$a$         OR private.fac_manque_jusqu_a(f.profile_id, f.mois) < private.rch_minimum_carte() THEN  -- S1c
$a$,
       $a$         OR (private.pause_dette(f.id, p_jour)).en_pause  -- PAUSE : ni avis ni rappel
         OR private.fac_manque_jusqu_a(f.profile_id, f.mois) < private.rch_minimum_carte() THEN  -- S1c
$a$],
      [$a$         OR private.pav_ni_coupure(f.id, p_jour)  -- PAV
$a$,
       $a$         OR private.pav_ni_coupure(f.id, p_jour)  -- PAV
         OR private.pause_ni_coupure(f.id, p_jour)  -- PAUSE : ni pendant, ni avant l'avis du retour et son delai
$a$],
      [$a$  v_relances := v_relances + private.pav_rappeler(p_jour);  -- PAV
$a$,
       $a$  v_relances := v_relances + private.pav_rappeler(p_jour);  -- PAV
  v_relances := v_relances + private.pause_rappeler(p_jour);  -- PAUSE
$a$]]),
    ('private.pav_rappeler(date)', '62080f268cc6f5df07c58351c6aa9f36', 'd890a8de6bb58f89e8eba950f66fea61', ARRAY[
      [$a$              AND x.clos IS NOT NULL AND x.avis IS NULL
$a$,
       $a$              AND x.clos IS NOT NULL AND x.avis IS NULL
              AND NOT (private.pause_dette(f.id, p_jour)).en_pause  -- PAUSE
$a$]]),
    ('private.fac_couper(uuid,text)', 'bd457144484837829421e740d5640bdd', 'd699eb402e7197c9022335f5a2c1ac22', ARRAY[
      [$a$     AND private.fac_manque_jusqu_a(p_profil, x.mois) >= private.rch_minimum_carte()
$a$,
       $a$     AND private.fac_manque_jusqu_a(p_profil, x.mois) >= private.rch_minimum_carte()
     AND NOT (private.pause_dette(x.id, v_jour)).en_pause  -- PAUSE
$a$]]),
    ('private.fac_etat_paiement(uuid)', 'da03ed97898c0ebeec526c993c9434da', 'cd2111d963bc63ae9a8a0abbff3cbda3', ARRAY[
      [$a$                        AND NOT private.pav_ni_coupure(f.id, private.fac_aujourdhui())  -- PAV
$a$,
       $a$                        AND NOT private.pav_ni_coupure(f.id, private.fac_aujourdhui())  -- PAV
                        AND NOT private.pause_ni_retard(f.id)  -- PAUSE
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

