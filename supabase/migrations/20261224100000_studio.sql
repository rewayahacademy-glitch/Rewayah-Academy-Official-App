-- Le Studio des personnes invitées (directeur, 22/12/2026 : « Je confirme les maquettes »).
--
-- Une personne à qui la direction confie une mission arrive aujourd'hui sur la liste entière des candidatures, sans
-- savoir par quoi commencer. Le Studio lui dit une chose à faire, où elle en est, et la suite. La direction confie en
-- trois choix (qui, quoi, combien), suit chacun, et répond sur un travail précis.
--
-- Ce qui est nouveau :
--   studio_objectifs   combien par jour et par semaine, pour une mission confiée ;
--   studio_remises     « Laisser la direction décider », avec une remarque ;
--   studio_retours     la réponse de la direction sur un travail : bien fait, ou à reprendre avec la raison ;
--   studio_ressources  les vidéos, documents et liens que la direction ajoute, rangés par travail.
-- Rien d'autre n'est écrit : ouvrir le Studio ne note rien, et les gestes sur un dossier restent ceux qui existent.
--
-- Compter : un dossier compte une fois par jour ; seule une décision compte, jamais une lecture ; le jour et la semaine
-- (du lundi) sont ceux de la personne.
-- Les dossiers déjà acceptés n'entrent dans « À faire » que si la direction en a rendu la personne responsable
-- (décision du 18/12 : on n'appelle quelqu'un que si on en a besoin).
--
-- Corrigé au passage : le porteur d'une mission ne lit ni ne décide plus sa propre candidature ; et il peut enfin choisir
-- ce qu'il demande quand il demande une précision (la liste arrivait vide).
--
-- À LIRE AVANT D'INSTALLER : le mot interdit figure deux fois, dans la réécriture des CHECK
-- notifications_evenement_check et notifications_destination_check (seule exception admise). Deux fonctions en place changent : private.mission_droit_dossier (une condition) et
-- private.mission_capacites (les listes des gestes permis).

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.mission_droit_dossier(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.mission_porteuse()') IS NULL
     OR pg_catalog.to_regprocedure('private.mission_capacites()') IS NULL
     OR pg_catalog.to_regprocedure('private.candidature_complement_codes(text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_ajouter(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.dir3_resume_fuseau(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.creer_mission(text,text[],uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.accorder_mission(uuid,uuid,jsonb,timestamptz,timestamptz,uuid)') IS NULL
     OR pg_catalog.to_regclass('private.studio_objectifs') IS NOT NULL THEN
    RAISE EXCEPTION 'STUDIO : une fonction attendue manque ou le Studio est deja la, rien n''est installe';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. Les tables.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE TABLE private.studio_objectifs (
  attribution_id uuid        PRIMARY KEY REFERENCES private.mission_attributions (id),
  travail        text        NOT NULL CHECK (travail IN ('etudier', 'planifier')),
  par_jour       smallint    NOT NULL CHECK (par_jour BETWEEN 1 AND 30),
  par_semaine    smallint    NOT NULL CHECK (par_semaine BETWEEN 1 AND 150),
  regle_par      uuid        NOT NULL REFERENCES public.profiles (id),
  regle_le       timestamptz NOT NULL DEFAULT pg_catalog.now(),
  CONSTRAINT studio_objectifs_ordre CHECK (par_semaine >= par_jour)
);
COMMENT ON TABLE private.studio_objectifs IS 'Le Studio : combien par jour et par semaine pour une mission confiée.';

CREATE TABLE private.studio_remises (
  id             uuid        PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  candidature_id uuid        NOT NULL REFERENCES public.candidatures (id),
  auteur_id      uuid        NOT NULL REFERENCES public.profiles (id),
  remarque       text        CHECK (remarque IS NULL OR pg_catalog.length(pg_catalog.btrim(remarque)) BETWEEN 1 AND 500),
  cle            uuid        NOT NULL,
  cree_le        timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  UNIQUE (auteur_id, cle)
);
CREATE INDEX studio_remises_candidature_idx ON private.studio_remises (candidature_id, cree_le DESC);
COMMENT ON TABLE private.studio_remises IS
  'Le Studio : « Laisser la direction décider ». Vaut tant que le dossier n''a pas bougé depuis.';

CREATE TABLE private.studio_retours (
  id             uuid        PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  evenement_id   bigint      NOT NULL UNIQUE REFERENCES public.candidature_evenements (id),
  candidature_id uuid        NOT NULL REFERENCES public.candidatures (id),
  destinataire   uuid        NOT NULL REFERENCES public.profiles (id),
  verdict        text        NOT NULL CHECK (verdict IN ('bien', 'reprendre')),
  raison         text        CHECK (raison IS NULL OR pg_catalog.length(pg_catalog.btrim(raison)) BETWEEN 1 AND 500),
  pose_par       uuid        NOT NULL REFERENCES public.profiles (id),
  pose_le        timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CONSTRAINT studio_retours_raison CHECK (verdict = 'bien' OR raison IS NOT NULL)
);
CREATE INDEX studio_retours_destinataire_idx ON private.studio_retours (destinataire, pose_le DESC);
COMMENT ON TABLE private.studio_retours IS 'Le Studio : la réponse de la direction sur une décision précise.';

CREATE TABLE private.studio_ressources (
  id          uuid        PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  travail     text        CHECK (travail IN ('etudier', 'planifier')),
  nature      text        NOT NULL CHECK (nature IN ('video', 'document', 'lien')),
  titre       text        NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(titre)) BETWEEN 1 AND 80),
  utilite     text        CHECK (utilite IS NULL OR pg_catalog.length(pg_catalog.btrim(utilite)) BETWEEN 1 AND 160),
  adresse     text        NOT NULL CHECK (adresse ~ '^https://[^\s<>"]{4,490}$'),
  minutes     smallint    CHECK (minutes BETWEEN 1 AND 240),
  cle         uuid        NOT NULL,
  cree_par    uuid        NOT NULL REFERENCES public.profiles (id),
  cree_le     timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  retiree_par uuid        REFERENCES public.profiles (id),
  retiree_le  timestamptz,
  UNIQUE (cree_par, cle),
  CONSTRAINT studio_ressources_retrait CHECK ((retiree_le IS NULL) = (retiree_par IS NULL))
);
COMMENT ON TABLE private.studio_ressources IS
  'Le Studio : ce que la direction ajoute pour aider. Sans travail : pour toute personne invitée. Jamais vu des familles.';

