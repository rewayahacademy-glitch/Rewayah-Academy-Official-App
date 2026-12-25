DO $m$ DECLARE t text := $charge$SET LOCAL lock_timeout = '5s';

-- Un depart sort l'eleve de ses cours a venir des que son jour commence a Riyad. S'il est encore la veille chez lui, ses
-- cours de ce soir-la lui sont dus : la sortie qui vient d'avoir lieu (le meme instant) les lui laisse. Rien d'autre.
CREATE OR REPLACE FUNCTION private.remb_dernier_soir(p_eleve uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $f$
  UPDATE public.session_participants sp SET deleted_at = NULL
    FROM public.sessions s, public.eleve_departs d, public.profiles p, public.households h
   WHERE sp.profile_id = p_eleve AND sp.deleted_at = pg_catalog.now() AND s.id = sp.session_id AND s.deleted_at IS NULL
     AND s.started_at > pg_catalog.now() AND d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NULL
     AND p.id = p_eleve AND h.id = p.household_id AND (s.started_at AT TIME ZONE h.timezone)::date < d.date_effet;
$f$;
REVOKE ALL ON FUNCTION private.remb_dernier_soir(uuid) FROM public, anon, authenticated, service_role;

-- La direction rend d'elle-meme, avec une raison gardee.
CREATE OR REPLACE FUNCTION public.remboursement_rendre(p_paiement bigint, p_montant bigint, p_raison text, p_mot text,
  p_reste_en_classe boolean, p_reference text, p_cle uuid) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  p record;
  v_raison text := coalesce(nullif(pg_catalog.btrim(coalesce(p_raison, '')), ''), 'non_precisee');
  v_mot text := nullif(pg_catalog.btrim(coalesce(p_mot, '')), '');
  v_cas jsonb;
  v_id uuid;
  v_meme boolean;
BEGIN
  IF NOT private.fn115c_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO p FROM private.remb_paiement(p_paiement);
  IF p.entry_id IS NULL THEN
    RAISE EXCEPTION 'paiement introuvable' USING ERRCODE = 'P0002';
  END IF;
  IF p_cle IS NULL OR pg_catalog.length(v_mot) > 500 OR v_raison NOT IN ('retractation', 'pas_commence', 'double',
       'mauvaise_somme', 'arret', 'autre', 'academie_arrete', 'depart', 'non_precisee') THEN
    RAISE EXCEPTION 'remboursement invalide' USING ERRCODE = '22023';
  END IF;
  PERFORM private.remb_verrouiller(p.household_id, p_paiement, p.commande_id);
  SELECT d.id INTO v_id FROM public.demandes_remboursement d WHERE d.demande_par = auth.uid() AND d.cle = p_cle;
  IF v_id IS NOT NULL THEN
    RETURN private.remb_json(v_id);
  END IF;
  SELECT d.id INTO v_id FROM public.demandes_remboursement d WHERE d.entry_id = p_paiement AND d.etat = 'ouverte';
  IF v_id IS NOT NULL THEN
    RAISE EXCEPTION 'demande_ouverte' USING ERRCODE = 'RB010', DETAIL = v_id::text;
  END IF;
  IF v_raison = 'autre' AND v_mot IS NULL THEN
    RAISE EXCEPTION 'mot_requis' USING ERRCODE = 'RB003';
  END IF;
  -- Deux personnes de la direction, dont une avec un ecran perime : le meme paiement du meme eleve, rendu a l'instant, par
  -- carte ou autrement, ne se rend pas une seconde fois. Un geste refuse par la banque ne compte pas.
  -- « Deja fait » : meme raison, meme choix de classe, meme somme (absente : celle que le serveur conseillait pour cette
  -- raison). Sinon la seconde decision serait perdue sans que personne le sache.
  SELECT d.id, d.raison = v_raison AND coalesce(p_montant, d.conseille_mineur) = d.montant_mineur
         AND CASE private.remb_classe(v_raison) WHEN 'choisir' THEN p_reste_en_classe IS NOT DISTINCT FROM d.reste_en_classe
               WHEN 'sort' THEN p_reste_en_classe IS NOT TRUE WHEN 'reste' THEN p_reste_en_classe IS NOT FALSE
               ELSE p_reste_en_classe IS NULL END
    INTO v_id, v_meme FROM public.demandes_remboursement d
   WHERE d.entry_id = p_paiement AND d.etat = 'acceptee' AND private.remb_etape(d) <> 'echec'
     AND greatest(d.decide_le, (SELECT r.demande_le FROM public.remboursements_demandes r WHERE r.id = d.remboursement_id))
         > pg_catalog.clock_timestamp() - interval '10 minutes'
   ORDER BY d.decide_le DESC LIMIT 1;
  IF v_id IS NOT NULL AND v_meme THEN
    RETURN private.remb_json(v_id);
  ELSIF v_id IS NOT NULL THEN
    RAISE EXCEPTION 'deja_rendu_a_l_instant' USING ERRCODE = 'RB013', DETAIL = v_id::text;
  END IF;
  v_cas := private.remb_cas(p_paiement, v_raison, pg_catalog.now());
  INSERT INTO public.demandes_remboursement (entry_id, commande_id, profile_id, household_id, origine, raison, mot, devise,
      conseille_mineur, dans_delai, detail, demande_par, cle)
  VALUES (p_paiement, p.commande_id, p.profile_id, p.household_id, 'direction', v_raison, v_mot, p.devise,
      (v_cas ->> 'montant_mineur')::bigint, (v_cas ->> 'dans_delai')::boolean, v_cas -> 'detail', auth.uid(), p_cle)
  RETURNING id INTO v_id;
  PERFORM private.remb_accepter(v_id, p_montant, p_reste_en_classe, v_mot, p_reference, p_cle);
  RETURN private.remb_json(v_id);
END;
$f$;
REVOKE ALL ON FUNCTION public.remboursement_rendre(bigint, bigint, text, text, boolean, text, uuid) FROM public, anon, authenticated, service_role;

-- « A valider » : la meme liste, la meme decision, le meme journal que les autres demandes.
CREATE OR REPLACE FUNCTION private.remb_lister(p_etat text, p_nature text, p_objet uuid, p_ouvertes boolean) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce(pg_catalog.jsonb_agg(private.remb_json(d.id) ORDER BY d.demande_le DESC, d.id), '[]'::jsonb)
    FROM public.demandes_remboursement d
   WHERE private.fn115c_direction() AND (d.etat = 'ouverte') = p_ouvertes
     AND (p_nature IS NULL OR p_nature = 'remboursement') AND (p_objet IS NULL OR d.profile_id = p_objet)
     AND (p_etat IS NULL OR p_etat = CASE d.etat WHEN 'ouverte' THEN 'en_attente' WHEN 'acceptee' THEN 'validee'
                                                 WHEN 'refusee' THEN 'refusee' ELSE 'annulee' END);
$f$;
REVOKE ALL ON FUNCTION private.remb_lister(text, text, uuid, boolean) FROM public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.remb_journal(p_id uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
      'id', d.id::text || ':demande', 'date', d.demande_le, 'action', 'demandee',
      'initiateur', pg_catalog.btrim(coalesce(q.first_name, '') || ' ' || coalesce(q.last_name, '')),
      'montant', CASE WHEN d.detail ->> 'regle' IS DISTINCT FROM 'a_saisir' THEN private.bf1_montant(d.conseille_mineur, d.devise) END, 'reference', NULL))
    || CASE WHEN d.decideur IS NULL THEN '[]'::jsonb ELSE pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
      'id', d.id::text || ':decision', 'date', d.decide_le,
      'action', CASE d.etat WHEN 'acceptee' THEN 'validee' ELSE 'refusee' END,
      'initiateur', pg_catalog.btrim(coalesce(k.first_name, '') || ' ' || coalesce(k.last_name, '')),
      'montant', CASE WHEN d.montant_mineur IS NOT NULL THEN private.bf1_montant(d.montant_mineur, d.devise) END,
      'reference', d.reference)) END
    FROM public.demandes_remboursement d JOIN public.profiles q ON q.id = d.demande_par
    LEFT JOIN public.profiles k ON k.id = d.decideur WHERE d.id = p_id;
