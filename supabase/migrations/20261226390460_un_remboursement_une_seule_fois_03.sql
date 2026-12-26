DO $m$ DECLARE t text := $charge$SET LOCAL lock_timeout = '5s';

-- ---------------------------------------------------------------------------
-- 5. Ce qui agit : les fonctions deja en service
-- ---------------------------------------------------------------------------
-- Outil de la migration (ne vit que le temps de la session), le meme que 20261203000000.
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0
     AND (pg_catalog.strpos(p_neuf, p_ancre) > 0 OR pg_catalog.strpos(v_def, p_ancre) = 0) THEN
    RETURN;  -- deja remplace : rejeu sans effet
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'PAIEMENT S2 : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
  v_com := pg_catalog.obj_description(p_fonction, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

-- La place reprend l'etat qu'elle avait avant d'etre « remboursee ».
CREATE OR REPLACE FUNCTION private.vt_remboursement_revenu() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  g public.garanties_demande;
  v_avant text;
  v_rendu bigint;
BEGIN
  SELECT * INTO g FROM public.garanties_demande x
   WHERE x.commande_id = NEW.commande_id AND x.profile_id = NEW.profile_id AND x.etat = 'remboursee';
  IF g.id IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT coalesce(sum(rp.montant_mineur), 0) - coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
           WHERE x.commande_id = NEW.commande_id AND x.profile_id = NEW.profile_id), 0) INTO v_rendu
    FROM public.remboursements_paiement rp
   WHERE rp.commande_id = NEW.commande_id AND rp.profile_id = NEW.profile_id AND rp.origine = 'remboursement';
  IF v_rendu < g.montant_mineur THEN
    SELECT j.etat_avant INTO v_avant FROM public.garanties_demande_journal j
     WHERE j.garantie_id = g.id AND j.etat_apres = 'remboursee' ORDER BY j.id DESC LIMIT 1;
    -- Une raison de rendre est gardee sur la place : elle est de nouveau a rembourser.
    v_avant := CASE WHEN g.motif IS NOT NULL THEN 'a_rembourser'
                    WHEN v_avant = 'affectee' AND g.groupe_id IS NOT NULL THEN 'affectee' ELSE 'en_reserve' END;
    -- Un autre paiement tient deja la place : celui-ci est en double.
    IF v_avant = 'en_reserve' AND EXISTS (SELECT 1 FROM public.garanties_demande o
                                           WHERE o.demande_id = g.demande_id AND o.id <> g.id AND o.etat = 'en_reserve') THEN
      v_avant := 'a_rembourser';
      g.motif := 'double_paiement';
    END IF;
    PERFORM private.vt_mouvement(g.id, 'reprise', v_avant, g.motif, g.groupe_id, NULL,
      pg_catalog.jsonb_build_object('rendu_mineur', v_rendu, 'refuse_par_la_banque', NEW.remboursement_stripe));
  END IF;
  RETURN NULL;
END;
$f$;

REVOKE ALL ON FUNCTION private.vt_remboursement_revenu() FROM public, anon, authenticated, service_role;
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$  v_exces bigint;
BEGIN$a$,
$b$  v_exces bigint;
  v_vise bigint := 0;
  v_en_route bigint := 0;
BEGIN$b$);

SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$    SELECT coalesce(sum(montant_mineur), 0) INTO v_deja FROM public.remboursements_paiement
     WHERE commande_id = v_c.id AND origine = 'remboursement';
$a$,
$b$    -- S2c : d'abord la part de chaque demande reconnue, a son eleve ; le cumul ne sert qu'au reste.
    SELECT x.p_profil, x.p_ecrit, x.p_en_route INTO p_profil, v_vise, v_en_route
      FROM private.fac_ecrire_vises(v_c.id, p_montant, p_evenement, p_profil) x;
    SELECT coalesce(sum(montant_mineur), 0) INTO v_deja FROM public.remboursements_paiement
     WHERE commande_id = v_c.id AND origine = 'remboursement';
$b$);

SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$    IF coalesce(p_montant, 0) <= v_deja THEN$a$,
$b$    v_deja := v_deja + v_en_route;  -- S2c
    IF coalesce(p_montant, 0) <= v_deja AND v_vise = 0 THEN$b$);

SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$      v_delta := p_montant - v_deja;$a$,
$b$      v_delta := greatest(coalesce(p_montant, 0) - v_deja, 0);$b$);

SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$      v_rendu := private.fac_rendre_commande(v_c.id, v_delta - v_tp, 'remboursement', NULL,
                                             p_evenement, p_profil);
      v_exces := v_delta - v_tp - v_rendu;$a$,
