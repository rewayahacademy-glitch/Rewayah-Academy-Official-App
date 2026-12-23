-- MINIMUM-UN-SEUL-REGLAGE (directeur, 23/12/2026) : « Le minimum pour ouvrir une classe vaut 4 dans le reglage ; le site dit
-- trois, des courriels disaient deux. Fais lire le reglage partout. »
--
-- Cause : la politique commerciale portait son propre minimum (3), publie au site par tarifs_publics(), a cote du seul
-- reglage que lisent la vitrine, les demandes et la creation d'une classe (groupe.minimum_lancement, 4). Le site lit
-- maintenant ce reglage. Les courriels qui disaient deux ont ete ecrits a la main le 12/12 : aucun modele ne porte de nombre.
--
-- Une seule fonction, meme signature, memes droits (CREATE OR REPLACE les garde). Aucune donnee touchee. La colonne
-- politiques_commerciales.minimum_ouverture reste (versions publiees immuables), plus personne ne la lit pour ouvrir une classe.
-- Aucun mot d'effacement. Rejouable.

CREATE OR REPLACE FUNCTION private.pub_tarifs_politique(p public.politiques_commerciales)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'version', p.version,
    'dateEffet', pg_catalog.to_char(p.date_effet, 'YYYY-MM-DD'),
    'devise', p.devise,
    -- Les prix publics s'entendent hors taxes (DECISION-TARIFS-2026-10-18).
    'horsTaxes', true,
    'ageAdulte', p.age_formule_adulte,
    'tarifEnfantMineur', p.tarif_enfant_mineur,
    'tarifAdulteMineur', p.tarif_adulte_mineur,
    'essaiActif', p.essai_actif,
    'essaisMax', p.essais_max,
    -- REMB-14 : le delai de retractation, en jours a compter du paiement.
    'remboursementDelaiJours', p.remboursement_delai_jours,
    'remisesFoyer', coalesce((
      SELECT pg_catalog.jsonb_agg(
               pg_catalog.jsonb_build_object('aPartirDuRang', (r ->> 'a_partir_du_rang')::integer)
               || CASE WHEN r ? 'pour_mille'
                    THEN pg_catalog.jsonb_build_object('pourMille', (r ->> 'pour_mille')::integer)
                    ELSE pg_catalog.jsonb_build_object('montantMineur', (r ->> 'remise_mineur')::bigint) END
               ORDER BY (r ->> 'a_partir_du_rang')::integer)
        FROM pg_catalog.jsonb_array_elements(p.remises_par_rang) AS r), '[]'::jsonb),
    -- H22 (18/12/2026) : la remise du trimestre n'est rendue que si 3 mois peuvent se payer en une fois, celle de
    -- l'annee que si 12 le peuvent (reglage paiement.mois_max, 1 par defaut).
    'prepaiement', (
      SELECT CASE
        WHEN t.trimestre IS NULL AND t.annee IS NULL THEN NULL
        ELSE pg_catalog.jsonb_build_object('trimestrielPourMille', t.trimestre, 'annuelPourMille', t.annee) END
        FROM (SELECT CASE WHEN m.n >= 3 THEN p.prepaiement_trimestriel_pour_mille END AS trimestre,
                     CASE WHEN m.n >= 12 THEN p.prepaiement_annuel_pour_mille END AS annee
                FROM (SELECT private.rch_mois_max() AS n) m) t),
    'parrainageCreditMineur', p.parrainage_credit_mineur,
    'bourse', CASE
      WHEN p.bourse_pour_mille IS NULL THEN NULL
      ELSE pg_catalog.jsonb_build_object(
             'pourMille', p.bourse_pour_mille,
             'dureeMois', p.bourse_duree_mois) END,
    'cumulMaxPourMille', p.cumul_max_pour_mille,
    'classes', pg_catalog.jsonb_build_object(
      'tailleEnfant', p.capacite_enfant,
      'tailleAdulte', p.capacite_adulte,
      -- Le reglage de la direction (Configuration, Regles), jamais celui de la politique : une politique publiee est
      -- immuable et disait encore 3.
      'ouvertureMinimum', public.app_config_int('groupe.minimum_lancement', 4)));
$function$;

COMMENT ON FUNCTION private.pub_tarifs_politique(public.politiques_commerciales) IS
  'PUB-TARIFS, H22 (18/12/2026), MINIMUM (23/12/2026) : ce que le site public lit d''une politique. Le minimum d''ouverture vient du reglage groupe.minimum_lancement, jamais de la politique.';

DO $controle$
BEGIN
  IF (public.tarifs_publics() #>> '{courante,classes,ouvertureMinimum}')::integer
     IS DISTINCT FROM public.app_config_int('groupe.minimum_lancement', 4)
     AND public.tarifs_publics() -> 'courante' <> 'null'::jsonb THEN
    RAISE EXCEPTION 'MINIMUM : le site ne lit pas le reglage de la direction';
  END IF;
END
$controle$;