$f$;
REVOKE ALL ON FUNCTION private.remb_journal(uuid) FROM public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 8. Un depart avec de l'argent au compte
-- ---------------------------------------------------------------------------
-- Une demande par paiement dont une part se rend. Rien ne part : la direction decide. Le demandeur est celui qui paie.
CREATE OR REPLACE FUNCTION private.remb_depart(p_profil uuid) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  p record;
  v_cas jsonb;
  v_id uuid;
  v_n integer := 0;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = p_profil) THEN
    RETURN 0;
  END IF;
  FOR p IN SELECT o.* FROM public.wallet_entries e CROSS JOIN LATERAL private.remb_paiement(e.id) o
            WHERE e.beneficiaire_id = p_profil AND e.reference_type = 'credit'
              AND NOT EXISTS (SELECT 1 FROM public.demandes_remboursement d WHERE d.entry_id = e.id
                                 AND (d.etat = 'ouverte' OR (d.origine = 'depart' AND d.etat = 'refusee')))
            ORDER BY o.paye_le LOOP
    v_cas := private.remb_cas(p.entry_id, 'depart', pg_catalog.now());
    CONTINUE WHEN (v_cas ->> 'montant_mineur')::bigint <= 0;
    INSERT INTO public.demandes_remboursement (entry_id, commande_id, profile_id, household_id, origine, raison, devise,
        conseille_mineur, dans_delai, detail, demande_par, cle)
    SELECT p.entry_id, p.commande_id, p_profil, p.household_id, 'depart', 'depart', p.devise,
           (v_cas ->> 'montant_mineur')::bigint, (v_cas ->> 'dans_delai')::boolean, v_cas -> 'detail',
           coalesce(h.primary_guardian_id, p_profil), pg_catalog.gen_random_uuid()
      FROM public.households h WHERE h.id = p.household_id
    ON CONFLICT DO NOTHING RETURNING id INTO v_id;
    IF v_id IS NOT NULL THEN
      PERFORM private.remb_prevenir_direction(v_id);
      v_n := v_n + 1;
    END IF;
  END LOOP;
  RETURN v_n;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_depart(uuid) FROM public, anon, authenticated, service_role;

