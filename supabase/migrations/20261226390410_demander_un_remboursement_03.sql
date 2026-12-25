DO $m$ DECLARE t text := $charge$SET LOCAL lock_timeout = '5s';

-- ---------------------------------------------------------------------------
-- 4. Ce que chacun lit
-- ---------------------------------------------------------------------------
-- « choisir » : ce que chaque issue rendrait, a la somme conseillee. La direction seule le lit. L'acceptation emploie la
-- meme part d'un mois a venir (private.remb_accepter) : le chiffre lu est le chiffre applique.
CREATE OR REPLACE FUNCTION private.remb_a_venir(p_entry bigint) RETURNS bigint
LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce((private.remb_calcul_au(p_entry, 'hors_delai') ->> 'montant_mineur')::bigint, 0);
$f$;
REVOKE ALL ON FUNCTION private.remb_a_venir(bigint) FROM public, anon, authenticated, service_role;
CREATE OR REPLACE FUNCTION private.remb_issues(p_entry bigint, p_montant bigint, p_devise text) RETURNS jsonb
LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT pg_catalog.jsonb_build_object(
    'sort', pg_catalog.jsonb_build_object('montant', private.bf1_montant(p_montant, p_devise)),
    'reste', pg_catalog.jsonb_build_object('montant', private.bf1_montant(p_montant, p_devise),
      'geste', CASE WHEN p_montant > v.mineur THEN private.bf1_montant(p_montant - v.mineur, p_devise) END,
      'aVenir', CASE WHEN least(p_montant, v.mineur) > 0 THEN private.bf1_montant(least(p_montant, v.mineur), p_devise) END))
    FROM (SELECT private.remb_a_venir(p_entry) AS mineur) v;
$f$;
REVOKE ALL ON FUNCTION private.remb_issues(bigint, bigint, text) FROM public, anon, authenticated, service_role;

-- L'etape vraie d'une demande : demandee, acceptee, envoyee, remboursee, refusee, echec, retiree.
CREATE OR REPLACE FUNCTION private.remb_etape(d public.demandes_remboursement) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT CASE d.etat WHEN 'ouverte' THEN 'demandee' WHEN 'refusee' THEN 'refusee' WHEN 'retiree' THEN 'retiree'
    ELSE CASE WHEN d.refund_entry_id IS NOT NULL THEN 'remboursee'
              ELSE CASE (SELECT r.etat FROM public.remboursements_demandes r WHERE r.id = d.remboursement_id)
                     WHEN 'envoyee' THEN 'envoyee' WHEN 'remboursee' THEN 'remboursee' WHEN 'echec' THEN 'echec'
                     ELSE 'acceptee' END END END;
$f$;
REVOKE ALL ON FUNCTION private.remb_etape(public.demandes_remboursement) FROM public, anon, authenticated, service_role;

-- Les dates deja notees, et elles seules : l'envoi ne se date que tant qu'il est l'etape en cours (la date est ensuite
-- remplacee) ; rendu, quand l'avis de Stripe a complete la somme ; echec, quand la banque ou Stripe a refuse. Sinon null.
CREATE OR REPLACE FUNCTION private.remb_dates(d public.demandes_remboursement) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT pg_catalog.jsonb_build_object(
    'envoyeLe', CASE WHEN r.etat = 'envoyee' THEN r.maj_le END,
    'rembourseLe', CASE WHEN d.refund_entry_id IS NOT NULL THEN (SELECT w.created_at FROM public.wallet_entries w WHERE w.id = d.refund_entry_id)
      WHEN r.etat = 'remboursee' THEN (
        SELECT min(x.cree_le) FROM (SELECT rp.cree_le, sum(rp.montant_mineur) OVER (ORDER BY rp.id) AS rendu
                                      FROM public.remboursements_paiement rp
                                     WHERE rp.commande_id = d.commande_id AND rp.profile_id = d.profile_id
                                       AND rp.origine = 'remboursement' AND rp.cree_le >= r.demande_le) x
         WHERE x.rendu >= d.montant_mineur) END,
    'echecLe', CASE WHEN r.etat = 'echec' THEN coalesce(
      (SELECT max(x.cree_le) FROM public.remboursements_echecs x WHERE x.demande_id = r.id), r.maj_le) END)
    FROM (SELECT 1) u LEFT JOIN public.remboursements_demandes r ON r.id = d.remboursement_id AND d.etat = 'acceptee';
