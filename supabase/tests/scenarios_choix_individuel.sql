-- Choisir « En classe » ou « Cours individuel » (docs/current/COURS-INDIVIDUEL/03-LE-CHOIX-DE-LA-FAMILLE.md).
--   1 la famille demande : la demande porte ses jours, la durée et le prix du réglage ; rejouée, elle ne se double pas ;
--   2 les refus : trop peu de jours, sans voeu, un autre foyer, sans compte ;
--   3 jamais regroupée : ni seuil, ni classe créée avec elle, ni horaire de classe compté ;
--   4 rien à payer tant que l'enseignant n'est pas trouvé ;
--   5 la direction crée le cours d'un seul geste, rejouable : prix écrit, élève placé, demande fermée, avis « individuel » ;
--   6 un prix plus haut que celui montré est refusé, un enseignant pris aussi : rien n'est écrit ;
--   7 trois classes déjà : un cours individuel passe, une quatrième classe non ;
--   8 la remise de fratrie vaut en individuel ; un prix spécial accordé est le prix payé, en individuel comme en classe ;
--   9 passer en classe remplace la demande individuelle, même aux mêmes heures ;
--  10 l'inscription garde le choix de chaque enfant, et une valeur inconnue ne la fait pas échouer ;
--  11 la direction lit le choix (dossier, liste, Arrivées) et la famille sans choix est vue comme telle.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Ce que la famille lit aujourd'hui : l'offre du site et de l'application.
CREATE FUNCTION pg_temp.lu() RETURNS jsonb LANGUAGE sql AS
  $$ SELECT jsonb_build_object('duree_minutes', o -> 'dureeMinutes', 'seances_semaine', o -> 'seancesParSemaine', 'prix_mineur', o -> 'prixEnfantMineur')
       FROM (SELECT public.tarifs_publics() -> 'individuel' AS o) x $$;
CREATE FUNCTION pg_temp.demander(p_eleve uuid, p_voeu jsonb, p_cle uuid DEFAULT gen_random_uuid(), p_lu jsonb DEFAULT pg_temp.lu()) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  r := public.demander_cours_individuel(p_eleve, 'Europe/Paris', p_cle, p_voeu, p_lu);
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;
CREATE FUNCTION pg_temp.voeu3() RETURNS jsonb LANGUAGE sql AS
  $$ SELECT '{"creneaux":[{"jour":1,"heure":18},{"jour":3,"heure":18},{"jour":5,"heure":18}]}'::jsonb $$;
CREATE FUNCTION pg_temp.dem(p_eleve uuid) RETURNS public.demandes_horaires_famille LANGUAGE sql AS
  $$ SELECT d FROM public.demandes_horaires_famille d WHERE d.eleve_id = p_eleve ORDER BY d.created_at DESC, d.id LIMIT 1 $$;

