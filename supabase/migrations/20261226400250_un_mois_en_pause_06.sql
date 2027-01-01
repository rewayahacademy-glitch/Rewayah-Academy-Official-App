-- PAUSE ET PAIEMENT (25/12/2026), 6 sur 6 : les gestes de la pause.
--   private.pause_suivre (declencheur) : chaque pause acceptee, annulee ou ecourtee recale aussitot l'argent de l'eleve, quel
--     que soit le geste. Il refuse, en annulant le geste entier :
--       pause_fin_de_mois           : la pause finirait avant la fin d'un mois pas encore commence quand elle a ete accordee
--                                     (retour en cours de mois : aucune regle ecrite, c'est ici le seul endroit a changer) ;
--       pause_avance_plusieurs_mois : plusieurs mois payes d'avance ne peuvent pas glisser sans perte.
--   private.pause_notifier_reponse et public.pause_exception_accorder : la famille apprend aussi une pause d'exception, si le mois
--     commence reste du, et ou passe un mois deja paye.
--   public.pause_demander : une avance de plusieurs mois sur ce mois va a la direction.
--   public.pauses_a_traiter : par demande, mois commence (elle ne s'accepte plus), mois deja paye, dette d'avant.
-- Le reglage pause.demande_famille_ouverte n'est pas touche. A installer en dernier, apres 20261226400240. Les pauses passees ne
-- sont pas corrigees. Rejouable : oui. Must-pass : supabase/tests/scenarios_pause_paiement.sql.
SET LOCAL lock_timeout = '5s';

CREATE OR REPLACE FUNCTION private.pause_suivre() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  IF NEW.statut NOT IN ('acceptee', 'annulee') OR (TG_OP = 'UPDATE'
     AND (OLD.statut, OLD.debut, OLD.fin) IS NOT DISTINCT FROM (NEW.statut, NEW.debut, NEW.fin)) THEN
    RETURN NULL;
  END IF;
  IF NEW.statut = 'acceptee' AND private.pause_mois(NEW.student_id, NEW.fin) = 'a_trancher' THEN
    RAISE EXCEPTION 'pause_fin_de_mois' USING ERRCODE = '22023',
      DETAIL = 'La pause doit finir le dernier jour d''un mois.';
  END IF;
  PERFORM private.pause_recaler(NEW.student_id);
  IF NEW.statut = 'acceptee' AND private.pause_avance_bloquee(NEW.student_id) THEN
    RAISE EXCEPTION 'pause_avance_plusieurs_mois' USING ERRCODE = '22023',
      DETAIL = 'Plusieurs mois sont deja payes d''avance : ce mois ne peut pas etre decale sans perte.';
  END IF;
  RETURN NULL;
END;
$f$;
-- Ce que la direction lit avant de repondre : ce mois est-il deja paye, un mois d'avant est-il encore du ?
CREATE OR REPLACE FUNCTION private.pause_deja_payee(p_eleve uuid, p_mois date) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                  WHERE f.profile_id = p_eleve AND f.mois = p_mois AND f.statut = 'financee' AND f.total_mineur > 0)
      OR EXISTS (SELECT 1 FROM public.engagements_prepaiement e
                  WHERE e.profile_id = p_eleve AND e.annule_le IS NULL AND p_mois >= e.mois_debut
                    AND p_mois < (e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date);
$f$;
CREATE OR REPLACE FUNCTION private.pause_dette_avant(p_eleve uuid, p_mois date) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                  WHERE f.profile_id = p_eleve AND f.mois < p_mois AND f.statut = 'a_financer' AND f.total_mineur > 0);
$f$;
REVOKE ALL ON FUNCTION private.pause_suivre(), private.pause_deja_payee(uuid, date), private.pause_dette_avant(uuid, date) FROM public, anon, authenticated, service_role;

-- Chaque fonction est prise telle qu'elle est en service : une autre version que celle attendue arrete tout, rien n'est installe.
DO $patchs$
DECLARE
  r record;
  v_def text;
  v_src text;
  k integer;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('private.pause_notifier_reponse(uuid)', '4777a61b8d26177cf3d2c949eddf5385', '1b80bef4ed61d77ca08cd47c755ef61e', ARRAY[
      [$a$  v_prenom text;
  r record;
$a$,
       $a$  v_prenom text;
  v_du boolean;
  v_report date;
  r record;
$a$],
      [$a$  IF v_type IS NULL THEN
    RETURN;
  END IF;
$a$,
       $a$  IF v_type IS NULL THEN
    RETURN;
  END IF;
  -- PAUSE : ce que devient l'argent se dit avec la reponse (mois commence, qui reste du ; mois deja paye, reporte).
  v_du := p.statut = 'acceptee' AND private.pause_mois(p.student_id, p.debut) = 'du';
  v_report := CASE WHEN p.statut = 'acceptee' THEN private.pause_report(p.student_id) END;
$a$],
      [$a$                'prenom', CASE WHEN v_type = 'minor' THEN v_prenom END),
$a$,
       $a$                'prenom', CASE WHEN v_type = 'minor' THEN v_prenom END)
              || CASE WHEN p.statut = 'acceptee' THEN pg_catalog.jsonb_build_object('mois_du', v_du) ELSE '{}'::jsonb END
              || CASE WHEN v_report IS NOT NULL
                      THEN pg_catalog.jsonb_build_object('reporte', pg_catalog.to_char(v_report, 'YYYY-MM')) ELSE '{}'::jsonb END
              || CASE WHEN p.type = 'exception' THEN pg_catalog.jsonb_build_object('type', 'exception',
                        'debut', p.debut, 'fin', p.fin) ELSE '{}'::jsonb END,
$a$]]),
    ('public.pause_exception_accorder(uuid,date,date,text)', '9e04029aeb1b2700761666bfd62c6c99', '9b42351f36f5825bbde323d1e6569024', ARRAY[
      [$a$  RETURNING id INTO v_id;
$a$,
       $a$  RETURNING id INTO v_id;
  PERFORM private.pause_notifier_reponse(v_id);  -- PAUSE : la famille l'apprend, et sait quel mois reste du
$a$]]),
    ('public.pause_demander(uuid,date)', 'b6939985efb407f3c9f9252f7ee78468', '7aef83862ce280932bfa48fe45436d46', ARRAY[
      [$a$  v_direction := private.pause_depasse_plafond(p_eleve_id, v_debut);
$a$,
       $a$  -- PAUSE : une avance de plusieurs mois qui couvre ce mois : la direction repond, jamais l'acceptation automatique.
  v_direction := private.pause_depasse_plafond(p_eleve_id, v_debut)
    OR EXISTS (SELECT 1 FROM public.engagements_prepaiement e
                WHERE e.profile_id = p_eleve_id AND e.annule_le IS NULL AND e.nb_mois > 1 AND v_debut >= e.mois_debut
                  AND v_debut < (e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date);
$a$]]),
    ('public.pauses_a_traiter()', '3fc6cc8878766c9c7dff6d6964ec965d', 'b914462cdc3b3a77230486c77600f2f9', ARRAY[
      [$a$      'exception_mois_max', public.app_config_int('pause.exception_mois_max', 3)),
    'a_traiter'$a$,
       $a$      'exception_mois_max', public.app_config_int('pause.exception_mois_max', 3),
      'mois_entier_non_paye', true),  -- PAUSE : l'application le lit avant de le dire
    'a_traiter'$a$],
      [$a$               'en_retard', p.repondre_avant < private.jour_academie(),
$a$,
       $a$               'en_retard', p.repondre_avant < private.jour_academie(),
               'mois_commence', p.debut <= private.jour_academie(),  -- PAUSE : le meme jour que pause_decider
               'mois_paye', private.pause_deja_payee(p.student_id, p.debut), 'dette_avant', private.pause_dette_avant(p.student_id, p.debut),
$a$]])
  ) x(fonction, avant, apres, morceaux) LOOP
    SELECT p.prosrc, pg_catalog.pg_get_functiondef(p.oid) INTO v_src, v_def
      FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(r.fonction);
    CONTINUE WHEN pg_catalog.md5(v_src) = r.apres;  -- deja fait
    IF pg_catalog.md5(v_src) IS DISTINCT FROM r.avant THEN
      RAISE EXCEPTION 'PAUSE : % n''est pas la version attendue (md5 %), rien n''est installe', r.fonction, pg_catalog.md5(v_src);
    END IF;
    FOR k IN 1 .. pg_catalog.array_length(r.morceaux, 1) LOOP
      IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, r.morceaux[k][1]), 1) IS DISTINCT FROM 2 THEN
        RAISE EXCEPTION 'PAUSE : morceau % introuvable ou repete dans %', k, r.fonction;
      END IF;
      v_def := pg_catalog.replace(v_def, r.morceaux[k][1], r.morceaux[k][2]);
    END LOOP;
    EXECUTE v_def;
    SELECT pg_catalog.md5(p.prosrc) INTO v_src FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(r.fonction);
    IF v_src IS DISTINCT FROM r.apres THEN
      RAISE EXCEPTION 'PAUSE : % reecrite autrement que prevu (md5 %)', r.fonction, v_src;
    END IF;
  END LOOP;
END
$patchs$;

DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.pauses_eleve'::pg_catalog.regclass AND t.tgname = 'pauses_eleve_suivre') THEN
    CREATE TRIGGER pauses_eleve_suivre AFTER INSERT OR UPDATE ON public.pauses_eleve
      FOR EACH ROW EXECUTE FUNCTION private.pause_suivre();
  END IF;
  -- Apres un retour en arriere, il est eteint : on le rallume.
  ALTER TABLE public.pauses_eleve ENABLE TRIGGER pauses_eleve_suivre;
END
$declencheur$;
