-- Contrat de l'enseignant : douze mois sans proposer de cours payants aux familles connues par l'académie, au lieu de six.
--
-- Directeur, 23/12/2026 : « Oui, ajoute la clause avec douze mois ». La clause est écrite dans le contrat depuis le début ;
-- sa durée se lit dans le réglage `contrat.non_sollicitation_mois`, posé à 6 au départ.
--
-- Le texte du contrat ne change pas, ni sa version : le nombre se lit au moment où la personne ouvre, puis se fige dans
-- son exemplaire quand elle signe. Une personne qui avait déjà ouvert le texte à six mois ne peut pas signer sans
-- le relire (« texte_change »). Un contrat déjà signé garde ses nombres.
--
-- Rien d'autre que 6 n'est remplacé : toute autre valeur arrête l'installation.

DO $douze$
DECLARE
  v_avant  jsonb;
  v_signes integer;
BEGIN
  SELECT c.value INTO v_avant FROM public.app_config c WHERE c.key = 'contrat.non_sollicitation_mois' FOR UPDATE;
  IF v_avant IS DISTINCT FROM '6'::jsonb THEN
    RAISE EXCEPTION 'contrat douze mois : le reglage vaut % au lieu de 6, rien n''est change', coalesce(v_avant::text, 'absent');
  END IF;
  SELECT pg_catalog.count(*) INTO v_signes FROM private.contrats_signatures s
   WHERE s.sorte = 'teacher_service_contract' AND s.remplacee_le IS NULL;
  IF v_signes > 0 THEN
    RAISE EXCEPTION 'contrat douze mois : % enseignant(s) ont deja signe a six mois, rien n''est change', v_signes;
  END IF;
  UPDATE public.app_config SET value = '12'::jsonb, updated_at = pg_catalog.now()
   WHERE key = 'contrat.non_sollicitation_mois' AND value = '6'::jsonb;
  IF (private.contrat_chiffres() ->> 'non_sollicitation') IS DISTINCT FROM '12' THEN
    RAISE EXCEPTION 'contrat douze mois : le contrat ne lit pas 12, rien n''est change';
  END IF;
END
$douze$;