ALTER TABLE private.studio_objectifs ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.studio_remises ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.studio_retours ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.studio_ressources ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.studio_objectifs, private.studio_remises, private.studio_retours, private.studio_ressources
  FROM PUBLIC, anon, authenticated, service_role;

-- Compter les décisions d'une personne sans relire tout l'historique.
CREATE INDEX candidature_evenements_auteur_idx ON public.candidature_evenements (auteur_id, cree_le)
  WHERE auteur_id IS NOT NULL;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. La notification : une mission confiée, un retour, un dossier laissé à la direction.
-- ---------------------------------------------------------------------------------------------------------------------
DO $contrainte$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                   AND c.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev IS NULL OR v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'STUDIO : forme inattendue de la contrainte des notifications';
  END IF;
  IF pg_catalog.strpos(v_ev, '''studio''') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = %L)) NOT VALID',
      pg_catalog.substr(v_ev, 7), 'studio');
  END IF;
END
$contrainte$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;

-- Les deux pages que cette notification ouvre.
DO $destinations$
DECLARE
  v_dest text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                   WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                     AND c.conname = 'notifications_destination_check');
BEGIN
  IF v_dest IS NULL OR v_dest !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'STUDIO : forme inattendue de la contrainte des destinations';
  END IF;
  IF pg_catalog.strpos(v_dest, '''/admin/studio''') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_destination_check, '
      'ADD CONSTRAINT notifications_destination_check CHECK (%s OR (destination = ANY (ARRAY[%L, %L]))) NOT VALID',
      pg_catalog.substr(v_dest, 7), '/admin/studio', '/admin/equipe/studio');
  END IF;
END
$destinations$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_destination_check;

INSERT INTO private.notification_courriel (evenement, portee, courriel, push) VALUES
  ('studio', '*', false, true)
ON CONFLICT (evenement, portee) DO NOTHING;
INSERT INTO private.push_evenements (evenement, categorie, tag) VALUES
  ('studio', 'suivi', NULL)
ON CONFLICT (evenement) DO NOTHING;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Une mission ne porte jamais sur la candidature de la personne elle-même.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.mission_droit_dossier(p_candidature uuid, p_geste text)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid() AND EXISTS (
    SELECT 1
      FROM private.mission_attributions a
      JOIN private.missions m ON m.id = a.mission_id
      JOIN public.profiles h ON h.id = a.profile_id
      JOIN public.candidatures c ON c.id = p_candidature
     WHERE a.profile_id = auth.uid() AND a.retiree_le IS NULL
       AND a.debut <= pg_catalog.clock_timestamp()
       AND (a.fin IS NULL OR a.fin > pg_catalog.clock_timestamp())
       AND m.archivee_le IS NULL AND p_geste = ANY (m.gestes)
       AND h.deleted_at IS NULL AND h.account_status = 'active'::public.account_status
       AND h.gender IS NOT NULL AND c.genre = h.gender
       AND c.profile_id IS DISTINCT FROM a.profile_id
       AND (a.perimetre -> 'langues' IS NULL
            OR ARRAY(SELECT pg_catalog.jsonb_array_elements_text(a.perimetre -> 'langues'))
               && private.candidature_langues(c.id))
       AND (a.perimetre -> 'etapes' IS NULL
            OR c.etape = ANY (ARRAY(SELECT pg_catalog.jsonb_array_elements_text(a.perimetre -> 'etapes'))))
       AND (a.perimetre -> 'dossiers' IS NULL
            OR a.perimetre -> 'dossiers' @> pg_catalog.to_jsonb(c.id::text))), false);
$function$;

