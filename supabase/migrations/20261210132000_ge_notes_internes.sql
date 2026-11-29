-- GESTION-ELEVES NOTES-INTERNES (29/11/2026) : les notes de la direction sur le dossier d'un eleve.
-- Decision C3 du directeur : « Notes internes : direction seulement, jamais d'information medicale, effacees avec le
-- compte. » Capacite du socle : `eleves.noter` (lecture : `eleves.voir` ET `eleves.noter`).
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE (a lire d'abord)
--  1. « Jamais d'information medicale » n'est PAS verifiable par le serveur : il n'y a que la consigne ecrite dans
--     l'ecran (a ajouter par le lot ecran) et la limite de 2000 signes. Rien n'est detecte.
--  2. La capacite `eleves.noter` etait `disponible = false` dans le catalogue du socle : cette migration la passe a vrai
--     (UPDATE d'une ligne de catalogue, aucune donnee de personne). Par defaut un collaborateur `associe` l'a
--     (`defaut_collaborateur` vrai dans le socle) ; un enseignant ou un comptable ne l'a que si on la lui accorde.
--  3. Code de reponse nouveau a traduire par l'ecran : `non_auteur` (retrait par une autre personne que l'auteur).
--  4. Le « nom d'equipe » de l'auteur = prenom et nom de son profil (aucune table de noms d'equipe n'existe).
--  5. Effacement : `private.cpt_anonymiser` est retouchee PAR ANCRE (une insertion apres la ligne
--     `DELETE FROM public.device_tokens`), corps relu en production en lecture seule le 29/11/2026. Les notes d'un eleve
--     efface sont videes (texte '') et marquees `efface_le`, jamais supprimees physiquement (G1) ; elles ne sont plus
--     listees. Les notes ECRITES PAR un collaborateur efface restent (elles parlent d'eleves) : l'auteur s'affiche alors
--     « Compte supprime ».
--  6. La cle d'idempotence est un `text` (signature demandee) converti en uuid ; un texte qui n'est pas un uuid leve 22023.
--
-- Additif : aucune suppression de donnee. Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_conclure(text,uuid,jsonb,text,jsonb,jsonb,text,uuid,uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_refuser(text,jsonb,text,jsonb,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.exiger_capacite(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_verrouiller(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_foyer_de(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.cpt_anonymiser(uuid)') IS NULL
     OR pg_catalog.to_regclass('private.gestes_catalogue') IS NULL THEN
    RAISE EXCEPTION 'NOTES-INTERNES : installer d''abord le socle (20261210115000_ge_socle.sql)';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.capacites_catalogue c WHERE c.code = 'eleves.noter') THEN
    RAISE EXCEPTION 'NOTES-INTERNES : la capacite eleves.noter manque au catalogue';
  END IF;
END
$preflight$;

-- 1. La table ------------------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS private.notes_eleve (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  eleve_id uuid NOT NULL REFERENCES public.profiles (id),
  auteur_id uuid NOT NULL REFERENCES public.profiles (id),
  texte text NOT NULL,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  retiree_le timestamptz,
  retiree_par uuid REFERENCES public.profiles (id),
  retrait_motif text,
  efface_le timestamptz,
  CONSTRAINT notes_eleve_texte CHECK (
    (efface_le IS NULL AND pg_catalog.length(pg_catalog.btrim(texte)) BETWEEN 1 AND 2000)
    OR (efface_le IS NOT NULL AND texte = '')),
  CONSTRAINT notes_eleve_retrait CHECK (
    (retiree_le IS NULL AND retiree_par IS NULL AND retrait_motif IS NULL)
    OR (retiree_le IS NOT NULL AND retiree_par IS NOT NULL))
);
CREATE INDEX IF NOT EXISTS notes_eleve_liste_idx ON private.notes_eleve (eleve_id, cree_le DESC, id DESC);
ALTER TABLE private.notes_eleve ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.notes_eleve FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON TABLE private.notes_eleve IS
  'NOTES-INTERNES: notes de la direction sur un eleve (decision C3). RLS sans politique, aucun droit API : lue et ecrite par les fonctions public.*_note_eleve seulement. Jamais visible d''une famille, d''un eleve ou d''un enseignant.';

UPDATE private.capacites_catalogue SET disponible = true WHERE code = 'eleves.noter';

-- 2. ajouter_note_eleve ----------------------------------------------------------------------------------
CREATE FUNCTION public.ajouter_note_eleve(p_eleve uuid, p_texte text, p_cle_idempotence text)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_cle uuid;
  v_texte text := pg_catalog.btrim(p_texte);
  v_o jsonb;
  v_id uuid;
BEGIN
  BEGIN
    v_cle := nullif(pg_catalog.btrim(p_cle_idempotence), '')::uuid;
  EXCEPTION WHEN invalid_text_representation THEN
    RAISE EXCEPTION 'cle d''idempotence invalide' USING ERRCODE = '22023';
  END;
  v_o := private.ge_ouvrir('ajouter_note_eleve', v_cle,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'texte', v_texte), NULL, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; END IF;
  IF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;

  IF p_eleve IS NULL OR NOT EXISTS (SELECT 1 FROM public.student_profiles sp WHERE sp.profile_id = p_eleve) THEN
    RETURN private.ge_refuser('ajouter_note_eleve', v_o, 'introuvable',
      pg_catalog.jsonb_build_object('cible', 'eleve'), 'eleve', p_eleve);
  END IF;
  IF v_texte IS NULL OR pg_catalog.length(v_texte) NOT BETWEEN 1 AND 2000 THEN
    RETURN private.ge_refuser('ajouter_note_eleve', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'texte'), 'eleve', p_eleve);
  END IF;

  PERFORM private.ge_verrouiller('eleve', p_eleve);
  INSERT INTO private.notes_eleve (eleve_id, auteur_id, texte)
  VALUES (p_eleve, (v_o ->> 'acteur')::uuid, v_texte)
  RETURNING id INTO v_id;

  -- Le texte n'est jamais copie dans le journal (il part avec le compte).
  RETURN private.ge_conclure('ajouter_note_eleve', v_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('noteId', v_id, 'eleveId', p_eleve),
    'eleve', p_eleve, private.ge_foyer_de(p_eleve), NULL,
    pg_catalog.jsonb_build_object('noteId', v_id, 'taille', pg_catalog.length(v_texte)));
END;
$function$;

-- 3. lister_notes_eleve ----------------------------------------------------------------------------------
CREATE FUNCTION public.lister_notes_eleve(p_eleve uuid, p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid;
  v_super boolean;
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_ts timestamp;
  v_id uuid;
  v_lignes jsonb;
  v_n integer;
  v_suite jsonb;
BEGIN
  PERFORM private.exiger_capacite('eleves.voir');
  v_acteur := private.exiger_capacite('eleves.noter');
  SELECT a.super_admin INTO v_super FROM private.ge_acteur() a;

  IF p_eleve IS NULL OR NOT EXISTS (SELECT 1 FROM public.student_profiles sp WHERE sp.profile_id = p_eleve) THEN
    RETURN private.ge_reponse(false, 'introuvable', pg_catalog.jsonb_build_object('cible', 'eleve'), '{}'::pg_catalog.jsonb);
  END IF;

  IF nullif(pg_catalog.btrim(p_curseur), '') IS NOT NULL THEN
    BEGIN
      v_ts := pg_catalog.split_part(p_curseur, '|', 1)::timestamp;
      v_id := pg_catalog.split_part(p_curseur, '|', 2)::uuid;
    EXCEPTION WHEN OTHERS THEN
      RETURN private.ge_reponse(false, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'curseur'), '{}'::pg_catalog.jsonb);
    END;
  END IF;

  WITH page AS (
    SELECT n.id, n.texte, n.auteur_id, n.cree_le,
           pg_catalog.btrim(coalesce(a.first_name, '') || ' ' || coalesce(a.last_name, '')) AS auteur_nom
      FROM private.notes_eleve n
      LEFT JOIN public.profiles a ON a.id = n.auteur_id
     WHERE n.eleve_id = p_eleve AND n.retiree_le IS NULL AND n.efface_le IS NULL
       AND (v_ts IS NULL OR (n.cree_le AT TIME ZONE 'UTC', n.id) < (v_ts, v_id))
     ORDER BY n.cree_le DESC, n.id DESC
     LIMIT v_taille + 1)
  SELECT pg_catalog.count(*)::integer,
         coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', g.id, 'texte', g.texte,
           'auteur', pg_catalog.jsonb_build_object('id', g.auteur_id, 'nom', g.auteur_nom),
           'creeLe', pg_catalog.to_char(g.cree_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
           'retirable', coalesce(v_super, false) OR g.auteur_id = v_acteur,
           'curseur', pg_catalog.to_char(g.cree_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US') || '|' || g.id::text
         ) ORDER BY g.cree_le DESC, g.id DESC), '[]'::pg_catalog.jsonb)
    INTO v_n, v_lignes
    FROM page g;

  IF v_n > v_taille THEN
    v_suite := v_lignes -> (v_taille - 1) -> 'curseur';
  ELSE
    v_suite := 'null'::pg_catalog.jsonb;
  END IF;
  v_lignes := (SELECT coalesce(pg_catalog.jsonb_agg(e.v - 'curseur' ORDER BY e.o), '[]'::pg_catalog.jsonb)
                 FROM pg_catalog.jsonb_array_elements(v_lignes) WITH ORDINALITY AS e(v, o)
                WHERE e.o <= v_taille);

  RETURN private.ge_reponse(true, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('notes', v_lignes, 'curseur', v_suite));
END;
$function$;

-- 4. retirer_note_eleve ----------------------------------------------------------------------------------
CREATE FUNCTION public.retirer_note_eleve(p_note uuid, p_motif text, p_cle_idempotence text)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_cle uuid;
  v_o jsonb;
  v_n private.notes_eleve;
  v_super boolean;
BEGIN
  BEGIN
    v_cle := nullif(pg_catalog.btrim(p_cle_idempotence), '')::uuid;
  EXCEPTION WHEN invalid_text_representation THEN
    RAISE EXCEPTION 'cle d''idempotence invalide' USING ERRCODE = '22023';
  END;
  v_o := private.ge_ouvrir('retirer_note_eleve', v_cle,
    pg_catalog.jsonb_build_object('note', p_note), p_motif, true);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; END IF;
  IF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;

  SELECT n.* INTO v_n FROM private.notes_eleve n WHERE n.id = p_note AND n.efface_le IS NULL;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('retirer_note_eleve', v_o, 'introuvable',
      pg_catalog.jsonb_build_object('cible', 'note'), 'eleve', NULL);
  END IF;
  PERFORM private.ge_verrouiller('eleve', v_n.eleve_id);
  SELECT n.* INTO v_n FROM private.notes_eleve n WHERE n.id = p_note FOR UPDATE;

  SELECT a.super_admin INTO v_super FROM private.ge_acteur() a;
  IF v_n.auteur_id <> (v_o ->> 'acteur')::uuid AND NOT coalesce(v_super, false) THEN
    RETURN private.ge_refuser('retirer_note_eleve', v_o, 'non_auteur', '{}'::pg_catalog.jsonb, 'eleve', v_n.eleve_id);
  END IF;
  IF v_n.retiree_le IS NOT NULL THEN
    RETURN private.ge_conclure('retirer_note_eleve', v_cle, v_o, 'deja_fait', '{}'::pg_catalog.jsonb,
      pg_catalog.jsonb_build_object('noteId', p_note, 'eleveId', v_n.eleve_id),
      'eleve', v_n.eleve_id, private.ge_foyer_de(v_n.eleve_id), v_o ->> 'motif');
  END IF;

  UPDATE private.notes_eleve
     SET retiree_le = pg_catalog.clock_timestamp(), retiree_par = (v_o ->> 'acteur')::uuid,
         retrait_motif = v_o ->> 'motif'
   WHERE id = p_note;
  RETURN private.ge_conclure('retirer_note_eleve', v_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('noteId', p_note, 'eleveId', v_n.eleve_id),
    'eleve', v_n.eleve_id, private.ge_foyer_de(v_n.eleve_id), v_o ->> 'motif',
    pg_catalog.jsonb_build_object('noteId', p_note));
END;
$function$;

-- 5. Effacement avec le compte : retouche par ancre de private.cpt_anonymiser ----------------------------
DO $effacement$
DECLARE
  v_sig constant text := 'private.cpt_anonymiser(uuid)';
  v_ancre constant text := E'  DELETE FROM public.device_tokens WHERE profile_id = p;\n';
  v_neuf constant text := v_ancre ||
    E'  -- NOTES-INTERNES (decision C3) : les notes de la direction sur cet eleve partent avec le compte.\n' ||
    E'  UPDATE private.notes_eleve SET texte = '''', efface_le = coalesce(efface_le, pg_catalog.clock_timestamp())\n' ||
    E'   WHERE eleve_id = p;\n';
  v_def text;
  v_n integer;
BEGIN
  v_def := pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v_sig));
  IF pg_catalog.strpos(v_def, 'private.notes_eleve') > 0 THEN
    RAISE NOTICE 'notes_internes : % deja retouchee', v_sig;
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_ancre, '')))
         / pg_catalog.length(v_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'notes_internes : % ancre(s) trouvee(s) dans % (1 attendue)', v_n, v_sig;
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre, v_neuf);
END
$effacement$;

-- 6. Catalogue des gestes ---------------------------------------------------------------------------------
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot)
VALUES
  ('ajouter_note_eleve', 'eleves.noter', 'eleves',
   'Ajouter une note interne (direction seulement, jamais d''information medicale) au dossier d''un eleve',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l''eleve"},{"nom":"p_texte","type":"text","requis":true,"sens":"1 a 2000 signes"},{"nom":"p_cle_idempotence","type":"text","requis":true,"sens":"uuid cree par l''ecran"}]'::jsonb,
   false, 'jamais', 'NOTES-INTERNES'),
  ('lister_notes_eleve', 'eleves.noter', 'eleves',
   'Lister les notes internes d''un eleve, de la plus recente a la plus ancienne, a curseur (eleves.voir et eleves.noter)',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l''eleve"},{"nom":"p_curseur","type":"text","requis":false,"sens":"curseur de la page suivante"},{"nom":"p_taille","type":"integer","requis":false,"sens":"1 a 100, 20 par defaut"}]'::jsonb,
   true, 'jamais', 'NOTES-INTERNES'),
  ('retirer_note_eleve', 'eleves.noter', 'eleves',
   'Retirer une note interne (l''auteur ou le super administrateur) ; retrait date, jamais de suppression',
   '[{"nom":"p_note","type":"uuid","requis":true,"sens":"la note"},{"nom":"p_motif","type":"text","requis":true,"sens":"3 a 500 signes"},{"nom":"p_cle_idempotence","type":"text","requis":true,"sens":"uuid cree par l''ecran"}]'::jsonb,
   false, 'jamais', 'NOTES-INTERNES')
ON CONFLICT (nom) DO NOTHING;

-- 7. Droits -------------------------------------------------------------------------------------------------
DO $droits$
DECLARE
  s text;
BEGIN
  FOREACH s IN ARRAY ARRAY['public.ajouter_note_eleve(uuid,text,text)',
                           'public.lister_notes_eleve(uuid,text,integer)',
                           'public.retirer_note_eleve(uuid,text,text)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', s);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', s);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', s);
  END LOOP;
END
$droits$;

COMMENT ON FUNCTION public.ajouter_note_eleve(uuid, text, text) IS
  'NOTES-INTERNES: guard_type=CAPACITE:eleves.noter; owner=postgres; search_path=""; VOLATILE; date=2026-11-29. Ajoute une note interne ; reponse uniforme du contrat, idempotente.';
COMMENT ON FUNCTION public.lister_notes_eleve(uuid, text, integer) IS
  'NOTES-INTERNES: guard_type=CAPACITE:eleves.voir ET eleves.noter; owner=postgres; search_path=""; STABLE; date=2026-11-29. Notes non retirees, plus recentes d''abord, curseur stable.';
COMMENT ON FUNCTION public.retirer_note_eleve(uuid, text, text) IS
  'NOTES-INTERNES: guard_type=CAPACITE:eleves.noter + auteur ou super administrateur; owner=postgres; search_path=""; VOLATILE; date=2026-11-29. Retrait date, jamais de suppression.';

-- 8. Postflight ---------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  r text;
  s text;
BEGIN
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'private.notes_eleve'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'NOTES-INTERNES : RLS inactive sur private.notes_eleve';
  END IF;
  FOREACH r IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF pg_catalog.has_table_privilege(r, 'private.notes_eleve', 'SELECT, INSERT, UPDATE, REFERENCES, TRIGGER') THEN
      RAISE EXCEPTION 'NOTES-INTERNES : % a un droit sur private.notes_eleve', r;
    END IF;
  END LOOP;
  FOREACH s IN ARRAY ARRAY['public.ajouter_note_eleve(uuid,text,text)',
                           'public.lister_notes_eleve(uuid,text,integer)',
                           'public.retirer_note_eleve(uuid,text,text)'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = s::pg_catalog.regprocedure AND p.prosecdef
                     AND p.proowner = 'postgres'::pg_catalog.regrole AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'NOTES-INTERNES : % n''est pas SECURITY DEFINER, proprietaire postgres, search_path vide', s;
    END IF;
    IF NOT pg_catalog.has_function_privilege('authenticated', s::pg_catalog.regprocedure, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', s::pg_catalog.regprocedure, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', s::pg_catalog.regprocedure, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', s::pg_catalog.regprocedure, 'EXECUTE') THEN
      RAISE EXCEPTION 'NOTES-INTERNES : droits d''execution de % incorrects', s;
    END IF;
  END LOOP;
  IF (SELECT p.provolatile FROM pg_catalog.pg_proc p WHERE p.oid = 'public.lister_notes_eleve(uuid,text,integer)'::pg_catalog.regprocedure) <> 's' THEN
    RAISE EXCEPTION 'NOTES-INTERNES : lister_notes_eleve doit etre STABLE';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM private.gestes_catalogue g WHERE g.lot = 'NOTES-INTERNES') <> 3 THEN
    RAISE EXCEPTION 'NOTES-INTERNES : le catalogue des gestes doit porter 3 lignes';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.cpt_anonymiser(uuid)'::pg_catalog.regprocedure), 'private.notes_eleve') = 0 THEN
    RAISE EXCEPTION 'NOTES-INTERNES : cpt_anonymiser ne vide pas les notes';
  END IF;
END
$postflight$;
