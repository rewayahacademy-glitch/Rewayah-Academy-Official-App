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
  -- Un depart deja enregistre plus tot l'emporte : sa date est le premier jour dehors, son dernier jour est la veille.
  RETURN least((v_mois + interval '1 month' - interval '1 day')::date,
    (SELECT x.date_effet - 1 FROM public.eleve_departs x
      WHERE x.eleve_id = p.profile_id AND x.annule_le IS NULL AND x.reinscrit_le IS NULL));
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_fin_payee(bigint) FROM public, anon, authenticated, service_role;

-- Une contestation ouverte aupres de la banque retient l'argent de ce paiement pour cet eleve.
CREATE OR REPLACE FUNCTION private.remb_conteste(p_commande uuid, p_profil uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.litiges_paiement l JOIN public.remboursements_paiement rp ON rp.litige_id = l.id
                  WHERE l.commande_id = p_commande AND rp.profile_id = p_profil AND l.statut = 'ouvert');
$f$;
REVOKE ALL ON FUNCTION private.remb_conteste(uuid, uuid) FROM public, anon, authenticated, service_role;

-- « L'academie arrete » (directeur, 25/12/2026) : aucune somme conseillee, une seance se remplace et ne se rend pas en
-- argent. La direction lit ces faits et saisit la somme : ce qui a ete paye, les seances du mois en cours, les mois a
-- venir payes.
CREATE OR REPLACE FUNCTION private.remb_faits(p_entry bigint) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  p record;
  v_mois date := private.fac_mois_courant();
  v_suivies integer;
  v_manquees integer;
  v_restantes integer;
BEGIN
  SELECT * INTO p FROM private.remb_paiement(p_entry);
  SELECT count(*) FILTER (WHERE x.suivie), count(*) FILTER (WHERE NOT x.suivie AND x.tenue) INTO v_suivies, v_manquees
    FROM (SELECT s.status IN ('ended', 'student_absent') AS tenue,
                 EXISTS (SELECT 1 FROM public.session_participants sp WHERE sp.session_id = s.id AND sp.profile_id = p.profile_id
                            AND sp.role = 'student' AND sp.deleted_at IS NULL AND sp.entered_at IS NOT NULL) AS suivie
            FROM public.sessions s
           WHERE s.deleted_at IS NULL AND s.started_at >= v_mois AND s.started_at < v_mois + interval '1 month'
             AND (EXISTS (SELECT 1 FROM public.session_participants sp WHERE sp.session_id = s.id AND sp.profile_id = p.profile_id
                             AND sp.role = 'student' AND sp.deleted_at IS NULL)
                  OR EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.groupe_id = s.groupe_id AND m.student_id = p.profile_id
                                AND s.started_at >= m.joined_at AND s.started_at < coalesce(m.left_at, 'infinity'::timestamptz)))) x;
  SELECT count(*) INTO v_restantes FROM public.groupe_membres m CROSS JOIN LATERAL private.rch_seances_mois(m.groupe_id, v_mois) q
   WHERE m.student_id = p.profile_id AND m.left_at IS NULL AND q.debut > pg_catalog.now();
  RETURN pg_catalog.jsonb_build_object(
    'paye', private.bf1_montant(p.paye, p.devise), 'reste', private.bf1_montant(private.remb_reste(p_entry), p.devise),
    'seancesSuivies', v_suivies, 'seancesManquees', v_manquees, 'seancesRestantes', v_restantes,
    'moisAVenir', private.bf1_montant(private.remb_a_venir(p_entry), p.devise));
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_faits(bigint) FROM public, anon, authenticated, service_role;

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
  v_d := private.remb_calcul_au(p_entry, CASE p_raison WHEN 'arret' THEN 'hors_delai' WHEN 'academie_arrete' THEN 'hors_delai'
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
    WHEN 'academie_arrete' THEN
      v_d := v_d || pg_catalog.jsonb_build_object('regle', 'a_saisir', 'montant_mineur', 0, 'seances_deduites_mineur', 0,
                                                  'faits', private.remb_faits(p_entry));
    ELSE
      v_montant := (v_d ->> 'montant_mineur')::bigint;
  END CASE;
  IF v_reste = 0 THEN
    v_montant := 0;
    v_cause := CASE WHEN private.remb_en_cours(p_entry) > 0 THEN 'remboursement_en_cours'
                    WHEN private.remb_conteste(p.commande_id, p.profile_id) THEN 'contestation_ouverte' ELSE 'deja_rendu' END;
  ELSIF v_cause IS NULL AND v_montant = 0 AND p_raison IN ('retractation', 'pas_commence', 'double') THEN
    v_cause := 'rien_a_rendre';
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'code', p_raison,
    'article', CASE p_raison WHEN 'retractation' THEN '[7]' WHEN 'pas_commence' THEN '[4]' WHEN 'double' THEN '[6]'
                             WHEN 'mauvaise_somme' THEN '[5, 16]' WHEN 'arret' THEN '[8]' WHEN 'academie_arrete' THEN '[8]'
                             WHEN 'autre' THEN '[15]' ELSE '[]' END::jsonb,
    'droit', p_raison NOT IN ('autre', 'depart', 'non_precisee', 'academie_arrete'),
    'possible', v_cause IS NULL,
    'cause', v_cause,
    'montant_mineur', least(greatest(v_montant, 0), v_reste),
    'classe', private.remb_classe(p_raison),
    'fin_le', CASE WHEN p_raison = 'arret' THEN private.remb_fin_payee(p_entry) END,
    'dans_delai', v_dans, 'fin_delai', v_fin, 'reste_mineur', v_reste, 'detail', v_d);
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_cas(bigint, text, timestamptz) FROM public, anon, authenticated, service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> '8e00a6e4f30e2aa9b4c0dace3d8ecd5c' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_saisi_propose(bigint)') IS NULL THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_cas(bigint,text,timestamp with time zone)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
