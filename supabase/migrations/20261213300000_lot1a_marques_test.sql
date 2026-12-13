-- LOT 1-A (13/12/2026), lignes 2 et 71 de docs/current/GESTION-ELEVES/INVENTAIRE-ACTIONS-2026-12-13.md : comptes et
-- classes de test marques UNE fois, par un geste de la direction journalise, et exclus des demandes, des compteurs de la
-- direction et (fichier 20261213300100) de la vitrine.
--
-- Inventaire avant d'ecrire (13/12/2026) : aucune marque de test n'existe. Ni colonne (is_test, est_test, compte_test,
-- demo, essai, fictif : aucune dans public, private, app_private, relu en production en lecture seule), ni table, ni
-- reglage. Les classes et comptes de test ne se reconnaissent aujourd'hui qu'a leur nom, ce qu'on ne code pas.
--
-- Pourquoi une table privee et pas une colonne booleenne sur profiles et groupes : `authenticated` a le droit UPDATE sur
-- toute la table profiles, avec la politique profiles_self_update ; une colonne `est_test` y serait modifiable par la
-- personne elle-meme. La table private.marques_test n'est lisible par aucun role client (schema prive, aucun GRANT), et
-- ne s'ecrit que par public.marquer_test, sous la capacite reglages.generaux (super administrateur par defaut, delegable).
--
-- Regles :
--   * un compte est de test s'il est marque, ou si le titulaire de son foyer l'est (les enfants d'un tuteur de test) ;
--   * une classe est de test si elle est marquee, ou si son enseignant attitre est un compte de test.
--
-- Exclusions posees ici (retouches par ancrage, chaque ancre trouvee une fois, sinon arret) :
--   * private.cy_base : les demandes d'un compte de test ne sont plus dans la file de la direction ;
--   * private.cy_vivantes : ni dans les regroupements, les seuils, la vitrine (demandes par creneau), ni dans
--     creer_classe_depuis_demandes (qui ne lit que des demandes vivantes) ;
--   * public.compteurs_gestion_eleves : eleves (sans classe, en pause, suspendus, a suivre), demandes a ouvrir, seances
--     reportees et classes a surveiller, hors comptes et classes de test.
-- Le moteur (private.moteur_*, public.classes_conseillees) n'est PAS touche : un autre lot y travaille. Il devra appeler
-- private.est_classe_test dans private.moteur_classes (ou moteur_candidats) et private.est_compte_test dans
-- private.moteur_sujets en mode liste.
--
-- Additif : une table, trois fonctions, une ligne du catalogue des gestes, trois retouches de fonctions.
-- MOTS D'EFFACEMENT : 0. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code executable.

DO $preflight$
DECLARE
  v_ligne record;
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_conclure(text,uuid,jsonb,text,jsonb,jsonb,text,uuid,uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regclass('private.gestes_catalogue') IS NULL
     OR NOT EXISTS (SELECT 1 FROM private.capacites_catalogue c WHERE c.code = 'reglages.generaux') THEN
    RAISE EXCEPTION 'LOT1A-TEST : le socle des gestes (GE) est absent';
  END IF;
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('private.cy_base()', '580bbd5a108112700629f4e4d97b4e44'),
      ('private.cy_vivantes(text,text,text,text)', '8e0865e9effd1660e8f1ed28a014c06e'),
      ('public.compteurs_gestion_eleves()', '6edac72e903d9ab09d1f51263dc78f26')
    ) AS t(signature, empreinte)
  LOOP
    IF pg_catalog.to_regprocedure(v_ligne.signature) IS NULL THEN
      RAISE EXCEPTION 'LOT1A-TEST : % est absente', v_ligne.signature;
    END IF;
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature)) IS DISTINCT FROM v_ligne.empreinte THEN
      RAISE EXCEPTION 'LOT1A-TEST : % n''est plus celle relue le 13/12 (md5 %), relire avant d''installer',
        v_ligne.signature, v_ligne.empreinte;
    END IF;
  END LOOP;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La marque
-- ---------------------------------------------------------------------------
-- Une ligne par marque posee ; la retirer la ferme (retiree_le), jamais d'effacement : l'historique reste.
CREATE TABLE IF NOT EXISTS private.marques_test (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  sorte text NOT NULL CHECK (sorte IN ('compte', 'classe')),
  objet_id uuid NOT NULL,
  pose_par uuid NOT NULL REFERENCES public.profiles(id),
  pose_le timestamptz NOT NULL DEFAULT pg_catalog.now(),
  motif text NOT NULL CHECK (pg_catalog.length(motif) BETWEEN 3 AND 500),
  retiree_par uuid REFERENCES public.profiles(id),
  retiree_le timestamptz,
  retrait_motif text CHECK (retrait_motif IS NULL OR pg_catalog.length(retrait_motif) BETWEEN 3 AND 500),
  CHECK ((retiree_le IS NULL) = (retiree_par IS NULL) AND (retiree_le IS NULL) = (retrait_motif IS NULL))
);
CREATE UNIQUE INDEX IF NOT EXISTS marques_test_active_uniq ON private.marques_test (sorte, objet_id) WHERE retiree_le IS NULL;
ALTER TABLE private.marques_test ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.marques_test FROM PUBLIC;
REVOKE ALL ON TABLE private.marques_test FROM anon;
REVOKE ALL ON TABLE private.marques_test FROM authenticated;
COMMENT ON TABLE private.marques_test IS
  'LOT1-A (13/12/2026) : comptes et classes de test, marques une fois par public.marquer_test (journal ge_journal). Lue par private.est_compte_test et private.est_classe_test. Aucun acces client.';

