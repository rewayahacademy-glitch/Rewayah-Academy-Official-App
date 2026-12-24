DO $m$ DECLARE t text := $charge$SET LOCAL lock_timeout = '5s';

-- La somme prevue a un moment donne : une date, « delai » (paye moins suivi, art. 7 et 8) ou « hors_delai » (l'argent
-- qui ne paie aucun mois commence).
CREATE OR REPLACE FUNCTION private.remb_calcul_au(p_entry bigint, p_au text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_c uuid;
  v_profil uuid;
  v_d jsonb;
BEGIN
  SELECT p.commande_id, p.profile_id INTO v_c, v_profil FROM private.remb_paiement(p_entry) p;
  PERFORM pg_catalog.set_config('remb.au', p_au, true);
  v_d := CASE WHEN v_c IS NULL THEN private.remb_saisi_propose(p_entry)
              ELSE private.fn115c_montant_propose(v_c, v_profil) END;
  PERFORM pg_catalog.set_config('remb.au', '', true);
  RETURN v_d;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_calcul_au(bigint, text) FROM public, anon, authenticated, service_role;

-- Un cours a-t-il eu lieu pour cet eleve : suivi par lui, ou tenu par sa classe pendant qu'il en etait membre ?
CREATE OR REPLACE FUNCTION private.remb_cours_commences(p_profil uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.session_participants sp JOIN public.sessions s ON s.id = sp.session_id
                  WHERE sp.profile_id = p_profil AND sp.role = 'student' AND sp.deleted_at IS NULL
                    AND sp.entered_at IS NOT NULL AND s.deleted_at IS NULL)
      OR EXISTS (SELECT 1 FROM public.groupe_membres m JOIN public.sessions s ON s.groupe_id = m.groupe_id
                  WHERE m.student_id = p_profil AND s.deleted_at IS NULL
                    AND s.status IN ('in_progress', 'ended', 'student_absent')
                    AND s.started_at >= m.joined_at AND s.started_at < coalesce(m.left_at, 'infinity'::timestamptz));
$f$;
REVOKE ALL ON FUNCTION private.remb_cours_commences(uuid) FROM public, anon, authenticated, service_role;

-- Ce qu'un paiement a coute en trop par rapport au prix convenu (art. 5 et 16) : la facture qu'il a payee au prix du
-- mois tel qu'il est accorde, puis chaque mois d'avance. Sans mois connu, rien ne se compare : 0.
CREATE OR REPLACE FUNCTION private.remb_ecart_prix(p_entry bigint) RETURNS bigint
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  a public.commandes_recharge_allocations;
  c public.commandes_recharge;
  v_dette bigint;
  v_avance bigint := 0;
BEGIN
  SELECT * INTO a FROM public.commandes_recharge_allocations WHERE entry_id = p_entry;
  SELECT * INTO c FROM public.commandes_recharge WHERE id = a.commande_id;
  IF c.id IS NULL OR (a.dette_mineur = 0 AND a.mois_debut IS NULL) THEN
    RETURN 0;
  END IF;
  SELECT sum(least(f.total_mineur, (private.fac_mensualite(f.profile_id, f.mois, private.fac_politique_au(f.mois),
                      f.rang_familial, f.lignes @> '[{"nature":"prorata"}]'::jsonb) ->> 'total')::bigint))
    INTO v_dette FROM public.factures_mensuelles f
   WHERE f.profile_id = a.profile_id AND f.statut = 'financee' AND f.financee_le BETWEEN c.confirme_le AND c.termine_le
     AND (a.mois_debut IS NULL OR f.mois < a.mois_debut);
  v_dette := least(coalesce(v_dette, a.dette_mineur), a.dette_mineur);
  IF a.mois_debut IS NOT NULL THEN
    SELECT coalesce(sum(least(coalesce(a.prix_mensuel_mineur, (a.montant_mineur - a.dette_mineur) / greatest(a.nb_mois, 1)),
             (private.fac_mensualite(a.profile_id, m::date, private.fac_politique_au(m::date),
                private.fac_rang_inscription(a.profile_id, m::date), false) ->> 'total')::bigint)), 0)
      INTO v_avance
      FROM pg_catalog.generate_series(a.mois_debut::timestamp,
             a.mois_debut + pg_catalog.make_interval(months => greatest(a.nb_mois, 1) - 1), interval '1 month') m;
  END IF;
  RETURN greatest(a.montant_mineur - v_dette - v_avance, 0);
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_ecart_prix(bigint) FROM public, anon, authenticated, service_role;

-- Ce qu'il advient de la classe : « sort » (l'eleve la quitte tout de suite), « fin_du_mois » (il part a la fin du
-- dernier mois paye, art. 8), « reste », « choisir » (la direction choisit), « inchangee ».
CREATE OR REPLACE FUNCTION private.remb_classe(p_raison text) RETURNS text
LANGUAGE sql IMMUTABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT CASE WHEN p_raison IN ('retractation', 'pas_commence') THEN 'sort' WHEN p_raison = 'arret' THEN 'fin_du_mois'
              WHEN p_raison IN ('double', 'mauvaise_somme') THEN 'reste'
              WHEN p_raison IN ('autre', 'academie_arrete') THEN 'choisir' ELSE 'inchangee' END;