-- Un geste permis vient avec ses listes : sans elles, « Demander une précision » s'ouvrait vide pour une personne
-- invitée. Rien d'autre ne change dans cette fonction.
CREATE OR REPLACE FUNCTION private.mission_capacites()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  WITH g AS (
    SELECT coalesce(pg_catalog.array_agg(DISTINCT x), '{}'::text[]) AS a
      FROM private.mission_attributions at
      JOIN private.missions m ON m.id = at.mission_id,
           LATERAL pg_catalog.unnest(m.gestes) AS x
     WHERE at.profile_id = auth.uid() AND at.retiree_le IS NULL
       AND at.debut <= pg_catalog.clock_timestamp()
       AND (at.fin IS NULL OR at.fin > pg_catalog.clock_timestamp())
       AND m.archivee_le IS NULL
  ), k AS (
    SELECT g.a, ('lire' = ANY (g.a)) AS lire, ('voir_contact' = ANY (g.a)) AS contact,
           ('demander_complement' = ANY (g.a)) AS complement,
           ('admettre_verifications' = ANY (g.a)) AS admettre,
           ('confirmer_moyen_paiement' = ANY (g.a)) AS confirmer,
           ('infirmer_moyen_paiement' = ANY (g.a)) AS infirmer,
           ('debloquer_versement' = ANY (g.a)) AS debloquer,
           ('retirer' = ANY (g.a)) AS retrait,
           ('rouvrir' = ANY (g.a)) AS rouvrir,
           ('definir_responsable' = ANY (g.a)) AS responsable,
           ('consigner_prevenu' = ANY (g.a)) AS prevenu,
           ('rattacher' = ANY (g.a)) AS rattacher,
           ('planifier_entretien' = ANY (g.a)) AS planifier,
           ('consigner_entretien_tenu' = ANY (g.a) OR 'consigner_entretien_non_tenu' = ANY (g.a)) AS consigner,
           ('valider_piece' = ANY (g.a)) AS piece
      FROM g
  )
  SELECT pg_catalog.jsonb_build_object(
    'peutLire', k.lire,
    'peutVoirContact', k.lire AND k.contact,
    'peutLireHorsGenre', false,
    'genreLecteurConnu', true,
    'peutDecider', (k.complement OR k.admettre OR k.confirmer OR k.infirmer OR k.debloquer OR k.retrait OR k.rouvrir
                    OR k.responsable OR k.prevenu OR k.rattacher OR k.planifier OR k.consigner OR k.piece),
    'peutImporter', false,
    'doubleVerificationRequise', false,
    'peutMenerEntretien', (k.planifier OR k.consigner),
    'peutPoserFondateur', false,
    'peutChoisirParticipants', k.planifier,
    'fondateursExiges', 'null'::jsonb,
    'peutEcrireReferentiel', false,
    'gestes', pg_catalog.jsonb_build_object(
      'demanderComplement', k.complement, 'cloreComplement', k.complement,
      'admettreVerifications', k.admettre, 'confirmerMoyenPaiement', k.confirmer,
      'infirmerMoyenPaiement', k.infirmer, 'debloquerVersement', k.debloquer,
      'mettreEnPause', false, 'leverPause', false, 'refuser', false,
      'consignerRetrait', k.retrait, 'rouvrir', k.rouvrir, 'definirResponsable', k.responsable,
      'agirEnLot', false, 'inviter', false, 'consignerPrevenu', k.prevenu, 'garderPourSuivi', false,
      'rattacher', k.rattacher, 'planifierEntretien', k.planifier, 'consignerEntretien', k.consigner,
      'dispenserEntretien', false, 'pieceACorriger', false, 'validerPiece', k.piece,
      'restreindre', false, 'leverRestriction', false, 'noterIndisponibilite', false,
      'leverIndisponibilite', false),
    'gestesGroupables', '[]'::jsonb,
    'listes', pg_catalog.jsonb_build_object(
      'modelesRefus', '[]'::jsonb, 'modelesPause', '[]'::jsonb,
      'complementSalleExamen', CASE WHEN k.complement
        THEN pg_catalog.to_jsonb(private.candidature_complement_codes('prequalification', 'enseignant'))
        ELSE '[]'::jsonb END,
      'complementSalleVerification', CASE WHEN k.complement
        THEN pg_catalog.to_jsonb(private.candidature_complement_codes('verifications', 'enseignant'))
        ELSE '[]'::jsonb END,
      'canauxRetrait', CASE WHEN k.retrait THEN '["conversation", "courriel"]'::jsonb ELSE '[]'::jsonb END,
      'codesClotureComplement', CASE WHEN k.complement THEN '["complement_clos"]'::jsonb ELSE '[]'::jsonb END,
      'canauxPrevenu', CASE WHEN k.prevenu THEN '["whatsapp"]'::jsonb ELSE '[]'::jsonb END,
      'modelesPrevenu', CASE WHEN k.prevenu THEN '["lien_inscription"]'::jsonb ELSE '[]'::jsonb END))
  FROM k;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Les pièces communes.
