-- ALLUMER LE PREMIER PAIEMENT (directeur, 01/01/2027 : accord pour allumer et prevenir les familles deja placees). Le reglage
-- paiement.premier_avant_cours passe a vrai ; son declencheur (20261226401200, 20261226401500) emet les factures et previent.
-- Sans effet sur une base sans vrai paiement abouti (base neuve, CI) et si le reglage est deja allume. Tout refus annule tout :
-- ni reglage, ni facture, ni avis. 0 effacement, aucun nom dans les messages.
SET LOCAL lock_timeout = '5s';

DO $allumage$
DECLARE
  v_prevenus integer;
  v_max bigint;
  v_journal bigint;
  v_dit jsonb;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.commandes_recharge c WHERE c.environnement = 'live' AND c.etat = 'completed') THEN
    RAISE NOTICE 'premier paiement : aucun vrai paiement abouti dans cette base, rien n''est allume';
    RETURN;
  END IF;
  PERFORM 1 FROM public.app_config c WHERE c.key = 'paiement.premier_avant_cours' FOR UPDATE;
  IF EXISTS (SELECT 1 FROM public.app_config c WHERE c.key = 'paiement.premier_avant_cours' AND c.value = 'true'::jsonb) THEN
    RAISE NOTICE 'premier paiement : deja allume, rien a faire';
    RETURN;
  END IF;
  -- Un seul mois demande pendant l'attente : 20261226401700 doit etre en place.
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = pg_catalog.to_regprocedure('private.fac_attente_deja_demandee(uuid,date)'))
     IS DISTINCT FROM '1599bcdc57139ae32da17032bb3fda0d' THEN
    RAISE EXCEPTION 'premier paiement non allume : 20261226401700 n''est pas installee, ou sa fonction a change';
  END IF;

  SELECT count(*) FILTER (WHERE a.prevenu), max(a.montant_mineur) FILTER (WHERE a.prevenu) INTO v_prevenus, v_max
    FROM private.fac_allumage_apercu() a;
  IF v_prevenus = 0 THEN
    RAISE EXCEPTION 'premier paiement non allume : aucun eleve a prevenir';
  END IF;
  IF v_prevenus > 12 THEN
    RAISE EXCEPTION 'premier paiement non allume : % eleves a prevenir, 12 au plus', v_prevenus;
  END IF;
  IF v_max IS NULL OR v_max > 6500 THEN
    RAISE EXCEPTION 'premier paiement non allume : un eleve se verrait demander % (centimes), 6500 au plus', v_max;
  END IF;

  SELECT coalesce(max(l.id), 0) INTO v_journal FROM public.audit_logs l WHERE l.action = 'premier_paiement_allume';
  INSERT INTO public.app_config (key, value) VALUES ('paiement.premier_avant_cours', 'true'::jsonb)
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = pg_catalog.now();

  SELECT l.payload INTO v_dit FROM public.audit_logs l
   WHERE l.action = 'premier_paiement_allume' AND l.id > v_journal ORDER BY l.id DESC LIMIT 1;
  IF v_dit IS NULL OR (v_dit ->> 'echecs')::integer IS DISTINCT FROM 0 THEN
    RAISE EXCEPTION 'premier paiement non allume : echecs au journal : %', coalesce(v_dit ->> 'echecs', 'inconnu');
  END IF;
  IF (v_dit ->> 'prevenus')::integer IS DISTINCT FROM v_prevenus THEN
    RAISE EXCEPTION 'premier paiement non allume : % eleves prevenus, % annonces par l''apercu', v_dit ->> 'prevenus', v_prevenus;
  END IF;
  RAISE NOTICE 'premier paiement allume : % eleves prevenus, % centimes au plus', v_prevenus, v_max;
END
$allumage$;
