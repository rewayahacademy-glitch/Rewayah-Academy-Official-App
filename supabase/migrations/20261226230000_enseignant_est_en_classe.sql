-- « Votre enseignant est en classe » (directeur, 23/12/2026 : « pourquoi ne pas ajouter un marqueur visible pour l'élève
-- pour lui indiquer que l'enseignant est en classe ? »). La réponse que la famille lit déjà (salle_etat_attente) dit en
-- plus si l'enseignant est là. Chaîne : docs/current/ELEVE-FAMILLE-ACCUEIL-SEANCE-2026-12-23/03-L-ENSEIGNANT-EST-EN-CLASSE.md.
-- La présence est celle de la règle du remplacement (private.enseignant_present, délai salle.sorties.delai_secondes) :
-- aucune seconde définition. La personne est l'enseignant effectif de la séance (le remplaçant quand il a pris le cours).
-- salle_etat_attente repart de 20261221000000_h27_remplacement_bout.sql, la même qu'en production le 23/12/2026
-- (empreinte ci-dessous) ; seules les réponses d'une séance encore attendue gagnent trois champs. Porte d'entrée, états et
-- droits inchangés. Une application plus ancienne ignore ces champs. Aucune donnée écrite. Rejouable.

DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = pg_catalog.to_regprocedure('public.salle_etat_attente(uuid)');
  IF v_md5 IS NULL OR v_md5 NOT IN ('bca6855f6ad7673a621bc0ede40aabc6', 'b5f960a0ce04beedd0e1f18552f3d346') THEN
    RAISE EXCEPTION 'enseignant_est_en_classe : corps inattendu pour salle_etat_attente (md5 %), relire la production', v_md5;
  END IF;
  IF pg_catalog.to_regprocedure('private.enseignant_present(uuid,uuid,timestamptz)') IS NULL
     OR pg_catalog.to_regprocedure('private.enseignant_connexion(uuid,uuid,timestamptz)') IS NULL
     OR pg_catalog.to_regprocedure('private.salle_enseignant_effectif(uuid)') IS NULL THEN
    RAISE EXCEPTION 'enseignant_est_en_classe : une fonction de la presence manque, relire la production';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.salle_enseignant_vu(p_session uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- enseignant_venu : il est entré au moins une fois (« pas encore » ne se dit plus après).
  SELECT pg_catalog.jsonb_build_object(
           'enseignant_present', private.enseignant_present(s.id, x.id, pg_catalog.clock_timestamp()),
           'enseignant_venu', c.ouvertes > 0 OR c.fermee_le IS NOT NULL,
           'par_remplacant', x.id IS DISTINCT FROM s.teacher_id)
    FROM public.sessions s
   CROSS JOIN LATERAL (SELECT private.salle_enseignant_effectif(s.id) AS id) x
   CROSS JOIN LATERAL private.enseignant_connexion(s.id, x.id, pg_catalog.clock_timestamp()) c
   WHERE s.id = p_session;
$function$;

CREATE OR REPLACE FUNCTION public.salle_etat_attente(p_session uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role public.app_role := public.app_role();
  v_autorise boolean := false;
  v_seance record;
  v_code text;
  v_motif text;
  v_depuis timestamptz;
  v_report record;
  v_nouvelle timestamptz;
  v_dernier record;
BEGIN
  -- Qui lit : l'eleve de la seance, ou le tuteur d'un eleve de la seance. Exigence positive ; la meme reponse pour une
  -- seance inconnue et pour une seance d'un autre.
  IF v_uid IS NOT NULL AND public.app_account_valid() THEN
    IF v_role = 'student' THEN
      v_autorise := EXISTS (SELECT 1 FROM private.acces_eleves_seance(p_session) AS e(id) WHERE e.id = v_uid);
    ELSIF v_role = 'guardian' THEN
      v_autorise := EXISTS (SELECT 1 FROM private.acces_eleves_seance(p_session) AS e(id)
                             WHERE public.est_du_foyer(e.id));
    END IF;
  END IF;
  IF v_autorise IS NOT TRUE THEN
    RAISE EXCEPTION 'SalleAttenteNonAutorisee' USING ERRCODE = '42501';
  END IF;

  SELECT s.status, s.motif_annulation, g.nature_fermeture
    INTO v_seance
    FROM public.sessions s
    LEFT JOIN public.groupes g ON g.id = s.groupe_id
   WHERE s.id = p_session AND s.deleted_at IS NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'SalleAttenteNonAutorisee' USING ERRCODE = '42501';
  END IF;

  -- Annulee : le motif, avec les regles des vues mes_seances_v et mes_seances_enseignant_v.
  IF v_seance.status IN ('canceled', 'canceled_late') THEN
    SELECT sse.motif, sse.constatee_le INTO v_code, v_depuis
      FROM public.seances_sans_eleve sse
     WHERE sse.session_id = p_session;
    IF v_code IS NULL THEN
      IF v_seance.nature_fermeture IS NOT NULL AND v_seance.motif_annulation LIKE 'fermeture de la classe (%' THEN
        v_code := 'classe_fermee';
        IF pg_catalog.strpos(v_seance.motif_annulation, ') : ') > 0 THEN
          v_motif := NULLIF(pg_catalog.btrim(pg_catalog.substr(v_seance.motif_annulation,
                       pg_catalog.strpos(v_seance.motif_annulation, ') : ') + 4)), '');
        END IF;
      ELSE
        v_motif := NULLIF(pg_catalog.btrim(v_seance.motif_annulation), '');
      END IF;
    END IF;
    RETURN pg_catalog.jsonb_build_object('etat', 'annulee', 'motif', v_motif, 'motif_code', v_code,
                                         'depuis', v_depuis);
  END IF;

  -- Reportee (H18) : la nouvelle date quand elle est fixee.
  SELECT r.cree_le, r.seance_nouvelle_id INTO v_report
    FROM public.seances_reportees r
   WHERE r.session_id = p_session;
  IF FOUND THEN
    SELECT n.started_at INTO v_nouvelle
      FROM public.sessions n
     WHERE n.id = v_report.seance_nouvelle_id AND n.deleted_at IS NULL
       AND n.status NOT IN ('canceled', 'canceled_late');
    RETURN pg_catalog.jsonb_build_object('etat', 'reportee', 'depuis', v_report.cree_le,
                                         'nouvelle_debut', v_nouvelle);
  END IF;

  -- Terminee : plus rien a attendre (l'ecran de fin le dit deja).
  IF v_seance.status IN ('ended', 'student_absent', 'tech_failure', 'teacher_absent') THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'terminee');
  END IF;

  -- Le remplacement : le dernier evenement de la seance.
  SELECT r.evenement, r.cree_le INTO v_dernier
    FROM public.remplacements_seance r
   WHERE r.session_id = p_session
   ORDER BY r.cree_le DESC, r.id DESC
   LIMIT 1;
  IF FOUND THEN
    IF v_dernier.evenement IN ('remplacement_pris', 'remplacement_designe_admin') THEN
      -- H27 (19/12/2026) : le remplacant retenu n'est pas venu, ou est sorti : un remplacant est de nouveau recherche.
      v_depuis := private.remplacement_cycle_remplacant_ouvert(p_session);
      IF v_depuis IS NOT NULL THEN
        RETURN pg_catalog.jsonb_build_object('etat', 'remplacant_cherche', 'depuis', v_depuis)
             || private.salle_enseignant_vu(p_session);
      END IF;
      RETURN pg_catalog.jsonb_build_object('etat', 'remplacant_arrive', 'depuis', v_dernier.cree_le)
             || private.salle_enseignant_vu(p_session);
    END IF;
    IF v_dernier.evenement = 'absence_declaree' THEN
      RETURN pg_catalog.jsonb_build_object('etat', 'remplacant_cherche', 'depuis', v_dernier.cree_le)
             || private.salle_enseignant_vu(p_session);
    END IF;
  END IF;

  -- La pre-alerte du cycle courant encore ouverte (H2) : un remplacant est recherche.
  SELECT pa.cree_le INTO v_depuis
    FROM public.remplacements_preparation pa
   WHERE pa.session_id = p_session AND pa.evenement = 'pre_alerte'
     AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                      WHERE x.session_id = p_session AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
     AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                      WHERE y.session_id = p_session AND y.cycle > pa.cycle)
   ORDER BY pa.cycle DESC
   LIMIT 1;
  IF FOUND THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'remplacant_cherche', 'depuis', v_depuis)
             || private.salle_enseignant_vu(p_session);
  END IF;

  RETURN pg_catalog.jsonb_build_object('etat', 'attente_titulaire') || private.salle_enseignant_vu(p_session);
END;
$function$;

REVOKE ALL ON FUNCTION private.salle_enseignant_vu(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.salle_etat_attente(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.salle_etat_attente(uuid) TO authenticated, service_role;