-- ---------------------------------------------------------------------------------------------------------------------
-- La décision que raconte un événement, ou NULL (une lecture, un contrôle automatique).
CREATE FUNCTION private.studio_reponse(p_geste text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT CASE p_geste WHEN 'admettre_verifications' THEN 'accepter'
                      WHEN 'demander_complement' THEN 'precision'
                      WHEN 'planifier_entretien' THEN 'planifier' END;
$function$;

-- Les travaux qu'ouvrent les missions actives d'une personne, et son objectif (le plus récent réglé).
CREATE FUNCTION private.studio_mission(p_profil uuid)
RETURNS TABLE (attribution_id uuid, travail text, par_jour smallint, par_semaine smallint, depuis timestamptz)
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT a.id, coalesce(o.travail, x.travail), o.par_jour, o.par_semaine, a.debut
    FROM private.mission_attributions a
    JOIN private.missions m ON m.id = a.mission_id
    LEFT JOIN private.studio_objectifs o ON o.attribution_id = a.id
    LEFT JOIN LATERAL (
      SELECT t.travail
        FROM (VALUES ('etudier', 'admettre_verifications', 'prequalification', 1),
                     ('planifier', 'planifier_entretien', 'verifications', 2)) AS t(travail, geste, etape, rang)
       WHERE t.geste = ANY (m.gestes)
         AND (a.perimetre -> 'etapes' IS NULL OR a.perimetre -> 'etapes' ? t.etape)
       ORDER BY t.rang LIMIT 1) x ON true
   WHERE a.profile_id = p_profil AND a.retiree_le IS NULL AND m.archivee_le IS NULL
     AND a.debut <= pg_catalog.clock_timestamp()
     AND (a.fin IS NULL OR a.fin > pg_catalog.clock_timestamp())
     AND coalesce(o.travail, x.travail) IS NOT NULL;
$function$;

-- Les décisions d'une personne entre deux instants : une par dossier et par jour de son fuseau.
CREATE FUNCTION private.studio_decisions(p_profil uuid, p_debut timestamptz, p_fuseau text)
RETURNS TABLE (candidature_id uuid, jour date, reponse text)
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT DISTINCT ON (d.candidature_id, d.jour) d.candidature_id, d.jour, d.reponse
    FROM (SELECT e.candidature_id, (e.cree_le AT TIME ZONE p_fuseau)::date AS jour, e.cree_le,
                 private.studio_reponse(e.details ->> 'geste') AS reponse
            FROM public.candidature_evenements e
           WHERE e.auteur_id = p_profil AND e.cree_le >= p_debut
             AND private.studio_reponse(e.details ->> 'geste') IS NOT NULL
          UNION ALL
          SELECT r.candidature_id, (r.cree_le AT TIME ZONE p_fuseau)::date, r.cree_le, 'laisser'
            FROM private.studio_remises r
           WHERE r.auteur_id = p_profil AND r.cree_le >= p_debut) d
   ORDER BY d.candidature_id, d.jour, d.cree_le DESC;
$function$;

-- La remise encore valable d'un dossier : rien n'a changé d'étape, d'état ni d'issue depuis.
CREATE FUNCTION private.studio_remise_active(p_candidature uuid)
RETURNS uuid
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT r.id FROM private.studio_remises r
   WHERE r.candidature_id = p_candidature
     AND NOT EXISTS (SELECT 1 FROM public.candidature_evenements e
                      WHERE e.candidature_id = r.candidature_id AND e.cree_le > r.cree_le
                        AND e.type IN ('transition', 'entretien', 'responsable'))
   ORDER BY r.cree_le DESC LIMIT 1;
$function$;

-- Le nom à montrer : celui en lettres latines quand il existe.
CREATE FUNCTION private.studio_nom(c public.candidatures)
RETURNS text
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$ SELECT coalesce(nullif(pg_catalog.btrim(c.nom_latin), ''), c.nom_complet); $function$;

REVOKE ALL ON FUNCTION private.studio_reponse(text), private.studio_mission(uuid),
  private.studio_decisions(uuid, timestamptz, text), private.studio_remise_active(uuid),
  private.studio_nom(public.candidatures) FROM PUBLIC, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. La personne invitée.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE FUNCTION public.mon_studio(p_fuseau text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi      uuid := auth.uid();
  v_fuseau   text;
  v_jour     date;
  v_semaine  date;
  v_travaux  text[];
  v_taches   jsonb;
  v_total    integer;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM private.ge_acteur() a WHERE a.profile_id = v_moi AND a.role <> 'admin') THEN
    RAISE EXCEPTION 'le Studio est aux personnes invitees par la direction' USING ERRCODE = '42501';
  END IF;
  v_fuseau := coalesce(private.moteur_fuseau_valide(p_fuseau), private.dir3_resume_fuseau(v_moi), 'UTC');
  v_jour := (pg_catalog.now() AT TIME ZONE v_fuseau)::date;
  v_semaine := pg_catalog.date_trunc('week', v_jour::timestamp)::date;
  SELECT coalesce(pg_catalog.array_agg(DISTINCT s.travail ORDER BY s.travail), '{}'::text[]) INTO v_travaux
    FROM private.studio_mission(v_moi) s;

  WITH candidates AS (
    -- À reprendre : un retour sans nouvelle décision depuis.
    SELECT 1 AS rang, 'reprendre' AS nature, c AS dossier, r.pose_le AS depuis
      FROM private.studio_retours r JOIN public.candidatures c ON c.id = r.candidature_id
     WHERE r.destinataire = v_moi AND r.verdict = 'reprendre' AND c.issue = 'en_cours'
       AND NOT EXISTS (SELECT 1 FROM public.candidature_evenements e
                        WHERE e.candidature_id = r.candidature_id AND e.auteur_id = v_moi AND e.cree_le > r.pose_le
                          AND private.studio_reponse(e.details ->> 'geste') IS NOT NULL)
    UNION ALL
    SELECT 2, 'etudier', c,
           coalesce((SELECT pg_catalog.max(e.cree_le) FROM public.candidature_evenements e
                      WHERE e.candidature_id = c.id AND e.etat_apres = 'en_examen'
                        AND e.etat_avant IS DISTINCT FROM 'en_examen'), c.recue_le)
      FROM public.candidatures c
     WHERE 'etudier' = ANY (v_travaux) AND c.type_code = 'enseignant' AND c.issue = 'en_cours'
       AND c.etape = 'prequalification' AND c.etat = 'en_examen' AND NOT c.en_pause
    UNION ALL
    SELECT 3, 'planifier', c, c.derniere_activite
      FROM public.candidatures c
     WHERE 'planifier' = ANY (v_travaux) AND c.type_code = 'enseignant' AND c.issue = 'en_cours'
       AND c.etape = 'verifications' AND c.etat = 'entretien_a_planifier' AND NOT c.en_pause
       AND c.responsable_id = v_moi
  ), ouvertes AS (
    SELECT DISTINCT ON ((k.dossier).id) k.*
      FROM candidates k
     WHERE private.mission_droit_dossier((k.dossier).id, 'lire')
       AND private.studio_remise_active((k.dossier).id) IS NULL
     ORDER BY (k.dossier).id, k.rang
  ), rangees AS (
    SELECT o.*, pg_catalog.row_number() OVER (ORDER BY o.rang, o.depuis, (o.dossier).id) AS n,
           pg_catalog.count(*) OVER () AS total
      FROM ouvertes o
  )
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'nature', x.nature, 'id', (x.dossier).id, 'reference', (x.dossier).reference,
           'nom', private.studio_nom(x.dossier), 'depuis', private.cand_instant(x.depuis),
           'raison', CASE WHEN x.nature = 'reprendre' THEN
             (SELECT r.raison FROM private.studio_retours r
               WHERE r.candidature_id = (x.dossier).id AND r.destinataire = v_moi AND r.verdict = 'reprendre'
               ORDER BY r.pose_le DESC LIMIT 1) END) ORDER BY x.n), '[]'::jsonb),
         coalesce(pg_catalog.max(x.total), 0)
    INTO v_taches, v_total
    FROM rangees x WHERE x.n <= 40;

  RETURN pg_catalog.jsonb_build_object(
    'prenom', (SELECT p.first_name FROM public.profiles p WHERE p.id = v_moi),
    'cote', (SELECT p.gender::text FROM public.profiles p WHERE p.id = v_moi),
    'travaux', pg_catalog.to_jsonb(v_travaux),
    'objectif', (SELECT pg_catalog.jsonb_build_object('jour', pg_catalog.sum(s.par_jour),
                                                      'semaine', pg_catalog.sum(s.par_semaine))
                   FROM private.studio_mission(v_moi) s WHERE s.par_jour IS NOT NULL HAVING pg_catalog.count(*) > 0),
    'fait', (SELECT pg_catalog.jsonb_build_object(
               'jour', pg_catalog.count(*) FILTER (WHERE d.jour = v_jour),
               'semaine', pg_catalog.count(*),
               'accepter', pg_catalog.count(*) FILTER (WHERE d.jour = v_jour AND d.reponse = 'accepter'),
               'precision', pg_catalog.count(*) FILTER (WHERE d.jour = v_jour AND d.reponse = 'precision'),
               'planifier', pg_catalog.count(*) FILTER (WHERE d.jour = v_jour AND d.reponse = 'planifier'),
               'laisser', pg_catalog.count(*) FILTER (WHERE d.jour = v_jour AND d.reponse = 'laisser'))
               FROM private.studio_decisions(v_moi, v_semaine::timestamp AT TIME ZONE v_fuseau, v_fuseau) d),
    'taches', v_taches,
    'total', v_total,
    'retour', (SELECT pg_catalog.jsonb_build_object(
                 'id', r.id, 'verdict', r.verdict, 'raison', r.raison, 'poseLe', private.cand_instant(r.pose_le),
                 'candidatureId', c.id, 'reference', c.reference, 'nom', private.studio_nom(c),
                 'reponse', private.studio_reponse(e.details ->> 'geste'), 'reponduLe', private.cand_instant(e.cree_le))
                 FROM private.studio_retours r
                 JOIN public.candidatures c ON c.id = r.candidature_id
                 JOIN public.candidature_evenements e ON e.id = r.evenement_id
                WHERE r.destinataire = v_moi AND r.pose_le > pg_catalog.now() - interval '14 days'
                  AND private.mission_droit_dossier(c.id, 'lire')
                ORDER BY r.pose_le DESC LIMIT 1));
