-- ESPAGNOL-PORTUGAIS (directeur, 02/01/2027 : « Je veux aussi que l'app soit
-- traduite dans ces 2 langues comme le site public. On a deja des users en
-- espagnol »).
--
-- L'application parle desormais aussi espagnol (es) et portugais (pt). Le
-- serveur tenait encore la liste « francais, anglais, arabe » a ces endroits :
--   * public.inscrire_candidat : refusait la demande (« langue » invalide). Un
--     candidat dont l'application est en espagnol n'aurait pas pu s'inscrire :
--     cette migration s'installe donc AVANT la mise en ligne de l'application ;
--   * private.inscrire_titulaire_avant_whatsapp et
--     private.convertir_compte_en_candidat_enseignant : notaient une autre langue ;
--   * public.inscription_etape_noter : ne notait pas la langue ;
--   * public.emettre_carte_membre, emettre_certificat_inscription, emettre_recu :
--     refusaient ces deux langues ;
--   * private.offre_publiee_prevenir_familles : ecrivait l'avis en francais ;
--   * les modeles WhatsApp de la direction : trois langues seulement.
--
-- Les contrats et les engagements ne sont pas touches : un texte qui se signe
-- n'existe qu'en francais, en anglais et en arabe.
--
-- Chaque fonction est changee par ancre : le nombre exact d'ancres est verifie
-- avant, le reste de la definition est identique a l'octet pres apres, et le
-- proprietaire, SECURITY DEFINER, search_path et les droits ne bougent pas
-- (CREATE OR REPLACE les garde, le postflight le prouve).
--
-- Rejouable : deja appliquee, elle ne fait rien. Pas de BEGIN ni de COMMIT.
-- MOT D'EFFACEMENT : trois contraintes CHECK retirees puis reposees plus larges
-- (DROP CONSTRAINT), aucune donnee effacee.

-- 1. Les colonnes.
ALTER TABLE public.candidatures DROP CONSTRAINT IF EXISTS candidatures_langue_check;
ALTER TABLE public.candidatures
  ADD CONSTRAINT candidatures_langue_check CHECK (langue IN ('fr', 'ar', 'en', 'es', 'pt'));
COMMENT ON COLUMN public.candidatures.langue IS
  'CAND-L3 : langue de l interface choisie a l inscription (fr, ar, en, es ou pt ; es et pt depuis le 02/01/2027), '
  'pour les courriels de la file (L5) ; jamais deduite.';

ALTER TABLE public.inscription_evenements DROP CONSTRAINT IF EXISTS inscription_evenements_langue_check;
ALTER TABLE public.inscription_evenements
  ADD CONSTRAINT inscription_evenements_langue_check
  CHECK (langue IS NULL OR langue IN ('fr', 'en', 'ar', 'es', 'pt'));

ALTER TABLE private.whatsapp_modeles DROP CONSTRAINT IF EXISTS whatsapp_modeles_langue_check;
ALTER TABLE private.whatsapp_modeles
  ADD CONSTRAINT whatsapp_modeles_langue_check CHECK (langue IN ('fr', 'en', 'ar', 'es', 'pt'));

-- 2. Les fonctions, par ancre.
DO $migration$
DECLARE
  r record;
  f regprocedure;
  v_avant record;
  v_def text;
  v_apres text;
  v_n integer;
  v_com text;
