-- GE V1-S-ANTIFUITE : masquage des contacts dans les messages enseignant ou collaborateur vers famille ou eleve,
-- exemptions (super administrateur, Praxis, famille, fils de candidature), signalement, archive, lecture tracee sur
-- litige, faux positifs. A rejouer apres stub_auth, toutes les migrations dont le socle 20261210115000 et
-- 20261210160000. Donnees inventees, tout est annule a la fin.
-- Non prouve ici : la concurrence de deux decisions simultanees (une seule session) ; elle repose sur
-- SELECT ... FOR UPDATE de private.af_signalements.
BEGIN;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text;
BEGIN
  v_jwt := pg_catalog.json_build_object('app_metadata', pg_catalog.json_build_object('role', p_role))::text;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('test.uid', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.ok(p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN RAISE NOTICE 'OK %', p_label; END $$;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF;
  PERFORM pg_temp.ok(p_label);
END $$;
CREATE FUNCTION pg_temp.refus(p_sql text, p_code text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION 'ROUGE : % (aucun refus)', p_label USING ERRCODE = 'P0001';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE <> p_code THEN RAISE EXCEPTION 'ROUGE : % (code % au lieu de % : %)', p_label, SQLSTATE, p_code, SQLERRM; END IF;
  END;
  PERFORM pg_temp.ok(p_label);
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.ok(text), pg_temp.vrai(boolean, text),
  pg_temp.refus(text, text, text) TO authenticated, agent_ro;

-- ------------------------------------------------------------
-- Fixtures (donnees inventees)
-- ------------------------------------------------------------
INSERT INTO auth.users(id, email) VALUES
 ('af000000-0000-4000-8000-0000000000a1','af-admin@test.invalid'),
 ('af000000-0000-4000-8000-0000000000a2','af-assoc@test.invalid'),
 ('af000000-0000-4000-8000-0000000000a3','af-admin2@test.invalid'),
 ('af000000-0000-4000-8000-0000000000b1','af-ens@test.invalid'),
 ('af000000-0000-4000-8000-0000000000d1','af-tut@test.invalid'),
 ('af000000-0000-4000-8000-0000000000e1','af-elv@test.invalid'),
 ('af000000-0000-4000-8000-0000000000e3','af-adulte@test.invalid');
INSERT INTO public.households(id, timezone) VALUES
 ('af000000-0000-4000-8000-0000000000f1','Europe/Paris'),
 ('af000000-0000-4000-8000-0000000000f3','Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 ('af000000-0000-4000-8000-0000000000a1','AF-ADM-0001','admin',NULL,'Direction','Af','active','female'),
 ('af000000-0000-4000-8000-0000000000a2','AF-ASS-0001','associe',NULL,'Associe','Af','active','male'),
 ('af000000-0000-4000-8000-0000000000a3','AF-ADM-0002','admin',NULL,'Seconde','Af','active','female'),
 ('af000000-0000-4000-8000-0000000000b1','AF-ENS-0001','teacher',NULL,'Maryam','Exemple','provisional_active','female'),
 ('af000000-0000-4000-8000-0000000000d1','AF-TUT-0001','guardian','af000000-0000-4000-8000-0000000000f1','Amina','Foyer1','active','female'),
 ('af000000-0000-4000-8000-0000000000e1','AF-ELV-0001','student','af000000-0000-4000-8000-0000000000f1','Yasmine','Foyer1','active','female'),
 ('af000000-0000-4000-8000-0000000000e3','AF-ELV-0003','student','af000000-0000-4000-8000-0000000000f3','Hamza','Adulte','active','male');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode) VALUES
 ('af000000-0000-4000-8000-0000000000e1','minor','standard'),
 ('af000000-0000-4000-8000-0000000000e3','autonomous','standard');
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 ('af000000-0000-4000-8000-0000000000c1','af000000-0000-4000-8000-0000000000b1','enfant',5,'An-Nour Test',1,9,'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id) VALUES
 ('af000000-0000-4000-8000-0000000000c1','af000000-0000-4000-8000-0000000000e1'),
 ('af000000-0000-4000-8000-0000000000c1','af000000-0000-4000-8000-0000000000e3');
-- l'associe n'a aucune capacite par defaut sur les messages ; la seconde direction est un second admin
-- fil de candidature (jamais filtre) : enseignant face a l'equipe
INSERT INTO public.com_fils(id, type_objet, objet_id, partie_a_nature, partie_a_id, partie_b_nature, partie_b_id) VALUES
 ('af000000-0000-4000-8000-00000000cc01','candidature','af000000-0000-4000-8000-00000000cc02','profil','af000000-0000-4000-8000-0000000000b1','equipe',NULL);

-- ------------------------------------------------------------
-- 1. Detection : faux positifs (rien ne doit etre masque), puis positifs
-- ------------------------------------------------------------
CREATE FUNCTION pg_temp.neg(p text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF private.af_detecter(p) <> '[]'::jsonb THEN
    RAISE EXCEPTION 'ROUGE : faux positif sur « % » : %', p, private.af_detecter(p);
  END IF;
  PERFORM pg_temp.ok('aucun masquage : ' || p);
END $$;
CREATE FUNCTION pg_temp.pos(p text, p_type text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v jsonb := private.af_detecter(p);
BEGIN
  IF jsonb_array_length(v) = 0 OR (p_type <> '*' AND NOT EXISTS (
       SELECT 1 FROM jsonb_array_elements(v) e WHERE e ->> 'type' = p_type)) THEN
    RAISE EXCEPTION 'ROUGE : % non masque (« % » -> %)', p_label, p, v;
  END IF;
  PERFORM pg_temp.ok('masque : ' || p_label);
END $$;

SELECT pg_temp.neg('Salam, la séance est à 18h30.');
SELECT pg_temp.neg('Rendez-vous à 18:30 ou 18 h 30, ou 18h.');
SELECT pg_temp.neg('Le 28/11/2026, puis le 2026-11-28, ou le 28.11.2026, ou le 28 11 2026.');
SELECT pg_temp.neg('Séance du 28/11 au 05/12.');
SELECT pg_temp.neg('Sourate 2, verset 255, page 604.');
SELECT pg_temp.neg('Apprendre 2:255 puis 36:1 et 112:1-4.');
SELECT pg_temp.neg('Le tarif est de 55 $ ou 65 $ par mois, soit 1 250,50 € par an, ou 12 500 000 $ (blague).');
SELECT pg_temp.neg('Votre matricule est RA-26-4817.');
SELECT pg_temp.neg('Référence de la demande : CAND-01482.');
SELECT pg_temp.neg('Rendez-vous sur Zoom demain, ou sur WhatsApp, ou Telegram.');
SELECT pg_temp.neg('On se retrouve sur Zoom à 18h30, et le signal est faible.');
SELECT pg_temp.neg('Bonjour.Me voilà, je commence.');
SELECT pg_temp.neg('السلام عليكم، الدرس الساعة ١٨:٣٠ وسورة البقرة الآية ٢:٢٥٥ صفحة ٦٠٤.');
SELECT pg_temp.neg('Mon fils a 9 ans, il est en classe depuis 3 mois, 4 séances par semaine.');
SELECT pg_temp.neg('Bravo, 15 sur 20 au dernier contrôle, soit 75 %.');
SELECT pg_temp.neg('Il doit réviser les pages 12, 13 et 14 puis les versets 255, 256 et 257.');
SELECT pg_temp.neg('Écrivez-moi dans l''application, merci.');

SELECT pg_temp.pos('Appelez-moi au 06 12 34 56 78 svp', 'telephone', 'telephone français avec espaces');
SELECT pg_temp.pos('Mon numéro : +33 6 12 34 56 78', 'telephone', 'telephone international');
SELECT pg_temp.pos('0033612345678', 'telephone', 'telephone 00 sans separateur');
SELECT pg_temp.pos('06.12.34.56.78', 'telephone', 'telephone avec points');
SELECT pg_temp.pos('(0612) 345-678', 'telephone', 'telephone avec parentheses et tirets');
SELECT pg_temp.pos('الرقم ٠٦١٢٣٤٥٦٧٨ شكرا', 'telephone', 'telephone en chiffres arabes');
SELECT pg_temp.pos('۰۶۱۲۳۴۵۶۷۸', 'telephone', 'telephone en chiffres persans');
SELECT pg_temp.pos('0 6 1 2 3 4 5 6 7 8', 'telephone', 'chiffres un par un');
SELECT pg_temp.pos('zero six un deux trois quatre cinq six sept huit', 'telephone', 'chiffres en toutes lettres');
SELECT pg_temp.pos('prof.ali@gmail.com', 'courriel', 'courriel');
SELECT pg_temp.pos('ali arobase gmail point com', 'courriel', 'courriel deguise (arobase, point com)');
SELECT pg_temp.pos('ali (at) gmail dot com', 'courriel', 'courriel deguise (at, dot)');
SELECT pg_temp.pos('Voir https://wa.me/33612345678', 'lien', 'lien https');
SELECT pg_temp.pos('Allez sur www.exemple.org/cours', 'lien', 'lien www');
SELECT pg_temp.pos('mon-site.com', 'lien', 'domaine nu .com');
SELECT pg_temp.pos('t.me/ali_prof', 'lien', 'lien t.me');
SELECT pg_temp.pos('Ajoutez @ali_prof92', 'pseudo', 'pseudo @identifiant');
SELECT pg_temp.pos('Mon whatsapp c''est ali.prof92', 'pseudo', 'messagerie suivie d''un identifiant');
SELECT pg_temp.pos('Telegram: 123 4567', 'pseudo', 'messagerie suivie d''un numero court');
SELECT pg_temp.pos('instagram ali_prof', 'pseudo', 'messagerie suivie d''un identifiant avec tiret bas');
SELECT pg_temp.pos('واتساب 0612345678', '*', 'messagerie arabe et numero');

-- Relecture du 29/11/2026 : faux positifs (chaque ligne doit rester intacte) et vrais positifs a garder
SELECT pg_temp.neg($q$Année scolaire 2026-2027$q$);
SELECT pg_temp.neg($q$٢٠٢٦-٢٠٢٧$q$);
SELECT pg_temp.neg($q$1447-1448 هـ$q$);
SELECT pg_temp.neg($q$Pages 100 101 102$q$);
SELECT pg_temp.neg($q$Versets 255 256 257 258$q$);
SELECT pg_temp.neg($q$versets 1 2 3 4 5 6 7 8$q$);
SELECT pg_temp.neg($q$v. 100 101 102$q$);
SELECT pg_temp.neg($q$Notes : 18 17 19 20$q$);
SELECT pg_temp.neg($q$facture 2026-0117$q$);
SELECT pg_temp.neg($q$Séance n°12345678$q$);
SELECT pg_temp.neg($q$Numéro de classe 20261101$q$);
SELECT pg_temp.neg($q$Année 2026-2027-2028$q$);
SELECT pg_temp.neg($q$I was at school. Me and my son have a question$q$);
SELECT pg_temp.neg($q$See you at home. Ma fille arrive$q$);
SELECT pg_temp.neg($q$We stopped at verse. Co-teaching starts$q$);
SELECT pg_temp.neg($q$Bonjour madame.me voici$q$);
SELECT pg_temp.neg($q$ok.me too$q$);
SELECT pg_temp.neg($q$Merci.co$q$);
SELECT pg_temp.neg($q$Al-Baqara.me dire$q$);
SELECT pg_temp.neg($q$Sur WhatsApp, M.Dupont$q$);
SELECT pg_temp.neg($q$Zoom demain pour la leçon_2$q$);
SELECT pg_temp.neg($q$imo la lesson_3 est facile$q$);
SELECT pg_temp.neg($q$snap of the page: v.10$q$);
SELECT pg_temp.neg($q$Je signal un souci v.10$q$);
SELECT pg_temp.neg($q$@Yassine a bien récité$q$);
SELECT pg_temp.neg($q$@Yassine. Il a bien récité$q$);
SELECT pg_temp.neg($q$un, deux, trois, quatre, cinq, six, sept, huit$q$);
SELECT pg_temp.neg($q$واحد اثنان ثلاثة أربعة خمسة ستة سبعة ثمانية$q$);
SELECT pg_temp.neg($q$Il y a 8 élèves, 12 présents et 5 absents, soit 25 au total$q$);
SELECT pg_temp.pos($q$06 12 34 56 78$q$, 'telephone', 'correction : 06 12 34 56 78');
SELECT pg_temp.pos($q$+33 6 12 34 56 78$q$, 'telephone', 'correction : +33 6 12 34 56 78');
SELECT pg_temp.pos($q$0612345678$q$, 'telephone', 'correction : 0612345678');
SELECT pg_temp.pos($q$00212 6 12 34 56 78$q$, 'telephone', 'correction : 00212 6 12 34 56 78');
SELECT pg_temp.pos($q$+966 5x xxx xxxx$q$, 'telephone', 'correction : +966 5x xxx xxxx');
SELECT pg_temp.pos($q$06/12/34/56/78$q$, 'telephone', 'correction : 06/12/34/56/78');
SELECT pg_temp.pos($q$06,12,34,56,78$q$, 'telephone', 'correction : 06,12,34,56,78');
SELECT pg_temp.pos($q$6 12 34 56 78$q$, 'telephone', 'correction : 6 12 34 56 78');
SELECT pg_temp.pos($q$612345678$q$, 'telephone', 'correction : 612345678');
SELECT pg_temp.pos($q$nom at gmail dot com$q$, 'courriel', 'correction : nom at gmail dot com');
SELECT pg_temp.pos($q$nom (at) gmail point com$q$, 'courriel', 'correction : nom (at) gmail point com');
SELECT pg_temp.pos($q$nom @ gmail . com$q$, 'courriel', 'correction : nom @ gmail . com');
SELECT pg_temp.pos($q$nom at gmail . com$q$, 'courriel', 'correction : nom at gmail . com');
SELECT pg_temp.pos($q$wa.me/33612345678$q$, 'lien', 'correction : wa.me/33612345678');
SELECT pg_temp.pos($q$t.me/profcoran$q$, 'lien', 'correction : t.me/profcoran');
SELECT pg_temp.pos($q$mon telegram : prof_coran12$q$, 'pseudo', 'correction : mon telegram : prof_coran12');
SELECT pg_temp.pos($q$monsite.fr$q$, 'lien', 'correction : monsite.fr');
SELECT pg_temp.pos($q$https://exemple.org/x$q$, 'lien', 'correction : https://exemple.org/x');
SELECT pg_temp.pos($q$Mon instagram @yassine_k$q$, 'pseudo', 'correction : Mon instagram @yassine_k');
SELECT pg_temp.pos($q$Sur WhatsApp : yassine.k92$q$, 'pseudo', 'correction : Sur WhatsApp : yassine.k92');

-- Au-dela de 200 occurrences d'un motif : la suite est masquee quand meme (jamais une fuite)
DO $t$
DECLARE v_t text := repeat('contact 0612345678. ', 250) || 'fin sans numero'; v jsonb;
BEGIN
  v := private.af_detecter(v_t);
  PERFORM pg_temp.vrai(jsonb_array_length(v) >= 200 AND (v -> (jsonb_array_length(v) - 1) ->> 'debut')::int
      + (v -> (jsonb_array_length(v) - 1) ->> 'longueur')::int - 1 = length(v_t),
    'plus de 200 occurrences : la suite du texte est masquee d''un bloc');
  PERFORM pg_temp.vrai(private.af_masquer(v_t, v) NOT LIKE '%0612345678%', 'plus de 200 occurrences : aucun numero ne reste');
END $t$;

DO $t$
DECLARE v jsonb; v_t text := 'Salam 06 12 34 56 78, à 18h30 le 28/11/2026, sourate 2:255.';
BEGIN
  v := private.af_detecter(v_t);
  PERFORM pg_temp.vrai(jsonb_array_length(v) = 1 AND private.af_masquer(v_t, v) =
    'Salam ⟦contact masqué⟧, à 18h30 le 28/11/2026, sourate 2:255.',
    'seul le numero est remplace, le reste du message est intact');
  v_t := 'Écris-moi : ali@gmail.com ou 06 12 34 56 78 ou @ali_92';
  PERFORM pg_temp.vrai((SELECT count(*) FROM jsonb_array_elements(private.af_detecter(v_t))) = 3,
    'trois passages distincts, trois masques');
  -- positions : debut en signes depuis 1
  PERFORM pg_temp.vrai(private.af_detecter('ab 0612345678 cd') = '[{"type":"telephone","debut":4,"longueur":10}]'::jsonb,
    'debut et longueur du masque');
END $t$;

-- ------------------------------------------------------------
-- 2. Exemptions et droits (en tant que proprietaire)
-- ------------------------------------------------------------
DO $t$
DECLARE f regprocedure;
BEGIN
  PERFORM pg_temp.vrai(NOT private.af_filtre_requis('af000000-0000-4000-8000-0000000000a1','admin',
      'af000000-0000-4000-8000-00000000cc01'), 'le fil de candidature n''est jamais filtre');
  PERFORM pg_temp.vrai(NOT private.af_filtre_requis('9ae15000-0000-4000-8000-000000000001','accountant',
      'af000000-0000-4000-8000-00000000cc01'), 'Praxis (compte officiel) n''est pas filtre');
  FOREACH f IN ARRAY ARRAY[
    'public.lister_signalements_contact(text,text,integer)'::regprocedure,
    'public.lire_signalement_contact(uuid,text)'::regprocedure,
    'public.traiter_signalement_contact(uuid,text,text,uuid)'::regprocedure,
    'public.lire_fil_litige(uuid,text,text,integer)'::regprocedure,
    'public.echanges_enseignant_famille(uuid)'::regprocedure] LOOP
    PERFORM pg_temp.vrai(has_function_privilege('authenticated', f, 'EXECUTE')
      AND NOT has_function_privilege('anon', f, 'EXECUTE')
      AND NOT has_function_privilege('service_role', f, 'EXECUTE')
      AND NOT has_function_privilege('agent_ro', f, 'EXECUTE'), 'droits d''execution de ' || f::text);
  END LOOP;
  PERFORM pg_temp.vrai(NOT has_table_privilege('authenticated', 'private.com_messages_originaux', 'SELECT')
    AND NOT has_table_privilege('authenticated', 'private.af_signalements', 'SELECT')
    AND NOT has_table_privilege('service_role', 'private.com_messages_originaux', 'SELECT'),
    'l''archive des originaux et les signalements ne sont lisibles par aucun role de l''API');
END $t$;

-- ------------------------------------------------------------
-- 3. Envoi : le tuteur ouvre le fil, l'enseignante ecrit
-- ------------------------------------------------------------
SELECT pg_temp.qui('af000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $t$
DECLARE v_fil jsonb; v jsonb;
BEGIN
  v_fil := public.com_ouvrir_conversation('classe','af000000-0000-4000-8000-0000000000c1','af000000-0000-4000-8000-0000000000b1');
  PERFORM set_config('test.f1', v_fil ->> 'id', true);
  v := public.com_envoyer_message((v_fil ->> 'id')::uuid, 'Voici mon numéro : 06 12 34 56 78, appelez-moi. @famille_92',
                                  'af000000-0000-4000-8000-000000000001');
  PERFORM pg_temp.vrai((v ->> 'masque')::boolean, 'sens famille vers enseignant : le message du tuteur est filtre aussi (masque = true)');
END $t$;
RESET ROLE;
DO $t$
BEGIN
  PERFORM pg_temp.vrai((SELECT texte FROM public.com_messages WHERE fil_id = current_setting('test.f1')::uuid)
      = 'Voici mon numéro : ⟦contact masqué⟧, appelez-moi. ⟦contact masqué⟧'
    AND (SELECT count(*) FROM private.af_signalements) = 1
    AND (SELECT o.texte_original FROM private.com_messages_originaux o JOIN public.com_messages m ON m.id = o.message_id
          WHERE m.fil_id = current_setting('test.f1')::uuid) LIKE '%06 12 34 56 78%',
    'message de la famille masque dans le fil, original archive, un signalement');
  PERFORM pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement = 'contact_masque'
      AND destinataire = 'af000000-0000-4000-8000-0000000000d1' AND destination = '/tuteur') = 1,
    'le tuteur est prevenu une fois, vers /tuteur');
END $t$;

SELECT pg_temp.qui('af000000-0000-4000-8000-0000000000b1','teacher');
SET LOCAL ROLE authenticated;
DO $t$
DECLARE v jsonb; v_b jsonb; v_fil uuid := current_setting('test.f1')::uuid;
BEGIN
  v := public.com_envoyer_message(v_fil, 'Salam, séance à 18h30 le 28/11/2026, sourate 2:255, page 604, 55 $, RA-26-4817.',
                                  'af000000-0000-4000-8000-000000000002');
  PERFORM pg_temp.vrai(NOT (v ? 'masque'), 'un message normal n''est pas altere et n''a pas de champ masque');
  v := public.com_envoyer_message(v_fil, 'Appelez-moi au 06 12 34 56 78 ou écrivez à ali@gmail.com, merci',
                                  'af000000-0000-4000-8000-000000000003');
  PERFORM pg_temp.vrai((v ->> 'masque')::boolean, 'la reponse de com_envoyer_message gagne masque = true');
  v_b := public.com_envoyer_message(v_fil, 'Appelez-moi au 06 12 34 56 78 ou écrivez à ali@gmail.com, merci',
                                    'af000000-0000-4000-8000-000000000003');
  PERFORM pg_temp.vrai((v_b ->> 'masque')::boolean AND v_b ->> 'id' = v ->> 'id',
    'rejeu de la meme cle : meme message, masque toujours vrai');
  v := public.com_envoyer_message(v_fil, 'Mon whatsapp c''est ali.prof92 ou le +33 6 99 88 77 66',
                                  'af000000-0000-4000-8000-000000000004');
  PERFORM pg_temp.vrai((v ->> 'masque')::boolean, 'second message masque');
END $t$;
RESET ROLE;
DO $t$
DECLARE v_fil uuid := current_setting('test.f1')::uuid; v_texte text;
BEGIN
  SELECT texte INTO v_texte FROM public.com_messages WHERE cle_idempotence = 'af000000-0000-4000-8000-000000000003';
  PERFORM pg_temp.vrai(v_texte = 'Appelez-moi au ⟦contact masqué⟧ ou écrivez à ⟦contact masqué⟧, merci',
    'le texte enregistre est le texte masque, jamais l''original : ' || v_texte);
  PERFORM pg_temp.vrai((SELECT texte FROM public.com_messages WHERE cle_idempotence = 'af000000-0000-4000-8000-000000000002')
    = 'Salam, séance à 18h30 le 28/11/2026, sourate 2:255, page 604, 55 $, RA-26-4817.',
    'le message normal est enregistre mot pour mot');
  PERFORM pg_temp.vrai((SELECT o.texte_original FROM private.com_messages_originaux o JOIN public.com_messages m ON m.id = o.message_id
      WHERE m.cle_idempotence = 'af000000-0000-4000-8000-000000000003')
    = 'Appelez-moi au 06 12 34 56 78 ou écrivez à ali@gmail.com, merci', 'l''original est dans l''archive privee');
  PERFORM pg_temp.vrai((SELECT count(*) FROM private.af_signalements) = 3, 'un signalement par message masque (le rejeu n''en ajoute pas)');
  -- relu apres coup : 5000 signes de numeros ne sont jamais tronques (signe court)
  v_texte := private.af_filtrer('af000000-0000-4000-8000-0000000000b1', 'teacher', v_fil,
               repeat('a 06123456 ', 190) || repeat('b', 2900)) ->> 'texte';
  PERFORM pg_temp.vrai(length(v_texte) <= 5000 AND v_texte NOT LIKE '%0612%' AND v_texte LIKE 'a ⟦…⟧ a ⟦…⟧%'
      AND v_texte NOT LIKE '%contact masqué%' AND v_texte LIKE '%' || repeat('b', 2900),
    'un texte qui depasserait 5000 signes une fois masque prend le signe court, sans troncature');
  v_texte := private.af_filtrer('af000000-0000-4000-8000-0000000000b1', 'teacher', v_fil, repeat('a', 4980) || ' 0612345678') ->> 'texte';
  PERFORM pg_temp.vrai(length(v_texte) = 4980 + 1 + 16 AND v_texte LIKE '%⟦contact masqué⟧', 'texte long qui tient encore : signe long, rien de tronque');
  PERFORM pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement = 'contact_masque'
      AND destinataire = 'af000000-0000-4000-8000-0000000000b1') = 1,
    'l''expediteur est prevenu une seule fois malgre deux messages masques');
  PERFORM pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement = 'fuite_signalee') = 4
    AND (SELECT count(DISTINCT params ->> 'source_id') FROM public.notifications WHERE evenement = 'fuite_signalee') = 2,
    'les responsables (2 admins) sont prevenus une seule fois par expediteur (tuteur, enseignante) et par fil en 24 h');
  PERFORM pg_temp.vrai((SELECT count(*) FROM private.ge_journal WHERE geste = 'af_masquer' AND code = 'contact_masque') = 3,
    'chaque masquage est journalise');
END $t$;

-- Le super administrateur n'est pas filtre ; l'associe est filtre (porte interne, comme les gestes de la direction)
SELECT pg_temp.qui('af000000-0000-4000-8000-0000000000a1','admin');
SET LOCAL ROLE authenticated;
DO $t$
DECLARE v jsonb; v_f jsonb;
BEGIN
  v_f := public.com_fil_pour_objet('dossier','af000000-0000-4000-8000-0000000000d1');
  PERFORM set_config('test.fd', v_f ->> 'id', true);
  v := public.com_envoyer_message((v_f ->> 'id')::uuid, 'Appelez le 06 12 34 56 78 ou ali@gmail.com', 'af000000-0000-4000-8000-000000000005');
  PERFORM pg_temp.vrai(NOT (v ? 'masque'), 'le super administrateur : pas de champ masque (porte humaine)');
END $t$;
RESET ROLE;
DO $t$ BEGIN
  PERFORM pg_temp.vrai((SELECT texte FROM public.com_messages WHERE cle_idempotence = 'af000000-0000-4000-8000-000000000005')
    = 'Appelez le 06 12 34 56 78 ou ali@gmail.com', 'le super administrateur n''est pas filtre : texte enregistre intact');
END $t$;
DO $t$
DECLARE v_fil uuid; v jsonb;
BEGIN
  -- le super administrateur est partie « equipe » du fil de la Classe : on le prouve sur le fil equipe de la famille
  PERFORM pg_temp.vrai(NOT private.af_filtre_requis('af000000-0000-4000-8000-0000000000a1','admin', current_setting('test.f1')::uuid),
    'le role admin n''est pas filtre');
  PERFORM pg_temp.vrai(private.af_filtre_requis('af000000-0000-4000-8000-0000000000a2','associe', current_setting('test.f1')::uuid),
    'un associe qui ecrit a une famille est filtre');
  PERFORM pg_temp.vrai(private.af_filtre_requis('af000000-0000-4000-8000-0000000000b1','teacher', current_setting('test.f1')::uuid),
    'un enseignant qui ecrit a une famille est filtre');
  PERFORM pg_temp.vrai(private.af_filtre_requis('af000000-0000-4000-8000-0000000000d1','guardian', current_setting('test.f1')::uuid),
    'un tuteur qui ecrit a l''enseignant est filtre');
  PERFORM pg_temp.vrai(private.af_filtre_requis('af000000-0000-4000-8000-0000000000e1','student', current_setting('test.f1')::uuid),
    'un eleve qui ecrit a l''enseignant est filtre');
  PERFORM pg_temp.vrai(NOT private.af_filtre_requis('af000000-0000-4000-8000-0000000000d1','guardian', current_setting('test.fd')::uuid),
    'un tuteur qui ecrit a la direction (fil dossier) n''est pas filtre');
  PERFORM pg_temp.vrai(NOT private.af_filtre_requis('af000000-0000-4000-8000-0000000000d1','admin', current_setting('test.f1')::uuid),
    'le role admin n''est jamais filtre, quel que soit le fil');
  v := private.com_envoyer_message_interne('af000000-0000-4000-8000-0000000000d1','guardian', 'af000000-0000-4000-8000-0000000000f1',
        current_setting('test.fd')::uuid, 'Mon numéro : 07 11 22 33 44', 'af000000-0000-4000-8000-00000000000a', false);
  PERFORM pg_temp.vrai(NOT (v ? 'masque') AND (SELECT texte FROM public.com_messages WHERE cle_idempotence = 'af000000-0000-4000-8000-00000000000a')
    = 'Mon numéro : 07 11 22 33 44', 'la famille ecrit son numero a la direction : message intact');
  v := private.com_envoyer_message_interne('af000000-0000-4000-8000-0000000000a2','associe', NULL, current_setting('test.f1')::uuid,
        'Mon numéro : 07 11 22 33 44', 'af000000-0000-4000-8000-000000000006', false);
  PERFORM pg_temp.vrai((v ->> 'masque')::boolean AND (SELECT texte FROM public.com_messages WHERE cle_idempotence = 'af000000-0000-4000-8000-000000000006')
    = 'Mon numéro : ⟦contact masqué⟧', 'message d''un associe vers une famille masque');
  v := private.com_envoyer_message_interne('af000000-0000-4000-8000-0000000000a1','admin', NULL, current_setting('test.f1')::uuid,
        'Mon numéro : 07 11 22 33 44', 'af000000-0000-4000-8000-000000000007', false);
  PERFORM pg_temp.vrai(NOT (v ? 'masque') AND (SELECT texte FROM public.com_messages WHERE cle_idempotence = 'af000000-0000-4000-8000-000000000007')
    = 'Mon numéro : 07 11 22 33 44', 'message du super administrateur jamais filtre');
  v := private.com_envoyer_message_interne('af000000-0000-4000-8000-0000000000b1','teacher', NULL, 'af000000-0000-4000-8000-00000000cc01',
        'Mon numéro : 07 11 22 33 44', 'af000000-0000-4000-8000-000000000008', false);
  PERFORM pg_temp.vrai(NOT (v ? 'masque'), 'fil de candidature jamais filtre');
END $t$;

-- ------------------------------------------------------------
-- 4. Panne du filtre : le message part tel quel, l'echec est journalise
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.af_detecter(p_texte text) RETURNS jsonb LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $$
BEGIN RAISE EXCEPTION 'panne simulee'; END $$;
DO $t$
DECLARE v jsonb;
BEGIN
  v := private.com_envoyer_message_interne('af000000-0000-4000-8000-0000000000b1','teacher', NULL, current_setting('test.f1')::uuid,
        'Voici 06 12 34 56 78', 'af000000-0000-4000-8000-000000000009', false);
  PERFORM pg_temp.vrai(v ->> 'id' IS NOT NULL AND NOT (v ? 'masque') AND (SELECT texte FROM public.com_messages
      WHERE cle_idempotence = 'af000000-0000-4000-8000-000000000009') = 'Voici 06 12 34 56 78',
    'si le filtre echoue, le message part tel quel (la messagerie ne tombe jamais)');
  PERFORM pg_temp.vrai((SELECT count(*) FROM private.ge_journal WHERE code = 'filtre_en_echec' AND issue = 'refuse') = 1,
    'l''echec du filtre est journalise');
END $t$;

-- ------------------------------------------------------------
-- 5. Lectures et gestes de la direction (ordre du filtre retabli : on annule la panne en rejouant la fonction reelle
--    n'est pas necessaire, les lectures ne l'appellent pas)
-- ------------------------------------------------------------
SELECT pg_temp.qui('af000000-0000-4000-8000-0000000000a2','associe');
SET LOCAL ROLE authenticated;
SELECT pg_temp.refus($$SELECT public.lister_signalements_contact()$$, '42501', 'associe sans capacite : liste refusee');
RESET ROLE;
-- l'associe recoit la capacite messages.signalements_contact (ligne active)
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle) VALUES
  ('af000000-0000-4000-8000-0000000000a2', 'messages.signalements_contact', 'accordee', 'af000000-0000-4000-8000-0000000000a1', 'test', 'af000000-0000-4000-8000-000000000f01'),
  ('af000000-0000-4000-8000-0000000000a2', 'messages.lire_litige', 'accordee', 'af000000-0000-4000-8000-0000000000a1', 'test', 'af000000-0000-4000-8000-000000000f01');
SELECT pg_temp.qui('af000000-0000-4000-8000-0000000000a2','associe');
SET LOCAL ROLE authenticated;
DO $t$
DECLARE v jsonb;
BEGIN
  v := public.lister_signalements_contact();
  PERFORM pg_temp.vrai((v ->> 'total')::int = 4 AND jsonb_array_length(v -> 'lignes') = 4
    AND NOT (v::text LIKE '%06 12%') AND NOT (v::text LIKE '%gmail%'),
    'associe avec capacite : 4 signalements ouverts (1 tuteur, 2 enseignante, 1 associe), aucun texte dans la liste');
  v := public.lister_signalements_contact('ouverts', NULL, 1);
  PERFORM pg_temp.vrai(jsonb_array_length(v -> 'lignes') = 1 AND v ->> 'suivant' IS NOT NULL, 'pagination : une ligne et un curseur');
  v := public.lister_signalements_contact('ouverts', v ->> 'suivant', 1);
  PERFORM pg_temp.vrai(jsonb_array_length(v -> 'lignes') = 1 AND v ->> 'suivant' IS NOT NULL, 'pagination : seconde page');
  v := public.lister_signalements_contact('ouverts', v ->> 'suivant', 1);
  PERFORM pg_temp.vrai(jsonb_array_length(v -> 'lignes') = 1 AND v ->> 'suivant' IS NOT NULL, 'pagination : troisieme page');
  v := public.lister_signalements_contact('ouverts', v ->> 'suivant', 1);
  PERFORM pg_temp.vrai(jsonb_array_length(v -> 'lignes') = 1 AND v ->> 'suivant' IS NULL, 'pagination : derniere page, fin');
  PERFORM pg_temp.refus($$SELECT public.lister_signalements_contact('nimporte')$$, '22023', 'vue inconnue refusee');
  PERFORM pg_temp.refus($$SELECT public.lister_signalements_contact('ouverts', 'abc!')$$, '22023', 'curseur illisible refuse');
  PERFORM pg_temp.refus($$SELECT public.lire_fil_litige(current_setting('test.f1')::uuid, 'litige')$$, '42501',
    'lire_fil_litige reste reserve au super administrateur (capacite non delegable)');
END $t$;
RESET ROLE;

SELECT pg_temp.qui('af000000-0000-4000-8000-0000000000a1','admin');
SET LOCAL ROLE authenticated;
DO $t$
DECLARE v jsonb; v_id uuid; v_fil uuid := current_setting('test.f1')::uuid; v_n integer; v_a integer;
BEGIN
  v := public.lister_signalements_contact();
  v_id := (v -> 'lignes' -> 0 ->> 'id')::uuid;
  PERFORM set_config('test.sig', v_id::text, true);
  v := public.lire_signalement_contact(v_id, 'x');
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'motif_requis', 'lire un signalement sans motif : refuse');
  EXECUTE 'RESET ROLE';
  SELECT count(*) INTO v_n FROM private.ge_journal WHERE geste = 'lire_signalement_contact' AND issue = 'fait';
  EXECUTE 'SET LOCAL ROLE authenticated';
  PERFORM pg_temp.vrai(v_n = 0, 'le refus n''est pas une lecture');
  v := public.lire_signalement_contact(v_id, 'Litige sur un échange de coordonnées');
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v -> 'donnees' ->> 'texteOriginal' = 'Mon numéro : 07 11 22 33 44'
    AND v -> 'donnees' ->> 'texteEnregistre' LIKE '%⟦contact masqué⟧%', 'lecture du signalement : original et texte enregistre');
  EXECUTE 'RESET ROLE';
  SELECT count(*) INTO v_n FROM private.ge_journal WHERE geste = 'lire_signalement_contact' AND issue = 'fait' AND motif IS NOT NULL;
  SELECT count(*) INTO v_a FROM public.audit_logs WHERE action = 'signalement_contact_lu';
  EXECUTE 'SET LOCAL ROLE authenticated';
  PERFORM pg_temp.vrai(v_n = 1 AND v_a >= 1, 'la lecture d''un signalement est tracee (journal des gestes et audit)');

  v := public.lire_fil_litige(v_fil, 'ab');
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'motif_requis', 'lire un fil sur litige sans motif : refuse');
  v := public.lire_fil_litige(v_fil, 'Litige : coordonnées échangées', NULL, 2);
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND jsonb_array_length(v -> 'donnees' -> 'lignes') = 2
    AND v -> 'donnees' ->> 'suivant' IS NOT NULL, 'lecture d''un fil sur litige, paginee');
  v := public.lire_fil_litige(v_fil, 'Litige : coordonnées échangées', NULL, 100);
  PERFORM pg_temp.vrai((SELECT count(*) FROM jsonb_array_elements(v -> 'donnees' -> 'lignes') e
       WHERE (e ->> 'masque')::boolean) = 4,
    'le fil rend l''original des messages masques');
  EXECUTE 'RESET ROLE';
  SELECT count(*) INTO v_n FROM private.ge_journal WHERE geste = 'lire_fil_litige' AND issue = 'fait';
  SELECT count(*) INTO v_a FROM public.audit_logs WHERE action = 'fil_lu_sur_litige';
  EXECUTE 'SET LOCAL ROLE authenticated';
  PERFORM pg_temp.vrai(v_n = 2 AND v_a >= 2, 'chaque lecture d''un fil sur litige est tracee (2 appels, 2 lignes)');
  v := public.lire_fil_litige('af000000-0000-4000-8000-00000000cc01', 'Litige : fil de candidature');
  PERFORM pg_temp.vrai(v ->> 'code' = 'introuvable', 'un fil de candidature n''est pas un fil enseignant-famille');

  v := public.echanges_enseignant_famille('af000000-0000-4000-8000-0000000000f1');
  PERFORM pg_temp.vrai(jsonb_array_length(v) = 1 AND (v -> 0 ->> 'nombre')::int >= 4
    AND v -> 0 -> 'enseignant' ->> 'prenom' = 'Maryam' AND NOT (v::text LIKE '%Appelez%') AND NOT (v::text LIKE '%Salam%'),
    'echanges enseignant-famille : enseignant, nombre, date, jamais le texte');
  PERFORM pg_temp.vrai(public.echanges_enseignant_famille('af000000-0000-4000-8000-0000000000f3') = '[]'::jsonb,
    'echanges : un autre foyer est vide');

  -- traiter
  v := public.traiter_signalement_contact(v_id, 'rappel_fait', 'Rappel envoyé à l''enseignante', 'af000000-0000-4000-8000-0000000000e1');
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'fait', 'traiter : fait');
  v := public.traiter_signalement_contact(v_id, 'rappel_fait', 'Rappel envoyé à l''enseignante', 'af000000-0000-4000-8000-0000000000e1');
  PERFORM pg_temp.vrai((v ->> 'rejoue')::boolean, 'traiter : meme cle, reponse rejouee');
  v := public.traiter_signalement_contact(v_id, 'rappel_fait', NULL, 'af000000-0000-4000-8000-0000000000e2');
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'deja_fait', 'traiter : meme decision, nouvelle cle : deja_fait');
  v := public.traiter_signalement_contact(v_id, 'sans_suite', NULL, 'af000000-0000-4000-8000-0000000000e3');
  PERFORM pg_temp.vrai(v ->> 'code' = 'deja_decide' AND v -> 'params' ? 'par', 'traiter : une autre decision voit « deja_decide » et qui a decide');
  v := public.traiter_signalement_contact(v_id, 'nimporte', NULL, 'af000000-0000-4000-8000-0000000000e4');
  PERFORM pg_temp.vrai(v ->> 'code' = 'parametre_invalide', 'traiter : decision inconnue refusee');
  v := public.traiter_signalement_contact(gen_random_uuid(), 'sans_suite', NULL, 'af000000-0000-4000-8000-0000000000e5');
  PERFORM pg_temp.vrai(v ->> 'code' = 'introuvable', 'traiter : signalement inconnu');
  PERFORM pg_temp.refus($$SELECT public.traiter_signalement_contact(current_setting('test.sig')::uuid, 'sans_suite', NULL, NULL)$$, '22023',
    'traiter : cle nulle refusee');
  v := public.lister_signalements_contact('ouverts');
  PERFORM pg_temp.vrai((v ->> 'total')::int = 3, 'apres traitement : trois signalements restent ouverts');
  v := public.lister_signalements_contact('traites');
  PERFORM pg_temp.vrai((v ->> 'total')::int = 1 AND v -> 'lignes' -> 0 ->> 'decision' = 'rappel_fait', 'vue traites');
END $t$;
RESET ROLE;

-- les roles qui n'ont aucune capacite n'entrent pas (enseignant, tuteur)
SELECT pg_temp.qui('af000000-0000-4000-8000-0000000000b1','teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.refus($$SELECT public.lister_signalements_contact()$$, '42501', 'enseignant : liste des signalements refusee');
SELECT pg_temp.refus($$SELECT public.lire_signalement_contact(current_setting('test.sig')::uuid, 'pour voir')$$, '42501', 'enseignant : lecture refusee');
SELECT pg_temp.refus($$SELECT public.lire_fil_litige(current_setting('test.f1')::uuid, 'pour voir')$$, '42501', 'enseignant : fil sur litige refuse');
RESET ROLE;
SELECT pg_temp.qui('af000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.refus($$SELECT public.lister_signalements_contact()$$, '42501', 'tuteur : liste des signalements refusee');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT pg_temp.refus($$SELECT public.lister_signalements_contact()$$, '42501', 'anonyme : refuse');
RESET ROLE;

ROLLBACK;
