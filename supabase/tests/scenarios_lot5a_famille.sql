-- LOT 5A (14/12/2026) : scenarios de la migration 20261214500000 (WhatsApp, corrections, etape, contact note).
--  W1. Demander le numero : fiche avant (peutDemander), geste fait, notification whatsapp_demande a la famille sans
--      courriel, phrase « demande par » sur l'objet, une par jour (refus deja_demande_aujourdhui), rejeu de la cle.
--  W2. La famille lit demandeLe sur son accueil (mon_whatsapp).
--  W3. Famille sans demande d'admission : la lecture le dit (raison, aucun bouton), les gestes le refusent.
--  W4. Ajouter le numero : illisible, sans motif, puis fait ; jamais le numero au journal ; compte_corrige ;
--      « ajoute par la direction » ; demander devient numero_deja_connu ; meme numero : deja_fait.
--  W5. Une famille (tuteur) n'a ni la lecture ni les gestes (42501).
--  P1. Photo : le depot n'ouvre que le dossier de l'eleve vise ; cle hors du dossier refusee ; pose, depot ferme,
--      journal, « photo changee par » ; la politique du seau existe et lit photo_direction_dossier.
--  L1. Langue de cours : inconnue refusee, corrigee, deja_fait, « langue corrigee par ».
--  N1. Etape : brouillon refuse (etape_hors_programme) ; premiere decision permise ; eleve_etape_en_cours pose
--      (origine decision) ; meme etape deja_fait ; « etape definie par ».
--  C1. Contact hors application : canal inconnu, date future refuses ; la note porte canal et moment ; lister le rend.
--  W6. (revue du 14/12) Aucun tuteur joignable : le geste est fait, mais rend notifies = 0 (l'ecran ne pretend pas l'envoi).
--  P2. (revue du 14/12) Une cle valide mais sans fichier dans le seau : refus photo_absente, rien n'est pose.
--  N2. (dans N1, revue du 14/12) Sans classe : etapeEnCours rend l'etape posee et son nom ; l'etape du geste porte son nom ;
--  N3. (revue du 14/12) Un eleve sans etape n'a ni l'etape du geste ni d'etape en cours.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Chaque cas est une sous-transaction
-- annulee. Aucun nom reel.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Une famille qui a fait sa demande d'admission : foyer, titulaire, candidature.
CREATE FUNCTION pg_temp.famille_demande(OUT f uuid, OUT t uuid, OUT c uuid) LANGUAGE plpgsql AS $$
BEGIN
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  c := gen_random_uuid();
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.households SET primary_guardian_id = t WHERE id = f;
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, fuseau_iana)
  VALUES (c, 'famille', t, 'female', 'Tuteur Fixture', 'lien_public', 'Europe/Paris');
  PERFORM set_config('session_replication_role', 'origin', true);
END $$;