$b$      v_rendu := CASE WHEN p_profil IS NULL
        THEN private.fac_rendre_hors_application(v_c.id, v_delta - v_tp, p_evenement)
        ELSE private.fac_rendre_commande(v_c.id, v_delta - v_tp, 'remboursement', NULL, p_evenement, p_profil) END;
      v_exces := v_delta - v_tp - v_rendu;
      v_rendu := v_rendu + v_vise;
      v_delta := v_delta + v_vise;$b$);

-- Une demande n'est soldee que si la somme est ecrite pour cet enfant.
SELECT pg_temp.remplacer('public.remboursement_solder_stripe(text)',
$a$   WHERE stripe_remboursement = p_remboursement AND etat = 'envoyee';$a$,
$b$   WHERE stripe_remboursement = p_remboursement AND etat = 'envoyee' AND private.fac_demande_ecrite(id);  -- S2c$b$);

-- « Vrai » dit que la demande est soldee, meme si l'ecriture l'a deja fait.
SELECT pg_temp.remplacer('public.remboursement_solder_stripe(text)',
$a$  RETURN FOUND;$a$,
$b$  RETURN FOUND OR EXISTS (SELECT 1 FROM public.remboursements_demandes  -- S2c
                           WHERE stripe_remboursement = p_remboursement AND etat = 'remboursee');$b$);

-- Un remboursement fait hors de l'application, puis refuse : l'argent rendu par une demande n'est pas repris a sa place.
SELECT pg_temp.remplacer('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
$a$                                WHERE rp.commande_id = v_c.id AND rp.origine = 'remboursement'), 0)
                     - coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                                  WHERE x.commande_id = v_c.id), 0)), 0);$a$,
$b$                                WHERE rp.commande_id = v_c.id AND rp.origine = 'remboursement' AND rp.demande_id IS NULL), 0)  -- S2c
                     - coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                                  WHERE x.commande_id = v_c.id AND NOT private.fac_echec_lie(x.demande_id)), 0)), 0);$b$);

SELECT pg_temp.remplacer('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
$a$                  WHERE rp.commande_id = v_c.id AND rp.origine = 'remboursement'
                  GROUP BY rp.profile_id$a$,
$b$                  WHERE rp.commande_id = v_c.id AND rp.origine = 'remboursement' AND rp.demande_id IS NULL  -- S2c
                  GROUP BY rp.profile_id$b$);

SELECT pg_temp.remplacer('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
$a$                                        WHERE x.commande_id = v_c.id AND x.profile_id = r.profile_id), 0);
          v_part := LEAST(v_reste$a$,
$b$                                        WHERE x.commande_id = v_c.id AND x.profile_id = r.profile_id
                                          AND NOT private.fac_echec_lie(x.demande_id)), 0);  -- S2c
          v_part := LEAST(v_reste$b$);

CREATE OR REPLACE TRIGGER s2c_garantie_revenue AFTER INSERT ON public.remboursements_echecs
  FOR EACH ROW EXECUTE FUNCTION private.vt_remboursement_revenu();

GRANT EXECUTE ON FUNCTION public.remboursement_charge_stripe(text, text, text, text, jsonb) TO service_role;
GRANT EXECUTE ON FUNCTION public.remboursement_envoi_commencer(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.remboursement_envoi_incertain(uuid, text) TO service_role;

DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.fac_demande_ecrite(uuid)', 'private.fac_echec_lie(uuid)', 'private.fac_ecrire_demande(uuid,text)',
      'private.fac_ecrire_vises(uuid,bigint,text,uuid)', 'private.fac_parts_libres(uuid)', 'private.fac_rendre_hors_application(uuid,bigint,text)',
      'private.vt_remboursement_revenu()', 'public.remboursement_charge_stripe(text,text,text,text,jsonb)',
      'public.remboursement_envoi_commencer(uuid)', 'public.remboursement_envoi_incertain(uuid,text)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE') OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE') <> (v_f LIKE 'public.%') THEN
      RAISE EXCEPTION 'S2c : droits inattendus sur %', v_f;
    END IF;
  END LOOP;
END
$postflight$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '8c154105f836ae843cab7c724ff869b7' THEN RAISE EXCEPTION 'morceau 3 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('public.remboursement_envoi_incertain(uuid,text)') IS NULL THEN
  RAISE EXCEPTION 'morceau 3 : le morceau 2 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.vt_remboursement_revenu()') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 3 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