END;
$function$;
REVOKE ALL ON FUNCTION public.mon_studio(text) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.mon_studio(text) TO authenticated;
COMMENT ON FUNCTION public.mon_studio(text) IS
  'Le Studio d''une personne invitée : sa mission, ce qu''elle a fait, ses tâches dans l''ordre, le dernier retour. N''écrit rien.';

CREATE FUNCTION public.studio_laisser(p_candidature uuid, p_remarque text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi      uuid := auth.uid();
  v_remarque text := nullif(pg_catalog.btrim(coalesce(p_remarque, '')), '');
  v_c        public.candidatures;
  v_id       uuid;
BEGIN
  IF p_candidature IS NULL OR p_cle IS NULL OR pg_catalog.length(coalesce(v_remarque, '')) > 500 THEN
    RAISE EXCEPTION 'remise invalide' USING ERRCODE = '22023';
  END IF;
  IF NOT private.mission_droit_dossier(p_candidature, 'lire') THEN
    RAISE EXCEPTION 'dossier hors de la mission' USING ERRCODE = '42501';
  END IF;
  SELECT r.id INTO v_id FROM private.studio_remises r WHERE r.auteur_id = v_moi AND r.cle = p_cle;
  IF v_id IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('id', v_id, 'rejoue', true);
  END IF;
  SELECT c.* INTO v_c FROM public.candidatures c WHERE c.id = p_candidature FOR UPDATE;
  IF v_c.issue <> 'en_cours' THEN
    RAISE EXCEPTION 'candidature terminee' USING ERRCODE = '22023';
  END IF;
  v_id := private.studio_remise_active(p_candidature);
  IF v_id IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('id', v_id, 'rejoue', true);
  END IF;
  INSERT INTO private.studio_remises (candidature_id, auteur_id, remarque, cle)
  VALUES (p_candidature, v_moi, v_remarque, p_cle) RETURNING id INTO v_id;
  PERFORM public.log_sensitive_access('studio_dossier_laisse', 'public.candidatures', p_candidature::text,
                                      pg_catalog.jsonb_build_object('remise', v_id));
  PERFORM private.push1_ajouter(d, 'studio', pg_catalog.jsonb_build_object('portee', 'direction', 'sujet', 'laisse'),
                                '/admin/equipe/studio', 'studio:laisse:' || v_id::text)
    FROM private.gp_direction_alertes() d;
  RETURN pg_catalog.jsonb_build_object('id', v_id, 'rejoue', false);
END;
$function$;
REVOKE ALL ON FUNCTION public.studio_laisser(uuid, text, uuid) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.studio_laisser(uuid, text, uuid) TO authenticated;
COMMENT ON FUNCTION public.studio_laisser(uuid, text, uuid) IS
  'Le Studio : laisser la direction décider d''un dossier de sa mission. Le dossier ne change pas ; la direction est prévenue.';

CREATE FUNCTION public.studio_ressources()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_role text := (SELECT a.role FROM private.ge_acteur() a WHERE a.profile_id = auth.uid());
BEGIN
  IF v_role IS NULL THEN
    RAISE EXCEPTION 'les ressources du Studio sont a l''equipe' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', r.id, 'travail', r.travail, 'nature', r.nature, 'titre', r.titre, 'utilite', r.utilite,
             'adresse', r.adresse, 'minutes', r.minutes, 'creeLe', private.cand_instant(r.cree_le))
           ORDER BY r.travail NULLS LAST, r.cree_le, r.id)
      FROM private.studio_ressources r
     WHERE r.retiree_le IS NULL
       AND (v_role = 'admin' OR r.travail IS NULL
            OR r.travail IN (SELECT s.travail FROM private.studio_mission(auth.uid()) s))), '[]'::jsonb);
