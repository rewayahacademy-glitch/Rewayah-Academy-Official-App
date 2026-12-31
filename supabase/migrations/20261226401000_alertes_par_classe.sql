-- CLASSE-ET-PAIEMENT C (directeur, 31/12/2026) : un interrupteur « Alertes d'absence et de retard » dans les reglages de
-- CHAQUE classe, allume par defaut, direction seulement, ecrit au journal. Eteint, rien ne part pour cette classe : retard,
-- absence, recherche d'un remplacant, offres aux autres enseignants, alertes a la direction, dans la cloche, en push et en
-- courriel. Ce qui s'est passe reste vrai : la seance non tenue passe « enseignant absent » et son report est ecrit, sans
-- message.
--
-- UNE SEULE REGLE : private.classe_alertes(groupe). Elle est lue a trois endroits :
--   1. private.classe_alertes_garde, posee sur notifications et courriels_sortants : aucune ligne d'absence ou de retard ne
--      nait pour cette classe, d'ou qu'elle vienne (le push part d'une notification) ;
--   2. private.remplacement_candidat : personne n'est candidat, donc aucune offre ni « Je suis pret » ;
--   3. private.remplacement_auto_passer et private.seance_attente_prevenir : la recherche ne s'ouvre pas, et l'ecran
--      d'attente ne dit pas qu'on cherche quelqu'un.
-- Rejouable ; rien n'est efface. Sans ligne de reglage, tout est comme avant : l'ancienne application n'y voit rien.

CREATE TABLE IF NOT EXISTS public.classes_reglages (
  groupe_id uuid PRIMARY KEY REFERENCES public.groupes(id),
  alertes boolean NOT NULL DEFAULT true,
  alertes_par uuid REFERENCES public.profiles(id),
  alertes_le timestamptz
);
ALTER TABLE public.classes_reglages ENABLE ROW LEVEL SECURITY;
-- Aucune politique : la table ne se lit et ne s'ecrit que par les portes ci-dessous (une famille ne lit pas ces reglages).
REVOKE ALL ON TABLE public.classes_reglages FROM PUBLIC, anon, authenticated;
COMMENT ON TABLE public.classes_reglages IS
  'Reglages d''une classe tenus par la direction (alertes d''absence et de retard). Sans ligne : tout est allume.';

CREATE OR REPLACE FUNCTION private.classe_alertes(p_groupe uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce((SELECT r.alertes FROM public.classes_reglages r WHERE r.groupe_id = p_groupe), true);
$$;
REVOKE ALL ON FUNCTION private.classe_alertes(uuid) FROM PUBLIC, anon, authenticated;

-- Les evenements d'absence, de retard et de remplacement. « seance_reportee_fixee » n'en est pas : une personne a choisi la
-- nouvelle date, la famille doit la connaitre.
CREATE OR REPLACE FUNCTION private.evenement_alerte_classe(p_evenement text)
RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $$
  SELECT coalesce(p_evenement = ANY (ARRAY[
    'enseignante_absente', 'titulaire_en_retard', 'enseignant_sorti_salle',
    'remplacement_propose', 'remplacement_pris', 'remplacement_avertissement', 'remplacement_pre_alerte',
    'remplacement_inutile', 'remplacement_personne_en_salle', 'remplacant_arrive',
    'seance_reportee', 'seance_reportee_direction', 'seance_reportee_sans_date',
    'assiduite_avertissement', 'assiduite_classe_a_retirer']), false);
$$;
REVOKE ALL ON FUNCTION private.evenement_alerte_classe(text) FROM PUBLIC, anon, authenticated;

-- La garde : la classe se lit dans la ligne (groupe_id, sinon la seance).
CREATE OR REPLACE FUNCTION private.classe_alertes_garde()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_ligne jsonb;
  v_params jsonb;
  v_groupe uuid;
  v_uuid constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
BEGIN
  v_ligne := pg_catalog.to_jsonb(NEW);
  IF NOT private.evenement_alerte_classe(v_ligne ->> CASE WHEN TG_TABLE_NAME = 'notifications'
                                                          THEN 'evenement' ELSE 'modele' END) THEN
    RETURN NEW;
  END IF;
  v_params := v_ligne -> CASE WHEN TG_TABLE_NAME = 'notifications' THEN 'params' ELSE 'donnees' END;
  IF (v_params ->> 'groupe_id') ~ v_uuid THEN
    v_groupe := (v_params ->> 'groupe_id')::uuid;
  ELSIF (v_params ->> 'session_id') ~ v_uuid THEN
    SELECT s.groupe_id INTO v_groupe FROM public.sessions s WHERE s.id = (v_params ->> 'session_id')::uuid;
  END IF;
  IF v_groupe IS NOT NULL AND NOT private.classe_alertes(v_groupe) THEN
    RETURN NULL;
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION private.classe_alertes_garde() FROM PUBLIC, anon, authenticated;

-- « a_ » : avant les autres declencheurs BEFORE INSERT.
CREATE OR REPLACE TRIGGER a_classe_alertes_garde BEFORE INSERT ON public.notifications
  FOR EACH ROW EXECUTE FUNCTION private.classe_alertes_garde();
CREATE OR REPLACE TRIGGER a_classe_alertes_garde BEFORE INSERT ON public.courriels_sortants
  FOR EACH ROW EXECUTE FUNCTION private.classe_alertes_garde();

CREATE OR REPLACE FUNCTION private.remplacement_candidat(p_session_id uuid, p_teacher_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (SELECT 1 FROM public.sessions s
                  WHERE s.id = p_session_id AND s.teacher_id <> p_teacher_id
                    -- 31/12/2026 : les alertes de cette classe sont eteintes, aucun remplacant n'est cherche.
                    AND private.classe_alertes(s.groupe_id))
     AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r
                      WHERE r.session_id = p_session_id
                        AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
                        AND r.enseignant_remplacant_id = p_teacher_id)
     AND private.remplacant_eligible_sans_genre(p_session_id, p_teacher_id)
     AND private.remplacant_libre_a_l_heure(p_session_id, p_teacher_id);
$$;

CREATE OR REPLACE FUNCTION private.seance_attente_prevenir(p_session uuid)
RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_groupe uuid;
  v_debut timestamptz;
  v_n integer;
BEGIN
  SELECT s.groupe_id, s.started_at INTO v_groupe, v_debut
    FROM public.sessions s
    JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
   WHERE s.id = p_session AND s.deleted_at IS NULL
     AND s.status IN ('planned', 'preflight', 'in_progress');
  -- 31/12/2026 : alertes eteintes, personne n'est prevenu et l'attente ne dit pas qu'un remplacant est recherche.
  IF v_groupe IS NULL OR NOT private.classe_alertes(v_groupe) THEN
    RETURN false;
  END IF;
  INSERT INTO public.seances_attente_prevenue (session_id) VALUES (p_session)
  ON CONFLICT (session_id) DO NOTHING;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  IF v_n = 0 THEN
    RETURN false;
  END IF;
  PERFORM private.notifier_classe(
    v_groupe, 'titulaire_en_retard', p_session := p_session, p_instant := v_debut,
    p_sans_enseignant := true);
  RETURN true;
END;
$$;

-- La recherche d'un remplacant (etape a) : une seule condition de plus dans la fonction installee, relue telle qu'elle est.
-- Le texte attendu absent ou en double : la migration s'arrete, rien n'est ecrit a moitie.
DO $migration$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.remplacement_auto_passer(timestamptz)'::regprocedure);
  v_ancre constant text := 'OR private.seance_sans_eleve(v_s.id) IS NOT NULL THEN
        CONTINUE;';
  v_neuf constant text := 'OR private.seance_sans_eleve(v_s.id) IS NOT NULL
         -- 31/12/2026 : les alertes de la classe sont eteintes, aucune recherche ne s''ouvre.
         OR NOT private.classe_alertes(v_s.groupe_id) THEN
        CONTINUE;';
BEGIN
  IF pg_catalog.strpos(v_def, 'private.classe_alertes(v_s.groupe_id)') > 0 THEN
    RETURN;
  END IF;
  IF (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_ancre, '')))
     <> pg_catalog.length(v_ancre) THEN
    RAISE EXCEPTION 'remplacement_auto_passer : ancre introuvable ou multiple';
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre, v_neuf);
END;
$migration$;

