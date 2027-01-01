-- UN COURS DONNE SE PAIE PLEIN (directeur, 01/01/2027 : « il faut payer le plein pour les cours. Oui, les 12 $ ou les 18 $ là, c'est
-- petit, il faut compléter pour que ça corresponde à ce qui est dans le guide »). Dans une classe « groupe » planifiee plus courte
-- que la formule (60 minutes enfants, 90 adultes : seance.duree_minutes_*), la paie suivait les minutes planifiees.
--   . enfant : un cours donne en entier, tel qu'il est planifie, vaut le cours entier de la formule ;
--   . adulte (directeur, meme jour : « l'enseignant est payé plus pour les groupes d'adultes parce qu'il a 1h30. Mais avec un cours
--     individuel entre 30 et 45 minutes, non, on les paye comme l'enfant ») : il vaut le cours entier d'un enfant ;
--   . adulte plus long que 45 minutes (arbitrage du pilote) : le taux adulte a la duree planifiee quand il depasse le cours d'un
--     enfant, jamais plus que le cours adulte de la formule ;
--   . sous le reglage paie.cours_entier_minimum_minutes (30, la plus petite duree que le directeur a citee ; arbitrage du pilote),
--     la valeur est en proportion : 15 minutes valent la moitie. Reglage absent ou illisible : la seance part a la direction ;
--   . un cours tenu en partie se paie en proportion de sa duree PLANIFIEE ;
--   . la presence qui donne droit au cours entier est, pour un cours plus court, les trois quarts de sa duree (comme en individuel).
-- Ne changent pas : un cours a la duree de la formule ou plus long, le cours individuel, les poids des eleves, la preuve d'une classe
-- vide, le partage entre enseignants, la caisse, un montant decide par la direction, et le prix des familles.
-- Effet : les seances dont l'heure de debut suit l'installation. Rien d'ecrit n'est recompte. Rejouable, 0 effacement.
SET lock_timeout = '5s';

-- L'instant d'effet et les durees de reference lues ce jour-la, poses une seule fois : rejouee, la migration les garde. Baisser
-- ensuite seance.duree_minutes_* ne baisse donc pas la valeur d'un cours ; le monter la monte (le plus favorable a l'enseignant).
CREATE TABLE IF NOT EXISTS private.paie_cours_entier (
  seul boolean PRIMARY KEY DEFAULT true CHECK (seul),
  depuis timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  minutes_enfant integer NOT NULL CHECK (minutes_enfant BETWEEN 15 AND 240),
  minutes_adulte integer NOT NULL CHECK (minutes_adulte BETWEEN 15 AND 240)
);
ALTER TABLE private.paie_cours_entier ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.paie_cours_entier FROM PUBLIC, anon, authenticated, service_role;
INSERT INTO private.paie_cours_entier (minutes_enfant, minutes_adulte)
VALUES (public.app_config_int('seance.duree_minutes_enfant', 60), public.app_config_int('seance.duree_minutes_adulte', 90))
ON CONFLICT (seul) DO NOTHING;

