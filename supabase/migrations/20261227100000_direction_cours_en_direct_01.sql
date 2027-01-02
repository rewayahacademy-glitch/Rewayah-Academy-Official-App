DO $m$ DECLARE t text := $charge$-- COURS EN DIRECT (directeur, 01/01/2027) : entrer dans toutes les salles et remplacer l'enseignant, un seul parcours.
-- Plan : docs/current/COURS-EN-DIRECT-2027-01-01.md.
--
-- Une seule verite, "qui tient le cours" (private.c29_enseignant_effectif_session), lue par la salle, les avis, la
-- presence, la paie et le cahier. La direction l'ecrit dans le journal qui existe deja (public.remplacements_seance) :
--   confier a un enseignant ; rendre au titulaire (remplacant = titulaire) ; le prendre elle-meme (remplacant = elle).
-- Une decision de la direction est ferme (decision_direction) : le premier entre ne la defait plus.
--
-- Les grandes fonctions sont retouchees au passage exact (private.lot1_inserer) : si un passage manque ou apparait un autre
-- nombre de fois, tout s'arrete et rien n'est ecrit.
--
-- Aucune ligne effacee. Seuls mots d'effacement : la reecriture d'un CHECK (remplacements_seance_payload_check).

-- 1. Le journal.
ALTER TABLE public.remplacements_seance
  ADD COLUMN decision_direction boolean NOT NULL DEFAULT false,
  ADD COLUMN motif text,
  ADD CONSTRAINT remplacements_seance_motif_check
    CHECK (motif IS NULL OR motif IN ('absent', 'connexion', 'autre', 'retour', 'direction'));
ALTER TABLE public.remplacements_seance DROP CONSTRAINT remplacements_seance_payload_check;
ALTER TABLE public.remplacements_seance ADD CONSTRAINT remplacements_seance_payload_check CHECK (
  (evenement = 'absence_declaree' AND enseignant_remplacant_id IS NULL AND NOT decision_direction)
  OR (evenement IN ('remplacement_pris', 'remplacement_designe_admin') AND enseignant_remplacant_id IS NOT NULL
      AND (enseignant_remplacant_id <> enseignant_titulaire_id
           OR (decision_direction AND evenement = 'remplacement_designe_admin'))));
COMMENT ON COLUMN public.remplacements_seance.decision_direction IS
  'Decision prise par la direction pendant le cours : elle dit seule qui tient la seance (le premier entre n''y change rien).';
COMMENT ON COLUMN public.remplacements_seance.motif IS
  'Pourquoi la direction l''a decide : absent, connexion, autre, retour (rendu au titulaire), direction (elle donne le cours).';

