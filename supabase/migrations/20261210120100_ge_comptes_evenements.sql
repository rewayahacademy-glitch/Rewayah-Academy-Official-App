-- GE COMPTES (V1-S-COMPTES, 29/11/2026) : les deux evenements de notification du lot, compte_corrige et
-- enfant_ajoute, entrent dans la contrainte notifications_evenement_check (CONTRAT-V1 §1.8).
--
-- FICHIER A UN MOT D'EFFACEMENT : une seule instruction DROP CONSTRAINT (la reecriture d'un CHECK, seule
-- exception admise, supabase/CLAUDE.md). Aucun autre mot d'effacement, aucune donnee touchee, sans BEGIN ni
-- COMMIT de premier niveau. Precedent : 20261112000000_push1_contraintes_notifications.sql.
--
-- La nouvelle liste est la liste INSTALLEE, lue dans la contrainte actuelle, plus les deux evenements : aucun
-- evenement ajoute par un autre lot entre-temps n'est perdu. Les destinations utilisees (/tuteur) sont deja
-- admises par notifications_destination_check. Rejouable : si les deux evenements sont deja la, rien ne change.

DO $reecriture$
DECLARE
  v_def text;
  v_liste text[];
  v_vue text[];
  v_n integer;
BEGIN
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def
    FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check';
  IF v_def IS NULL THEN
    RAISE EXCEPTION 'GE-COMPTES : notifications_evenement_check est absente';
  END IF;
  IF v_def LIKE '%compte_corrige%' AND v_def LIKE '%enfant_ajoute%' THEN
    RAISE NOTICE 'GE-COMPTES : evenements deja admis, rien a reecrire';
    RETURN;
  END IF;
  -- Les evenements de la contrainte installee : litteraux 'a'::text, 'b'::text, ... ou tableau {a,b,...}.
  IF v_def ~ '\{[a-z0-9_,]+\}' THEN
    v_liste := pg_catalog.string_to_array((pg_catalog.regexp_match(v_def, '\{([a-z0-9_,]+)\}'))[1], ',');
  ELSE
    SELECT pg_catalog.array_agg(m[1] ORDER BY ord) INTO v_liste
      FROM pg_catalog.regexp_matches(v_def, '''([a-z0-9_]+)''::text', 'g') WITH ORDINALITY AS t(m, ord);
  END IF;
  IF v_liste IS NULL OR pg_catalog.cardinality(v_liste) < 50 THEN
    RAISE EXCEPTION 'GE-COMPTES : la liste des evenements installee est illisible (%)', v_def;
  END IF;
  v_n := pg_catalog.cardinality(v_liste);
  v_liste := v_liste || ARRAY['compte_corrige', 'enfant_ajoute']::text[];
  SELECT pg_catalog.array_agg(DISTINCT e) INTO v_vue FROM pg_catalog.unnest(v_liste) AS e;
  EXECUTE 'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check';
  EXECUTE pg_catalog.format(
    'ALTER TABLE public.notifications ADD CONSTRAINT notifications_evenement_check CHECK (evenement = ANY (%L::text[]))',
    (SELECT pg_catalog.array_agg(e ORDER BY e) FROM pg_catalog.unnest(v_vue) AS e));
  RAISE NOTICE 'GE-COMPTES : % evenements, 2 ajoutes', v_n;
END
$reecriture$;

DO $postflight$
DECLARE
  v_def text;
BEGIN
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def
    FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check';
  IF v_def IS NULL OR v_def NOT LIKE '%compte_corrige%' OR v_def NOT LIKE '%enfant_ajoute%'
     OR v_def NOT LIKE '%annonce_direction%' OR v_def NOT LIKE '%paiement_recu%'
     OR v_def NOT LIKE '%demande_recue%' THEN
    RAISE EXCEPTION 'GE-COMPTES : contrainte des evenements incomplete : %', v_def;
  END IF;
END
$postflight$;
