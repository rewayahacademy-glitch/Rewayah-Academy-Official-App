-- LOT 3 (13/12/2026) : la page Eleves, une liste par situation (PLAN-MAITRE-2026-12-13 §2, lot 3 ;
-- INVENTAIRE-ACTIONS-2026-12-13 lignes 20, 21, 23, 24, 49, 65, 71, 72, 73, 86). Aucune donnee de personne ici.
--
-- Ce que l'ecran ne peut pas calculer, le serveur le rend, une seule fois :
--   1. private.ge_demande_en_cours(eleve) : la date de la plus ancienne demande d'horaire encore vivante (demande de la
--      vitrine `envoyee`, creneau personnalise en attente de quota, horaire insatisfait en attente). Une seule lecture,
--      pour la liste, les compteurs et le resume du matin.
--   2. private.ge_fuseau_a_confirmer(foyer) : la regle du lot 1-B (`diagnostics_eleves_direction`, ligne 73) sortie dans
--      une fonction, lue par le diagnostic, par la ligne d'un eleve et par le filtre de la liste.
--   3. private.ge_compteurs_situations(jour) : le nombre d'eleves de chaque situation, lu par la barre (compteurs),
--      les onglets de la page Eleves, le tableau de bord et le resume du matin. Memes regles que la liste.
--
-- Les situations (une liste chacune, chaque eleve dans une seule) :
--   a_placer  : accepte, sans classe, aucune demande d'horaire vivante (a placer par la direction, ou a relancer) ;
--   demandes  : accepte, sans classe, une demande d'horaire vivante (la classe se forme) ;
--   bloques   : phase `suspendu` (acces coupe, place gardee : ETUDE-DOMAINE.md:78) ; vue serveur `suspendus` ;
--   en_classe, en_pause (pause ou vacances), partis : les phases de private.ge_phase.
--
-- Retouches PAR ANCRAGE (corps relus sur la pile locale de main au 13/12/2026, lot 1-B compris, empreintes verifiees) :
--   * public.lister_eleves : vues `a_placer` et `demandes` ; comptes de test exclus (ligne 71 : « exclus partout », la
--     meme liste que les compteurs de la barre, qui les excluaient deja) ; recherche par telephone (titulaire ou eleve,
--     chiffres seulement, avec la capacite `eleves.voir_contact`, comme le courriel) ; filtre `fuseauAConfirmer` ; sur
--     chaque ligne : situation, demandeLe, langue (langue de cours, lecture unique du lot 1-B), fuseau du foyer,
--     fuseauAConfirmer, responsable (meme forme que lister_familles).
--   * public.compteurs_gestion_eleves : `eleves.situations`.
--   * public.diagnostics_eleves_direction : lit private.ge_fuseau_a_confirmer (meme resultat).
--   * private.cy_tache_horaire : le resume du matin dit aussi les eleves a placer et bloques, et part s'il y en a.
-- Additive : aucune donnee modifiee, aucun effacement. Sans BEGIN ni COMMIT.

DO $preflight$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('public.lister_eleves(text,text,jsonb,text,text,integer)', '1d18c951a0002c57c96426999ed4ee0e'),
    ('public.compteurs_gestion_eleves()', '7c339e56a52f31f66f300ba80d620efa'),
    ('public.diagnostics_eleves_direction()', 'd18840d893cd793f36a1c50cb1384136'),
    ('private.cy_tache_horaire()', 'a4a44fb6e336507ea8528a0b7a9dbdb4')) t(signature, empreinte)
  LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.signature))
       IS DISTINCT FROM v.empreinte THEN
      RAISE EXCEPTION 'LOT3 : % a change depuis la relecture du 13/12 (attendu md5 %), relire', v.signature, v.empreinte;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'LOT3 : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- 1. La demande d'horaire vivante d'un eleve.
