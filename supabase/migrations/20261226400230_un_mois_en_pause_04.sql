-- PAUSE ET PAIEMENT (25/12/2026), 4 sur 6 : ce que la famille lit.
--   private.rch_dette : un mois en pause n'est jamais annonce comme du.
--   private.rch_options et private.rch_limite : la page de paiement propose le premier mois qui n'est pas en pause.
--   private.bf1_finance_profil : etat 'pause' (deja connu de l'application), ce qui reste du d'avant a cote, le prochain mois a
--     payer, et une cle nouvelle, « pause » (du, au, mois ou passe la somme deja versee). Rien d'autre ne change.
-- A installer apres 20261226400220. Aucune donnee ecrite. Rejouable : oui.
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
    ('private.rch_dette(uuid)', 'f44a00b40fd77061ef53e86207dfeeac', '5a615591a57151343b15bb011bfcf581', ARRAY[
      [$a$     AND NOT private.remb_parti(p_profil, v_m0)
$a$,
       $a$     AND NOT private.remb_parti(p_profil, v_m0)
     AND private.pause_mois(p_profil, v_m0) = 'du'  -- PAUSE
$a$]]),
    ('private.rch_options(uuid)', 'f3e71d7b2de63acfdd0036a55f85b8a8', '416411ff410a130eb934a6d0cb345cc3', ARRAY[
      [$a$    v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));
$a$,
       $a$    v_debut := private.pause_mois_payable(p_profil,  -- PAUSE : un mois en pause est saute
      greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0)));
$a$],
      [$a$private.rch_mois_avance_pris(v_debut, v_dette);$a$,
       $a$private.rch_mois_avance_pris(v_debut, v_dette) + private.pause_mois_sautes(p_profil, v_debut);$a$],
      [$a$    IF v_avance_max <= 0 OR private.rch_solde_libre(p_profil)
$a$,
       $a$    IF v_avance_max <= 0 OR v_libre >= private.pause_prix_tenu(p_profil, v_debut) OR private.rch_solde_libre(p_profil)
$a$],
      [$a$      EXIT WHEN v_a IS NULL OR private.remb_parti($a$,
       $a$      EXIT WHEN v_a IS NULL OR (n > 1 AND private.pause_mois(p_profil, (v_debut + pg_catalog.make_interval(months => n - 1))::date) <> 'du')
             OR private.remb_parti($a$]]),
    ('private.rch_limite(uuid)', '677606c41034d4206cdafa57c42848e1', '7e8b7031d26b2c31f7b6cde8b245f9b2', ARRAY[
      [$a$  v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));
$a$,
       $a$  v_debut := private.pause_mois_payable(p_profil,  -- PAUSE
    greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0)));
$a$],
      [$a$- private.rch_mois_avance_pris(v_debut, v_dette), 0);$a$,
       $a$- private.rch_mois_avance_pris(v_debut, v_dette) + private.pause_mois_sautes(p_profil, v_debut), 0);$a$]]),
    ('private.bf1_finance_profil(uuid)', 'a571888009adf78aba63fda6e17d2779', '8b4d981169bf614a19b13c26af416cfb', ARRAY[
      [$a$  v_passee boolean;
BEGIN
$a$,
       $a$  v_passee boolean;
  v_payable date;  -- PAUSE
  v_pause jsonb;
BEGIN
$a$],
      [$a$        v_estime := private.fac_mensualite(p_profil, v_suivant,
          coalesce(private.fac_politique_au(v_suivant), v_pol), private.fac_rang_attendu(p_profil, v_suivant), false);
$a$,
       $a$        v_payable := private.pause_mois_payable(p_profil, (v_fin_financee + interval '1 month')::date);
        v_estime := private.fac_mensualite(p_profil, v_payable,
          coalesce(private.fac_politique_au(v_payable), v_pol), private.fac_rang_attendu(p_profil, v_payable), false);
$a$],
      [$a$          'date', pg_catalog.to_char((v_fin_financee + interval '1 month')::date, 'YYYY-MM-DD'),
$a$,
       $a$          'date', pg_catalog.to_char(v_payable, 'YYYY-MM-DD'),
$a$],
      [$a$  ELSIF v_essai THEN
    v_etat := 'essai';
$a$,
       $a$  ELSIF private.pause_mois(p_profil, v_mois) = 'pause' THEN
    v_etat := 'pause';
    IF v_next.id IS NOT NULL THEN
      v_payable := v_suivant; v_lignes := v_next.lignes; v_mensualite := v_next.total_mineur;
    ELSIF v_pol.version IS NOT NULL THEN
      v_payable := private.pause_mois_payable(p_profil, v_suivant);
      v_estime := private.fac_mensualite(p_profil, v_payable,
        coalesce(private.fac_politique_au(v_payable), v_pol), private.fac_rang_attendu(p_profil, v_payable), false);
      v_lignes := v_estime -> 'lignes'; v_mensualite := (v_estime ->> 'total')::bigint;
    END IF;
    IF v_payable IS NOT NULL AND v_next.statut IS DISTINCT FROM 'financee' THEN
      v_debit := pg_catalog.jsonb_build_object('date', pg_catalog.to_char(v_payable, 'YYYY-MM-DD'),
        'montant', private.bf1_montant(v_mensualite, v_devise));
    END IF;
  ELSIF v_essai THEN
    v_etat := 'essai';
$a$],
      [$a$  SELECT g.libelle INTO v_classe FROM public.groupe_membres m
$a$,
       $a$  -- PAUSE : le mois en cours ou le prochain, du premier au dernier jour des mois en pause qui se suivent.
  SELECT pg_catalog.jsonb_build_object('debut', pg_catalog.to_char(x.premier, 'YYYY-MM-DD'),
           'fin', pg_catalog.to_char(private.pause_mois_payable(p_profil, x.premier) - 1, 'YYYY-MM-DD'),
           'reporteAu', pg_catalog.to_char(private.pause_report(p_profil), 'YYYY-MM-DD'))
    INTO v_pause
    FROM (SELECT CASE WHEN private.pause_mois(p_profil, v_mois) = 'pause' THEN v_mois
                      WHEN private.pause_mois(p_profil, v_suivant) = 'pause' THEN v_suivant END AS premier) x
   WHERE x.premier IS NOT NULL;

  SELECT g.libelle INTO v_classe FROM public.groupe_membres m
$a$],
      [$a$    'manque', CASE WHEN v_etat IN ('manque', 'a_regulariser', 'expire')
$a$,
       $a$    'pause', v_pause,
    'manque', CASE WHEN v_etat IN ('manque', 'a_regulariser', 'expire', 'pause')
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