-- Le depart enregistre ferme les mois d'apres ; s'il prend effet, l'argent restant attend la direction.
CREATE OR REPLACE FUNCTION private.remb_sur_depart() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  IF NEW.annule_le IS NULL AND NEW.reinscrit_le IS NULL THEN
    IF TG_OP = 'INSERT' THEN
      PERFORM private.remb_clore(NEW.eleve_id);
      IF NEW.date_effet <= private.jour_academie() THEN
        PERFORM private.remb_depart(NEW.eleve_id);
      END IF;
    END IF;
  ELSE
    UPDATE public.demandes_remboursement SET etat = 'retiree'
     WHERE profile_id = NEW.eleve_id AND origine = 'depart' AND etat = 'ouverte';
  END IF;
  RETURN NULL;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_sur_depart() FROM public, anon, authenticated, service_role;
-- Un eleve deja sans classe le jour de son depart : la tournee ne le prend pas, son argent attend quand meme la direction.
-- Trois jours de rattrapage si une nuit manque ; une demande deja faite pour ce depart ne revient pas.
CREATE OR REPLACE FUNCTION private.remb_departs_sans_classe(p_jour date) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_d record;
BEGIN
  FOR v_d IN
    SELECT d.eleve_id, d.motif, d.enregistre_par FROM public.eleve_departs d
     WHERE d.annule_le IS NULL AND d.reinscrit_le IS NULL AND d.date_effet BETWEEN p_jour - 3 AND p_jour
       AND NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = d.eleve_id AND m.left_at IS NULL)
       AND NOT EXISTS (SELECT 1 FROM public.demandes_remboursement r
                        WHERE r.profile_id = d.eleve_id AND r.origine = 'depart' AND r.demande_le >= d.enregistre_le)
     ORDER BY d.eleve_id
  LOOP
    BEGIN
      PERFORM private.remb_depart(v_d.eleve_id);
    EXCEPTION WHEN OTHERS THEN
      INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code, motif, details)
      VALUES ('depart_echu', v_d.enregistre_par, 'eleve', v_d.eleve_id, 'refuse', 'argent_a_rendre', v_d.motif,
              pg_catalog.jsonb_build_object('par', 'tache', 'sqlstate', SQLSTATE,
                                            'message', pg_catalog.left(SQLERRM, 300)));
    END;
  END LOOP;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_departs_sans_classe(date) FROM public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.remb_sur_retrait() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  IF NEW.restaure_le IS NULL THEN
    PERFORM private.remb_depart(NEW.profile_id);
  ELSE
    UPDATE public.demandes_remboursement SET etat = 'retiree'
     WHERE profile_id = NEW.profile_id AND origine = 'depart' AND etat = 'ouverte';
  END IF;
  RETURN NULL;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_sur_retrait() FROM public, anon, authenticated, service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> 'a258f8537b8b0a95eb74d49b5f088d67' THEN RAISE EXCEPTION 'morceau 7 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('public.remboursement_demande_decider(uuid,text,bigint,boolean,text,text,uuid)') IS NULL THEN
  RAISE EXCEPTION 'morceau 7 : le morceau 6 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_sur_retrait()') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 7 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
