-- « ENSEIGNANTS LIBRES » ET « CANDIDATS A RECEVOIR », CHACUN SON NOMBRE (pilote, 25/12/2026). La direction lisait « 1 enseignant
-- libre » pour un creneau que seul un candidat a recevoir tient. Le nombre montre aux familles, la vitrine, les places et « prete
-- a ouvrir » ne changent pas (GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md §3) : le serveur rend seulement, a cote, ses deux parts,
-- a la direction : la liste et le dossier d'un creneau, la page d'une demande, la cloche et le resume du matin.
-- S'installe APRES 20261226397000. Sept fonctions modifiees par passages, controlees avant et apres ; deux fonctions neuves, privees.
-- Aucune table, aucun reglage, aucune ligne ecrite. Rejouee, elle ne change rien.
DO $avant$
DECLARE v record; v_md5 text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('private.of_nombres_profil(text,text,jsonb)', '58c643bf587427b1d1e2c095ed617b6d', 'c683c9b854dc1ff94e8c6cee43e62f9b'),
    ('public.demandes_par_creneau_direction(text,integer)', 'ea65caf588adcf02ba885e96455bb551', '8b4f9ca1e9b7af288d719dc2f64cd954'),
    ('public.demandes_creneaux_direction(text,text,integer)', '86173b2a0915b3f51695d31eed6be29d', 'd8a8f349d8f8bb5558f3af7d6074cf3b'),
    ('private.cy_nouvelle_demande(uuid)', 'fdea723f342249c4ba4ac29341bfa6c5', 'e416ff4f08946580e23e107c772504cf'),
    ('private.cy_verifier_seuil(uuid)', 'c86ae95ffc32d4600c62fa0766a6cc9f', '7e38eb373e04445ba118895331d6fce4'),
    ('private.cy_tache_horaire()', 'a85a21c7cf891e3cfe12f9c89eddd8f2', 'a1d234ca136fa16b3fc4322db454a8de'),
    ('private.cy_enseignants(uuid[])', 'e313c80619e047a24fc752f99b56cdce', 'e7071c0780052076c5bb7f7946a65b69')) x(f, avant, apres) LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f);
    IF v_md5 IS DISTINCT FROM v.avant AND v_md5 IS DISTINCT FROM v.apres THEN
      RAISE EXCEPTION 'candidats a recevoir : % n''est pas la version attendue (%), rien n''est installe', v.f, v_md5;
    END IF;
  END LOOP;
END
$avant$;

-- Le nombre d'une demande et ses deux parts : la definition de private.cy_enseignants, qui n'est plus qu'une lecture de celle-ci.
CREATE OR REPLACE FUNCTION private.cy_enseignants_detail(p_demandes uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $f$
DECLARE
  r record;
  v_nb jsonb;
  v_res jsonb := '{}'::jsonb;
BEGIN
  IF p_demandes IS NULL OR pg_catalog.cardinality(p_demandes) = 0 THEN
    RETURN v_res;
  END IF;
  FOR r IN
    SELECT (pg_catalog.array_agg(d.eleve_id ORDER BY d.eleve_id))[1] AS rep,
           pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'jeton', d.id::text, 'langue', d.langue_code, 'groupe', NULL,
             'creneaux', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                   'jour', d.jours[i], 'heure', d.heures_locales[i],
                                   'duree', coalesce(d.duree_minutes::integer, app_private.duree_seance_minutes(NULL, d.type_public)), 'fuseau', d.fuseau_iana))
                            FROM pg_catalog.generate_subscripts(d.jours, 1) i))) AS cartes
      FROM public.demandes_horaires_famille d
      JOIN public.profiles p ON p.id = d.eleve_id
      JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
     WHERE d.id = ANY (p_demandes) AND p.gender IS NOT NULL AND sp.cohorte IS NOT NULL
     GROUP BY p.gender, sp.cohorte
  LOOP
    v_nb := coalesce(private.of_nombres_cartes(r.rep, r.cartes), '{}'::jsonb);
    SELECT v_res || coalesce(pg_catalog.jsonb_object_agg(x.key, pg_catalog.jsonb_build_object(
                             'n', (x.value ->> 'nb_enseignants')::integer, 'actifs', (x.value ->> 'nb_actifs')::integer,
                             'candidats', (x.value ->> 'nb_candidats')::integer)), '{}'::jsonb)
      INTO v_res
      FROM pg_catalog.jsonb_each(v_nb) x;
  END LOOP;
  RETURN v_res;
END;
$f$;
REVOKE ALL ON FUNCTION private.cy_enseignants_detail(uuid[]) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.cy_enseignants(p_demandes uuid[])
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $f$
  SELECT coalesce(pg_catalog.jsonb_object_agg(x.key, (x.value ->> 'n')::integer), '{}'::jsonb)
    FROM pg_catalog.jsonb_each(private.cy_enseignants_detail(p_demandes)) x
