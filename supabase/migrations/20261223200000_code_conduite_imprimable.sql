-- Le code de conduite de l'enseignant s'imprime (directeur, 22/12/2026 : « les contrats doivent être imprimables »).
--
-- 593 enseignants ont accepté le code de conduite, version 2026-10-19. Son texte ne vivait que dans l'application : la
-- base gardait l'accord et sa version, pas les mots, et aucun exemplaire ne pouvait se créer. Le texte est recopié ici,
-- mot pour mot. Vérifié dans l'historique : il n'a pas changé depuis le 19/10/2026, avant la première acceptation
-- (24/10/2026) ; l'anglais est arrivé le 20/11/2026.
--
-- Une table à part, et non `contract_texts` : les gardes de signature et d'activation lisent celle-ci. Rien ne change
-- pour elles, ni pour les accords déjà donnés. Aucun mot d'effacement.
-- Restent sans texte gardé : les conditions de paie, les conditions du tuteur, l'information sur l'enregistrement.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.documents_personne(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.emettre_engagement(uuid,text,text,text)') IS NULL
     OR pg_catalog.to_regclass('private.engagements_textes') IS NOT NULL THEN
    RAISE EXCEPTION 'code de conduite : les documents attestes manquent ou le texte est deja la, rien n''est installe';
  END IF;
END
$preflight$;

CREATE TABLE private.engagements_textes (
  contract_kind text NOT NULL,
  version       text NOT NULL,
  locale        text NOT NULL CHECK (locale IN ('fr', 'en', 'ar')),
  body          text NOT NULL CHECK (length(body) > 0),
  PRIMARY KEY (contract_kind, version, locale)
);
ALTER TABLE private.engagements_textes ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.engagements_textes FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON TABLE private.engagements_textes IS
  'Le texte exact d''engagements acceptés dans l''application et absents de contract_texts. Lu pour imprimer un exemplaire.';

INSERT INTO private.engagements_textes (contract_kind, version, locale, body) VALUES
  ('teacher_conduct_code', '2026-10-19', 'fr', $texte$Ces règles protègent les élèves, et elles vous protègent. Lisez-les, puis acceptez.

1. Vos cours se tiennent dans la salle de l'académie. Un cours peut être enregistré en audio, et une personne chargée du contrôle peut le suivre en direct sans vous prévenir du moment. Un parent peut aussi assister au cours pendant un temps limité, pour voir comment se passe la séance : vous en êtes averti. Vous acceptez ces mesures : elles protègent les enfants et elles vous protègent.

2. Vous voyez le prénom de vos élèves. Leur nom complet n'est pas affiché, pour garder l'écran court. Vous ne voyez jamais les coordonnées d'une famille : ni courriel, ni téléphone.

3. Ce que vous savez d'un enfant reste à l'académie, pour protéger ses données personnelles. Vous ne le rendez pas public et vous ne le montrez pas aux autres familles.

4. Vous ne contactez jamais un élève ou sa famille en privé, hors de l'application.

5. Devant la caméra, votre tenue est correcte et le fond derrière vous est neutre et calme.

6. Vous êtes à l'heure. Vous ouvrez la salle avant le début du cours.

7. Vous êtes aussi des prédicateurs : soyez exemplaires dans vos paroles et vos gestes, et patients avec chaque élève.

8. Si la sécurité d'un enfant vous inquiète, signalez-le tout de suite avec « Signaler un besoin », catégorie « Sécurité d'un enfant ». La direction le lit en priorité.

9. Si vous refusez ces règles, l'académie ne peut pas vous confier d'élèves, car elles protègent les enfants.$texte$),
  ('teacher_conduct_code', '2026-10-19', 'en', $texte$These rules protect students, and they protect you. Read them, then accept.

1. Your classes are held in the academy's room. A class may be audio-recorded, and a person in charge of review may follow it live without telling you when. A parent may also attend the class for a limited time, to see how the session goes: you are informed. You accept these measures: they protect children and they protect you.

2. You see your students' first names. Their full name is not shown, to keep the screen short. You never see a family's contact details: no email, no phone.

3. What you know about a child stays with the academy, to protect their personal data. You do not make it public and you do not show it to other families.

4. You never contact a student or their family privately, outside the app.

5. In front of the camera, your dress is appropriate and the background behind you is neutral and calm.

6. You are on time. You open the room before the class starts.

7. You are also callers to the faith: be exemplary in your words and gestures, and patient with each student.

8. If a child's safety worries you, report it right away with "Report a need", category "A child's safety". The management reads it first.

9. If you refuse these rules, the academy cannot entrust students to you, because they protect children.$texte$),
  ('teacher_conduct_code', '2026-10-19', 'ar', $texte$تحمي هذه القواعد التلاميذ، وتحميك أنت أيضًا. اقرأها ثم وافق عليها.

1. تُعقد دروسك في قاعة الأكاديمية. قد يُسجَّل الدرس صوتيًا، ويمكن لشخص مكلّف بالمراقبة أن يتابعه مباشرة دون أن يُعلمك بوقت ذلك. ويمكن لأحد الوالدين أيضًا أن يحضر الدرس مدة محدودة ليرى كيف تسير الحصة، وسيتم إعلامك بذلك. أنت توافق على هذه الإجراءات: فهي تحمي الأطفال وتحميك.

2. ترى الاسم الأول لتلاميذك. أما اسمهم الكامل فلا يُعرض، حتى تبقى الشاشة قصيرة. ولا ترى أبدًا بيانات التواصل الخاصة بأسرة: لا البريد الإلكتروني ولا الهاتف.

3. ما تعرفه عن طفل يبقى داخل الأكاديمية، لحماية بياناته الشخصية. لا تنشره ولا تُظهره لأسر أخرى.

4. لا تتواصل أبدًا مع تلميذ أو مع أسرته على انفراد، خارج التطبيق.

5. أمام الكاميرا، يكون مظهرك لائقًا وتكون الخلفية خلفك محايدة وهادئة.

6. التزم بالمواعيد. افتح القاعة قبل بدء الدرس.

7. أنت أيضًا من الدعاة: كن قدوة في أقوالك وأفعالك، وصبورًا مع كل تلميذ.

8. إذا أقلقتك سلامة طفل، فأبلغ فورًا عبر «الإشارة إلى حاجة»، فئة «سلامة طفل». تقرؤه الإدارة أولًا.

9. إذا رفضت هذه القواعد، فلا تستطيع الأكاديمية أن تُسند إليك تلاميذ، لأنها تحمي الأطفال.$texte$);

CREATE VIEW private.documents_textes AS
  SELECT t.contract_kind, t.version, t.locale, t.body FROM public.contract_texts t
  UNION ALL
  SELECT e.contract_kind, e.version, e.locale, e.body FROM private.engagements_textes e;
REVOKE ALL ON TABLE private.documents_textes FROM PUBLIC, anon, authenticated, service_role;

-- Les deux fonctions des documents lisent les deux sources ; un seul mot change dans chacune.
DO $lire$
DECLARE
  v_f    regprocedure;
  v_def  text;
  c_avant constant text := 'FROM public.contract_texts x';
BEGIN
  FOREACH v_f IN ARRAY ARRAY['public.documents_personne(uuid)'::regprocedure,
                             'public.emettre_engagement(uuid,text,text,text)'::regprocedure] LOOP
    v_def := pg_catalog.pg_get_functiondef(v_f);
    IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, c_avant), 1) IS DISTINCT FROM 2 THEN
      RAISE EXCEPTION 'code de conduite : % n''est pas celle attendue, rien n''est installe', v_f;
    END IF;
    EXECUTE pg_catalog.replace(v_def, c_avant, 'FROM private.documents_textes x');
  END LOOP;
END
$lire$;