$f$;
REVOKE ALL ON FUNCTION private.remb_dates(public.demandes_remboursement) FROM public, anon, authenticated, service_role;

-- La demande, pour celui qui paie. Le mot de la direction ne lui est pas montre.
CREATE OR REPLACE FUNCTION private.remb_json_famille(p_id uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT pg_catalog.jsonb_build_object(
    'id', d.id, 'paiementId', d.entry_id::text, 'eleveId', d.profile_id, 'prenom', e.first_name,
    'raison', d.raison, 'mot', CASE WHEN d.origine = 'famille' THEN d.mot END,
    'etat', private.remb_etape(d), 'demandeLe', d.demande_le, 'decideLe', d.decide_le,
    'motif', CASE WHEN d.etat = 'refusee' THEN d.motif END,
    -- « autre » n'annonce aucune somme avant la decision.
    'montant', CASE WHEN d.etat = 'acceptee' THEN private.bf1_montant(d.montant_mineur, d.devise)
                    WHEN d.raison IN ('autre', 'depart', 'non_precisee') THEN NULL
                    ELSE private.bf1_montant(d.conseille_mineur, d.devise) END,
    'moyen', CASE WHEN d.commande_id IS NULL THEN 'autrement' ELSE 'carte' END,
    'classe', CASE WHEN d.origine = 'famille' THEN private.remb_classe(d.raison) END, 'finLe', d.fin_le, 'sortiLe', d.sorti_le)
    || private.remb_dates(d)
    FROM public.demandes_remboursement d JOIN public.profiles e ON e.id = d.profile_id WHERE d.id = p_id;
$f$;
REVOKE ALL ON FUNCTION private.remb_json_famille(uuid) FROM public, anon, authenticated, service_role;

-- Dans les 14 jours, ni refus ; une inscription annulee ou un cours jamais commence ne se refusent jamais. Sauf quand
-- il n'y a rien a rendre (tout a deja ete rendu, ou toutes les seances sont suivies) : la demande doit pouvoir se fermer.
CREATE OR REPLACE FUNCTION private.remb_refus_interdit(d public.demandes_remboursement) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT d.origine = 'famille' AND (d.raison IN ('retractation', 'pas_commence') OR d.dans_delai)
     AND least(d.conseille_mineur, private.remb_reste(d.entry_id)) > 0;
$f$;
REVOKE ALL ON FUNCTION private.remb_refus_interdit(public.demandes_remboursement) FROM public, anon, authenticated, service_role;
-- La somme conseillee est due : la direction peut rendre plus, jamais moins.
CREATE OR REPLACE FUNCTION private.remb_somme_due(d public.demandes_remboursement) RETURNS boolean
LANGUAGE sql IMMUTABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT d.origine = 'famille' AND (d.dans_delai OR d.raison <> 'autre');
$f$;
REVOKE ALL ON FUNCTION private.remb_somme_due(public.demandes_remboursement) FROM public, anon, authenticated, service_role;

-- La demande dans « A valider » : les memes champs que private.fv_json, puis ceux du remboursement.
CREATE OR REPLACE FUNCTION private.remb_json(p_id uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT pg_catalog.jsonb_build_object(
    'id', d.id, 'nature', 'remboursement', 'date', d.demande_le,
    'demandeur', pg_catalog.btrim(coalesce(q.first_name, '') || ' ' || coalesce(q.last_name, '')),
    'objet', pg_catalog.btrim(coalesce(e.first_name, '') || ' ' || coalesce(e.last_name, ''))
             || CASE WHEN e.immutable_id IS NULL THEN '' ELSE ' (' || e.immutable_id || ')' END,
    'objetId', d.profile_id,
    'montant', private.bf1_montant(coalesce(d.montant_mineur, x.conseille), d.devise),
    'raison', d.raison, 'reference', d.reference,
    'etat', CASE d.etat WHEN 'ouverte' THEN 'en_attente' WHEN 'acceptee' THEN 'validee' WHEN 'refusee' THEN 'refusee'
                        ELSE 'annulee' END,
    'decideur', CASE WHEN d.decideur IS NULL THEN NULL
                     ELSE pg_catalog.btrim(coalesce(k.first_name, '') || ' ' || coalesce(k.last_name, '')) END,
    'motif', d.motif, 'dateDecision', d.decide_le,
    'actions', CASE WHEN d.etat <> 'ouverte' OR d.demande_par = auth.uid() OR NOT private.fn115c_direction() THEN '[]'::jsonb
                    WHEN private.remb_refus_interdit(d) THEN '["accepter"]'::jsonb
                    ELSE '["accepter", "refuser"]'::jsonb END,
    'blocages', CASE WHEN d.etat = 'ouverte' AND d.demande_par = auth.uid() THEN '{"accepter": "auto_paiement"}'::jsonb
                     ELSE '{}'::jsonb END,
    'remboursement', pg_catalog.jsonb_build_object(
      'paiementId', d.entry_id::text, 'commandeId', d.commande_id, 'paiementReference', p.reference, 'payeLe', p.paye_le,
      'moyen', CASE WHEN d.commande_id IS NULL THEN 'autrement' ELSE 'carte' END,
      'origine', d.origine, 'mot', d.mot,
      'paye', private.bf1_montant(p.paye, d.devise),
      'dejaRendu', private.bf1_montant(private.fac_rendu_net(d.entry_id), d.devise),
      'reste', private.bf1_montant(private.remb_reste(d.entry_id), d.devise),
      -- « aSaisir » : aucune somme n'est conseillee, la direction la saisit (conseille vaut alors 0).
      'conseille', private.bf1_montant(x.conseille, d.devise), 'aSaisir', coalesce(d.detail ->> 'regle' = 'a_saisir', false),
      'creditParrainage', CASE WHEN (d.detail ->> 'credit_parrainage_mineur')::bigint > 0
                               THEN private.bf1_montant((d.detail ->> 'credit_parrainage_mineur')::bigint, d.devise) END,
      'plancher', private.bf1_montant(CASE WHEN private.remb_somme_due(d) THEN x.conseille ELSE 0 END, d.devise),
      'seancesSuivies', d.detail -> 'seances_suivies',
      'dansDelai', d.dans_delai, 'refusPossible', NOT private.remb_refus_interdit(d),
      'classe', private.remb_classe(d.raison),
      'finLe', CASE WHEN d.raison = 'arret' THEN coalesce(d.fin_le, CASE WHEN d.etat = 'ouverte' THEN private.remb_fin_payee(d.entry_id) END) END,
      'geste', CASE WHEN d.geste_mineur > 0 THEN private.bf1_montant(d.geste_mineur, d.devise) END,
      'enClasse', EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = d.profile_id AND m.left_at IS NULL),
      'etape', private.remb_etape(d), 'resteEnClasse', d.reste_en_classe, 'sortiLe', d.sorti_le,
      -- Ce que la fonction Edge « remboursement-stripe » attend (demandeId), tant que l'argent n'est pas parti.
      -- « incertainLe » : Stripe n'a pas repondu, on ne sait pas encore si l'argent est parti ; renvoyer est sans danger.
      'remboursementId', d.remboursement_id, 'incertainLe', CASE WHEN r.etat = 'confirmee' THEN r.incertain_le END,
      -- Un arret plus lointain que ce qu'un depart accepte : la direction l'enregistrera plus tard.
      'departAEnregistrer', d.etat = 'acceptee' AND d.raison = 'arret' AND d.fin_le IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM public.eleve_departs v WHERE v.eleve_id = d.profile_id AND v.annule_le IS NULL AND v.enregistre_le >= d.demande_le)
        AND NOT EXISTS (SELECT 1 FROM public.eleve_departs v WHERE v.eleve_id = d.profile_id AND v.annule_le IS NULL AND v.reinscrit_le IS NULL),
      'aEnvoyer', coalesce(r.etat = 'confirmee', false))
      || CASE WHEN d.etat = 'ouverte' AND private.remb_classe(d.raison) = 'choisir'
              THEN pg_catalog.jsonb_build_object('issues', private.remb_issues(d.entry_id, x.conseille, d.devise)) ELSE '{}'::jsonb END)
    FROM public.demandes_remboursement d
    JOIN public.profiles q ON q.id = d.demande_par
    JOIN public.profiles e ON e.id = d.profile_id
    LEFT JOIN public.profiles k ON k.id = d.decideur
    LEFT JOIN public.remboursements_demandes r ON r.id = d.remboursement_id
    CROSS JOIN LATERAL private.remb_paiement(d.entry_id) p
    CROSS JOIN LATERAL (SELECT CASE WHEN d.etat = 'ouverte' THEN least(d.conseille_mineur, private.remb_reste(d.entry_id))
                                    ELSE d.conseille_mineur END AS conseille) x
   WHERE d.id = p_id;
