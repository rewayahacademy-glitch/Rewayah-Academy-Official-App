-- Trois factures impayees nees d'une classe fermee ne se reclament pas (decision du directeur, 01/01/2027, executee par le
-- pilote). Aucun geste de la direction ne sait annuler une facture d'un mois passe : elles le sont ici, une seule fois,
-- avec leur phrase ; rien n'est efface. L'eleve est designe par l'empreinte de son identifiant.
-- Sans effet sur une base ou il n'existe pas, et sans effet si c'est deja fait. Toute autre situation arrete tout.
-- Le mois en cours suit la classe d'aujourd'hui : l'emission le refait, depuis l'entree dans cette classe.
DO $annuler$
DECLARE
  v_phrase constant text := 'Cette classe a été fermée : la facture n''est pas à payer.';
  v_eleve uuid;
  v_id uuid;
  v_n integer;
BEGIN
  SELECT p.id INTO v_eleve FROM public.profiles p WHERE pg_catalog.md5(p.id::text) = '69893183d428c2e1cde40def0b0b4586';
  IF v_eleve IS NULL OR (SELECT count(*) FROM public.factures_mensuelles f
                          WHERE f.profile_id = v_eleve AND f.statut = 'annulee' AND f.motif_annulation = v_phrase) = 3 THEN
    RETURN;
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || v_eleve::text, 0));
  SELECT count(*) INTO v_n FROM public.factures_mensuelles f WHERE f.profile_id = v_eleve AND f.statut = 'a_financer';
  IF v_n <> 3 OR EXISTS (SELECT 1 FROM public.factures_mensuelles f WHERE f.profile_id = v_eleve AND f.statut = 'a_financer'
                            AND f.mois NOT IN ('2026-11-01', '2026-12-01', '2027-01-01')) THEN
    RAISE EXCEPTION 'factures a annuler : 3 attendues, de novembre a janvier ; % trouvees', v_n;
  END IF;
  FOR v_id IN SELECT f.id FROM public.factures_mensuelles f WHERE f.profile_id = v_eleve AND f.statut = 'a_financer' ORDER BY f.mois LOOP
    UPDATE public.factures_mensuelles SET statut = 'annulee', annulee_le = pg_catalog.clock_timestamp(), motif_annulation = v_phrase
     WHERE id = v_id;
    PERFORM public.log_sensitive_access('facture_annulee_classe_fermee', 'factures_mensuelles', v_id::text,
      pg_catalog.jsonb_build_object('motif', v_phrase, 'decision', 'sur décision du directeur, exécuté par le pilote'));
  END LOOP;
  -- Un acces coupe pour l'une d'elles se rouvre, sans avis : « le paiement est recu » serait faux.
  UPDATE public.acces_suspensions_paiement SET retabli_le = pg_catalog.clock_timestamp(), retabli_motif = 'facture_close'
   WHERE profile_id = v_eleve AND retabli_le IS NULL;
END
$annuler$;