$f$;
REVOKE ALL ON FUNCTION private.remb_classe(text) FROM public, anon, authenticated, service_role;

-- Un arret (art. 8) : le dernier jour du dernier mois encore paye quand ce paiement est rendu. Le mois en cours, sauf si
-- un autre paiement couvre des mois a venir.
CREATE OR REPLACE FUNCTION private.remb_fin_payee(p_entry bigint) RETURNS date
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  p record;
  o record;
  v_mois date := private.fac_mois_courant();
BEGIN
  SELECT * INTO p FROM private.remb_paiement(p_entry);
  FOR o IN SELECT e.id FROM public.wallet_entries e
            WHERE e.beneficiaire_id = p.profile_id AND e.reference_type = 'credit' AND e.id <> p_entry
              AND private.remb_reste(e.id) > 0 LOOP
    CONTINUE WHEN (private.remb_calcul_au(o.id, 'hors_delai') ->> 'montant_mineur')::bigint = 0;
    SELECT greatest(v_mois,
      (SELECT max((e.mois_debut + pg_catalog.make_interval(months => e.nb_mois - 1))::date) FROM public.engagements_prepaiement e
        WHERE e.profile_id = p.profile_id AND e.annule_le IS NULL
          AND e.commande_id IS DISTINCT FROM p.commande_id),
      (SELECT max(f.mois) FROM public.factures_mensuelles f
        WHERE f.profile_id = p.profile_id AND f.statut = 'financee' AND f.total_mineur > 0
          AND NOT EXISTS (SELECT 1 FROM public.engagements_prepaiement e
                           WHERE e.profile_id = p.profile_id AND e.annule_le IS NULL AND e.commande_id = p.commande_id
                             AND f.mois >= e.mois_debut
                             AND f.mois < e.mois_debut + pg_catalog.make_interval(months => e.nb_mois)))) INTO v_mois;
  END LOOP;
  -- Un depart deja enregistre plus tot l'emporte.
  RETURN least((v_mois + interval '1 month' - interval '1 day')::date,
    (SELECT x.date_effet FROM public.eleve_departs x
      WHERE x.eleve_id = p.profile_id AND x.annule_le IS NULL AND x.reinscrit_le IS NULL));
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_fin_payee(bigint) FROM public, anon, authenticated, service_role;

-- Un cas du contrat : l'article, le droit, la somme, et ce qu'il advient de la classe.
--   classe : private.remb_classe.
CREATE OR REPLACE FUNCTION private.remb_cas(p_entry bigint, p_raison text, p_le timestamptz) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  p record;
  v_reste bigint := private.remb_reste(p_entry);
  v_jours integer;
  v_fin timestamptz;
  v_dans boolean;
  v_d jsonb;
  v_montant bigint := 0;
  v_cause text;
  v_autre_paiement boolean;