CREATE OR REPLACE FUNCTION private.ge_demande_en_cours(p_eleve uuid)
RETURNS timestamptz
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- Les trois sources de private.cy_base(), dans leur etat vivant : une demande de la vitrine envoyee, un creneau
  -- personnalise en attente de quota, un horaire insatisfait en attente. La plus ancienne date.
  SELECT pg_catalog.min(x.le) FROM (
    SELECT d.created_at AS le FROM public.demandes_horaires_famille d
     WHERE d.eleve_id = p_eleve AND d.etat = 'envoyee'
    UNION ALL
    SELECT q.created_at FROM public.demandes_creneau_personnalise q
     WHERE q.eleve_id = p_eleve AND q.etat = 'en_attente_quota'
    UNION ALL
    SELECT m.created_at FROM public.matching_requests m
     WHERE m.subject_profile_id = p_eleve AND m.kind = 'horaire_insatisfait' AND m.status = 'pending') x;
$function$;
REVOKE ALL ON FUNCTION private.ge_demande_en_cours(uuid) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.ge_demande_en_cours(uuid) IS
  'LOT3 : date de la plus ancienne demande d''horaire vivante d''un eleve (nulle : aucune). Separe « A placer » de « Demandes ».';

-- 2. Le fuseau d'un foyer a confirmer (regle du lot 1-B, ligne 73).
CREATE OR REPLACE FUNCTION private.ge_fuseau_a_confirmer(p_foyer uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- « Europe/Paris » est la valeur par defaut de la colonne : seule une demande d'horaire ou une candidature avec
  -- fuseau la confirme.
  SELECT coalesce((
    SELECT h.timezone = 'Europe/Paris'
           AND NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille d
                             JOIN public.profiles m ON m.id = d.eleve_id
                            WHERE m.household_id = h.id)
           AND NOT EXISTS (SELECT 1 FROM public.candidatures c
                            WHERE c.profile_id = h.primary_guardian_id AND c.fuseau_iana IS NOT NULL)
      FROM public.households h
     WHERE h.id = p_foyer AND h.deleted_at IS NULL), false);
$function$;
REVOKE ALL ON FUNCTION private.ge_fuseau_a_confirmer(uuid) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.ge_fuseau_a_confirmer(uuid) IS
  'LOT3 : vrai si le fuseau du foyer est la valeur par defaut que rien ne confirme (ligne 73). Lu par la liste Eleves et le diagnostic.';

-- 3. Les compteurs des situations.
CREATE OR REPLACE FUNCTION private.ge_compteurs_situations(p_jour date)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  WITH t AS (SELECT private.moteur_comptes_test() AS ids),
  e AS (
    SELECT e.eleve_id, e.phase,
           CASE WHEN e.phase = 'accepte_sans_classe' THEN private.ge_demande_en_cours(e.eleve_id) END AS demande
      FROM private.ge_eleves_phases(p_jour) e, t
     WHERE e.officiel AND NOT (e.eleve_id = ANY (t.ids)))
  SELECT pg_catalog.jsonb_build_object(
    'aPlacer', pg_catalog.count(*) FILTER (WHERE e.phase = 'accepte_sans_classe' AND e.demande IS NULL)::integer,
    'demandes', pg_catalog.count(*) FILTER (WHERE e.phase = 'accepte_sans_classe' AND e.demande IS NOT NULL)::integer,
    'bloques', pg_catalog.count(*) FILTER (WHERE e.phase = 'suspendu')::integer,
    'enClasse', pg_catalog.count(*) FILTER (WHERE e.phase = 'en_classe')::integer,
    'enPause', pg_catalog.count(*) FILTER (WHERE e.phase = 'en_pause')::integer,
    'partis', pg_catalog.count(*) FILTER (WHERE e.phase = 'parti')::integer,
    'tous', pg_catalog.count(*) FILTER (WHERE e.phase <> 'parti')::integer)
    FROM e;
$function$;
REVOKE ALL ON FUNCTION private.ge_compteurs_situations(date) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.ge_compteurs_situations(date) IS
  'LOT3 : le nombre d''eleves officiels (hors comptes de test) de chaque situation de la page Eleves.';