CREATE OR REPLACE FUNCTION private.est_compte_test(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT p_profil IS NOT NULL AND (
    EXISTS (SELECT 1 FROM private.marques_test m WHERE m.sorte = 'compte' AND m.objet_id = p_profil AND m.retiree_le IS NULL)
    OR EXISTS (SELECT 1 FROM public.profiles p
                 JOIN public.households h ON h.id = p.household_id
                 JOIN private.marques_test m ON m.sorte = 'compte' AND m.objet_id = h.primary_guardian_id AND m.retiree_le IS NULL
                WHERE p.id = p_profil));
$f$;
REVOKE ALL ON FUNCTION private.est_compte_test(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION private.est_compte_test(uuid) FROM anon;
COMMENT ON FUNCTION private.est_compte_test(uuid) IS
  'LOT1-A : vrai si le compte est marque de test, ou si le titulaire de son foyer l''est.';

CREATE OR REPLACE FUNCTION private.est_classe_test(p_classe uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT p_classe IS NOT NULL AND (
    EXISTS (SELECT 1 FROM private.marques_test m WHERE m.sorte = 'classe' AND m.objet_id = p_classe AND m.retiree_le IS NULL)
    OR EXISTS (SELECT 1 FROM public.groupes g
                WHERE g.id = p_classe AND g.teacher_id IS NOT NULL AND private.est_compte_test(g.teacher_id)));
$f$;
REVOKE ALL ON FUNCTION private.est_classe_test(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION private.est_classe_test(uuid) FROM anon;
COMMENT ON FUNCTION private.est_classe_test(uuid) IS
  'LOT1-A : vrai si la classe est marquee de test, ou si son enseignant attitre est un compte de test.';

-- ---------------------------------------------------------------------------
-- 2. Le geste de la direction : marquer, ou retirer la marque
-- ---------------------------------------------------------------------------
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('marquer_test', 'reglages.generaux', 'reglages',
   'Marquer un compte ou une classe comme compte de test (ou retirer la marque) : exclu des demandes, de la vitrine et des compteurs',
   '[{"nom":"p_sorte","type":"text","requis":true,"sens":"compte ou classe"},{"nom":"p_objet","type":"uuid","requis":true,"sens":"le compte ou la classe"},{"nom":"p_test","type":"boolean","requis":true,"sens":"vrai pour marquer, faux pour retirer la marque"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'LOT1-A')
ON CONFLICT (nom) DO NOTHING;

CREATE OR REPLACE FUNCTION public.marquer_test(p_sorte text, p_objet uuid, p_test boolean, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_o jsonb;
  v_cible text;
  v_avant boolean;
BEGIN
  v_o := private.ge_ouvrir('marquer_test', p_cle,
           pg_catalog.jsonb_build_object('sorte', p_sorte, 'objet', p_objet, 'test', p_test), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_sorte IS NULL OR p_sorte NOT IN ('compte', 'classe') OR p_objet IS NULL OR p_test IS NULL THEN
    RETURN private.ge_refuser('marquer_test', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', CASE WHEN p_objet IS NULL THEN 'p_objet'
                                                         WHEN p_test IS NULL THEN 'p_test' ELSE 'p_sorte' END),
             'reglage', NULL);
  END IF;
  IF p_sorte = 'compte' THEN
    SELECT CASE WHEN p.role = 'student' THEN 'eleve' ELSE 'collaborateur' END INTO v_cible
      FROM public.profiles p WHERE p.id = p_objet;
  ELSE
    SELECT 'classe' INTO v_cible FROM public.groupes g WHERE g.id = p_objet;
  END IF;
  IF v_cible IS NULL THEN
    RETURN private.ge_refuser('marquer_test', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('sorte', p_sorte), 'reglage', NULL);
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('lot1a:test:' || p_sorte || ':' || p_objet::text, 0));
  v_avant := EXISTS (SELECT 1 FROM private.marques_test m
                      WHERE m.sorte = p_sorte AND m.objet_id = p_objet AND m.retiree_le IS NULL);
  IF p_test AND NOT v_avant THEN
    INSERT INTO private.marques_test (sorte, objet_id, pose_par, motif)
    VALUES (p_sorte, p_objet, (v_o ->> 'acteur')::uuid, v_o ->> 'motif');
  ELSIF NOT p_test AND v_avant THEN
    -- Retirer la marque : la ligne est fermee, jamais effacee.
    UPDATE private.marques_test
       SET retiree_par = (v_o ->> 'acteur')::uuid, retiree_le = pg_catalog.now(), retrait_motif = v_o ->> 'motif'
     WHERE sorte = p_sorte AND objet_id = p_objet AND retiree_le IS NULL;
  END IF;
  RETURN private.ge_conclure('marquer_test', p_cle, v_o,
           CASE WHEN p_test = v_avant THEN 'deja_fait' ELSE 'fait' END, '{}'::jsonb,
           pg_catalog.jsonb_build_object('sorte', p_sorte, 'objet', p_objet, 'test', p_test),
           v_cible, p_objet, NULL, v_o ->> 'motif',
           pg_catalog.jsonb_build_object('sorte', p_sorte, 'test', p_test, 'avant', v_avant));
END;
$f$;

REVOKE ALL ON FUNCTION public.marquer_test(text,uuid,boolean,text,uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.marquer_test(text,uuid,boolean,text,uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.marquer_test(text,uuid,boolean,text,uuid) TO authenticated;
COMMENT ON FUNCTION public.marquer_test(text,uuid,boolean,text,uuid) IS
  'LOT1-A (13/12/2026) : marque un compte ou une classe de test (p_test vrai) ou retire la marque (faux). Capacite reglages.generaux, motif, cle d''idempotence, journal ge_journal. Reponse uniforme GE.';

-- ---------------------------------------------------------------------------
-- 3. Exclusions, par ancrage sur la definition en vigueur
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION pg_temp.lot1a_remplacer(p_def text, p_avant text, p_apres text, p_nom text, p_fois integer DEFAULT 1)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> p_fois THEN
    RAISE EXCEPTION 'LOT1A : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_fois;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- cy_base : la file de la direction, sans les demandes d'un compte de test.
DO $cy_base$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.cy_base()'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'    FROM public.demandes_horaires_famille d\n  UNION ALL',
    E'    FROM public.demandes_horaires_famille d\n   WHERE NOT private.est_compte_test(d.eleve_id)\n  UNION ALL', 'cy_base demandes');
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'   WHERE m.kind = ''horaire_insatisfait''',
    E'   WHERE m.kind = ''horaire_insatisfait'' AND NOT private.est_compte_test(m.subject_profile_id)', 'cy_base avant vitrine');
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'    FROM public.demandes_creneau_personnalise q;',
    E'    FROM public.demandes_creneau_personnalise q\n   WHERE NOT private.est_compte_test(q.eleve_id);', 'cy_base quota');
  EXECUTE v_def;
END
$cy_base$;

-- cy_vivantes : ni seuil, ni regroupement, ni vitrine, ni creation de classe avec la demande d'un compte de test.
DO $cy_vivantes$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.cy_vivantes(text,text,text,text)'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'     WHERE d.etat = ''envoyee''\n',
    E'     WHERE d.etat = ''envoyee''\n       AND NOT private.est_compte_test(d.eleve_id)\n', 'cy_vivantes');
  EXECUTE v_def;
END
$cy_vivantes$;

-- compteurs_gestion_eleves : les badges de la direction, sans comptes ni classes de test.
DO $compteurs$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.compteurs_gestion_eleves()'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'     WHERE e.officiel;',
    E'     WHERE e.officiel AND NOT private.est_compte_test(e.eleve_id);', 'compteurs eleves');
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'                   WHERE d.etat = ''envoyee''\n',
    E'                   WHERE d.etat = ''envoyee'' AND NOT private.est_compte_test(d.eleve_id)\n', 'compteurs a ouvrir');
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'JOIN public.groupes g ON g.id = sr.groupe_id AND g.ended_at IS NULL\n',
    E'JOIN public.groupes g ON g.id = sr.groupe_id AND g.ended_at IS NULL AND NOT private.est_classe_test(g.id)\n',
    'compteurs seances reportees');
  v_def := pg_temp.lot1a_remplacer(v_def,
    E'FROM private.cl_etat(v_jour) e WHERE e.a_surveiller)',
    E'FROM private.cl_etat(v_jour) e WHERE e.a_surveiller AND NOT private.est_classe_test(e.id))',
    'compteurs a surveiller');
  EXECUTE v_def;
END
$compteurs$;

-- Postflight : chaque retouche est en place, les droits sont ceux attendus.
DO $postflight$
BEGIN
  IF pg_catalog.pg_get_functiondef('private.cy_base()'::pg_catalog.regprocedure) NOT LIKE '%est_compte_test(q.eleve_id)%'
     OR pg_catalog.pg_get_functiondef('private.cy_vivantes(text,text,text,text)'::pg_catalog.regprocedure) NOT LIKE '%est_compte_test(d.eleve_id)%'
     OR pg_catalog.pg_get_functiondef('public.compteurs_gestion_eleves()'::pg_catalog.regprocedure) NOT LIKE '%est_classe_test(e.id)%' THEN
    RAISE EXCEPTION 'LOT1A-TEST : une exclusion manque';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.marquer_test(text,uuid,boolean,text,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.est_compte_test(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.est_classe_test(uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.marquer_test(text,uuid,boolean,text,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'LOT1A-TEST : droits inattendus';
  END IF;
END
$postflight$;