BEGIN
  SELECT * INTO p FROM private.remb_paiement(p_entry);
  v_jours := (private.fac_politique_au(p.paye_le::date)).remboursement_delai_jours;
  v_fin := private.remb_fin_delai(p.profile_id, p.paye_le, v_jours);
  v_dans := p_le < v_fin;
  v_d := private.remb_calcul_au(p_entry, CASE p_raison WHEN 'arret' THEN 'hors_delai' WHEN 'academie_arrete' THEN 'delai'
                                         ELSE p_le::text END);
  CASE p_raison
    WHEN 'pas_commence' THEN
      IF private.remb_cours_commences(p.profile_id) THEN v_cause := 'cours_commences'; ELSE v_montant := v_reste; END IF;
    WHEN 'double' THEN
      -- Un autre paiement du meme eleve, garde par l'academie, et qui n'est pas lui-meme demande comme « en trop ».
      v_autre_paiement := EXISTS (SELECT 1 FROM public.wallet_entries e
                                   WHERE e.beneficiaire_id = p.profile_id AND e.reference_type = 'credit' AND e.id <> p_entry
                                     AND private.remb_reste(e.id) > 0
                                     AND NOT EXISTS (SELECT 1 FROM public.demandes_remboursement d
                                                      WHERE d.entry_id = e.id AND d.etat = 'ouverte' AND d.raison = 'double'));
      IF NOT v_autre_paiement THEN
        v_cause := 'un_seul_paiement';
      ELSIF EXISTS (SELECT 1 FROM public.garanties_demande g WHERE g.commande_id = p.commande_id AND g.profile_id = p.profile_id
                       AND g.etat = 'a_rembourser' AND g.motif = 'double_paiement')
         OR (private.fac_avance_a_venir(p.commande_id, p.profile_id) = 0
             AND (private.remb_calcul_au(p_entry, 'hors_delai') ->> 'montant_mineur')::bigint >= v_reste) THEN
        v_montant := v_reste;
      ELSE
        v_cause := 'paie_un_mois';
      END IF;
    WHEN 'mauvaise_somme' THEN
      v_montant := least(greatest(private.remb_ecart_prix(p_entry) - private.fac_rendu_net(p_entry), 0), v_reste);
      IF v_montant = 0 THEN v_cause := 'somme_conforme'; END IF;
    WHEN 'retractation' THEN
      IF v_dans THEN v_montant := (v_d ->> 'montant_mineur')::bigint; ELSE v_cause := 'delai_passe'; END IF;
    WHEN 'arret' THEN
      v_montant := (v_d ->> 'montant_mineur')::bigint;
      IF v_montant = 0 THEN v_cause := 'mois_commence'; END IF;
    ELSE
      v_montant := (v_d ->> 'montant_mineur')::bigint;
  END CASE;
  IF v_reste = 0 THEN
    v_montant := 0;
    v_cause := CASE WHEN private.remb_en_cours(p_entry) > 0 THEN 'remboursement_en_cours' ELSE 'deja_rendu' END;
  ELSIF v_cause IS NULL AND v_montant = 0 AND p_raison IN ('retractation', 'pas_commence', 'double') THEN
    v_cause := 'rien_a_rendre';
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'code', p_raison,
    'article', CASE p_raison WHEN 'retractation' THEN '[7]' WHEN 'pas_commence' THEN '[4]' WHEN 'double' THEN '[6]'
                             WHEN 'mauvaise_somme' THEN '[5, 16]' WHEN 'arret' THEN '[8]' WHEN 'academie_arrete' THEN '[8]'
                             WHEN 'autre' THEN '[15]' ELSE '[]' END::jsonb,
    'droit', p_raison NOT IN ('autre', 'depart', 'non_precisee'),
    'possible', v_cause IS NULL,
    'cause', v_cause,
    'montant_mineur', least(greatest(v_montant, 0), v_reste),
    'classe', private.remb_classe(p_raison),
    'fin_le', CASE WHEN p_raison = 'arret' THEN private.remb_fin_payee(p_entry) END,
    'dans_delai', v_dans, 'fin_delai', v_fin, 'reste_mineur', v_reste, 'detail', v_d);
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_cas(bigint, text, timestamptz) FROM public, anon, authenticated, service_role;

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
$charge$; BEGIN IF pg_catalog.md5(t) <> 'babb5866225e7eec673260afd4ecc0da' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_saisi_propose(bigint)') IS NULL THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_etape(public.demandes_remboursement)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