-- ===== 1 et 2
DO $cas$ DECLARE f uuid; e uuid; g uuid; f2 uuid; g2 uuid; r jsonb; k uuid := gen_random_uuid(); d public.demandes_horaires_famille; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  f2 := pg_temp.mk_foyer(); g2 := pg_temp.mk_tuteur(f2);
  PERFORM pg_temp.etre_tuteur(g, f);
  PERFORM pg_temp.verifier(public.formats_cours_foyer() -> 0 ->> 'format' = 'classe', 'la classe est le choix par defaut');
  r := public.choisir_format_cours(e, 'individuel');
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND public.formats_cours_foyer() -> 0 ->> 'format' = 'individuel'
    AND public.formats_cours_foyer() -> 0 -> 'demande' = 'null'::jsonb, 'le choix de l''inscription se lit, sans rien demander');
  -- Rien d'accorde : aucun prix a part. Un prix special : la famille lit le sien, dans les deux formats.
  PERFORM pg_temp.verifier(public.formats_cours_foyer() -> 0 -> 'prix_accorde' = 'null'::jsonb, 'sans prix accorde, rien');
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.bourses_eleves (profile_id, nature, montant_mineur, devise, mois_debut, mois_fin, motif, accordee_par)
  VALUES (e, 'prix_special', 500, 'USD', private.fac_mois_courant(), private.fac_mois_courant(), 'essai', g);
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.verifier(public.formats_cours_foyer() -> 0 -> 'prix_accorde' = jsonb_build_object('classe_mineur', 500,
    'individuel_mineur', 500, 'devise', 'USD', 'offert', false, 'dernier_mois', to_char(private.fac_mois_courant(), 'YYYY-MM-DD')),
    'la famille lit son prix special : ' || (public.formats_cours_foyer() -> 0)::text);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.bourses_eleves SET retiree_le = now(), retiree_par = g WHERE profile_id = e;
  PERFORM set_config('session_replication_role', 'origin', true);
  r := pg_temp.demander(e, pg_temp.voeu3(), k);
  d := pg_temp.dem(e);
  PERFORM pg_temp.verifier(r ->> 'code' = 'demande_envoyee' AND d.format = 'individuel' AND d.jours = ARRAY[1,3,5]::smallint[]
    AND d.duree_minutes = public.app_config_int('individuel.duree_minutes', 0)
    AND d.seances_semaine = public.app_config_int('individuel.seances_par_semaine', 0)
    AND d.prix_mineur = public.app_config_int('individuel.prix_mensuel_mineur', 0), 'la demande porte ce que la famille a lu : ' || r::text);
  r := pg_temp.demander(e, pg_temp.voeu3(), k);
  PERFORM pg_temp.verifier((r ->> 'rejoue')::boolean, 'meme cle : rejoue');
  r := pg_temp.demander(e, pg_temp.voeu3());
  PERFORM pg_temp.verifier(r ->> 'code' = 'deja_fait' AND (SELECT count(*) = 1 FROM public.demandes_horaires_famille WHERE eleve_id = e),
    'la meme demande deux fois : une seule');
  PERFORM pg_temp.verifier((public.formats_cours_foyer() -> 0 -> 'demande' ->> 'id')::uuid = d.id, 'la famille lit sa demande');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM public.notifications n WHERE n.evenement = 'demande_recue'
    AND n.params ->> 'demande_id' = d.id::text AND n.params ->> 'format' = 'individuel'),
    'l''avis recu porte le format');
  -- Un eleve mineur, sur son propre compte : son choix, jamais un prix.
  PERFORM pg_temp.etre_adulte(e);
  PERFORM pg_temp.verifier(public.formats_cours_foyer() -> 0 -> 'demande' ->> 'id' = d.id::text
    AND public.formats_cours_foyer() -> 0 -> 'demande' -> 'prix_mineur' = 'null'::jsonb
    AND public.formats_cours_foyer() -> 0 -> 'prix_accorde' = 'null'::jsonb, 'un mineur ne recoit aucun prix : ' || (public.formats_cours_foyer() -> 0)::text);
  PERFORM pg_temp.etre_tuteur(g, f);
  PERFORM pg_temp.verifier((public.formats_cours_foyer() -> 0 -> 'demande' ->> 'prix_mineur')::bigint = d.prix_mineur, 'son parent, si');
  -- 2 : les refus. Le reglage a change depuis la lecture : rien n'est ecrit, et la meme cle resert ensuite.
  k := gen_random_uuid();
  FOR r IN SELECT x FROM jsonb_array_elements(jsonb_build_array(pg_temp.lu() || '{"prix_mineur": 100}', pg_temp.lu() || '{"duree_minutes": 30}',
             pg_temp.lu() || '{"seances_semaine": 2}', '{}'::jsonb)) x LOOP
    PERFORM pg_temp.verifier(pg_temp.demander(e, '{"creneaux":[{"jour":2,"heure":17},{"jour":4,"heure":17},{"jour":6,"heure":17}]}', k, r) ->> 'code' = 'offre_changee'
      AND (pg_temp.dem(e)).id = d.id, 'offre changee : ' || r::text);
  END LOOP;
  r := pg_temp.demander(e, '{"creneaux":[{"jour":2,"heure":17},{"jour":4,"heure":17},{"jour":6,"heure":17}]}', k, pg_temp.lu() || '{"prix_mineur": null}');
  PERFORM pg_temp.verifier(r ->> 'code' = 'demande_envoyee', 'aucun prix a l''ecran (version des magasins) : la demande passe : ' || r::text);
  r := pg_temp.demander(e, pg_temp.voeu3());
  d := pg_temp.dem(e);
  r := pg_temp.demander(e, '{"creneaux":[{"jour":1,"heure":18}]}'::jsonb);
  PERFORM pg_temp.verifier(r ->> 'code' = 'nombre_de_jours', 'un seul jour : refuse : ' || r::text);
  r := pg_temp.demander(e, NULL);
  PERFORM pg_temp.verifier(r ->> 'code' = 'creneau_manquant', 'sans jour ni heure : refuse');
  PERFORM pg_temp.etre_tuteur(g2, f2);
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT pg_temp.demander(%L, pg_temp.voeu3())', e)) = '42501', 'un autre foyer : 42501');
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT public.choisir_format_cours(%L, ''classe'')', e)) = '42501', 'un autre foyer ne change pas le choix');
  PERFORM pg_temp.verifier(public.formats_cours_foyer() = '[]'::jsonb, 'un autre foyer ne lit rien');
  PERFORM pg_temp.verifier(NOT has_function_privilege('anon', 'public.demander_cours_individuel(uuid,text,uuid,jsonb,jsonb)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.formats_cours_foyer()', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.fac_prix_accorde(uuid,date,text,bigint)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.choisir_format_cours(uuid,text)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.creer_cours_individuel_depuis_demande(uuid,uuid,bigint,text,text,uuid)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.ind_creer(uuid,text,text,text,jsonb,text,bigint,smallint,text,text)', 'EXECUTE'),
    'sans compte : rien');
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT public.creer_cours_individuel_depuis_demande(%L, %L, NULL, NULL, ''essai'', gen_random_uuid())', d.id, g2)) = '42501',
    'une famille ne cree pas le cours');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('1-2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 3 et 4 : quatre demandes de classe et une individuelle, au meme creneau
DO $cas$ DECLARE f uuid; e uuid; g uuid; ids uuid[] := '{}'; x uuid; i integer; r jsonb; d public.demandes_horaires_famille; n integer; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  PERFORM pg_temp.demander(e, pg_temp.voeu3());
  d := pg_temp.dem(e);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM private.rch_options(e)), '4 : rien a payer avec la demande individuelle');
  PERFORM pg_temp.admin();
  PERFORM pg_temp.verifier(private.cy_cle_demande(d.id) IS NULL AND NOT EXISTS (SELECT 1 FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v WHERE v.id = d.id),
    '3 : aucune cle de regroupement');
  SELECT coalesce(sum(q.demandes), 0) INTO n FROM private.cl_par_horaire() q;
  FOR i IN 1 .. 4 LOOP
    x := pg_temp.fillette(pg_temp.mk_foyer());
    ids := ids || pg_temp.mk_demande(x, ARRAY[1,3,5], ARRAY[18,18,18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  END LOOP;
  PERFORM pg_temp.verifier((SELECT coalesce(sum(q.demandes), 0) FROM private.cl_par_horaire() q) = n + 4, '3 : le pilotage compte les quatre demandes de classe, pas la cinquieme');
  r := public.demande_creneau_direction(d.id);
  PERFORM pg_temp.verifier(r ->> 'format' = 'individuel' AND (r -> 'individuel' ->> 'prix_mineur')::bigint = d.prix_mineur
    AND r -> 'demandes_meme_creneau' = 'null'::jsonb AND r -> 'gestes' ? 'creer_cours_individuel_depuis_demande'
    AND NOT r -> 'gestes' ? 'creer_classe_depuis_demandes' AND (r -> 'creneau_famille' ->> 'duree')::int = d.duree_minutes,
    '3 : la direction lit « individuel » et son geste : ' || (r -> 'gestes')::text);
  r := public.demandes_creneaux_direction('individuelles');
  PERFORM pg_temp.verifier((r -> 'compteurs' ->> 'individuelles')::int = jsonb_array_length(r -> 'lignes')
    AND EXISTS (SELECT 1 FROM jsonb_array_elements(r -> 'lignes') l WHERE l ->> 'id' = d.id::text)
    AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(r -> 'lignes') l WHERE l ->> 'format' <> 'individuel'),
    '3 : le filtre ne rend que les demandes individuelles : ' || (r -> 'compteurs')::text);
  r := public.demande_creneau_direction(ids[1]);
  PERFORM pg_temp.verifier(r ->> 'format' = 'classe' AND (r ->> 'demandes_meme_creneau')::int = 4, '3 : une demande de classe en compte quatre');
  r := public.creer_classe_depuis_demandes(ids[1:3] || d.id, NULL, NULL, 'essai de melange', gen_random_uuid());
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean, '3 : une classe ne prend pas une demande individuelle');
  PERFORM pg_temp.verifier((pg_temp.dem(e)).etat = 'envoyee', '3 : elle reste en attente');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('3-4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 5, 6 et 7
DO $cas$ DECLARE f uuid; e uuid; aine uuid; g uuid; ens uuid; pris uuid; r jsonb; k uuid := gen_random_uuid(); d public.demandes_horaires_famille; c uuid; BEGIN
  PERFORM pg_temp.admin();
  ens := pg_temp.ens_dispo('female'); PERFORM pg_temp.charger(ens, 3);
  pris := pg_temp.ens_dispo('female');
  PERFORM pg_temp.mk_classe('Meme heure', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, pris);
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  PERFORM pg_temp.etre_tuteur(g, f);
  PERFORM pg_temp.demander(e, pg_temp.voeu3());
  d := pg_temp.dem(e);
  PERFORM pg_temp.admin();
  -- 5 : la direction lit qui est libre a cet horaire, les libres d'abord ; et le compteur « a ouvrir » ne compte pas cette demande
  r := public.enseignants_cours_individuel(d.id);
  PERFORM pg_temp.verifier((SELECT x ->> 'etat' FROM jsonb_array_elements(r) x WHERE x ->> 'id' = ens::text) = 'libre'
    AND (SELECT x ->> 'etat' FROM jsonb_array_elements(r) x WHERE x ->> 'id' = pris::text) = 'pris'
    AND r -> 0 ->> 'etat' = 'libre', '5 : libre et pris : ' || r::text);
  PERFORM pg_temp.verifier(pg_temp.erreur_de('SELECT public.enseignants_cours_individuel(gen_random_uuid())') = 'P0002'
    AND NOT has_function_privilege('anon', 'public.enseignants_cours_individuel(uuid)', 'EXECUTE'), '5 : une demande inconnue, un visiteur : rien');
  PERFORM pg_temp.verifier((public.compteurs_gestion_eleves() -> 'classes' ->> 'aOuvrir')::int
    = (SELECT count(DISTINCT x.eleve_id) FROM public.demandes_horaires_famille x WHERE x.etat = 'envoyee' AND x.format = 'classe' AND NOT private.est_compte_test(x.eleve_id)
         AND NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = x.eleve_id AND m.left_at IS NULL)), '5 : « a ouvrir » : les classes seulement');
  -- 6 : les refus n'ecrivent rien
  r := public.creer_cours_individuel_depuis_demande(d.id, ens, d.prix_mineur + 100, NULL, 'prix plus haut', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'prix_plus_haut', '6 : jamais plus cher que le prix montre : ' || r::text);
  r := public.creer_cours_individuel_depuis_demande(d.id, pris, NULL, NULL, 'enseignant pris', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'enseignant_occupe' AND r -> 'params' ->> 'classe' LIKE 'Meme heure%' AND (r -> 'params' ->> 'heure')::int = 18
    AND NOT EXISTS (SELECT 1 FROM public.groupes WHERE format = 'individuel')
    AND (pg_temp.dem(e)).etat = 'envoyee', '6 : enseignant deja pris : refuse, rien n''est ecrit : ' || r::text);
  -- 7 : trois classes deja, et pourtant
  PERFORM pg_temp.verifier(app_private.classes_actives_enseignant(ens) = 3, '7 : trois classes');
  -- 5 : le geste
  r := public.creer_cours_individuel_depuis_demande(d.id, ens, NULL, NULL, 'enseignante trouvee', k);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, '5 : le cours est cree : ' || r::text);
  c := (pg_temp.dem(e)).groupe_id;
  PERFORM pg_temp.verifier((pg_temp.dem(e)).etat = 'enseignant_affecte'
    AND EXISTS (SELECT 1 FROM public.groupes x WHERE x.id = c AND x.format = 'individuel' AND x.seuil_max = 1 AND x.teacher_id = ens
                  AND x.etat = 'active' AND x.langue_code = 'francais')
    AND EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.groupe_id = c AND m.student_id = e AND m.left_at IS NULL)
    AND (SELECT count(*) = 3 AND min(gc.duree_minutes) = d.duree_minutes AND max(gc.duree_minutes) = d.duree_minutes
           FROM public.groupe_creneaux gc WHERE gc.groupe_id = c)
    AND private.ind_prix(c, date_trunc('month', now())::date) = d.prix_mineur
    AND EXISTS (SELECT 1 FROM public.sessions s WHERE s.groupe_id = c AND s.teacher_id = ens),
    '5 : cours, enseignante, eleve, duree, prix et seances');
  -- L'alerte du telephone porte le mot : le texte peut dire « cours individuel »
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
  VALUES (g, 'https://fcm.googleapis.com/fcm/send/choix', repeat('A', 87), repeat('A', 22));
  INSERT INTO public.push_sortants (notification_id, destinataire, evenement, destination)
  SELECT n.id, g, n.evenement, coalesce(n.destination, '/tuteur') FROM public.notifications n
   WHERE n.destinataire = g AND n.evenement = 'tout_est_pret' ON CONFLICT DO NOTHING;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.verifier((SELECT bool_and(x ->> 'format' = 'individuel') FROM jsonb_array_elements(public.push_reserver(100)) x
    WHERE x ->> 'evenement' = 'tout_est_pret'), '5 : l''alerte du telephone porte le format');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = g AND n.evenement = 'tout_est_pret'
    AND n.params ->> 'format' = 'individuel'), '5 : la famille est prevenue, avec le mot juste');
  r := public.creer_cours_individuel_depuis_demande(d.id, ens, NULL, NULL, 'enseignante trouvee', k);
  PERFORM pg_temp.verifier((r ->> 'rejoue')::boolean AND (SELECT count(*) = 1 FROM public.groupes WHERE format = 'individuel'), '5 : rejoue, un seul cours');
  r := public.creer_cours_individuel_depuis_demande(d.id, ens, NULL, NULL, 'une seconde fois', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'demande_deja_traitee', '5 : une seconde fois : refuse');
  PERFORM pg_temp.verifier(app_private.classes_actives_enseignant(ens) = 3, '7 : il ne compte pas comme une quatrieme classe');
  PERFORM pg_temp.verifier(NOT 'sous_minimum' = ANY ((SELECT x.signaux FROM private.cl_etat(current_date, ARRAY[c]) x)::text[]), '7 : jamais sous le minimum');
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT app_private.verifier_plafond_classes_enseignant(%L, NULL)', ens)) = 'P0001', '7 : une quatrieme classe reste refusee');
  -- 8 : la remise de fratrie vaut aussi en individuel, sur le prix du cours
  aine := pg_temp.fillette(f);
  PERFORM pg_temp.membre(pg_temp.mk_classe('Classe de l ainee', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 5, pg_temp.ens_dispo('female')), aine);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET created_at = now() - interval '40 days' WHERE id = aine;
  PERFORM set_config('session_replication_role', 'origin', true);
  r := private.rch_prix_avance(e, (date_trunc('month', now()) + interval '1 month')::date, 1);
  PERFORM pg_temp.verifier(r::text LIKE '%remise_famille%' AND (r ->> 'totalMineur')::bigint BETWEEN 1 AND d.prix_mineur - 1,
    '8 : remise de fratrie : ' || coalesce(r::text, 'rien'));
  -- 8 : un prix special accorde est celui que la famille paie : en individuel, puis en classe, puis de nouveau en individuel
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.bourses_eleves (profile_id, nature, montant_mineur, devise, mois_debut, mois_fin, motif, accordee_par)
  VALUES (e, 'prix_special', 500, 'USD', date_trunc('month', now())::date, (date_trunc('month', now()) + interval '2 months')::date, 'essai', auth.uid());
  PERFORM set_config('session_replication_role', 'origin', true);
  r := private.rch_prix_avance(e, (date_trunc('month', now()) + interval '1 month')::date, 1);
  PERFORM pg_temp.verifier((r ->> 'totalMineur')::bigint = 500, '8 : prix special en individuel : ' || coalesce(r::text, 'rien'));
  -- 8 : ce que la page du choix montre est la mensualite, au centime, pour les trois sortes d'accord et les deux formats
  DECLARE v_m date := private.fac_mois_courant(); v_p public.politiques_commerciales := private.fac_politique_au(private.fac_aujourdhui()); v_b record; v_f text;
  BEGIN
    FOR v_b IN SELECT * FROM (VALUES ('prix_special', NULL::int, 500::bigint), ('prix_special', NULL, 999999), ('prix_special', 333, NULL),
                 ('bourse', 333, NULL), ('acces_offert', 1000, NULL)) x(nature, pour_mille, montant) LOOP
      PERFORM set_config('session_replication_role', 'replica', true);
      UPDATE public.bourses_eleves SET nature = v_b.nature, pour_mille = v_b.pour_mille, montant_mineur = v_b.montant,
        devise = CASE WHEN v_b.montant IS NULL THEN NULL ELSE 'USD' END WHERE profile_id = e;
      FOREACH v_f IN ARRAY ARRAY['individuel', 'groupe'] LOOP
        UPDATE public.groupes SET format = v_f WHERE id = c;
        PERFORM pg_temp.verifier(private.fac_prix_accorde(e, v_m, v_p.devise, private.fac_tarif_profil_au(e, v_p, v_m))
          = (private.fac_mensualite(e, v_m, v_p, NULL, false) ->> 'total')::bigint,
          '8 : prix montre = mensualite : ' || v_b.nature || ' ' || v_f);
      END LOOP;
      UPDATE public.groupes SET format = 'individuel' WHERE id = c;
      PERFORM set_config('session_replication_role', 'origin', true);
    END LOOP;
    PERFORM set_config('session_replication_role', 'replica', true);
    UPDATE public.bourses_eleves SET nature = 'prix_special', pour_mille = NULL, montant_mineur = 500, devise = 'USD' WHERE profile_id = e;
    PERFORM set_config('session_replication_role', 'origin', true);
  END;
  UPDATE public.groupes SET format = 'groupe' WHERE id = c;
  r := private.rch_prix_avance(e, (date_trunc('month', now()) + interval '1 month')::date, 1);
  PERFORM pg_temp.verifier((r ->> 'totalMineur')::bigint = 500, '8 : prix special en classe : ' || coalesce(r::text, 'rien'));
  UPDATE public.groupes SET format = 'individuel' WHERE id = c;
  r := private.rch_prix_avance(e, (date_trunc('month', now()) + interval '1 month')::date, 1);
  PERFORM pg_temp.verifier((r ->> 'totalMineur')::bigint = 500, '8 : prix special de retour en individuel : ' || coalesce(r::text, 'rien'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('5-8', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 9
DO $cas$ DECLARE f uuid; e uuid; g uuid; r jsonb; d1 uuid; d public.demandes_horaires_famille; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  PERFORM pg_temp.demander(e, pg_temp.voeu3());
  d1 := (pg_temp.dem(e)).id;
  r := pg_temp.choisir(e, 'personnalise', gen_random_uuid(), pg_temp.voeu3());
  SELECT x.* INTO d FROM public.demandes_horaires_famille x WHERE x.eleve_id = e AND x.etat = 'envoyee';
  PERFORM pg_temp.verifier(r ->> 'code' = 'demande_envoyee' AND d.format = 'classe' AND d.id <> d1
    AND (SELECT x.etat = 'retiree' FROM public.demandes_horaires_famille x WHERE x.id = d1)
    AND public.formats_cours_foyer() -> 0 ->> 'format' = 'classe', '9 : la classe remplace, aux memes heures : ' || r::text);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM private.rch_options(e)), '9 : la classe se paie avec la demande, comme avant');
  r := pg_temp.demander(e, pg_temp.voeu3());
  PERFORM pg_temp.verifier(r ->> 'code' = 'demande_envoyee' AND (SELECT count(*) = 1 FROM public.demandes_horaires_famille x WHERE x.eleve_id = e AND x.etat = 'envoyee'),
    '9 : et l''inverse : une seule demande vivante');
  -- La direction propose une classe a la place ; la famille accepte : la demande et le choix retenu disent « classe »
  PERFORM pg_temp.admin();
  SELECT x.* INTO d FROM public.demandes_horaires_famille x WHERE x.eleve_id = e AND x.etat = 'envoyee';
  d1 := pg_temp.mk_classe('Proposee', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 5, pg_temp.ens_dispo('female'));
  r := public.contre_proposer(d.id, jsonb_build_object('classe', d1), 'une classe plutot', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, '9 : une classe proposee : ' || r::text);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := public.repondre_contre_proposition(d.id, true, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (SELECT x.format = 'classe' FROM public.demandes_horaires_famille x WHERE x.id = d.id)
    AND (SELECT sp.format_souhaite = 'classe' FROM public.student_profiles sp WHERE sp.profile_id = e), '9 : acceptee, le choix devient « classe » : ' || r::text);
  -- L'application demande d'abord si ce serveur sait recevoir un cours individuel, avant meme un compte
  SET LOCAL ROLE anon;
  PERFORM pg_temp.verifier(public.cours_individuel_ouvert(), 'un visiteur lit que le cours individuel est ouvert');
  RESET ROLE;
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN RESET ROLE; INSERT INTO pg_temp.resultats VALUES ('9', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 10
DO $cas$ DECLARE v uuid := gen_random_uuid(); x text; BEGIN
  PERFORM pg_temp.mk_user(v);
  PERFORM set_config('request.jwt.claim.sub', v::text, true);
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v, 'role', 'authenticated')::text, true);
  PERFORM public.inscrire_titulaire('famille', 'Awa', 'Fixture', 'female', 'Europe/Paris', false,
    '[{"prenom":"Bilal","age":8,"genre":"male","niveau":"debut_lettres","objectif":"apprendre_a_lire","langue":"francais","format":"individuel"},
      {"prenom":"Aya","age":9,"genre":"female","niveau":"debut_lettres","objectif":"apprendre_a_lire","langue":"francais"},
      {"prenom":"Zayd","age":10,"genre":"male","niveau":"debut_lettres","objectif":"apprendre_a_lire","langue":"francais","format":"autre chose"}]'::jsonb);
  SELECT string_agg(a.prenom || '=' || coalesce(a.format_souhaite, 'vide'), ' ' ORDER BY a.rang) INTO x
    FROM public.candidature_apprenants a JOIN public.candidatures c ON c.id = a.candidature_id WHERE c.profile_id = v;
  PERFORM pg_temp.verifier(x = 'Bilal=individuel Aya=vide Zayd=vide', '10 : ' || coalesce(x, 'rien'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('10', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 11
CREATE FUNCTION pg_temp.agir(p_admin uuid) RETURNS void LANGUAGE plpgsql AS $$ BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_admin::text, true);
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', p_admin, 'app_metadata', jsonb_build_object('role', 'admin'))::text, true);
END $$;
CREATE FUNCTION pg_temp.lu_partout(p_eleve uuid) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(public.dossier_eleve(p_eleve) ->> 'choixCours', 'rien') || '/' ||
         coalesce((SELECT l ->> 'choixCours' FROM jsonb_array_elements(public.lister_eleves('tous', NULL, '{}'::jsonb, NULL, NULL, 100) -> 'lignes') l
                    WHERE l ->> 'id' = p_eleve::text), 'rien') $$;
DO $cas$ DECLARE f uuid; e uuid; g uuid; a uuid; v uuid := gen_random_uuid(); x text; BEGIN
  a := pg_temp.admin();
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  -- Personne n'a choisi.
  PERFORM pg_temp.verifier(private.choix_cours(e) = 'aucun', '11 : vide : ' || private.choix_cours(e));
  PERFORM pg_temp.verifier(pg_temp.lu_partout(e) = 'aucun/aucun', '11 : la direction, vide : ' || pg_temp.lu_partout(e));
  PERFORM pg_temp.etre_tuteur(g, f);
  SELECT string_agg((l ->> 'a_choisi') || (l ->> 'format'), ',') INTO x FROM jsonb_array_elements(public.formats_cours_foyer()) l;
  PERFORM pg_temp.verifier(x = 'falseclasse', '11 : la famille, vide : ' || coalesce(x, 'rien'));
  -- Elle choisit la classe : partout « classe ».
  PERFORM public.choisir_format_cours(e, 'classe');
  SELECT string_agg((l ->> 'a_choisi') || (l ->> 'format'), ',') INTO x FROM jsonb_array_elements(public.formats_cours_foyer()) l;
  PERFORM pg_temp.verifier(x = 'trueclasse', '11 : la famille, choisi : ' || coalesce(x, 'rien'));
  PERFORM pg_temp.agir(a);
  PERFORM pg_temp.verifier(pg_temp.lu_partout(e) = 'classe/classe', '11 : la direction, choisi : ' || pg_temp.lu_partout(e));
  -- Arrivees : le choix de chacun, avant toute acceptation.
  PERFORM pg_temp.mk_user(v);
  PERFORM set_config('request.jwt.claim.sub', v::text, true);
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v, 'role', 'authenticated')::text, true);
  PERFORM public.inscrire_titulaire('famille', 'Awa', 'Fixture', 'female', 'Europe/Paris', false,
    '[{"prenom":"Bilal","age":8,"genre":"male","niveau":"debut_lettres","objectif":"apprendre_a_lire","langue":"francais","format":"individuel"},
      {"prenom":"Aya","age":9,"genre":"female","niveau":"debut_lettres","objectif":"apprendre_a_lire","langue":"francais","format":"classe"},
      {"prenom":"Zayd","age":10,"genre":"male","niveau":"debut_lettres","objectif":"apprendre_a_lire","langue":"francais"}]'::jsonb);
  PERFORM pg_temp.agir(a);
  SELECT string_agg((ap ->> 'prenom') || '=' || (ap ->> 'choixCours'), ' ' ORDER BY o) INTO x
    FROM jsonb_array_elements(public.lister_arrivees('toutes', NULL, '{}'::jsonb, NULL, 100) -> 'lignes') l,
         jsonb_array_elements(l -> 'apprenants') WITH ORDINALITY y(ap, o)
   WHERE l ->> 'id' = (SELECT c.id::text FROM public.candidatures c WHERE c.profile_id = v);
  PERFORM pg_temp.verifier(x = 'Bilal=individuel Aya=classe Zayd=aucun', '11 : Arrivees : ' || coalesce(x, 'rien'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN RESET ROLE; INSERT INTO pg_temp.resultats VALUES ('11', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

DO $$ DECLARE v text; BEGIN
  SELECT string_agg(cas || ' : ' || coalesce(detail, ''), E'\n') INTO v FROM pg_temp.resultats WHERE NOT ok;
  IF v IS NOT NULL THEN RAISE EXCEPTION 'CHOIX INDIVIDUEL ROUGE : %', v; END IF;
END $$;