BEGIN
  FOR r IN
    SELECT * FROM (VALUES
      ('public.inscrire_candidat(text,text,text,public.gender,text,text,text)',
       $a$p_langue NOT IN ('fr', 'ar', 'en')$a$,
       $a$p_langue NOT IN ('fr', 'ar', 'en', 'es', 'pt')$a$, 1),
      ('private.inscrire_titulaire_avant_whatsapp(text,text,text,public.gender,text,boolean,jsonb,text,text)',
       $a$v_langue_interface IN ('fr', 'ar', 'en')$a$,
       $a$v_langue_interface IN ('fr', 'ar', 'en', 'es', 'pt')$a$, 1),
      ('private.convertir_compte_en_candidat_enseignant(uuid,text)',
       $a$v_p.langue_communication IN ('fr', 'ar', 'en')$a$,
       $a$v_p.langue_communication IN ('fr', 'ar', 'en', 'es', 'pt')$a$, 1),
      ('public.inscription_etape_noter(text,uuid,boolean,text)',
       $a$p_langue IN ('fr', 'en', 'ar')$a$,
       $a$p_langue IN ('fr', 'en', 'ar', 'es', 'pt')$a$, 1),
      ('public.emettre_carte_membre(uuid,text,text,boolean,boolean)',
       $a$p_langue NOT IN ('fr', 'en', 'ar')$a$,
       $a$p_langue NOT IN ('fr', 'en', 'ar', 'es', 'pt')$a$, 1),
      ('public.emettre_certificat_inscription(uuid,text)',
       $a$p_langue NOT IN ('fr', 'en', 'ar')$a$,
       $a$p_langue NOT IN ('fr', 'en', 'ar', 'es', 'pt')$a$, 1),
      ('public.emettre_recu(bigint,text)',
       $a$p_langue NOT IN ('fr', 'en', 'ar')$a$,
       $a$p_langue NOT IN ('fr', 'en', 'ar', 'es', 'pt')$a$, 1),
      ('public.modifier_whatsapp_modele(text,text,text,uuid)',
       $a$p_langue NOT IN ('fr', 'en', 'ar')$a$,
       $a$p_langue NOT IN ('fr', 'en', 'ar', 'es', 'pt')$a$, 1),
      -- L'avis d'un horaire qui s'ouvre.
      ('private.offre_publiee_prevenir_familles()',
       $a$CASE pr.langue_communication WHEN 'en' THEN 'en' WHEN 'ar' THEN 'ar' ELSE 'fr' END$a$,
       $a$CASE WHEN pr.langue_communication IN ('en', 'ar', 'es', 'pt') THEN pr.langue_communication ELSE 'fr' END$a$, 1),
      ('private.offre_publiee_prevenir_familles()',
       $a$        WHEN 'ar' THEN 'فُتح موعد جديد'$a$,
       $a$        WHEN 'ar' THEN 'فُتح موعد جديد'
        WHEN 'es' THEN 'Se ha abierto un horario'
        WHEN 'pt' THEN 'Abriu um horário'$a$, 1),
      ('private.offre_publiee_prevenir_familles()',
       $a$        WHEN 'ar' THEN 'أصبح متاحًا موعد يناسب طلبك. اختره في التطبيق.'$a$,
       $a$        WHEN 'ar' THEN 'أصبح متاحًا موعد يناسب طلبك. اختره في التطبيق.'
        WHEN 'es' THEN 'Ya hay un horario que corresponde a su solicitud. Elíjalo en la aplicación.'
        WHEN 'pt' THEN 'Já há um horário que corresponde ao seu pedido. Escolha-o na aplicação.'$a$, 1),
      -- Les modeles WhatsApp.
      ('public.whatsapp_modeles_eleve(uuid,text)',
       $a$ IN ('fr', 'en', 'ar') THEN$a$,
       $a$ IN ('fr', 'en', 'ar', 'es', 'pt') THEN$a$, 3),
      ('public.whatsapp_modeles_eleve(uuid,text)',
       $a$WHEN 'ar' THEN 'الصورة'$a$,
       $a$WHEN 'ar' THEN 'الصورة' WHEN 'es' THEN 'la foto' WHEN 'pt' THEN 'a fotografia'$a$, 1),
      ('public.whatsapp_modeles_eleve(uuid,text)',
       $a$WHEN 'ar' THEN 'إكمال استمارة التسجيل'$a$,
       $a$WHEN 'ar' THEN 'إكمال استمارة التسجيل'
                            WHEN 'es' THEN 'terminar la ficha de inscripción' WHEN 'pt' THEN 'terminar a ficha de inscrição'$a$, 1),
      ('private.wm_jour(integer,text)',
       $a$    ELSE ARRAY['lundi',$a$,
       $a$    WHEN 'es' THEN ARRAY['lunes','martes','miércoles','jueves','viernes','sábado','domingo']
    WHEN 'pt' THEN ARRAY['segunda-feira','terça-feira','quarta-feira','quinta-feira','sexta-feira','sábado','domingo']
    ELSE ARRAY['lundi',$a$, 1),
      ('private.wm_mois(integer,text)',
       $a$    ELSE ARRAY['janvier',$a$,
       $a$    WHEN 'es' THEN ARRAY['enero','febrero','marzo','abril','mayo','junio','julio','agosto','septiembre','octubre',
                         'noviembre','diciembre']
    WHEN 'pt' THEN ARRAY['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro',
                         'novembro','dezembro']
    ELSE ARRAY['janvier',$a$, 1),
      ('private.wm_liste(text[],text)',
       $a$WHEN 'en' THEN ' and ' ELSE$a$,
       $a$WHEN 'en' THEN ' and ' WHEN 'es' THEN ' y ' WHEN 'pt' THEN ' e ' ELSE$a$, 1)
    ) AS x(fonction, ancre, neuf, fois)
  LOOP
    f := r.fonction::regprocedure;
    SELECT p.prosecdef, p.proowner, p.proconfig, p.proacl INTO v_avant
      FROM pg_catalog.pg_proc p WHERE p.oid = f;
    v_def := pg_catalog.pg_get_functiondef(f);

    -- Rejeu : deja changee, rien a faire.
    CONTINUE WHEN pg_catalog.strpos(v_def, r.neuf) > 0;

    -- Preflight : l'ancre, le nombre de fois attendu.
    v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, r.ancre, '')))
           / pg_catalog.length(r.ancre);
    IF v_n <> r.fois THEN
      RAISE EXCEPTION '% : ancre trouvee % fois (attendu %) : %', r.fonction, v_n, r.fois, r.ancre;
    END IF;

    EXECUTE pg_catalog.replace(v_def, r.ancre, r.neuf);

    -- L'empreinte F86 du commentaire suit la definition.
    v_com := pg_catalog.obj_description(f, 'pg_proc');
    IF v_com LIKE '%md5_functiondef=%' THEN
      v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
        'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(f)));
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', f, v_com);
    END IF;

    -- Postflight.
    v_apres := pg_catalog.pg_get_functiondef(f);
    IF pg_catalog.replace(v_apres, r.neuf, r.ancre) <> v_def THEN
      RAISE EXCEPTION '% : la definition differe ailleurs que par la langue', r.fonction;
    END IF;
    IF NOT EXISTS (
         SELECT 1 FROM pg_catalog.pg_proc p
          WHERE p.oid = f
            AND p.prosecdef = v_avant.prosecdef
            AND p.proowner = v_avant.proowner
            AND p.proconfig IS NOT DISTINCT FROM v_avant.proconfig
            AND p.proacl IS NOT DISTINCT FROM v_avant.proacl) THEN
      RAISE EXCEPTION '% : proprietaire, SECURITY DEFINER, search_path ou droits modifies', r.fonction;
    END IF;
  END LOOP;
END
$migration$;

-- 3. « lunes 5 de enero », « 5 de janeiro (segunda-feira) » : en portugais la
-- phrase dit « no dia {date} », que le jour de la semaine ne peut pas ouvrir.
CREATE OR REPLACE FUNCTION private.wm_date(p_jour date, p_langue text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE p_langue
    WHEN 'es' THEN private.wm_jour(pg_catalog.date_part('isodow', p_jour)::integer, p_langue) || ' '
         || pg_catalog.date_part('day', p_jour)::integer::text || ' de '
         || private.wm_mois(pg_catalog.date_part('month', p_jour)::integer, p_langue)
    WHEN 'pt' THEN pg_catalog.date_part('day', p_jour)::integer::text || ' de '
         || private.wm_mois(pg_catalog.date_part('month', p_jour)::integer, p_langue) || ' ('
         || private.wm_jour(pg_catalog.date_part('isodow', p_jour)::integer, p_langue) || ')'
    ELSE private.wm_jour(pg_catalog.date_part('isodow', p_jour)::integer, p_langue) || ' '
         || pg_catalog.date_part('day', p_jour)::integer::text || ' '
         || private.wm_mois(pg_catalog.date_part('month', p_jour)::integer, p_langue) END;
$function$;

-- 4. Les modeles WhatsApp, ecrits en espagnol et en portugais du Portugal. Un
-- modele deja corrige par la direction n'est jamais remplace.
INSERT INTO private.whatsapp_modeles (code, langue, texte)
SELECT v.code, v.langue,
       CASE WHEN v.titre THEN 'Assalamu alaykum {titre} {prenomTuteur},' ELSE 'Assalamu alaykum {prenomTuteur},' END
       || E'\n' || v.corps || E'\n#RA_STAFF\nRewayah Academy'
  FROM (VALUES
    ('bienvenue', 'es', false, 'Le damos la bienvenida a Rewayah Academy. [La cuenta de {prenom} ya está lista / Su cuenta ya está lista]. Lo que queda por hacer está en su página de inicio, en la aplicación.'),
    ('bienvenue', 'pt', false, 'Damos-lhe as boas-vindas à Rewayah Academy. [A conta de {prenom} já está pronta / A sua conta já está pronta]. O que falta fazer está na sua página inicial, na aplicação.'),
    ('manque_dossier', 'es', false, E'[Al expediente de {prenom} / A su expediente] todavía le falta: {manque}. Se hace en pocos minutos en la aplicación, desde su página de inicio.\nGracias.'),
    ('manque_dossier', 'pt', false, E'[Ao processo de {prenom} / Ao seu processo] ainda falta: {manque}. Faz-se em poucos minutos na aplicação, a partir da sua página inicial.\nObrigado.'),
    ('classe_attribuee', 'es', false, '[{prenom} ya tiene plaza / Ya tiene plaza] en la clase {classe}: cada {jour} a las {heure} ({heureMecque} en La Meca). El día de la clase, el botón «Entrar» está en su página de inicio, en la aplicación.'),
    ('classe_attribuee', 'pt', false, '[{prenom} já tem lugar / Já tem lugar] na turma {classe}: cada {jour} às {heure} ({heureMecque} em Meca). No dia da aula, o botão «Entrar» está na sua página inicial, na aplicação.'),
    ('premier_cours', 'es', false, '[La primera clase de {prenom} / Su primera clase] en {classe} es el {date} a las {heure} ({heureMecque} en La Meca). El botón «Entrar» aparece en su página de inicio, en la aplicación. Gracias por ser puntual.'),
    ('premier_cours', 'pt', false, '[A primeira aula de {prenom} / A sua primeira aula] na turma {classe} é no dia {date}, às {heure} ({heureMecque} em Meca). O botão «Entrar» aparece na sua página inicial, na aplicação. Obrigado pela pontualidade.'),
    ('absence', 'es', false, '[{prenom} no asistió / No asistió usted] a la sesión de {classe} del {date}. Cada sesión cuenta para avanzar. Si algo le impide venir, díganoslo aquí.'),
    ('absence', 'pt', false, '[{prenom} não assistiu / Não assistiu] à sessão de {classe} do dia {date}. Cada sessão conta para avançar. Se alguma coisa impede a presença, diga-nos aqui.'),
    ('paiement_attendu', 'es', false, E'Todavía no hemos recibido el pago de {mois} [de {prenom} / ]. Se hace en la aplicación, en «Pagos». Sin el pago, el acceso a las clases se suspende el {date}.\nGracias.'),
    ('paiement_attendu', 'pt', false, E'Ainda não recebemos o pagamento de {mois} [de {prenom} / ]. Faz-se na aplicação, em «Pagamentos». Sem o pagamento, o acesso às aulas é suspenso no dia {date}.\nObrigado.'),
    ('paiement_suspendu', 'es', false, '[El acceso de {prenom} a las clases / Su acceso a las clases] está suspendido: no hemos recibido el pago de {mois}. En cuanto lo haga en la aplicación, en «Pagos», el acceso vuelve de inmediato.'),
    ('paiement_suspendu', 'pt', false, '[O acesso de {prenom} às aulas / O seu acesso às aulas] está suspenso: não recebemos o pagamento de {mois}. Assim que o fizer na aplicação, em «Pagamentos», o acesso volta de imediato.'),
    ('seance_reportee', 'es', false, 'La sesión de {classe} del {date} queda aplazada. La nueva fecha estará en la aplicación en cuanto se fije.'),
    ('seance_reportee', 'pt', false, 'A sessão de {classe} do dia {date} foi adiada. A nova data estará na aplicação assim que for marcada.'),
    ('changement_horaire', 'es', false, 'A partir del {date}, [la clase de {prenom} / su clase] en {classe} será cada {jour} a las {heure} ({heureMecque} en La Meca). El horario actualizado está en la aplicación.'),
    ('changement_horaire', 'pt', false, 'A partir do dia {date}, [a aula de {prenom} / a sua aula] na turma {classe} passa a ser cada {jour} às {heure} ({heureMecque} em Meca). O horário atualizado está na aplicação.'),
    ('lien_groupe', 'es', false, E'Este es el enlace del grupo de WhatsApp «{nomGroupe}» de Rewayah Academy: {lien}\nEn este grupo, cada miembro ve el número de los demás.'),
    ('lien_groupe', 'pt', false, E'Esta é a ligação do grupo de WhatsApp «{nomGroupe}» da Rewayah Academy: {lien}\nNeste grupo, cada membro vê o número dos outros.'),
    ('en_attente', 'es', false, 'Todavía no hay plaza [para {prenom} / para usted] en el horario solicitado. Los horarios abiertos están en la aplicación: puede elegir otro.'),
    ('en_attente', 'pt', false, 'Ainda não há lugar [para {prenom} / para si] no horário pedido. Os horários abertos estão na aplicação: pode escolher outro.'),
    ('confirmer_numero', 'es', false, 'Este es el número de WhatsApp que tenemos [para la familia de {prenom} / para usted]. ¿Puede confirmarnos que es el correcto respondiendo aquí?'),
    ('confirmer_numero', 'pt', false, 'Este é o número de WhatsApp que temos [para a família de {prenom} / para si]. Pode confirmar que está certo, respondendo aqui?'),
    ('candidature_manque', 'es', true, 'A su candidatura todavía le falta: {manque}. Puede añadirlo en la aplicación, en «Su candidatura».'),
    ('candidature_manque', 'pt', true, 'À sua candidatura ainda falta: {manque}. Pode acrescentá-lo na aplicação, em «A sua candidatura».'),
    ('faisons_connaissance', 'es', true, 'Su candidatura avanza: nos gustaría conocerle. El siguiente paso está en la aplicación, en «Conozcámonos».'),
    ('faisons_connaissance', 'pt', true, 'A sua candidatura avança: gostaríamos de nos conhecer. O passo seguinte está na aplicação, em «Vamos conhecer-nos».'),
    ('bienvenue_equipe', 'es', true, 'Le damos la bienvenida al equipo de Rewayah Academy. Solo le queda configurar su espacio, en la aplicación.'),
    ('bienvenue_equipe', 'pt', true, 'Damos-lhe as boas-vindas à equipa da Rewayah Academy. Só falta configurar o seu espaço, na aplicação.'),
    ('point_fin_seance', 'es', true, E'El balance de la sesión de {classe} del {date} todavía no está completo. Se completa en la aplicación.\nGracias.'),
    ('point_fin_seance', 'pt', true, E'O balanço da sessão de {classe} do dia {date} ainda não está preenchido. Preenche-se na aplicação.\nObrigado.'),
    ('coordonnees_versement', 'es', true, 'Todavía faltan sus datos de cobro. Sin ellos no podemos enviarle su paga. Se escriben en la aplicación, en «Mis datos de cobro».'),
    ('coordonnees_versement', 'pt', true, 'Ainda faltam os seus dados de recebimento. Sem eles não podemos enviar-lhe o pagamento. Escrevem-se na aplicação, em «Os meus dados de recebimento».'),
    ('libre', 'es', false, '(su mensaje)'),
    ('libre', 'pt', false, '(a sua mensagem)')
  ) AS v(code, langue, titre, corps)
  JOIN private.whatsapp_modeles_catalogue c ON c.code = v.code
ON CONFLICT (code, langue) DO NOTHING;

DO $postflight$
BEGIN
  IF EXISTS (SELECT 1 FROM private.whatsapp_modeles_catalogue c
              CROSS JOIN (VALUES ('es'), ('pt')) l(langue)
              LEFT JOIN private.whatsapp_modeles m ON m.code = c.code AND m.langue = l.langue
              WHERE m.code IS NULL) THEN
    RAISE EXCEPTION 'un modele WhatsApp n''a pas son texte espagnol ou portugais';
  END IF;
  IF private.wm_date(DATE '2027-01-04', 'es') <> 'lunes 4 de enero'
     OR private.wm_date(DATE '2027-01-04', 'pt') <> '4 de janeiro (segunda-feira)'
     OR private.wm_date(DATE '2027-01-04', 'fr') <> 'lundi 4 janvier' THEN
    RAISE EXCEPTION 'wm_date : une date est mal ecrite';
  END IF;
END
$postflight$;