CREATE FUNCTION pg_temp.erreur(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE;
END $$;

-- ===== W1 : demander le numero
DO $cas$ DECLARE fa record; r jsonb; r2 jsonb; fi jsonb; cle uuid := gen_random_uuid(); n integer; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO fa FROM pg_temp.famille_demande();
  fi := public.whatsapp_fiche_direction(fa.c, NULL);
  PERFORM pg_temp.verifier(fi ->> 'numero' IS NULL AND (fi ->> 'peutDemander')::boolean
    AND (fi ->> 'peutAjouter')::boolean AND fi ->> 'raison' IS NULL AND fi -> 'demande' = 'null'::jsonb,
    'W1 : fiche avant ' || fi::text);
  -- Par le profil d'un eleve du foyer, la meme demande est trouvee.
  PERFORM pg_temp.verifier(public.whatsapp_fiche_direction(NULL, pg_temp.mk_eleve('Enfant', 'female', 'minor',
    'enfant_6_9', 'francais', 'lecture_lente', fa.f)) ->> 'candidature' = fa.c::text, 'W1 : par le profil de l''eleve');
  r := public.demander_whatsapp_famille(fa.c, cle);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait', 'W1 : geste ' || r::text);
  PERFORM pg_temp.verifier((r -> 'donnees' ->> 'notifies')::integer = 1, 'W1 : un tuteur prevenu ' || r::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = fa.t AND evenement = 'whatsapp_demande';
  PERFORM pg_temp.verifier(n = 1, 'W1 : notification a la famille ' || n);
  PERFORM pg_temp.verifier(NOT (SELECT nc.courriel FROM private.notification_courriel nc
    WHERE nc.evenement = 'whatsapp_demande'), 'W1 : aucun courriel');
  fi := public.whatsapp_fiche_direction(fa.c, NULL);
  PERFORM pg_temp.verifier(fi -> 'demande' ->> 'par' = 'Fixture D.' AND fi -> 'demande' ->> 'le' IS NOT NULL
    AND NOT (fi ->> 'peutDemander')::boolean AND (fi ->> 'demandeAujourdhui')::boolean, 'W1 : objet apres ' || fi::text);
  r2 := public.demander_whatsapp_famille(fa.c, cle);
  PERFORM pg_temp.verifier((r2 ->> 'rejoue')::boolean, 'W1 : rejeu ' || r2::text);
  r2 := public.demander_whatsapp_famille(fa.c, gen_random_uuid());
  PERFORM pg_temp.verifier(NOT (r2 ->> 'ok')::boolean AND r2 ->> 'code' = 'deja_demande_aujourdhui', 'W1 : une par jour ' || r2::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = fa.t AND evenement = 'whatsapp_demande';
  PERFORM pg_temp.verifier(n = 1, 'W1 : pas de seconde notification ' || n);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('W1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== W2 : la famille lit la demande
DO $cas$ DECLARE fa record; m jsonb; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO fa FROM pg_temp.famille_demande();
  PERFORM public.demander_whatsapp_famille(fa.c, gen_random_uuid());
  PERFORM pg_temp.etre_tuteur(fa.t, fa.f);
  m := public.mon_whatsapp();
  PERFORM pg_temp.verifier((m ->> 'possible')::boolean AND m ->> 'numero' IS NULL AND m ->> 'demandeLe' IS NOT NULL,
    'W2 : ' || m::text);
  -- La famille donne son numero : la demande ne se lit plus, l'ajout vient de la famille.
  PERFORM public.definir_mon_whatsapp('+33 6 12 34 56 78');
  m := public.mon_whatsapp();
  PERFORM pg_temp.verifier(m ->> 'demandeLe' IS NULL AND m ->> 'numero' = '+33612345678', 'W2 : apres ' || m::text);
  PERFORM pg_temp.admin();
  m := public.whatsapp_fiche_direction(fa.c, NULL);
  PERFORM pg_temp.verifier(m -> 'ajout' ->> 'source' = 'famille' AND m -> 'demande' = 'null'::jsonb, 'W2 : objet ' || m::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('W2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== W3 : sans demande d'admission
DO $cas$ DECLARE f uuid; t uuid; e uuid; fi jsonb; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  e := pg_temp.mk_eleve('Sansdemande', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  fi := public.whatsapp_fiche_direction(NULL, e);
  PERFORM pg_temp.verifier(fi ->> 'raison' = 'sans_demande_admission' AND NOT (fi ->> 'peutDemander')::boolean
    AND NOT (fi ->> 'peutAjouter')::boolean, 'W3 : lecture ' || fi::text);
  r := public.ajouter_whatsapp_famille(gen_random_uuid(), '+33612345678', 'Numero donne au telephone', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'sans_demande_admission', 'W3 : ajout ' || r::text);
  r := public.demander_whatsapp_famille(gen_random_uuid(), gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'sans_demande_admission', 'W3 : demande ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('W3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== W4 : ajouter le numero
DO $cas$ DECLARE fa record; r jsonb; fi jsonb; n integer; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO fa FROM pg_temp.famille_demande();
  r := public.ajouter_whatsapp_famille(fa.c, '06 12', 'Numero donne au telephone', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'numero_illisible', 'W4 : illisible ' || r::text);
  r := public.ajouter_whatsapp_famille(fa.c, '+33612345678', '', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'motif_requis', 'W4 : motif ' || r::text);
  r := public.ajouter_whatsapp_famille(fa.c, '+33 6 12 34 56 78', 'Numero donne au telephone', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait', 'W4 : fait ' || r::text);
  PERFORM pg_temp.verifier((SELECT telephone FROM public.candidature_contacts WHERE candidature_id = fa.c) = '+33612345678',
    'W4 : numero range');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.foyer_id = fa.f
    AND (j.details::text LIKE '%612345678%' OR coalesce(j.motif, '') LIKE '%612345678%')), 'W4 : numero hors du journal');
  SELECT pg_catalog.count(*) INTO n FROM public.notifications
   WHERE destinataire = fa.t AND evenement = 'compte_corrige' AND params ->> 'nature' = 'whatsapp';
  PERFORM pg_temp.verifier(n = 1, 'W4 : compte_corrige ' || n);
  fi := public.whatsapp_fiche_direction(fa.c, NULL);
  PERFORM pg_temp.verifier(fi ->> 'numero' = '+33612345678' AND fi -> 'ajout' ->> 'source' = 'direction'
    AND fi -> 'ajout' ->> 'par' = 'Fixture D.' AND NOT (fi ->> 'peutDemander')::boolean, 'W4 : objet ' || fi::text);
  r := public.demander_whatsapp_famille(fa.c, gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'numero_deja_connu', 'W4 : demander apres ' || r::text);
  r := public.ajouter_whatsapp_famille(fa.c, '+33612345678', 'Meme numero', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'deja_fait', 'W4 : deja_fait ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('W4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== W5 : une famille n'a ni la lecture ni les gestes
DO $cas$ DECLARE fa record; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO fa FROM pg_temp.famille_demande();
  PERFORM pg_temp.etre_tuteur(fa.t, fa.f);
  PERFORM pg_temp.verifier(pg_temp.erreur(pg_catalog.format('SELECT public.whatsapp_fiche_direction(%L::uuid, NULL)', fa.c)) = '42501',
    'W5 : lecture');
  PERFORM pg_temp.verifier(pg_temp.erreur(pg_catalog.format('SELECT public.demander_whatsapp_famille(%L::uuid, gen_random_uuid())', fa.c)) = '42501',
    'W5 : demander');
  PERFORM pg_temp.verifier(pg_temp.erreur(pg_catalog.format(
    'SELECT public.ajouter_whatsapp_famille(%L::uuid, ''+33612345678'', ''motif long'', gen_random_uuid())', fa.c)) = '42501',
    'W5 : ajouter');
  PERFORM pg_temp.verifier(NOT has_function_privilege('anon', 'public.demander_whatsapp_famille(uuid,uuid)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.whatsapp_fiche_direction(uuid,uuid)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.lot5_dernier(text,uuid,text[])', 'EXECUTE'), 'W5 : droits');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('W5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P1 : la photo par la direction
DO $cas$ DECLARE e uuid; autre uuid; r jsonb; fx jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.mk_eleve('Photo', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', NULL, false);
  autre := pg_temp.mk_eleve('Autre', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.verifier(NOT public.photo_direction_dossier(e::text), 'P1 : ferme avant');
  r := public.preparer_photo_eleve_direction(e);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r -> 'donnees' ->> 'seau' = 'avatars', 'P1 : preparer ' || r::text);
  PERFORM pg_temp.verifier(public.photo_direction_dossier(e::text), 'P1 : ouvert pour l''eleve');
  PERFORM pg_temp.verifier(NOT public.photo_direction_dossier(autre::text) AND NOT public.photo_direction_dossier('x'),
    'P1 : ferme pour un autre dossier');
  r := public.poser_photo_eleve_direction(e, autre::text || '/a.jpg', 'Photo envoyee par la famille', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'parametre_invalide', 'P1 : cle hors du dossier ' || r::text);
  r := public.poser_photo_eleve_direction(e, e::text || '/1.jpg', 'x', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'motif_requis', 'P1 : motif ' || r::text);
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO storage.buckets (id, name) VALUES ('avatars', 'avatars') ON CONFLICT (id) DO NOTHING;
  INSERT INTO storage.objects (bucket_id, name) VALUES ('avatars', e::text || '/1.jpg');
  PERFORM set_config('session_replication_role', 'origin', true);
  r := public.poser_photo_eleve_direction(e, e::text || '/1.jpg', 'Photo envoyee par la famille', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait', 'P1 : pose ' || r::text);
  PERFORM pg_temp.verifier((SELECT avatar_storage_key FROM public.student_profiles WHERE profile_id = e) = e::text || '/1.jpg',
    'P1 : cle posee');
  PERFORM pg_temp.verifier(NOT public.photo_direction_dossier(e::text), 'P1 : depot ferme apres la pose');
  fx := public.faits_corrections_eleve(e);
  PERFORM pg_temp.verifier(fx -> 'photo' ->> 'par' = 'Fixture D.' AND fx -> 'langue' = 'null'::jsonb, 'P1 : objet ' || fx::text);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.pg_policies WHERE schemaname = 'storage'
    AND tablename = 'objects' AND policyname = 'avatar_ecriture_direction'
    AND with_check LIKE '%photo_direction_dossier%'), 'P1 : politique du seau');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== L1 : la langue de cours
DO $cas$ DECLARE e uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.mk_eleve('Langue', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  r := public.corriger_langue_cours(e, 'klingon', 'Erreur de saisie', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'parametre_invalide', 'L1 : inconnue ' || r::text);
  r := public.corriger_langue_cours(e, 'english', 'Erreur de saisie', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait'
    AND (SELECT langue_cours FROM public.student_profiles WHERE profile_id = e) = 'english', 'L1 : fait ' || r::text);
  r := public.corriger_langue_cours(e, 'english', 'Encore', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'deja_fait', 'L1 : deja_fait ' || r::text);
  PERFORM pg_temp.verifier(public.faits_corrections_eleve(e) -> 'langue' ->> 'par' = 'Fixture D.', 'L1 : objet');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('L1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== N1 : l'etape, dans le programme publie
DO $cas$ DECLARE ad uuid; e uuid; vp uuid := gen_random_uuid(); vb uuid := gen_random_uuid(); n1 uuid := gen_random_uuid();
  n2 uuid := gen_random_uuid(); nb uuid := gen_random_uuid(); r jsonb; et jsonb; BEGIN
  ad := pg_temp.admin();
  e := pg_temp.mk_eleve('Etape', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.programme_versions (id, statut, numero_version, cree_par, publiee_par, publiee_at) VALUES
    (vp, 'publiee', 901, ad, ad, now()), (vb, 'brouillon', 902, ad, NULL, NULL);
  INSERT INTO public.programme_niveaux (id, version_id, code_technique, nom_humain, cycle, ordre) VALUES
    (n1, vp, 'FIXTURE-1', 'Etape fixture une', 'Fixture', 1),
    (n2, vp, 'FIXTURE-2', 'Etape fixture deux', 'Fixture', 2),
    (nb, vb, 'FIXTURE-1', 'Etape fixture une', 'Fixture', 1);
  PERFORM set_config('session_replication_role', 'origin', true);
  et := public.etapes_programme_publie();
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(et) >= 2
    AND NOT et @> pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('niveau_id', nb)), 'N1 : publie seulement ' || et::text);
  r := public.definir_etape_eleve(e, nb, 'Evaluation d''entree', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'etape_hors_programme', 'N1 : brouillon ' || r::text);
  r := public.definir_etape_eleve(e, n1, 'Evaluation d''entree', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait', 'N1 : premiere decision ' || r::text);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM public.eleve_etape_en_cours f WHERE f.student_id = e AND f.niveau_id = n1
    AND f.origine = 'decision'), 'N1 : etape posee');
  r := public.definir_etape_eleve(e, n1, 'Encore', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'deja_fait', 'N1 : deja_fait ' || r::text);
  r := public.definir_etape_eleve(e, n2, 'Correction apres seance', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND EXISTS (SELECT 1 FROM public.eleve_etape_en_cours f
    WHERE f.student_id = e AND f.niveau_id = n2), 'N1 : correction ' || r::text);
  PERFORM pg_temp.verifier(public.faits_corrections_eleve(e) -> 'etape' ->> 'par' = 'Fixture D.', 'N1 : objet');
  -- N2 : l'eleve n'a pas de classe ; le dossier lit quand meme l'etape posee, et le geste porte son nom.
  PERFORM pg_temp.verifier(public.faits_corrections_eleve(e) -> 'etape' ->> 'nom' = 'Etape fixture deux',
    'N2 : nom de l''etape du geste ' || (public.faits_corrections_eleve(e))::text);
  PERFORM pg_temp.verifier(public.faits_corrections_eleve(e) -> 'etapeEnCours' ->> 'nom' = 'Etape fixture deux'
    AND public.faits_corrections_eleve(e) -> 'etapeEnCours' ->> 'origine' = 'decision', 'N2 : etape en cours sans classe');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.groupe_membres gm WHERE gm.student_id = e), 'N2 : sans classe');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('N1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C1 : un contact hors de l'application
DO $cas$ DECLARE e uuid; r jsonb; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.mk_eleve('Contact', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  r := public.noter_contact_eleve(e, 'pigeon', 'Appel de la mere', NULL, gen_random_uuid()::text);
  PERFORM pg_temp.verifier(r ->> 'code' = 'parametre_invalide', 'C1 : canal ' || r::text);
  r := public.noter_contact_eleve(e, 'appel', 'Appel de la mere', now() + interval '2 days', gen_random_uuid()::text);
  PERFORM pg_temp.verifier(r ->> 'code' = 'parametre_invalide' AND r -> 'params' ->> 'champ' = 'quand', 'C1 : futur ' || r::text);
  r := public.noter_contact_eleve(e, 'appel', 'Appel de la mere : reprise lundi', now() - interval '1 hour',
    gen_random_uuid()::text);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'C1 : fait ' || r::text);
  l := public.lister_notes_eleve(e, NULL, 20) -> 'donnees' -> 'notes' -> 0;
  PERFORM pg_temp.verifier(l -> 'contact' ->> 'canal' = 'appel' AND l -> 'contact' ->> 'le' IS NOT NULL
    AND l -> 'auteur' ->> 'nom' = 'Fixture Direction', 'C1 : liste ' || l::text);
  PERFORM public.ajouter_note_eleve(e, 'Note ordinaire', gen_random_uuid()::text);
  l := public.lister_notes_eleve(e, NULL, 20) -> 'donnees' -> 'notes' -> 0;
  PERFORM pg_temp.verifier(l -> 'contact' = 'null'::jsonb, 'C1 : note ordinaire ' || l::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== W6 : aucun tuteur joignable
DO $cas$ DECLARE fa record; r jsonb; n integer; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO fa FROM pg_temp.famille_demande();
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET account_status = 'pending_kyc' WHERE id = fa.t;
  PERFORM set_config('session_replication_role', 'origin', true);
  r := public.demander_whatsapp_famille(fa.c, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'notifies')::integer = 0, 'W6 : notifies 0 ' || r::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = fa.t AND evenement = 'whatsapp_demande';
  PERFORM pg_temp.verifier(n = 0, 'W6 : aucune notification ' || n);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('W6', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P2 : une cle sans fichier dans le seau
DO $cas$ DECLARE e uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.mk_eleve('Photo', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', NULL, false);
  r := public.preparer_photo_eleve_direction(e);
  r := public.poser_photo_eleve_direction(e, e::text || '/absente.jpg', 'Photo envoyee par la famille', gen_random_uuid());
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'photo_absente', 'P2 : refus ' || r::text);
  PERFORM pg_temp.verifier((SELECT avatar_storage_key FROM public.student_profiles WHERE profile_id = e) IS NULL, 'P2 : rien pose');
  PERFORM pg_temp.verifier(public.faits_corrections_eleve(e) -> 'photo' = 'null'::jsonb, 'P2 : aucun fait');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== N3 : un eleve sans etape
DO $cas$ DECLARE e uuid; fx jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.mk_eleve('Sans', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  fx := public.faits_corrections_eleve(e);
  PERFORM pg_temp.verifier(fx -> 'etape' = 'null'::jsonb AND fx -> 'etapeEnCours' = 'null'::jsonb, 'N3 : rien ' || fx::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('N3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Verdict
SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
DO $verdict$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) OR (SELECT pg_catalog.count(*) FROM pg_temp.resultats) <> 12 THEN
    RAISE EXCEPTION 'LOT5A ROUGE : des cas echouent';
  END IF;
END $verdict$;
