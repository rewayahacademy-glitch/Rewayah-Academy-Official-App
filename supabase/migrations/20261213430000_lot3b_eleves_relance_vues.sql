-- LOT 3 bis (13/12/2026) : la suite de la page Eleves (PLAN-MAITRE-2026-12-13 §2 ; INVENTAIRE-ACTIONS-2026-12-13
-- lignes 12, 65, 72, 86). Apres 20261213420000. Aucune donnee de personne ici.
--
--   1. public.relancer_eleves_a_placer(eleves, motif, cle) : la relance groupee des eleves « A placer » (lignes 65 et
--      72). Un bouton qui porte son verbe, jamais a l'ouverture d'une page. Pour chaque eleve encore a placer (eleve
--      officiel, sans classe, sans demande d'horaire vivante) : la famille recoit la notification existante
--      `places_disponibles` (« Des creneaux sont ouverts pour … : choisissez-en un »), SEULEMENT si la vitrine de cet eleve
--      (private.vitrine_pour, la fonction de sa page) a au moins un horaire ouvert ; sinon refus `aucun_horaire_ouvert`,
--      rien n'est envoye (jamais un fait faux a une famille) ; la verite s'ecrit sur l'objet : une
--      ligne `relancer_eleves_a_placer` au journal de CET eleve (fait ou refuse, avec sa raison). Une relance par
--      eleve et par jour au plus, lue au journal de l'eleve, le jour compte dans le fuseau de l'academie (private.ge_jour). De 1 a 50 eleves par geste. Capacite
--      `classes.placer` (celle de `inviter_vitrine`). Motif facultatif.
--   2. public.lister_eleves : sur chaque ligne, `relanceLe` (la derniere relance faite, lue au journal de l'eleve) ;
--      filtre `responsable` (« Qui s'en occupe » : l'identifiant d'un membre de l'equipe, ou `aucun`).
--   3. public.dossier_eleve : `fuseau` et `fuseauAConfirmer` du foyer (ligne 12 : le drapeau du pays n'est montre
--      que si le fuseau est confirme).
--   4. Les vues enregistrees de la liste des eleves (ligne 86, DECISION-LISTES, SPEC-LISTE-PERSONNES §1 : « chaque
--      membre de l'equipe peut enregistrer les siennes ») : private.ge_vues_liste, et trois fonctions :
--      public.mes_vues_liste(liste), public.enregistrer_vue_liste(liste, nom, requete), public.retirer_vue_liste(id).
--      Chacun ne lit et ne retire que les siennes ; une vue retiree est marquee, jamais effacee. Une vue garde la situation et les filtres, jamais le texte cherche
--      (le nom d'une personne). 20 vues par personne et par liste au plus.
--   5. Un seul mot pour un meme etat (verificateur de #951) : private.ge_situation(eleve, jour), la situation de la
--      page Eleves (a_placer, demandes, bloques, en_classe, en_pause, partis), lue par dossier_eleve (`situation`) et
--      (avec `langue`, la langue de cours, ligne 9 : l'identite aussi dans le dossier) et
--      par lire_famille (`situation` de chaque enfant et de la fiche d'eleve d'un adulte, qui recoit aussi `etat`,
--      la phrase d'etat du serveur, comme la liste, le volet et le dossier).
-- Retouches PAR ANCRAGE (corps relus sur la pile locale au 13/12/2026, 20261213420000 compris, empreintes verifiees).
-- Additive : aucune donnee modifiee, aucun effacement. Sans BEGIN ni COMMIT.

DO $preflight$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('public.lister_eleves(text,text,jsonb,text,text,integer)', '63f64c5395329aab4f0891b2d5f87a7c'),
    ('public.dossier_eleve(uuid)', 'aac415eef5ada06cbe000e690770427f'),
    ('public.lire_famille(uuid)', '8c6b1130fc41e49737731cbc6ec325d9'),
    ('private.ge_famille_eleve_adulte(uuid,date)', 'ae1b7e18deec6bdfdf598a36b4adb7d4'),
    ('public.inviter_vitrine(uuid,text,uuid)', 'b9ac1adeb83253defbd6818bbd36badb'),
    ('private.cy_traiter_quota(text,jsonb,uuid,uuid)', '8e3ff6b84737bd87232ee750733e94b8')) t(signature, empreinte)
  LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.signature))
       IS DISTINCT FROM v.empreinte THEN
      RAISE EXCEPTION 'LOT3B : % a change depuis la relecture du 13/12 (attendu md5 %), relire', v.signature, v.empreinte;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('private.ge_demande_en_cours(uuid)') IS NULL THEN
    RAISE EXCEPTION 'LOT3B : 20261213420000 manque';
  END IF;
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
    RAISE EXCEPTION 'LOT3B : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. La relance groupee des eleves a placer
-- ---------------------------------------------------------------------------
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('relancer_eleves_a_placer', 'classes.placer', 'eleves',
   'Envoyer a la famille de chaque eleve a placer (sans classe, sans demande d''horaire) les places libres de la vitrine ; une ligne au journal de chaque eleve',
   '[{"nom":"p_eleves","type":"uuid[]","requis":true,"sens":"de 1 a 50 eleves"},{"nom":"p_motif","type":"text","requis":false,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'LOT3B');

CREATE FUNCTION public.relancer_eleves_a_placer(p_eleves uuid[], p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_agent boolean;
  v_ids uuid[];
  v_x uuid;
  v_foyer uuid;
  v_familles uuid[] := ARRAY[]::uuid[];
  v_prenom text;
  v_n integer;
  v_jour date := private.ge_jour();
  -- La meme horloge que private.ge_jour() (fuseau de l'academie) : « aujourd'hui » se compare dans ce fuseau, jamais
  -- en UTC (verificateur de #954 : entre 21 h et minuit UTC, Riyad est deja le lendemain).
  v_fuseau text := coalesce((SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie'), 'UTC');
  v_code text;
  v_faits integer := 0;
  v_refus jsonb := '[]'::jsonb;
  v_reponse jsonb;
BEGIN
  SELECT coalesce(pg_catalog.array_agg(DISTINCT x ORDER BY x), ARRAY[]::uuid[]) INTO v_ids
    FROM pg_catalog.unnest(p_eleves) x WHERE x IS NOT NULL;
  v_o := private.ge_ouvrir('relancer_eleves_a_placer', p_cle,
           pg_catalog.jsonb_build_object('eleves', pg_catalog.to_jsonb(v_ids)), p_motif, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;
  v_agent := coalesce((v_o ->> 'par_agent')::boolean, false);
  IF p_eleves IS NULL OR pg_catalog.cardinality(v_ids) NOT BETWEEN 1 AND 50
     OR pg_catalog.cardinality(v_ids) <> pg_catalog.cardinality(p_eleves) THEN
    RETURN private.ge_refuser('relancer_eleves_a_placer', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_eleves'), 'eleve', NULL);
  END IF;

  -- Verrous : foyers, puis eleves (ordre du socle).
  FOR v_x IN SELECT DISTINCT coalesce(private.ge_foyer_de(e), e) FROM pg_catalog.unnest(v_ids) e ORDER BY 1 LOOP
    PERFORM private.ge_verrouiller('foyer', v_x);
  END LOOP;
  FOREACH v_x IN ARRAY v_ids LOOP
    PERFORM private.ge_verrouiller('eleve', v_x);
  END LOOP;

  FOREACH v_x IN ARRAY v_ids LOOP
    v_foyer := private.ge_foyer_de(v_x);
    v_code := NULL;
    IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_x AND p.deleted_at IS NULL) THEN
      v_code := 'introuvable';
    ELSIF NOT private.ge_est_officiel(v_x)
          OR private.ge_phase(v_x, v_jour) IS DISTINCT FROM 'accepte_sans_classe'
          OR private.ge_demande_en_cours(v_x) IS NOT NULL THEN
      -- Deja en classe, en demande, en pause, parti ou pas encore accepte : rien a relancer.
      v_code := 'pas_a_placer';
    ELSIF pg_catalog.jsonb_array_length(coalesce(
            private.vitrine_pour(v_x, NULL, NULL, NULL, 1) -> 'cartes', '[]'::jsonb)) = 0 THEN
      -- Jamais un fait faux a une famille (directeur) : « Des creneaux sont ouverts pour … » ne part que si la vitrine
      -- de CET eleve (la meme fonction que sa page, age, categorie et langue compris) a au moins un horaire ouvert.
      v_code := 'aucun_horaire_ouvert';
    ELSIF EXISTS (SELECT 1 FROM private.ge_journal j
                   WHERE j.geste = 'relancer_eleves_a_placer' AND j.cible_type = 'eleve'
                     AND j.cible_id = v_x AND j.issue = 'fait'
                     AND (j.cree_le AT TIME ZONE v_fuseau)::date = v_jour) THEN
      -- Une par jour au plus, lue dans le journal (la notification a pu etre lue ou ecartee depuis : push1_ajouter ne
      -- deduplique que les notifications encore en attente).
      v_code := 'deja_relance';
    ELSE
      SELECT p.first_name INTO v_prenom FROM public.profiles p WHERE p.id = v_x;
      v_n := private.ge_notifier_famille(v_x, 'places_disponibles',
               pg_catalog.jsonb_build_object('eleve_id', v_x, 'prenom', v_prenom),
               '/tuteur/parcours/' || v_x::text, 'ge_relance:' || v_x::text || ':' || v_jour::text);
      IF coalesce(v_n, 0) = 0 THEN
        -- Aucun adulte joignable (la relance du jour a ete ecartee plus haut).
        v_code := 'famille_injoignable';
      END IF;
    END IF;
    IF v_code IS NULL THEN
      v_faits := v_faits + 1;
      INSERT INTO private.ge_journal
        (geste, acteur_id, par_agent, agent_cle_id, cible_type, cible_id, foyer_id, issue, code, motif, details)
      VALUES ('relancer_eleves_a_placer', v_acteur, v_agent, nullif(v_o ->> 'agent_cle', '')::uuid, 'eleve', v_x,
              v_foyer, 'fait', 'fait', v_o ->> 'motif', pg_catalog.jsonb_build_object('notifications', v_n));
      -- L'avis dit combien de familles ont recu la relance (deux freres d'une famille : une famille).
      IF NOT coalesce(v_foyer, v_x) = ANY (v_familles) THEN
        v_familles := v_familles || coalesce(v_foyer, v_x);
      END IF;
    ELSE
      v_refus := v_refus || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('eleve', v_x, 'code', v_code));
      INSERT INTO private.ge_journal
        (geste, acteur_id, par_agent, agent_cle_id, cible_type, cible_id, foyer_id, issue, code, motif, details)
      VALUES ('relancer_eleves_a_placer', v_acteur, v_agent, nullif(v_o ->> 'agent_cle', '')::uuid, 'eleve', v_x,
              v_foyer, 'refuse', v_code, v_o ->> 'motif', '{}'::jsonb);
    END IF;
  END LOOP;

  v_reponse := private.ge_reponse(true, CASE WHEN v_faits = 0 THEN 'aucune_relance' ELSE 'fait' END,
                 pg_catalog.jsonb_build_object('n', v_faits),
                 pg_catalog.jsonb_build_object('relances', v_faits, 'familles', pg_catalog.cardinality(v_familles),
                                               'refus', v_refus));
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, 'relancer_eleves_a_placer', v_o ->> 'empreinte', v_reponse);
  PERFORM public.log_sensitive_access('relancer_eleves_a_placer', 'profiles', '',
    pg_catalog.jsonb_build_object('eleves', pg_catalog.cardinality(v_ids), 'relances', v_faits, 'par_agent', v_agent));
  RETURN v_reponse;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 1 bis. La meme regle pour l'invitation de la direction (re-verification de #954, pilote, 14/12/2026) : inviter_vitrine
-- (demande d'avant la vitrine) et private.cy_traiter_quota (demande du quota) envoient le meme texte « Des creneaux sont
-- ouverts pour … » ; ils ne l'envoient plus si la page de la famille (private.vitrine_pour) n'a aucun creneau pour
-- l'eleve : refus `aucun_horaire_ouvert` (ge_refuser l'ecrit au journal), la demande reste ouverte, rien n'est envoye.
-- ---------------------------------------------------------------------------
DO $invitation$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef('public.inviter_vitrine(uuid,text,uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '  SELECT p.first_name INTO v_prenom FROM public.profiles p WHERE p.id = v_m.subject_profile_id;',
    '  IF pg_catalog.jsonb_array_length(coalesce(private.vitrine_pour(v_m.subject_profile_id, NULL, NULL, NULL, 1) -> ''cartes'',' || E'\n' ||
    '       ''[]''::jsonb)) = 0 THEN' || E'\n' ||
    '    RETURN private.ge_refuser(''inviter_vitrine'', v_o, ''aucun_horaire_ouvert'', ''{}''::jsonb, ''demande'', p_demande);' || E'\n' ||
    '  END IF;' || E'\n' ||
    '  SELECT p.first_name INTO v_prenom FROM public.profiles p WHERE p.id = v_m.subject_profile_id;',
    1, 'inviter_vitrine prenom');
  EXECUTE v_def;

  v_def := pg_catalog.pg_get_functiondef('private.cy_traiter_quota(text,jsonb,uuid,uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '    SELECT p.first_name INTO v_prenom FROM public.profiles p WHERE p.id = v_q.eleve_id;',
    '    IF pg_catalog.jsonb_array_length(coalesce(private.vitrine_pour(v_q.eleve_id, NULL, NULL, NULL, 1) -> ''cartes'',' || E'\n' ||
    '         ''[]''::jsonb)) = 0 THEN' || E'\n' ||
    '      RETURN private.ge_refuser(p_geste, p_o, ''aucun_horaire_ouvert'', ''{}''::jsonb, ''demande'', p_demande);' || E'\n' ||
    '    END IF;' || E'\n' ||
    '    SELECT p.first_name INTO v_prenom FROM public.profiles p WHERE p.id = v_q.eleve_id;',
    1, 'cy_traiter_quota prenom');
  EXECUTE v_def;
END
$invitation$;

-- ---------------------------------------------------------------------------
-- 4. Les vues enregistrees d'une liste
-- ---------------------------------------------------------------------------
CREATE TABLE private.ge_vues_liste (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  profil_id uuid NOT NULL REFERENCES public.profiles (id),
  liste text NOT NULL CHECK (liste IN ('eleves')),
  nom text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(nom)) BETWEEN 1 AND 60),
  requete jsonb NOT NULL CHECK (pg_catalog.jsonb_typeof(requete) = 'object'),
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.now(),
  -- Retirer une vue la marque retiree (aucun effacement) ; elle ne se lit plus.
  retiree_le timestamptz
);
CREATE UNIQUE INDEX ge_vues_liste_nom ON private.ge_vues_liste (profil_id, liste, nom) WHERE retiree_le IS NULL;
ALTER TABLE private.ge_vues_liste ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.ge_vues_liste FROM PUBLIC;
DO $droits_table$
DECLARE
  v_role text;
BEGIN
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON TABLE private.ge_vues_liste FROM %I', v_role);
    END IF;
  END LOOP;
END
$droits_table$;
COMMENT ON TABLE private.ge_vues_liste IS
  'LOT3B : les vues enregistrees de chaque membre de l''equipe (situation et filtres, jamais le texte cherche). Lues par public.mes_vues_liste.';

-- La capacite qui ouvre une liste.
CREATE FUNCTION private.ge_vues_capacite(p_liste text)
RETURNS uuid
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF p_liste IS DISTINCT FROM 'eleves' THEN
    RAISE EXCEPTION 'liste inconnue : %', p_liste USING ERRCODE = '22023';
  END IF;
  RETURN private.exiger_capacite('eleves.voir');
END;
$function$;
REVOKE ALL ON FUNCTION private.ge_vues_capacite(text) FROM PUBLIC, anon, authenticated;

CREATE FUNCTION public.mes_vues_liste(p_liste text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := private.ge_vues_capacite(p_liste);
BEGIN
  RETURN (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                   'id', v.id, 'nom', v.nom, 'requete', v.requete) ORDER BY v.nom, v.id), '[]'::jsonb)
            FROM private.ge_vues_liste v WHERE v.profil_id = v_moi AND v.liste = p_liste AND v.retiree_le IS NULL);
END;
$function$;

CREATE FUNCTION public.enregistrer_vue_liste(p_liste text, p_nom text, p_requete jsonb)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := private.ge_vues_capacite(p_liste);
  v_nom text := pg_catalog.btrim(coalesce(p_nom, ''));
  v_req jsonb := coalesce(p_requete, '{}'::jsonb);
  v_id uuid;
BEGIN
  IF pg_catalog.length(v_nom) NOT BETWEEN 1 AND 60 THEN
    RETURN private.ge_reponse(false, 'nom_invalide', '{}'::jsonb, '{}'::jsonb);
  END IF;
  IF pg_catalog.jsonb_typeof(v_req) <> 'object' THEN
    RETURN private.ge_reponse(false, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'p_requete'),
                              '{}'::jsonb);
  END IF;
  -- Jamais le texte cherche : c'est le nom d'une personne.
  v_req := v_req - 'q' - 'recherche';
  SELECT v.id INTO v_id FROM private.ge_vues_liste v
   WHERE v.profil_id = v_moi AND v.liste = p_liste AND v.nom = v_nom AND v.retiree_le IS NULL;
  IF v_id IS NOT NULL THEN
    UPDATE private.ge_vues_liste SET requete = v_req WHERE id = v_id;
    RETURN private.ge_reponse(true, 'remplacee', '{}'::jsonb, pg_catalog.jsonb_build_object('id', v_id));
  END IF;
  IF (SELECT pg_catalog.count(*) FROM private.ge_vues_liste v
       WHERE v.profil_id = v_moi AND v.liste = p_liste AND v.retiree_le IS NULL) >= 20 THEN
    RETURN private.ge_reponse(false, 'trop_de_vues', pg_catalog.jsonb_build_object('max', 20), '{}'::jsonb);
  END IF;
  INSERT INTO private.ge_vues_liste (profil_id, liste, nom, requete) VALUES (v_moi, p_liste, v_nom, v_req)
  RETURNING id INTO v_id;
  RETURN private.ge_reponse(true, 'enregistree', '{}'::jsonb, pg_catalog.jsonb_build_object('id', v_id));
END;
$function$;

CREATE FUNCTION public.retirer_vue_liste(p_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_liste text;
  v_moi uuid;
BEGIN
  SELECT v.liste INTO v_liste FROM private.ge_vues_liste v WHERE v.id = p_id AND v.retiree_le IS NULL;
  v_moi := private.ge_vues_capacite(coalesce(v_liste, 'eleves'));
  -- La vue d'une autre personne n'existe pas pour moi : meme reponse qu'une vue inconnue.
  UPDATE private.ge_vues_liste SET retiree_le = pg_catalog.now()
   WHERE id = p_id AND profil_id = v_moi AND retiree_le IS NULL;
  IF NOT FOUND THEN
    RETURN private.ge_reponse(false, 'introuvable', '{}'::jsonb, '{}'::jsonb);
  END IF;
  RETURN private.ge_reponse(true, 'retiree', '{}'::jsonb, '{}'::jsonb);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 2 et 3. La liste et le dossier
-- ---------------------------------------------------------------------------
DO $patch$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef('public.lister_eleves(text,text,jsonb,text,text,integer)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '       AND (NOT v_mes OR EXISTS (SELECT 1 FROM private.foyer_responsables r
                                  WHERE r.foyer_id = b.foyer_id AND r.clos_le IS NULL
                                    AND r.responsable_id = v_acteur))',
    '       AND (NOT v_mes OR EXISTS (SELECT 1 FROM private.foyer_responsables r
                                  WHERE r.foyer_id = b.foyer_id AND r.clos_le IS NULL
                                    AND r.responsable_id = v_acteur))
       -- LOT3B : « Qui s''en occupe » (ligne 86) : un membre de l''equipe, ou personne.
       AND (v_filtre ->> ''responsable'' IS NULL
            OR (v_filtre ->> ''responsable'' = ''aucun'' AND NOT EXISTS (
                  SELECT 1 FROM private.foyer_responsables r
                   WHERE r.foyer_id = b.foyer_id AND r.clos_le IS NULL))
            OR (v_filtre ->> ''responsable'' <> ''aucun'' AND EXISTS (
                  SELECT 1 FROM private.foyer_responsables r
                   WHERE r.foyer_id = b.foyer_id AND r.clos_le IS NULL
                     AND r.responsable_id::text = v_filtre ->> ''responsable'')))', 1, 'filtre responsable');
  v_def := pg_temp.remplacer(v_def,
    '               ''demandeLe'', CASE WHEN x.phase = ''accepte_sans_classe'' THEN private.ge_demande_en_cours(x.id) END,',
    '               ''demandeLe'', CASE WHEN x.phase = ''accepte_sans_classe'' THEN private.ge_demande_en_cours(x.id) END,
               ''relanceLe'', (SELECT pg_catalog.max(j.cree_le) FROM private.ge_journal j
                                WHERE j.geste = ''relancer_eleves_a_placer'' AND j.cible_type = ''eleve''
                                  AND j.cible_id = x.id AND j.issue = ''fait''),', 1, 'relance');
  EXECUTE v_def;

  v_def := pg_catalog.pg_get_functiondef('public.dossier_eleve(uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '    ''journal'', v_journal);',
    '    ''journal'', v_journal,
    -- LOT3B (ligne 12) : le fuseau du foyer, et s''il est confirme (le drapeau ne se montre qu''alors).
    ''fuseau'', (SELECT h.timezone FROM public.households h WHERE h.id = v_foyer),
    ''fuseauAConfirmer'', v_foyer IS NOT NULL AND private.ge_fuseau_a_confirmer(v_foyer),
    ''relanceLe'', (SELECT pg_catalog.max(j.cree_le) FROM private.ge_journal j
                     WHERE j.geste = ''relancer_eleves_a_placer'' AND j.cible_type = ''eleve''
                       AND j.cible_id = p_eleve AND j.issue = ''fait''));', 1, 'dossier');
  EXECUTE v_def;
END
$patch$;

-- ---------------------------------------------------------------------------
-- 5. La situation, la meme partout (liste, volet, dossier, famille)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.ge_situation(p_eleve uuid, p_jour date)
RETURNS text
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $f$
  SELECT CASE WHEN private.ge_est_officiel(p_eleve) THEN
    CASE private.ge_phase(p_eleve, p_jour)
      WHEN 'accepte_sans_classe' THEN
        CASE WHEN private.ge_demande_en_cours(p_eleve) IS NULL THEN 'a_placer' ELSE 'demandes' END
      WHEN 'suspendu' THEN 'bloques'
      WHEN 'en_pause' THEN 'en_pause'
      WHEN 'en_classe' THEN 'en_classe'
      WHEN 'parti' THEN 'partis' END
  END;
$f$;
REVOKE ALL ON FUNCTION private.ge_situation(uuid, date) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.ge_situation(uuid, date) IS
  'LOT3B : la situation de la page Eleves (meme calcul que lister_eleves), lue par le dossier et la famille.';

CREATE OR REPLACE FUNCTION private.ge_famille_eleve_adulte(p_profil uuid, p_jour date)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT CASE WHEN EXISTS (SELECT 1 FROM public.student_profiles sp
                            WHERE sp.profile_id = p_profil AND sp.deleted_at IS NULL) THEN
    pg_catalog.jsonb_build_object(
      'id', p_profil,
      'phase', CASE WHEN private.ge_est_officiel(p_profil) THEN private.ge_phase(p_profil, p_jour) END,
      -- LOT3B : la phrase d'etat du serveur et la situation, comme la liste et le dossier.
      'etat', CASE WHEN private.ge_est_officiel(p_profil) THEN private.ge_etat_eleve(p_profil, p_jour) END,
      'situation', private.ge_situation(p_profil, p_jour),
      'signaux', pg_catalog.to_jsonb(private.ge_signaux(p_profil)),
      'classe', (SELECT pg_catalog.jsonb_build_object('id', g.id, 'libelle', g.libelle)
                   FROM public.groupe_membres m
                   JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
                  WHERE m.student_id = p_profil AND m.left_at IS NULL LIMIT 1))
  END;
$function$;

DO $patch_situation$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef('public.dossier_eleve(uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '    ''phase'', CASE WHEN v_officiel THEN private.ge_phase(p_eleve, v_jour) END,',
    '    ''phase'', CASE WHEN v_officiel THEN private.ge_phase(p_eleve, v_jour) END,
    ''situation'', private.ge_situation(p_eleve, v_jour),
    ''langue'', private.eleve_langue_cours(p_eleve),', 1, 'dossier situation');
  EXECUTE v_def;

  v_def := pg_catalog.pg_get_functiondef('public.lire_famille(uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '''etat'', CASE WHEN private.ge_est_officiel(m.id) THEN private.ge_etat_eleve(m.id, v_jour) END,',
    '''etat'', CASE WHEN private.ge_est_officiel(m.id) THEN private.ge_etat_eleve(m.id, v_jour) END,
           ''situation'', private.ge_situation(m.id, v_jour),', 2, 'famille situation');
  EXECUTE v_def;
END
$patch_situation$;

-- ---------------------------------------------------------------------------
-- Droits, commentaires, preuve
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.relancer_eleves_a_placer(uuid[],text,uuid)'::pg_catalog.regprocedure,
    'public.mes_vues_liste(text)'::pg_catalog.regprocedure,
    'public.enregistrer_vue_liste(text,text,jsonb)'::pg_catalog.regprocedure,
    'public.retirer_vue_liste(uuid)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;
END
$droits$;

COMMENT ON FUNCTION public.relancer_eleves_a_placer(uuid[],text,uuid) IS
  'LOT3B: guard_type=CAPACITE:classes.placer; owner=postgres; search_path=""; VOLATILE; date=2026-12-13. Relance groupee des eleves a placer : places de la vitrine envoyees a la famille, une ligne au journal de chaque eleve.';
COMMENT ON FUNCTION public.mes_vues_liste(text) IS
  'LOT3B: guard_type=CAPACITE:eleves.voir; owner=postgres; search_path=""; STABLE; date=2026-12-13. Les vues enregistrees de la personne pour une liste.';
COMMENT ON FUNCTION public.enregistrer_vue_liste(text,text,jsonb) IS
  'LOT3B: guard_type=CAPACITE:eleves.voir; owner=postgres; search_path=""; VOLATILE; date=2026-12-13. Enregistre (ou remplace, meme nom) une vue de la personne ; jamais le texte cherche.';
COMMENT ON FUNCTION public.retirer_vue_liste(uuid) IS
  'LOT3B: guard_type=CAPACITE:eleves.voir; owner=postgres; search_path=""; VOLATILE; date=2026-12-13. Retire une vue de la personne (marquee retiree, jamais effacee).';
COMMENT ON FUNCTION private.ge_vues_capacite(text) IS
  'LOT3B : la capacite qui ouvre une liste (eleves : eleves.voir) ; rend la personne.';

DO $postflight$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('public.lister_eleves(text,text,jsonb,text,text,integer)'),
    ('public.dossier_eleve(uuid)'),
    ('public.relancer_eleves_a_placer(uuid[],text,uuid)'),
    ('public.mes_vues_liste(text)'),
    ('public.enregistrer_vue_liste(text,text,jsonb)'),
    ('public.retirer_vue_liste(uuid)'),
    ('private.ge_vues_capacite(text)')) t(signature)
  LOOP
    IF NOT (SELECT p.prosecdef AND 'search_path=""' = ANY (p.proconfig)
              FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.signature)) THEN
      RAISE EXCEPTION 'LOT3B : % sans SECURITY DEFINER ou search_path vide', v.signature;
    END IF;
    IF v.signature LIKE 'public.%' AND pg_catalog.has_function_privilege('anon', v.signature, 'EXECUTE') THEN
      RAISE EXCEPTION 'LOT3B : % ouverte a anon', v.signature;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('authenticated', 'private.ge_vues_capacite(text)', 'EXECUTE')
     OR pg_catalog.has_table_privilege('authenticated', 'private.ge_vues_liste', 'SELECT') THEN
    RAISE EXCEPTION 'LOT3B : la table ou l''aide des vues est ouverte a authenticated';
  END IF;
END
$postflight$;
