-- MESSAGES ET ANNONCES DE CLASSE : L'ENSEIGNANT PAR SON PRENOM ET SON INITIALE (pilote, 25/12/2026 ; regle du 18/12,
-- H21-FICHE-ENSEIGNANT.md). La famille, l'eleve et le candidat recevaient le nom de famille entier de l'enseignant avec chaque
-- conversation, chaque message et chaque annonce. Ils recoivent l'initiale (« S. »), sous la meme cle « nom ».
-- La direction, les enseignants acceptes, et chacun pour son propre nom : inchanges.
-- Le lecteur est celui du contexte ouvert (public.app_role) ; sans role, le plus restrictif.
-- La liste lit ce droit une fois par appel, et non par message. Rejouable. Aucun mot d'effacement.
CREATE OR REPLACE FUNCTION private.com_nom_entier() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  -- Qui lit le nom de famille entier d'un enseignant : la direction, et un enseignant dont le compte est ouvert.
  SELECT coalesce(CASE public.app_role()::text
           WHEN 'guardian' THEN false
           WHEN 'student' THEN false
           WHEN 'teacher' THEN public.app_account_valid()
           ELSE public.app_role() IS NOT NULL END, false);
$f$;
CREATE OR REPLACE FUNCTION private.com_nom_lu(p_nom text, p_entier boolean) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path TO '' AS $f$
  -- Le nom entier, ou son initiale (meme ecriture que private.ge_par).
  SELECT CASE WHEN p_entier THEN p_nom
              ELSE pg_catalog.upper(pg_catalog.left(nullif(pg_catalog.btrim(p_nom), ''), 1)) || '.' END;
$f$;
REVOKE ALL ON FUNCTION private.com_nom_entier() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.com_nom_lu(text, boolean) FROM PUBLIC, anon, authenticated;

DO $m$
DECLARE v record; v_def text; v_droits text; v_md5 text; i integer;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    (1, 'private.com_participant(text,uuid,text,uuid)', '374cd277632528b4d4fbf491fcaec486', '4220129a3b4d3ba2d3645eba9f013c7b',
     ARRAY[$a$'nom', CASE WHEN p.role = 'teacher' THEN p.last_name END$a$],
     ARRAY[$a$'nom', CASE WHEN p.role = 'teacher' THEN private.com_nom_lu(p.last_name, p.id = auth.uid() OR private.com_nom_entier()) END$a$]),
    (2, 'private.com_fils_lot(uuid,text,uuid,integer,timestamp with time zone,uuid,boolean)', '29cd6a2b28b31fa54f477dd445041901', '3bd1e374a0c2adf21b367e689d7a2a66',
     ARRAY[$a$  v_cote_homme boolean := false;
$a$, $a$'nom', CASE WHEN pe.role = 'teacher' THEN pe.last_name END$a$, $a$'nom', CASE WHEN pa.role = 'teacher' THEN pa.last_name END$a$, $a$'nom', CASE WHEN pb.role = 'teacher' THEN pb.last_name END$a$],
     ARRAY[$a$  v_nom_entier boolean := private.com_nom_entier();
  v_cote_homme boolean := false;
$a$, $a$'nom', CASE WHEN pe.role = 'teacher' THEN private.com_nom_lu(pe.last_name, pe.id = p_moi OR v_nom_entier) END$a$, $a$'nom', CASE WHEN pa.role = 'teacher' THEN private.com_nom_lu(pa.last_name, pa.id = p_moi OR v_nom_entier) END$a$, $a$'nom', CASE WHEN pb.role = 'teacher' THEN private.com_nom_lu(pb.last_name, pb.id = p_moi OR v_nom_entier) END$a$])) x(rang, f, avant, apres, a, b) ORDER BY rang LOOP
    SELECT pg_catalog.pg_get_functiondef(p.oid), p.proacl::text, pg_catalog.md5(p.prosrc) INTO v_def, v_droits, v_md5
      FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f);
    CONTINUE WHEN v_md5 = v.apres;
    IF v_md5 IS DISTINCT FROM v.avant THEN
      RAISE EXCEPTION 'nom de l''enseignant : % n''est pas la version attendue (%), rien n''est installe', v.f, v_md5;
    END IF;
    FOR i IN 1 .. pg_catalog.cardinality(v.a) LOOP
      IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v.a[i]), 1) <> 2 THEN
        RAISE EXCEPTION 'nom de l''enseignant : % ne porte pas une seule fois le passage %, rien n''est installe', v.f, i;
      END IF;
      v_def := pg_catalog.replace(v_def, v.a[i], v.b[i]);
    END LOOP;
    EXECUTE v_def;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f)
                     AND pg_catalog.md5(p.prosrc) = v.apres AND p.proacl::text = v_droits) THEN
      RAISE EXCEPTION 'nom de l''enseignant : % n''est pas la version essayee, rien n''est installe', v.f;
    END IF;
  END LOOP;
END
$m$;
