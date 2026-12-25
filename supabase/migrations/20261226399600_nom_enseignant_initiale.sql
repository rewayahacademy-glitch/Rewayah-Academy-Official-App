-- « MES DEMANDES » : L'ENSEIGNANT PAR SON PRENOM ET SON INITIALE (pilote, 25/12/2026 ; regle du 18/12, H21-FICHE-ENSEIGNANT.md :
-- « le nom de famille (seulement l'initiale) »). La famille recevait le nom entier apres l'affectation. private.ge_par, qui
-- ecrit deja « prenom et initiale » ailleurs, est reutilisee. suivi_demandes_horaires_foyer_utc lit la premiere : elle suit.
-- La direction garde le nom entier : ces deux fonctions sont reservees aux comptes famille.
-- Deux fonctions modifiees par un passage, controlees avant et apres. Rejouee, elle ne change rien. Aucun mot d'effacement.
DO $m$
DECLARE v record; v_def text; v_droits text; v_md5 text;
  v_a constant text := $a$nullif(pg_catalog.btrim(pg_catalog.concat_ws(' ', enseignant.first_name, enseignant.last_name)), '')$a$;
  v_b constant text := $b$private.ge_par(enseignant.id)$b$;
BEGIN
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.ge_par(uuid)'))
     IS DISTINCT FROM '9b767d79dfbd897f250721cee132617e' THEN
    RAISE EXCEPTION 'nom de l''enseignant : private.ge_par n''est pas la version attendue, rien n''est installe';
  END IF;
  FOR v IN SELECT * FROM (VALUES
    ('public.suivi_demandes_horaires_foyer()', 'cf6a76f57661b2d7b0836f267ae14497', '2c51b6fdc681edc0f219a616f6710edd'),
    ('public.suivi_demandes_horaires_foyer_v2()', 'f23a88dc42f87242e6d12b7760397444', 'bddfe406620cc7b7fdc414ee9b5706bf')) x(f, avant, apres) LOOP
    SELECT pg_catalog.pg_get_functiondef(p.oid), p.proacl::text, pg_catalog.md5(p.prosrc) INTO v_def, v_droits, v_md5
      FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f);
    CONTINUE WHEN v_md5 = v.apres;
    IF v_md5 IS DISTINCT FROM v.avant OR pg_catalog.array_length(pg_catalog.string_to_array(v_def, v_a), 1) <> 2 THEN
      RAISE EXCEPTION 'nom de l''enseignant : % n''est pas la version attendue (%), rien n''est installe', v.f, v_md5;
    END IF;
    EXECUTE pg_catalog.replace(v_def, v_a, v_b);
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f)
                     AND pg_catalog.md5(p.prosrc) = v.apres AND p.proacl::text = v_droits) THEN
      RAISE EXCEPTION 'nom de l''enseignant : % n''est pas la version essayee, rien n''est installe', v.f;
    END IF;
  END LOOP;
END
$m$;
