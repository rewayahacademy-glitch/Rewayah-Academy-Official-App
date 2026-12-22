-- Ferme au visiteur sans compte la lecture des réglages et des droits qui ne lui servent pas,
-- évite la relecture complète de la chaîne d'audit à chaque minute, garde en mémoire le tri de la
-- vitrine des familles, et reconnaît plus vite un ancien onglet de la salle.

-- 1. Un réglage ne se lit plus sans compte ; un réglage qui n'est pas un entier rend la valeur par
--    défaut au lieu d'une erreur qui citait son contenu.
CREATE OR REPLACE FUNCTION public.app_config_int(p_key text, p_defaut integer)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(
    (select case when (c.value #>> '{}') ~ '^-?[0-9]{1,9}$' then (c.value #>> '{}')::int end
       from public.app_config c
      where c.key = p_key),
    p_defaut);
$function$;
REVOKE EXECUTE ON FUNCTION public.app_config_int(text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.app_config_int(text, integer) TO authenticated, service_role;

-- 2. Droits du visiteur sur des tables qu'aucune règle ne lui ouvre.
REVOKE ALL ON
  public.mes_appareils_v, public.mes_codes_appairage_v, public.presence_seance_v,
  public.juz, public.mushaf, public.sourate, public.verset, public.page_mushaf,
  public.library_reading_position, public.student_reading_position, public.session_presence_override,
  public.library_resource, public.library_resource_groupe, public.resource_version,
  public.jetons_agent, public.video_token_grants, public.video_config, public.session_video_route,
  public.livekit_webhook_deliveries, public.contract_acceptances, public.audit_logs_default
  FROM anon;

-- 3. La tâche de chaque minute cherche la dernière date chaînée : un index la donne, sans relire la
--    table entière.
CREATE INDEX IF NOT EXISTS audit_chaine_audit_cree_le_idx
  ON app_private.audit_chaine (audit_cree_le DESC);

-- 4. Le tri de la vitrine tenait sur disque (3,5 Mo de mémoire par défaut).
ALTER FUNCTION public.vitrine_pour_eleve(uuid, text, jsonb, text, integer) SET work_mem = '32MB';
ALTER FUNCTION public.apercu_vitrine_eleve(uuid, text, jsonb, text, integer) SET work_mem = '32MB';
ALTER FUNCTION public.choisir_carte_vitrine(uuid, text, text, uuid, jsonb) SET work_mem = '32MB';

-- 5. L'application bat toutes les 5 secondes : 15 secondes de silence suffisent pour tenir un ancien
--    onglet pour fermé. À 30, la même personne attendait l'accord de son propre appareil.
UPDATE public.app_config SET value = '15'::jsonb
 WHERE key = 'salle.second_appareil.battement_perime_s' AND value = '30'::jsonb;