-- Le reglage du plus petit cours paye plein, avec les bornes et le controle des autres reglages de la paie (H13).
SELECT private.lot1_inserer('private.h13_bornes_reglage(text)'::regprocedure,
  '    WHEN ''paie.contestation_jours'' THEN', '    WHEN ''paie.cours_entier_minimum_minutes'' THEN pg_catalog.int4range(1, 60, ''[]'')
    WHEN ''paie.contestation_jours'' THEN');
INSERT INTO public.app_config (key, value) VALUES ('paie.cours_entier_minimum_minutes', '30'::jsonb) ON CONFLICT (key) DO NOTHING;

-- Cette seance est-elle un cours de classe plus court que sa formule, sous la nouvelle regle ?
CREATE OR REPLACE FUNCTION private.pai_cours_court(p_seance uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.format = 'groupe'
      JOIN private.paie_cours_entier e ON s.started_at >= e.depuis
     CROSS JOIN LATERAL private.pai_fenetre(s.id) f
     WHERE s.id = p_seance AND f.minutes > 0
       AND f.minutes < greatest(f.formule_minutes, CASE g.type_public WHEN 'adulte' THEN e.minutes_adulte ELSE e.minutes_enfant END));
$$;
REVOKE ALL ON FUNCTION private.pai_cours_court(uuid) FROM PUBLIC, anon, authenticated, service_role;

-- Le montant d'une seance : p_poids en milliemes (1000 par eleve present), p_payees minutes payees sur p_fenetre minutes planifiees.
-- Seule fonction qui le calcule : la paie, l'estimation de la direction et la relecture de la duree payee l'appellent.
CREATE OR REPLACE FUNCTION private.pai_montant_cours(
  p public.politiques_commerciales, p_seance uuid, p_poids bigint, p_payees numeric, p_fenetre numeric)
RETURNS bigint
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_adulte boolean;
  v_planifie numeric;
  v_taux bigint;
  v_enfant integer;
  v_formule_adulte integer;
  v_minimum integer;
  v_entier numeric; -- taux x minutes du cours entier, pour un eleve
BEGIN
  SELECT coalesce(g.type_public = 'adulte', false), extract(epoch FROM (s.ended_at - s.started_at)) / 60 INTO v_adulte, v_planifie
    FROM public.sessions s LEFT JOIN public.groupes g ON g.id = s.groupe_id WHERE s.id = p_seance;
  v_taux := CASE WHEN v_adulte THEN p.taux_eleve_heure_adulte_mineur ELSE p.taux_eleve_heure_enfant_mineur END;
  IF NOT private.pai_cours_court(p_seance) THEN
    RETURN pg_catalog.round(v_taux * p_poids * p_payees / 60000)::bigint;
  END IF;
  v_minimum := private.h13_reglage('paie.cours_entier_minimum_minutes');
  IF v_minimum IS NULL THEN
    RETURN NULL; -- aucune valeur par defaut : private.pai_due_seance confie la seance a la direction
  END IF;
  SELECT greatest(e.minutes_enfant, public.app_config_int('seance.duree_minutes_enfant', 0)),
         greatest(e.minutes_adulte, public.app_config_int('seance.duree_minutes_adulte', 0))
    INTO v_enfant, v_formule_adulte FROM private.paie_cours_entier e;
  v_entier := p.taux_eleve_heure_enfant_mineur * v_enfant;
  IF v_adulte THEN
    -- La duree planifiee, pas la fenetre : un reglage baisse raccourcirait la fenetre d'un cours de 90 minutes.
    v_entier := least(greatest(v_entier, v_taux * v_planifie), v_taux * v_formule_adulte::numeric);
  END IF;
  -- Multiplier avant de diviser : un cours donne en entier tombe juste.
  RETURN pg_catalog.round(v_entier * p_poids * p_payees * least(p_fenetre, v_minimum) / (60000 * p_fenetre * v_minimum))::bigint;
END;
$$;
REVOKE ALL ON FUNCTION private.pai_montant_cours(public.politiques_commerciales, uuid, bigint, numeric, numeric)
  FROM PUBLIC, anon, authenticated, service_role;

-- La presence qui suffit : la meme fonction sert la paie, l'estimation de la direction et la duree affichee.
SELECT private.lot1_inserer('private.ind_duree_due(integer,uuid,numeric)'::regprocedure,
  'AND g.format = ''individuel'')',
  'AND (g.format = ''individuel'' OR private.pai_cours_court(p_seance)))');

-- Le reglage manque : la seance part a la direction, avant que rien ne soit ecrit.
SELECT private.lot1_inserer('private.pai_due_seance(uuid,public.politiques_commerciales)'::regprocedure,
  '    v_duree_due := private.ind_duree_due(v_duree_due, p_seance, v_fenetre);',
  '    IF private.pai_cours_court(p_seance) AND private.h13_reglage(''paie.cours_entier_minimum_minutes'') IS NULL THEN
      PERFORM public.x217_mettre_en_file(''prestation'', p_seance::text, ''regle_remuneration_absente'');
      RETURN NULL;
    END IF;
    v_duree_due := private.ind_duree_due(v_duree_due, p_seance, v_fenetre);');

-- Le montant ecrit, puis le detail par eleve et la part de chaque enseignant, qui en decoulent.
SELECT private.lot1_inserer('private.pai_due_seance(uuid,public.politiques_commerciales)'::regprocedure,
  'pg_catalog.round(v_taux * v_presents * v_payees / 60)::bigint', 'private.pai_montant_cours(p, p_seance, v_presents * 1000::bigint, v_payees, v_fenetre)');
SELECT private.lot1_inserer('private.pai_due_seance(uuid,public.politiques_commerciales)'::regprocedure,
  'pg_catalog.round(v_taux * v_poids * v_payees / 60000)::bigint', 'private.pai_montant_cours(p, p_seance, v_poids, v_payees, v_fenetre)');

-- L'estimation montree a la direction dans « Séances à décider ».
SELECT private.lot1_inserer('private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)'::regprocedure,
  'pg_catalog.round(taux * presents * minutes_payees / 60)::bigint', 'private.pai_montant_cours(p, p_seance, presents * 1000::bigint, minutes_payees, v_fenetre)');
SELECT private.lot1_inserer('private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)'::regprocedure,
  'pg_catalog.round(taux * v_poids * minutes_payees / 60000)::bigint', 'private.pai_montant_cours(p, p_seance, v_poids, minutes_payees, v_fenetre)');

-- La duree payee de « Mes revenus » n'est dite que si elle redonne le montant ecrit : meme calcul.
SELECT private.lot1_inserer('private.pai_minutes_payees(uuid,public.politiques_commerciales)'::regprocedure,
  'pg_catalog.round(v_taux * v_poids * v_payees / 60000)::bigint', 'private.pai_montant_cours(p, p_seance, v_poids, v_payees, v_fenetre)');

DO $apres$
DECLARE
  f record;
BEGIN
  FOR f IN SELECT * FROM (VALUES ('private.pai_due_seance(uuid,public.politiques_commerciales)', 2),
                                 ('private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)', 2),
                                 ('private.pai_minutes_payees(uuid,public.politiques_commerciales)', 1)) x(nom, n) LOOP
    IF (SELECT pg_catalog.regexp_count(p.prosrc, 'private\.pai_montant_cours\(') FROM pg_catalog.pg_proc p
         WHERE p.oid = f.nom::regprocedure) <> f.n THEN
      RAISE EXCEPTION 'un cours donne se paie plein : % n''est pas dans l''etat attendu', f.nom;
    END IF;
  END LOOP;
  IF (SELECT count(*) FROM private.paie_cours_entier) <> 1
     OR (SELECT count(*) FROM public.app_config WHERE key = 'paie.cours_entier_minimum_minutes') <> 1
     OR pg_catalog.has_function_privilege('authenticated', 'private.pai_montant_cours(public.politiques_commerciales,uuid,bigint,numeric,numeric)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.pai_cours_court(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'un cours donne se paie plein : etat final inattendu';
  END IF;
END
$apres$;
RESET lock_timeout;