CREATE OR REPLACE FUNCTION public.reglages_classe(p_classe uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT coalesce(private.a_capacite('classes.voir'), false) THEN
    RAISE EXCEPTION 'ReglagesClasseNonAutorises' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = p_classe) THEN
    RAISE EXCEPTION 'classe introuvable' USING ERRCODE = 'P0002';
  END IF;
  RETURN (SELECT pg_catalog.jsonb_build_object(
            'alertes', coalesce(r.alertes, true),
            'alertes_par', nullif(pg_catalog.btrim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, '')), ''),
            'alertes_le', r.alertes_le)
            FROM (SELECT p_classe AS id) c
            LEFT JOIN public.classes_reglages r ON r.groupe_id = c.id
            LEFT JOIN public.profiles p ON p.id = r.alertes_par);
END;
$$;
REVOKE ALL ON FUNCTION public.reglages_classe(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reglages_classe(uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.regler_alertes_classe(p_classe uuid, p_actives boolean)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_avant boolean;
BEGIN
  IF NOT coalesce(private.a_capacite('classes.gerer'), false) THEN
    RAISE EXCEPTION 'ReglagesClasseNonAutorises' USING ERRCODE = '42501';
  END IF;
  IF p_actives IS NULL THEN
    RAISE EXCEPTION 'valeur absente' USING ERRCODE = '22023';
  END IF;
  PERFORM 1 FROM public.groupes g WHERE g.id = p_classe FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'classe introuvable' USING ERRCODE = 'P0002';
  END IF;
  v_avant := private.classe_alertes(p_classe);
  IF v_avant <> p_actives THEN
    INSERT INTO public.classes_reglages (groupe_id, alertes, alertes_par, alertes_le)
    VALUES (p_classe, p_actives, auth.uid(), pg_catalog.clock_timestamp())
    ON CONFLICT (groupe_id) DO UPDATE
       SET alertes = EXCLUDED.alertes, alertes_par = EXCLUDED.alertes_par, alertes_le = EXCLUDED.alertes_le;
    PERFORM public.log_sensitive_access('classe_alertes_reglees', 'groupes', p_classe::text,
      pg_catalog.jsonb_build_object('avant', v_avant, 'apres', p_actives));
  END IF;
  RETURN public.reglages_classe(p_classe);
END;
$$;
REVOKE ALL ON FUNCTION public.regler_alertes_classe(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.regler_alertes_classe(uuid, boolean) TO authenticated, service_role;