END;
$function$;
REVOKE ALL ON FUNCTION public.studio_ressources() FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.studio_ressources() TO authenticated;
COMMENT ON FUNCTION public.studio_ressources() IS
  'Le Studio : les ressources ajoutées par la direction ; une personne invitée lit celles de sa mission et les générales.';

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. La direction.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE FUNCTION private.studio_direction()
RETURNS uuid
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'admin', false) THEN
    RAISE EXCEPTION 'reserve a la direction active' USING ERRCODE = '42501';
  END IF;
  RETURN auth.uid();
END;
$function$;
REVOKE ALL ON FUNCTION private.studio_direction() FROM PUBLIC, anon, authenticated, service_role;

-- La direction lit les dossiers de son côté, comme dans les candidatures (tous pour le super-admin).
CREATE FUNCTION private.studio_lisible(p_genre public.gender)
RETURNS boolean
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT EXISTS (SELECT 1 FROM private.cand_lecteur() l WHERE l.super_admin OR l.genre = p_genre);
$function$;
REVOKE ALL ON FUNCTION private.studio_lisible(public.gender) FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.studio_suivi()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM private.studio_direction();
  RETURN pg_catalog.jsonb_build_object(
    'personnes', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'profilId', p.id, 'nom', private.be_nom_membre(p.id), 'role', p.role::text, 'cote', p.gender::text,
               'attributionId', s.attribution_id, 'travail', s.travail, 'depuis', private.cand_instant(s.depuis),
               'objectif', CASE WHEN s.par_jour IS NOT NULL THEN
                 pg_catalog.jsonb_build_object('jour', s.par_jour, 'semaine', s.par_semaine) END,
               'jour', f.jour, 'semaine', f.semaine, 'derniere', private.cand_instant(f.derniere))
             ORDER BY private.be_nom_membre(p.id), s.travail, s.attribution_id)
        FROM (SELECT DISTINCT a.profile_id FROM private.mission_attributions a WHERE a.retiree_le IS NULL) q
        JOIN public.profiles p ON p.id = q.profile_id AND p.deleted_at IS NULL
             AND p.account_status = 'active'::public.account_status
        CROSS JOIN LATERAL private.studio_mission(p.id) s
        CROSS JOIN LATERAL (SELECT private.dir3_resume_fuseau(p.id) AS nom) z
        CROSS JOIN LATERAL (SELECT (pg_catalog.now() AT TIME ZONE z.nom)::date AS auj) j
        CROSS JOIN LATERAL (
          SELECT pg_catalog.count(*) FILTER (WHERE d.jour = j.auj) AS jour, pg_catalog.count(*) AS semaine,
                 (SELECT pg_catalog.max(e.cree_le) FROM public.candidature_evenements e
                   WHERE e.auteur_id = p.id AND private.studio_reponse(e.details ->> 'geste') IS NOT NULL) AS derniere
            FROM private.studio_decisions(p.id,
                   pg_catalog.date_trunc('week', j.auj::timestamp) AT TIME ZONE z.nom, z.nom) d
           WHERE CASE s.travail WHEN 'planifier' THEN d.reponse = 'planifier' ELSE d.reponse <> 'planifier' END) f),
      '[]'::jsonb),
    'aRelire', coalesce((
      SELECT pg_catalog.jsonb_agg(x.j ORDER BY x.le DESC) FROM (
        SELECT e.cree_le AS le, pg_catalog.jsonb_build_object(
                 'evenementId', e.id, 'profilId', e.auteur_id, 'nom', private.be_nom_membre(e.auteur_id),
                 'candidatureId', c.id, 'reference', c.reference, 'candidat', private.studio_nom(c),
                 'reponse', private.studio_reponse(e.details ->> 'geste'), 'le', private.cand_instant(e.cree_le)) AS j
          FROM public.candidature_evenements e
          JOIN public.candidatures c ON c.id = e.candidature_id
         WHERE e.cree_le > pg_catalog.now() - interval '14 days' AND private.studio_lisible(c.genre)
           AND e.auteur_id IN (SELECT a.profile_id FROM private.mission_attributions a)
           AND private.studio_reponse(e.details ->> 'geste') IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM private.studio_retours r WHERE r.evenement_id = e.id)
         ORDER BY e.cree_le DESC LIMIT 20) x), '[]'::jsonb),
    'laisses', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'id', r.id, 'candidatureId', c.id, 'reference', c.reference, 'candidat', private.studio_nom(c),
               'nom', private.be_nom_membre(r.auteur_id), 'remarque', r.remarque,
               'le', private.cand_instant(r.cree_le)) ORDER BY r.cree_le)
        FROM private.studio_remises r JOIN public.candidatures c ON c.id = r.candidature_id
       WHERE c.issue = 'en_cours' AND private.studio_lisible(c.genre)
         AND private.studio_remise_active(c.id) = r.id), '[]'::jsonb));