DO $patch$
DECLARE
  v_def text;
BEGIN
  -- La liste.
  v_def := pg_catalog.pg_get_functiondef('public.lister_eleves(text,text,jsonb,text,text,integer)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '  v_res jsonb;
BEGIN',
    '  v_res jsonb;
  -- LOT3 : les comptes de test, lus une fois (ligne 71) ; les chiffres d''une recherche qui a la forme d''un numero.
  v_tests uuid[] := private.moteur_comptes_test();
  v_chiffres text := CASE WHEN coalesce(p_recherche, '''') ~ ''^[0-9 +().-]+$''
                          THEN pg_catalog.regexp_replace(p_recherche, ''[^0-9]'', '''', ''g'') END;
BEGIN', 1, 'declarations');
  v_def := pg_temp.remplacer(v_def,
    'IF v_vue NOT IN (''tous'', ''sans_classe'', ''en_classe'', ''en_pause'', ''suspendus'', ''partis'') THEN',
    'IF v_vue NOT IN (''tous'', ''sans_classe'', ''a_placer'', ''demandes'', ''en_classe'', ''en_pause'', ''suspendus'', ''partis'') THEN',
    1, 'vues');
  v_def := pg_temp.remplacer(v_def,
    '     WHERE b.officiel
',
    '     WHERE b.officiel AND NOT (b.eleve_id = ANY (v_tests))
', 1, 'tests');
  v_def := pg_temp.remplacer(v_def,
    '            OR v_vue = ''sans_classe'' AND b.phase = ''accepte_sans_classe''',
    '            OR v_vue = ''sans_classe'' AND b.phase = ''accepte_sans_classe''
            OR v_vue = ''a_placer'' AND b.phase = ''accepte_sans_classe'' AND private.ge_demande_en_cours(b.id) IS NULL
            OR v_vue = ''demandes'' AND b.phase = ''accepte_sans_classe'' AND private.ge_demande_en_cours(b.id) IS NOT NULL',
    1, 'situations');
  v_def := pg_temp.remplacer(v_def,
    '       AND (v_foyer IS NULL OR b.foyer_id = v_foyer)',
    '       AND (v_foyer IS NULL OR b.foyer_id = v_foyer)
       AND (NOT coalesce((v_filtre ->> ''fuseauAConfirmer'')::boolean, false)
            OR (b.foyer_id IS NOT NULL AND private.ge_fuseau_a_confirmer(b.foyer_id)))', 1, 'filtre fuseau');
  v_def := pg_temp.remplacer(v_def,
    '               ELSE false END)',
    '               ELSE false END
            OR CASE WHEN v_contact AND pg_catalog.length(coalesce(v_chiffres, '''')) >= 4 THEN EXISTS (
                 SELECT 1 FROM public.candidatures c
                   JOIN public.candidature_contacts k ON k.candidature_id = c.id
                  WHERE c.type_code IN (''famille'', ''eleve_adulte'') AND c.profile_id IN (b.titulaire_id, b.id)
                    AND pg_catalog.strpos(pg_catalog.regexp_replace(coalesce(k.telephone, k.telephone_brut, ''''),
                                                                    ''[^0-9]'', '''', ''g''), v_chiffres) > 0)
               ELSE false END)', 1, 'telephone');
  v_def := pg_temp.remplacer(v_def,
    '               ''entreLe'', x.entre,',
    '               ''entreLe'', x.entre,
               ''situation'', CASE x.phase
                                WHEN ''accepte_sans_classe'' THEN
                                  CASE WHEN private.ge_demande_en_cours(x.id) IS NULL THEN ''a_placer'' ELSE ''demandes'' END
                                WHEN ''suspendu'' THEN ''bloques''
                                WHEN ''en_pause'' THEN ''en_pause''
                                WHEN ''en_classe'' THEN ''en_classe''
                                WHEN ''parti'' THEN ''partis'' END,
               ''demandeLe'', CASE WHEN x.phase = ''accepte_sans_classe'' THEN private.ge_demande_en_cours(x.id) END,
               ''langue'', private.eleve_langue_cours(x.id),
               ''fuseau'', (SELECT h.timezone FROM public.households h WHERE h.id = x.foyer_id),
               ''fuseauAConfirmer'', x.foyer_id IS NOT NULL AND private.ge_fuseau_a_confirmer(x.foyer_id),
               ''responsable'', (SELECT pg_catalog.jsonb_build_object(
                                   ''id'', r.responsable_id,
                                   ''nom'', CASE WHEN v_masque THEN NULL ELSE private.ge_par(r.responsable_id) END)
                                   FROM private.foyer_responsables r
                                  WHERE r.foyer_id = x.foyer_id AND r.clos_le IS NULL LIMIT 1),', 1, 'ligne');
  EXECUTE v_def;

  -- Les compteurs de la barre : les situations.
  v_def := pg_catalog.pg_get_functiondef('public.compteurs_gestion_eleves()'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '''eleves'', v_ele,',
    '''eleves'', v_ele || pg_catalog.jsonb_build_object(''situations'', private.ge_compteurs_situations(v_jour)),',
    1, 'compteurs');
  EXECUTE v_def;

  -- Le diagnostic lit la meme regle du fuseau.
  v_def := pg_catalog.pg_get_functiondef('public.diagnostics_eleves_direction()'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '             WHERE h.deleted_at IS NULL AND h.timezone = ''Europe/Paris''
               AND NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille d
                                 JOIN public.profiles m ON m.id = d.eleve_id
                                WHERE m.household_id = h.id)
               AND NOT EXISTS (SELECT 1 FROM public.candidatures c
                                WHERE c.profile_id = h.primary_guardian_id AND c.fuseau_iana IS NOT NULL)),',
    '             WHERE h.deleted_at IS NULL AND private.ge_fuseau_a_confirmer(h.id)),', 1, 'diagnostic fuseau');
  EXECUTE v_def;

  -- Le resume du matin parle aussi des eleves (ligne 24).
  v_def := pg_catalog.pg_get_functiondef('private.cy_tache_horaire()'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '             ''jour'', v_jour,',
    '             ''jour'', v_jour,
             ''eleves'', private.ge_compteurs_situations(private.ge_jour()),', 1, 'resume eleves');
  v_def := pg_temp.remplacer(v_def,
    '       + (v_res ->> ''nouvelles_24h'')::integer > 0 THEN',
    '       + (v_res ->> ''nouvelles_24h'')::integer
       + coalesce((v_res -> ''eleves'' ->> ''aPlacer'')::integer, 0)
       + coalesce((v_res -> ''eleves'' ->> ''bloques'')::integer, 0) > 0 THEN', 1, 'resume envoi');
  EXECUTE v_def;
END
$patch$;

-- Apres : proprietaire, SECURITY DEFINER, search_path et droits inchanges (CREATE OR REPLACE les garde) ; preuve.
DO $postflight$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('public.lister_eleves(text,text,jsonb,text,text,integer)'),
    ('public.compteurs_gestion_eleves()'),
    ('public.diagnostics_eleves_direction()'),
    ('private.cy_tache_horaire()'),
    ('private.ge_demande_en_cours(uuid)'),
    ('private.ge_fuseau_a_confirmer(uuid)'),
    ('private.ge_compteurs_situations(date)')) t(signature)
  LOOP
    IF NOT (SELECT p.prosecdef AND 'search_path=""' = ANY (p.proconfig)
              FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.signature)) THEN
      RAISE EXCEPTION 'LOT3 : % sans SECURITY DEFINER ou search_path vide', v.signature;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('authenticated', 'private.ge_compteurs_situations(date)', 'EXECUTE') THEN
    RAISE EXCEPTION 'LOT3 : private.ge_compteurs_situations ne doit pas etre appelable par authenticated';
  END IF;
END
$postflight$;