$f$;
REVOKE ALL ON FUNCTION private.remb_json(uuid) FROM public, anon, authenticated, service_role;

-- Celui qui paie : le titulaire du foyer, ou l'eleve adulte pour ce qu'il a paye lui-meme. Ni le second parent, ni un
-- enfant, ni une autre famille.
CREATE OR REPLACE FUNCTION private.remb_est_payeur(p_foyer uuid, p_eleve uuid, p_payeur uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid() AND (
    (private.bf1_est_titulaire() AND public.app_household_id() = p_foyer)
    OR (public.app_role() = 'student' AND auth.uid() = p_eleve
        AND EXISTS (SELECT 1 FROM public.student_profiles s
                     WHERE s.profile_id = p_eleve AND s.student_type = 'autonomous' AND s.deleted_at IS NULL)
        AND (p_payeur = auth.uid()
             OR EXISTS (SELECT 1 FROM public.households h
                         WHERE h.id = p_foyer AND (h.primary_guardian_id IS NULL OR h.primary_guardian_id = auth.uid()))))), false);
$f$;
REVOKE ALL ON FUNCTION private.remb_est_payeur(uuid, uuid, uuid) FROM public, anon, authenticated, service_role;

-- L'avis a celui qui paie, a la decision. Evenement existant ; l'etat dit accepte ou refuse.
CREATE OR REPLACE FUNCTION private.remb_prevenir_famille(p_id uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $f$
  INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
  SELECT pr.id, d.household_id, 'remboursement_demande',
         pg_catalog.jsonb_build_object('portee', 'foyer', 'etat', d.etat, 'demande_id', d.id, 'source_id', d.id,
           'raison', d.raison, 'devise', d.devise)
         || CASE d.etat WHEN 'acceptee' THEN pg_catalog.jsonb_build_object('montant_mineur', d.montant_mineur)
                        ELSE pg_catalog.jsonb_build_object('motif', d.motif) END,
         CASE WHEN pr.role::text = 'student' THEN '/eleve/finances/mouvements' ELSE '/tuteur/compte/paiements' END
    FROM public.demandes_remboursement d
    JOIN public.households h ON h.id = d.household_id
    JOIN public.profiles pr ON pr.deleted_at IS NULL
     AND pr.id = CASE WHEN d.origine = 'famille' THEN d.demande_par ELSE coalesce(h.primary_guardian_id, d.profile_id) END
   WHERE d.id = p_id AND d.etat IN ('acceptee', 'refusee')
     -- Un depart refuse n'a jamais ete demande par la famille.
     AND NOT (d.origine = 'depart' AND d.etat = 'refusee')
     AND (pr.role::text = 'guardian' OR EXISTS (SELECT 1 FROM public.student_profiles s
                                                 WHERE s.profile_id = pr.id AND s.student_type = 'autonomous'));
$f$;
REVOKE ALL ON FUNCTION private.remb_prevenir_famille(uuid) FROM public, anon, authenticated, service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> '21fbc66b6d88e500998169738af0c016' THEN RAISE EXCEPTION 'morceau 3 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_cas(bigint,text,timestamp with time zone)') IS NULL THEN
  RAISE EXCEPTION 'morceau 3 : le morceau 2 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_prevenir_famille(uuid)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 3 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