END;
$function$;
REVOKE ALL ON FUNCTION public.studio_suivi() FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.studio_suivi() TO authenticated;
COMMENT ON FUNCTION public.studio_suivi() IS
  'Le Studio vu par la direction : où en est chacun, les décisions à relire, les dossiers laissés. N''écrit rien.';

CREATE FUNCTION public.studio_confier(p_profil uuid, p_travail text, p_jour integer, p_semaine integer, p_cle uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi         uuid := private.studio_direction();
  v_gestes      text[];
  v_etapes      jsonb;
  v_mission     uuid;
  v_attribution uuid;
  v_nouvelle    boolean := false;
BEGIN
  IF p_profil IS NULL OR p_cle IS NULL OR p_travail IS NULL OR p_travail NOT IN ('etudier', 'planifier')
     OR coalesce(p_jour, 0) NOT BETWEEN 1 AND 30 OR coalesce(p_semaine, 0) NOT BETWEEN p_jour AND 150 THEN
    RAISE EXCEPTION 'parametres du Studio invalides' USING ERRCODE = '22023';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('studio-confier:' || p_profil::text, 0));
  -- Une mission de ce travail est déjà confiée : on règle seulement combien.
  SELECT s.attribution_id INTO v_attribution FROM private.studio_mission(p_profil) s
   WHERE s.travail = p_travail ORDER BY s.depuis DESC LIMIT 1;
  IF v_attribution IS NULL THEN
    IF p_travail = 'etudier' THEN
      v_gestes := ARRAY['admettre_verifications', 'demander_complement', 'lire'];
      v_etapes := '{"etapes": ["prequalification", "verifications"]}'::jsonb;
    ELSE
      v_gestes := ARRAY['consigner_entretien_non_tenu', 'consigner_entretien_tenu', 'lire', 'planifier_entretien',
                        'voir_contact'];
      v_etapes := '{"etapes": ["verifications"]}'::jsonb;
    END IF;
    SELECT m.id INTO v_mission FROM private.missions m
     WHERE m.archivee_le IS NULL AND m.gestes = v_gestes ORDER BY m.cree_le LIMIT 1;
    IF v_mission IS NULL THEN
      v_mission := public.creer_mission(
        CASE p_travail WHEN 'etudier' THEN 'Étudier les candidatures' ELSE 'Planifier les entretiens' END,
        v_gestes, p_cle);
    END IF;
    v_attribution := public.accorder_mission(p_profil, v_mission, v_etapes, NULL, NULL, p_cle);
    v_nouvelle := true;
  END IF;
  INSERT INTO private.studio_objectifs AS o (attribution_id, travail, par_jour, par_semaine, regle_par)
  VALUES (v_attribution, p_travail, p_jour, p_semaine, v_moi)
  ON CONFLICT (attribution_id) DO UPDATE
    SET par_jour = EXCLUDED.par_jour, par_semaine = EXCLUDED.par_semaine, regle_par = EXCLUDED.regle_par,
        regle_le = pg_catalog.now();
  PERFORM public.log_sensitive_access('studio_mission_confiee', 'private.mission_attributions', v_attribution::text,
    pg_catalog.jsonb_build_object('profil', p_profil, 'travail', p_travail, 'jour', p_jour, 'semaine', p_semaine));
  IF v_nouvelle THEN
    PERFORM private.push1_ajouter(p_profil, 'studio', pg_catalog.jsonb_build_object('sujet', 'mission'),
                                  '/admin/studio', 'studio:mission:' || v_attribution::text);
  END IF;
  RETURN v_attribution;