$f$;

-- Pour une notification : le meme detail, ou rien. Une panne de ce calcul ne retient jamais une notification ; sans nombre,
-- elle garde sa phrase ordinaire.
CREATE OR REPLACE FUNCTION private.cy_enseignants_ou_rien(p_demandes uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $f$
BEGIN
  RETURN private.cy_enseignants_detail(p_demandes);
EXCEPTION WHEN query_canceled OR OTHERS THEN
  RAISE WARNING 'nombres d''enseignants illisibles : %', SQLERRM;
  RETURN '{}'::jsonb;
END;
$f$;
REVOKE ALL ON FUNCTION private.cy_enseignants_ou_rien(uuid[]) FROM PUBLIC, anon, authenticated;

DO $m$
DECLARE v record; r record; v_def text; v_droits text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('private.of_nombres_profil(text,text,jsonb)', '58c643bf587427b1d1e2c095ed617b6d', 'c683c9b854dc1ff94e8c6cee43e62f9b'),
    ('public.demandes_par_creneau_direction(text,integer)', 'ea65caf588adcf02ba885e96455bb551', '8b4f9ca1e9b7af288d719dc2f64cd954'),
    ('public.demandes_creneaux_direction(text,text,integer)', '86173b2a0915b3f51695d31eed6be29d', 'd8a8f349d8f8bb5558f3af7d6074cf3b'),
    ('private.cy_nouvelle_demande(uuid)', 'fdea723f342249c4ba4ac29341bfa6c5', 'e416ff4f08946580e23e107c772504cf'),
    ('private.cy_verifier_seuil(uuid)', 'c86ae95ffc32d4600c62fa0766a6cc9f', '7e38eb373e04445ba118895331d6fce4'),
    ('private.cy_tache_horaire()', 'a85a21c7cf891e3cfe12f9c89eddd8f2', 'a1d234ca136fa16b3fc4322db454a8de')) x(f, avant, apres) LOOP
    SELECT pg_catalog.pg_get_functiondef(p.oid), p.proacl::text INTO v_def, v_droits
      FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f) AND pg_catalog.md5(p.prosrc) = v.avant;
    -- Deja a jour : rien a refaire.
    CONTINUE WHEN v_def IS NULL;
    FOR r IN SELECT x.* FROM (VALUES
    (1, 'private.of_nombres_profil(text,text,jsonb)', $a$    SELECT e.jeton, p.lang, pg_catalog.bit_count(e.qui & p.qui)::integer AS n
      FROM elig e CROSS JOIN parle p
$a$,
$b$    SELECT e.jeton, p.lang, pg_catalog.bit_count(e.qui & p.qui)::integer AS n,
           pg_catalog.bit_count(e.qui & p.qui & recrutes.qui)::integer AS nr
      FROM elig e CROSS JOIN parle p CROSS JOIN recrutes
$b$),
    (2, 'private.of_nombres_profil(text,text,jsonb)', $a$           pg_catalog.jsonb_object_agg(n.lang, n.n) AS par
$a$,
$b$           pg_catalog.jsonb_object_agg(n.lang, n.n) AS par, pg_catalog.jsonb_object_agg(n.lang, n.nr) AS par_actifs
$b$),
    (3, 'private.of_nombres_profil(text,text,jsonb)', $a$           'nb_langues', coalesce(p.nl, 0),
$a$,
$b$           -- Les deux parts de ce nombre, pour la direction seulement : les enseignants recrutes, les candidats a recevoir.
           'nb_actifs', CASE WHEN c.langue IS NOT NULL THEN least(coalesce((p.par_actifs ->> c.langue)::integer, 0), 21) END,
           'nb_candidats', CASE WHEN c.langue IS NOT NULL THEN
              least(coalesce((p.par ->> c.langue)::integer - (p.par_actifs ->> c.langue)::integer, 0), 21) END,
           'nb_langues', coalesce(p.nl, 0),
$b$),
    (4, 'public.demandes_par_creneau_direction(text,integer)', $a$  v_ens := private.cy_enseignants(coalesce($a$,
$b$  v_ens := private.cy_enseignants_detail(coalesce($b$),
    (5, 'public.demandes_par_creneau_direction(text,integer)', $a$(v_ens ->> g.rep::text)::integer$a$,
$b$(v_ens -> g.rep::text ->> 'n')::integer$b$),
    (6, 'public.demandes_par_creneau_direction(text,integer)', $a$           'enseignants_possibles', o.ens,
$a$,
$b$           'enseignants_possibles', o.ens,
           'enseignants_actifs', coalesce((v_ens -> o.rep::text ->> 'actifs')::integer, 0),
           'candidats_a_recevoir', coalesce((v_ens -> o.rep::text ->> 'candidats')::integer, 0),
$b$),
    (7, 'public.demandes_creneaux_direction(text,text,integer)', $a$  v_ens := private.cy_enseignants(ARRAY($a$,
$b$  v_ens := private.cy_enseignants_detail(ARRAY($b$),
    (8, 'public.demandes_creneaux_direction(text,text,integer)', $a$CASE WHEN d.etat = 'envoyee' THEN coalesce((v_ens ->> d.id::text)::integer, 0) END,
$a$,
$b$CASE WHEN d.etat = 'envoyee' THEN coalesce((v_ens -> d.id::text ->> 'n')::integer, 0) END,
               'enseignants_actifs', CASE WHEN d.etat = 'envoyee' THEN coalesce((v_ens -> d.id::text ->> 'actifs')::integer, 0) END,
               'candidats_a_recevoir', CASE WHEN d.etat = 'envoyee' THEN coalesce((v_ens -> d.id::text ->> 'candidats')::integer, 0) END,
$b$),
    (9, 'public.demandes_creneaux_direction(text,text,integer)', $a$                  coalesce((v_ens ->> d.id::text)::integer, 0)
$a$,
$b$                  coalesce((v_ens -> d.id::text ->> 'n')::integer, 0)
$b$),
    (10, 'private.cy_nouvelle_demande(uuid)', $a$  v_n integer := 0;
$a$,
$b$  v_n integer := 0;
  v_ens jsonb;
$b$),
    (11, 'private.cy_nouvelle_demande(uuid)', $a$  FOR v_p IN SELECT d FROM private.cy_direction() d LOOP
$a$,
$b$  -- Une demande seule dit si un enseignant actif tient son creneau, ou seulement des candidats a recevoir (25/12/2026).
  v_ens := private.cy_enseignants_ou_rien(ARRAY[p_demande]) -> p_demande::text;
  FOR v_p IN SELECT d FROM private.cy_direction() d LOOP
$b$),
    (12, 'private.cy_nouvelle_demande(uuid)', $a$         SET params = n.params || pg_catalog.jsonb_build_object(
$a$,
$b$         SET params = n.params - 'actifs' - 'candidats' || pg_catalog.jsonb_build_object(
$b$),
    (13, 'private.cy_nouvelle_demande(uuid)', $a$'derniere_le', private.cy_iso(pg_catalog.now()), 'portee', 'direction'),
$a$,
$b$'derniere_le', private.cy_iso(pg_catalog.now()), 'portee', 'direction')
               || coalesce(v_ens - 'n', '{}'::jsonb),
$b$),
    (14, 'private.cy_verifier_seuil(uuid)', $a$private.cy_creneau_paris(v_d.jours, v_d.heures, v_d.fuseau_iana)),
$a$,
$b$private.cy_creneau_paris(v_d.jours, v_d.heures, v_d.fuseau_iana))
        || coalesce((private.cy_enseignants_ou_rien(ARRAY[p_demande]) -> p_demande::text) - 'n', '{}'::jsonb),
$b$),
    (15, 'private.cy_tache_horaire()', $a$GROUP BY v.cle HAVING pg_catalog.count(*) >= v_seuil) s))
$a$,
$b$GROUP BY v.cle HAVING pg_catalog.count(*) >= v_seuil) s),
             -- Les creneaux demandes sans enseignant actif, avec ou sans candidat (25/12/2026).
             'creneaux_sans_actif', (SELECT pg_catalog.count(*) FROM pg_catalog.jsonb_each(private.cy_enseignants_ou_rien(ARRAY(
                                       SELECT DISTINCT ON (v.cle) v.id FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v
                                        WHERE v.cle IS NOT NULL ORDER BY v.cle, v.cree_le, v.id))) e
                                      WHERE (e.value ->> 'actifs')::integer = 0))
$b$)) x(n, f, repere, neuf) WHERE x.f = v.f ORDER BY x.n LOOP
      IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, r.repere), 1) <> 2 THEN
        RAISE EXCEPTION 'candidats a recevoir : le passage % est introuvable dans %, rien n''est installe', r.n, v.f;
      END IF;
      v_def := pg_catalog.replace(v_def, r.repere, r.neuf);
    END LOOP;
    EXECUTE v_def;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f)
                     AND pg_catalog.md5(p.prosrc) = v.apres AND p.proacl::text = v_droits) THEN
      RAISE EXCEPTION 'candidats a recevoir : % n''est pas la version essayee, rien n''est installe', v.f;
    END IF;
  END LOOP;
END
$m$;