-- La direction a demande le report d'un cours que personne ne tient.
CREATE TABLE private.cours_reports_demandes (
  session_id uuid PRIMARY KEY REFERENCES public.sessions (id),
  demande_par uuid NOT NULL REFERENCES public.profiles (id),
  demande_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
ALTER TABLE private.cours_reports_demandes ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.cours_reports_demandes FROM PUBLIC, anon, authenticated;

-- Le delai apres lequel la carte propose un autre nom, reglable comme les autres delais du remplacement.
INSERT INTO public.app_config (key, value) VALUES ('remplacement.entree_attendue_minutes', '2'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- 2. Les lectures communes.
CREATE FUNCTION private.est_direction(p_profil uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = p_profil AND p.role = 'admin');
$f$;
REVOKE ALL ON FUNCTION private.est_direction(uuid) FROM PUBLIC, anon, authenticated;

-- Un compte de la direction est dans la salle, visible. Le jeton dit qui est entre comme direction, les arrivees et les
-- departs disent qui y est encore.
CREATE FUNCTION private.direction_en_salle(p_session uuid, p_maintenant timestamptz) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  SELECT EXISTS (
    SELECT 1
      FROM (SELECT DISTINCT g.profile_id FROM public.video_token_grants g
             WHERE g.session_id = p_session AND g.role IN ('admin_visible', 'teacher')) d
      JOIN public.profiles p ON p.id = d.profile_id AND p.role = 'admin'
     CROSS JOIN LATERAL private.enseignant_connexion(p_session, d.profile_id, p_maintenant) c
     WHERE c.ouvertes > 0);
$f$;
REVOKE ALL ON FUNCTION private.direction_en_salle(uuid, timestamptz) FROM PUBLIC, anon, authenticated;

CREATE FUNCTION private.eleves_en_salle(p_session uuid, p_maintenant timestamptz) RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  SELECT pg_catalog.count(*)::integer
    FROM private.acces_eleves_seance(p_session) AS e(id)
   CROSS JOIN LATERAL private.enseignant_connexion(p_session, e.id, p_maintenant) c
   WHERE c.ouvertes > 0;
$f$;
REVOKE ALL ON FUNCTION private.eleves_en_salle(uuid, timestamptz) FROM PUBLIC, anon, authenticated;

-- Le report automatique n'interrompt jamais un cours ou la direction est avec au moins un eleve, sauf si elle l'a demande.
CREATE FUNCTION private.direction_garde_la_salle(p_session uuid, p_maintenant timestamptz) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  SELECT NOT EXISTS (SELECT 1 FROM private.cours_reports_demandes r WHERE r.session_id = p_session)
         AND private.direction_en_salle(p_session, p_maintenant)
         AND private.eleves_en_salle(p_session, p_maintenant) > 0;
$f$;
REVOKE ALL ON FUNCTION private.direction_garde_la_salle(uuid, timestamptz) FROM PUBLIC, anon, authenticated;

-- Le cours peut encore changer de mains : commence, pas fini, pas reporte ; apres T + seance_non_tenue, tant que
-- quelqu'un est dans la salle.
CREATE FUNCTION private.cours_vivant(p_session uuid, p_maintenant timestamptz) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  SELECT private.remplacement_seance_en_cours(p_session, p_maintenant) OR coalesce((
    SELECT s.status IN ('planned', 'preflight', 'in_progress')
           AND s.started_at <= p_maintenant AND p_maintenant < s.ended_at
           AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
           AND NOT EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = s.id)
           AND (private.eleves_en_salle(s.id, p_maintenant) > 0
                OR private.direction_en_salle(s.id, p_maintenant)
                OR private.enseignant_present(s.id, private.salle_enseignant_effectif(s.id), p_maintenant))
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
     WHERE s.id = p_session AND s.deleted_at IS NULL AND s.teacher_id IS NOT NULL), false);
$f$;
REVOKE ALL ON FUNCTION private.cours_vivant(uuid, timestamptz) FROM PUBLIC, anon, authenticated;

CREATE FUNCTION private.cours_nom(p_profil uuid) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $f$
  SELECT nullif(pg_catalog.btrim(pg_catalog.concat_ws(' ', p.first_name, p.last_name)), '')
    FROM public.profiles p WHERE p.id = p_profil;
$f$;
REVOKE ALL ON FUNCTION private.cours_nom(uuid) FROM PUBLIC, anon, authenticated;

-- 3. Qui tient le cours : la decision de la direction passe avant le premier entre.
-- Apres un changement d'enseignant pendant le cours (20261226402300), la derniere decision fait foi : la direction peut
-- rendre ce cours a l'ancien, qui rentre alors dans la salle.
CREATE OR REPLACE FUNCTION private.ecarte_par_changement(p_session uuid, p_enseignant uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (SELECT 1 FROM public.remplacements_seance c
                  WHERE c.session_id = p_session AND c.origine = 'changement_classe')
     AND coalesce((SELECT r.enseignant_remplacant_id <> p_enseignant
                     FROM public.remplacements_seance r
                    WHERE r.session_id = p_session AND (r.origine = 'changement_classe' OR r.decision_direction)
                    ORDER BY r.cree_le DESC, r.id DESC LIMIT 1), false);
$$;
CREATE OR REPLACE FUNCTION private.a3bis_premier_entre(p_session_id uuid, p_titulaire uuid, p_remplacant uuid, p_depuis timestamp with time zone)
 RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $function$
  SELECT CASE WHEN EXISTS (SELECT 1 FROM public.remplacements_seance r
                            WHERE r.session_id = p_session_id AND r.cree_le = p_depuis
                              AND r.enseignant_remplacant_id = p_remplacant AND r.decision_direction)
    THEN p_remplacant
    ELSE (
      SELECT g.profile_id
        FROM public.video_token_grants g
       WHERE g.session_id = p_session_id
         AND g.role = 'teacher'
         AND g.profile_id IN (p_titulaire, p_remplacant)
         -- Le remplacant ne recoit un jeton enseignant qu'une fois la seance
         -- prise : tous les siens comptent. Ceux du titulaire, seulement depuis
         -- la prise (emis_le vaut now() de la demande, cree_le clock_timestamp()).
         AND (g.profile_id = p_remplacant
              OR (g.emis_le >= p_depuis AND NOT private.ecarte_par_changement(p_session_id, g.profile_id)))
       ORDER BY g.emis_le, g.id
       LIMIT 1)
  END;
$function$;

-- Le cours a-t-il ete tenu. Ajouts : tous ceux qui l'ont tenu comptent (pas seulement le dernier) ; apres une decision de
-- la direction, celui qu'elle a nomme garde le delai d'entree avant que le cours soit dit non tenu.
CREATE OR REPLACE FUNCTION private.snt_seance_tenue(p_session uuid, p_maintenant timestamp with time zone)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_s record;
  v_repere timestamptz;
  v_delai integer := public.app_config_int('salle.sorties.delai_secondes', 30);
  v_seuil integer := public.app_config_int('presence.seuil_present_pourcentage', 50);
  v_non_tenue integer := private.remplacement_reglage('remplacement.seance_non_tenue_minutes');
  v_entree integer := private.remplacement_reglage('remplacement.perte_acces_minutes');
  v_ens uuid;
  v_secondes numeric := 0;
BEGIN
  SELECT s.id, s.teacher_id, s.started_at, s.ended_at,
         (SELECT pg_catalog.array_agg(DISTINCT r.enseignant_remplacant_id) FROM public.remplacements_seance r
           WHERE r.session_id = s.id AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
             AND r.enseignant_remplacant_id <> s.teacher_id) AS remplacants,
         (SELECT pg_catalog.max(r.cree_le) FROM public.remplacements_seance r
           WHERE r.session_id = s.id AND r.decision_direction) AS decide_le
    INTO v_s
    FROM public.sessions s
   WHERE s.id = p_session;
  IF NOT FOUND OR p_maintenant IS NULL THEN
    RETURN false;
  END IF;
  IF EXISTS (SELECT 1 FROM private.cours_reports_demandes r WHERE r.session_id = p_session) THEN
    RETURN false;
  END IF;
  -- Le repere : T + seance_non_tenue (ou maintenant, ou la fin prevue, s'ils sont plus tot). Tout se lit a ce repere :
  -- la reponse ne change plus d'une minute a l'autre.
  v_repere := LEAST(p_maintenant,
                    GREATEST(v_s.started_at + pg_catalog.make_interval(mins => v_non_tenue),
                             v_s.decide_le + pg_catalog.make_interval(mins => v_entree)),
                    v_s.ended_at);
  -- La direction vient de nommer quelqu'un : il a le temps d'entrer.
  IF v_s.decide_le IS NOT NULL AND p_maintenant < v_s.decide_le + pg_catalog.make_interval(mins => v_entree)
     AND p_maintenant < v_s.ended_at THEN
    RETURN true;
  END IF;
  FOREACH v_ens IN ARRAY pg_catalog.array_remove(v_s.remplacants || v_s.teacher_id, NULL) LOOP
    -- Dans la salle au repere.
    IF coalesce((SELECT c.ouvertes > 0 FROM private.enseignant_connexion(p_session, v_ens, v_repere) c), false) THEN
      RETURN true;
    END IF;
    -- En train d'entrer : un jeton enseignant emis dans le delai qui precede le repere (le webhook de l'entree peut
    -- arriver une seconde apres ; le jeton est emis sous le verrou de la seance).
    IF EXISTS (SELECT 1 FROM public.video_token_grants t
                WHERE t.session_id = p_session AND t.profile_id = v_ens AND t.role = 'teacher'
                  AND t.emis_le > v_repere - pg_catalog.make_interval(secs => v_delai)
                  AND t.emis_le <= v_repere) THEN
      RETURN true;
    END IF;
    v_secondes := v_secondes + coalesce((
      SELECT m.secondes FROM private.presence_mesure(p_session, v_ens, v_s.started_at, v_repere) m), 0);
  END LOOP;
  -- Present une part suffisante du temps ecoule (meme seuil que la presence des eleves, reglage de la direction).
  RETURN v_repere > v_s.started_at
     AND v_secondes * 100 >= v_seuil * extract(epoch FROM (v_repere - v_s.started_at));
END;
$function$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '5400cabe1defdb7f05c732a892f6293b' THEN RAISE EXCEPTION 'morceau 1 : texte abime, rien n''est installe'; END IF; EXECUTE t; END $m$;