END;
$function$;
REVOKE ALL ON FUNCTION public.studio_confier(uuid, text, integer, integer, uuid) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.studio_confier(uuid, text, integer, integer, uuid) TO authenticated;
COMMENT ON FUNCTION public.studio_confier(uuid, text, integer, integer, uuid) IS
  'Le Studio : confier un travail à une personne de l''équipe, ou changer combien. La double vérification est celle des missions.';

CREATE FUNCTION public.studio_retourner(p_evenement bigint, p_verdict text, p_raison text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi    uuid := private.studio_direction();
  v_raison text := nullif(pg_catalog.btrim(coalesce(p_raison, '')), '');
  v_e      public.candidature_evenements;
  v_ex     private.studio_retours;
  v_id     uuid;
BEGIN
  IF p_evenement IS NULL OR p_verdict IS NULL OR p_verdict NOT IN ('bien', 'reprendre')
     OR pg_catalog.length(coalesce(v_raison, '')) > 500 OR (p_verdict = 'reprendre' AND v_raison IS NULL) THEN
    RAISE EXCEPTION 'retour invalide : la raison est obligatoire pour reprendre' USING ERRCODE = '22023';
  END IF;
  SELECT e.* INTO v_e FROM public.candidature_evenements e WHERE e.id = p_evenement FOR UPDATE;
  IF v_e.id IS NULL OR v_e.auteur_id IS NULL OR v_e.auteur_id = v_moi
     OR private.studio_reponse(v_e.details ->> 'geste') IS NULL
     OR NOT EXISTS (SELECT 1 FROM private.mission_attributions a WHERE a.profile_id = v_e.auteur_id)
     OR NOT EXISTS (SELECT 1 FROM public.candidatures c
                     WHERE c.id = v_e.candidature_id AND private.studio_lisible(c.genre)) THEN
    RAISE EXCEPTION 'ce travail ne se commente pas' USING ERRCODE = '22023';
  END IF;
  SELECT r.* INTO v_ex FROM private.studio_retours r WHERE r.evenement_id = p_evenement;
  IF v_ex.id IS NOT NULL THEN
    IF v_ex.verdict = p_verdict AND v_ex.raison IS NOT DISTINCT FROM v_raison THEN
      RETURN v_ex.id;
    END IF;
    RAISE EXCEPTION 'retour deja donne' USING ERRCODE = '22023';
  END IF;
  INSERT INTO private.studio_retours (evenement_id, candidature_id, destinataire, verdict, raison, pose_par)
  VALUES (p_evenement, v_e.candidature_id, v_e.auteur_id, p_verdict, v_raison, v_moi) RETURNING id INTO v_id;
  PERFORM private.push1_ajouter(v_e.auteur_id, 'studio', pg_catalog.jsonb_build_object('sujet', p_verdict),
                                '/admin/studio', 'studio:retour:' || v_id::text);
  RETURN v_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.studio_retourner(bigint, text, text) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.studio_retourner(bigint, text, text) TO authenticated;
COMMENT ON FUNCTION public.studio_retourner(bigint, text, text) IS
  'Le Studio : la direction dit d''une décision « bien fait » ou « à reprendre ». Une seule réponse par décision ; le dossier ne change pas.';

CREATE FUNCTION public.studio_ressource_ajouter(p_travail text, p_nature text, p_titre text, p_utilite text,
                                                p_adresse text, p_minutes integer, p_cle uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := private.studio_direction();
  v_id  uuid;
BEGIN
  IF p_cle IS NULL THEN
    RAISE EXCEPTION 'cle attendue' USING ERRCODE = '22023';
  END IF;
  SELECT r.id INTO v_id FROM private.studio_ressources r WHERE r.cree_par = v_moi AND r.cle = p_cle;
  IF v_id IS NOT NULL THEN
    RETURN v_id;
  END IF;
  INSERT INTO private.studio_ressources (travail, nature, titre, utilite, adresse, minutes, cle, cree_par)
  VALUES (nullif(p_travail, ''), p_nature, pg_catalog.btrim(p_titre),
          nullif(pg_catalog.btrim(coalesce(p_utilite, '')), ''), pg_catalog.btrim(p_adresse), p_minutes::smallint,
          p_cle, v_moi)
  RETURNING id INTO v_id;
  RETURN v_id;
EXCEPTION WHEN check_violation OR not_null_violation OR numeric_value_out_of_range THEN
  RAISE EXCEPTION 'ressource invalide' USING ERRCODE = '22023';
END;
$function$;
REVOKE ALL ON FUNCTION public.studio_ressource_ajouter(text, text, text, text, text, integer, uuid)
  FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.studio_ressource_ajouter(text, text, text, text, text, integer, uuid) TO authenticated;
COMMENT ON FUNCTION public.studio_ressource_ajouter(text, text, text, text, text, integer, uuid) IS
  'Le Studio : la direction ajoute une vidéo, un document ou un lien (adresse https).';

CREATE FUNCTION public.studio_ressource_retirer(p_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := private.studio_direction();
BEGIN
  UPDATE private.studio_ressources r SET retiree_le = pg_catalog.now(), retiree_par = v_moi
   WHERE r.id = p_id AND r.retiree_le IS NULL;
  RETURN FOUND;
END;
$function$;
REVOKE ALL ON FUNCTION public.studio_ressource_retirer(uuid) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.studio_ressource_retirer(uuid) TO authenticated;
COMMENT ON FUNCTION public.studio_ressource_retirer(uuid) IS 'Le Studio : retirer une ressource. Elle reste gardée, elle ne s''affiche plus.';
