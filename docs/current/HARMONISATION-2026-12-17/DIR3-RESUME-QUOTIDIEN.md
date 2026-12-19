# DIR-3 : un seul courriel par jour pour la direction, le résumé du matin

Objectif du directeur (plan d'harmonisation du 17/12/2026, `00-LIRE-D-ABORD.md`) : « Courriels reçus par la
direction : 1 résumé par jour au plus ; l'urgent arrive en push. » Décisions du pilote du 19/12/2026 (règle 8),
appliquées sans les reposer : destinataires, heure locale, contenu, coupe, exclusions, urgent inchangé, langues.

Branche `claude/dir3-resume-quotidien`. Migration `supabase/migrations/20261221400000_dir3_resume_quotidien.sql`
(md5 du fichier `54e97da81b42012c3ced155dd129ea6e`). Modèle de courriel
`supabase/functions/_shared/courriel/modeles_resume_direction.ts`. Scénario
`supabase/tests/scenarios_dir3_resume_quotidien.sql` (hors `ci.yml` : le pilote l'ajoute).

## 0. Ce qui est faux, bloqué, inconnu ou non prouvé

1. **Rien n'est installé, rien n'est prouvé en production.** Branche poussée, aucune PR (au pilote), aucune écriture en
   base de production (un seul `SELECT` en lecture le 19/12).
2. **Ordre d'installation obligatoire : la fonction Edge `courriels-envoi` d'abord, la migration ensuite.** Sans le
   nouveau modèle déployé, le premier résumé part en échec (« modele inconnu ») et ses faits ne seront pas repris le
   lendemain (la fenêtre suivante part de ce résumé). Ils restent dans la cloche.
3. **En production aujourd'hui (lu le 19/12) : une seule personne de direction, sans aucun abonnement push, avec un
   foyer réglé sur Europe/Paris** (peut-être la valeur par défaut d'un foyer, jamais choisie). Conséquences, à dire au
   directeur :
   - son résumé arrivera à **7 h, heure de Paris** ; si ce n'est pas son heure, son foyer doit porter son vrai fuseau ;
   - **son push ne marche pas** : avec ce lot, un fait non urgent (un message de candidat : environ 11 par jour sur
     30 jours) ne lui arrive plus par courriel un par un (H3 en laissait passer un par 24 h) ; il le voit dans la cloche
     s'il ouvre l'application, sinon dans le résumé du lendemain matin. L'urgent (séance sans enseignant, sortie de
     salle, séance reportée) lui arrive toujours par courriel tant que son push ne marche pas (repli H15, inchangé).
4. **Aucun écran pour changer l'heure (7) ou le nombre de lignes (5)** : réglages en base
   (`courriels.resume_direction.heure`, `courriels.resume_direction.lignes`), modifiés par un agent à la demande. La
   page des réglages de la direction ne les montre pas (aucune ligne de Dart dans ce lot, comme le brief l'annonçait).
5. **Un passage horaire manqué = pas de résumé ce jour-là**, par construction : aucun rattrapage plus tard dans la
   journée (sinon le résumé arriverait à n'importe quelle heure, dès le premier fait après 7 h). Les faits restent dans
   la cloche ; le résumé du lendemain ne les reprend que si le précédent date de moins de 48 h.
6. **« Un courriel non urgent par jour » n'est pas absolu** : restent hors de la porte, comme H3 l'avait décidé, les
   courriels de compte (sécurité), de facturation (argent : litige ouvert par exemple), ceux qu'une personne écrit à la
   main, et les rappels d'entretien (`entretien_*`, à l'heure près). En production, sur 30 jours, aucun de ces
   courriels n'a été envoyé à la direction ; tous les courriels qu'elle a reçus étaient des messages de candidats ou
   des alertes urgentes.
7. **Le contrôle et la comptabilité ne reçoivent pas de résumé** et gardent la limite H3 d'un courriel automatique par
   24 h (le brief ne visait que le rôle `admin`).
8. **Les signalements (sécurité d'un enfant) n'entrent jamais dans le résumé**, même comptés : règle « pour la sécurité
   d'un enfant, aucun e-mail, jamais » (COURRIELS-COMPLETS, 11/12/2026). Ni les contacts masqués, les fuites, les
   messages écrits par une personne, le résumé des créneaux (déjà un résumé), l'essai du push.
9. **Le résumé compte des notifications de la cloche, pas des personnes** : un candidat qui écrit cinq fois compte
   cinq. Les notifications déjà lues comptent aussi (le résumé raconte la journée).
10. **Le lien d'une ligne ouvre la page où l'on agit, pas la notification** (sauf quand toutes les notifications de
    la ligne mènent au même endroit, une seule conversation par exemple) ; « Lire la suite » et le bouton ouvrent la
    page des notifications.
11. **Non vu dans une vraie boîte de réception** (aucune capture) ; les textes arabe, espagnol et portugais sont écrits
    par l'agent, sans relecture d'un locuteur.
12. **Quatre scénarios de la CI adaptés** (règle des agents : on dit lequel et pourquoi ; chacun affirmait l'ancienne
    règle « la direction reçoit un courriel d'information par fait », ou « le premier du jour passe ») :
    `scenarios_h3_canaux.sql` (section 3 : la limite « un par 24 h » se prouve désormais sur un compte de contrôle ; la
    direction est refusée dès le premier courriel d'information) ; `scenarios_h15_repli.sql` (section 4 : le premier
    courriel d'information de la direction est refusé, le repli passe toujours) ; `scenarios_messagerie_push.sql`
    (point 3 : un message de candidat ne met plus aucun courriel en file, le résumé du matin le reprend) ;
    `scenarios_suivi_attente.sql` (section 8 quater : la garde des mineurs ne bloque pas la direction, prouvé par un
    courriel de compte ; le courriel d'information « demande close » ne lui part plus).

## 1. La chaîne, maillon par maillon

| Maillon | Avant | Après |
| :--- | :--- | :--- |
| Un fait arrive (séance reportée, candidature, message de candidat, sortie de salle…) | notification dans la cloche, push si le push marche | inchangé |
| Courriel d'information par fait à la direction | le premier des 24 h passait (H3) | **refusé** par la porte `public.courriel_enfiler` (rôle `admin`, catégories classes, recrutement, inscription, nouvelles, hors `entretien_*` et hors repli) |
| Alerte urgente, direction sans push qui marche | courriel de repli (H15) | inchangé ; le résumé ne le bloque pas, il ne bloque pas le résumé |
| Chaque heure, minute 3 | — | tâche `direction-resume-quotidien` : `private.dir3_resume_passer()` |
| À 07 h locale (foyer, sinon profil d'enseignant, sinon heure de l'académie) | — | une ligne de courriel au plus par personne et par jour local (clé `dir3-resume:<personne>:<jour>`), seulement s'il y a au moins un fait |
| Contenu enfilé | — | `groupes` (sorte, nombre, lien), `total`, `lignes_max`, `depuis`, `jusqua`, `jour`, `destination`, plus le prénom du destinataire posé par la porte ; aucun nom d'élève, aucun montant |
| Rendu (travailleur `courriels-envoi`) | — | langue du destinataire (fr, en, ar, es, pt) : salut, phrase, cinq lignes au plus « Sorte : nombre · Ouvrir », puis « Et N autres notifications. Lire la suite » ou le bouton « Ouvrir les notifications », et la note « Les alertes urgentes n'attendent pas ce résumé » |
| Ce que le résumé fait aux notifications | — | rien : aucune n'est marquée lue, aucun geste fait (règle 3) |
| Le lendemain | — | la fenêtre part du résumé précédent s'il date de moins de 48 h (aucun fait compté deux fois, aucun trou quand l'heure change), sinon des 24 dernières heures |
| Familles, élèves, enseignants | — | rien ne change pour eux |

## 2. Choix écrits par l'agent (règle 8)

- **Conflit avec la limite H3** : tranché dans le sens du pilote, « jamais deux courriels non urgents par jour ». Pour
  le rôle `admin`, le courriel d'information par fait est refusé dès le premier ; garder « le premier du jour » aurait
  fait deux courriels non urgents les jours de résumé.
- **Catégorie du résumé : `compte`** (essentielle, active, déjà présente) : un courriel de travail n'a pas de lien de
  désinscription. Une catégorie nouvelle aurait aussi paru dans la liste des catégories de l'envoi manuel de la page
  « Courriels » de la direction. Le pied dit « il concerne votre compte Rewayah Academy ».
- **Interrupteur sans code nouveau** : ajouter `direction_resume_quotidien` au réglage existant
  `courriels.modeles_jamais` coupe le résumé (prouvé au scénario, section 8).
- **Fuseau** : foyer, sinon profil d'enseignant, sinon `private.fuseau_academie()` (réglage `fuseau_academie`, La
  Mecque) ; un fuseau inconnu est ignoré.
- **Ligne « Sorte : nombre »** plutôt que « 2 séances reportées » : un seul gabarit juste dans les cinq langues, sans
  accorder le pluriel (l'arabe a quatre formes).
- **Sortes** (table `private.dir3_resume_sortes()`, 46 événements) : séances reportées, séances annulées, séances
  commencées sans enseignant, sorties de salle, retards, absences, remplacements, classes à confier, paiements des
  familles, paie des enseignants, demandes d'admission, demandes de créneau, candidatures, pièces d'identité, messages
  de candidats, entretiens, demandes de suppression de compte ; tout le reste dans « Autres notifications » (lien : la
  cloche). Un test Deno vérifie que les sortes du serveur sont celles du modèle.
- **Nouveau type de bloc `ligne`** dans `gabarit.ts` (texte de 15 px, puis lien court) : le bloc `lien` existant est
  gris et petit, illisible pour le corps du résumé.

## 3. Ce qui est livré

- Migration (ASCII, aucun mot d'effacement, sans `BEGIN`/`COMMIT`, rejouable, appliquée deux fois de suite sans
  erreur) : préflight (objets H3 et H15 présents, catégorie `compte` essentielle, pont des notifications en place,
  empreinte de la porte), deux réglages et leur garde (déclencheur `app_config_dir3_resume`), quatre fonctions privées,
  la porte remplacée, la tâche planifiée, droits, postflight.
- Empreintes de `public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)` :
  avant (production, relue le 19/12) md5 `prosrc` `4a9c5defff9d2c589d02f05994e9fb0c`, md5 définition
  `102c1143d14dbf1731042be58701be92` ; après md5 `prosrc` `ef4ca4eb9a1793c5d808ba4546fa6696`, md5 définition
  `778c9b77ef9ba16f260122ea7a36c3ed`. Corps recopié de la production ; seuls changent le bloc DIR-3 et les guillemets
  « » des commentaires, passés en ASCII. Aucune autre fonction existante remplacée.
- Tâche planifiée créée : `direction-resume-quotidien`, `3 * * * *`, `SELECT private.dir3_resume_passer()` (seulement si
  `pg_cron` est là). Aucune tâche existante remplacée ni retirée.
- Modèle `direction_resume_quotidien` dans les cinq langues (`modeles_resume_direction.ts`, enregistré dans
  `modeles_fr.ts`, `modeles_en.ts`, `modeles_ar.ts`, `modeles_es.ts`, `modeles_pt.ts`), bloc `ligne` (`gabarit.ts`),
  tests `dir3_resume_test.ts`.

## 4. Preuves (locales)

- Scénario `scenarios_dir3_resume_quotidien.sql` (BEGIN … ROLLBACK, base neuve) : 0 rouge. Il prouve : rien à 06:03,
  un résumé à 07:03 pour la seule personne dont c'est l'heure ; contenu exact (six sortes, ordre, liens, 12 faits,
  exclusions, faits de plus de 24 h et d'après l'heure écartés, clés des données) ; jamais deux (même passage, 20 min
  plus tard) ; New York à son heure ; lendemain avec le seul fait nouveau ; surlendemain sans fait : rien ; changement
  d'heure sans fait perdu ; aucun compte désactivé, échu, supprimé, ni contrôle, ni enseignant, ni personne sans fait ;
  aucun courriel par fait pour la direction dont le push marche (par le vrai pont des notifications) ; repli urgent
  inchangé pour celle qui n'en a pas ; limite H3 du contrôle inchangée ; compte, rappel d'entretien et envoi manuel
  passent ; rien marqué lu ; `courriels.modeles_jamais` coupe ; droits.
- Contre-épreuves (mutations sur une copie de la base, chacune rendue rouge par le scénario) : ancienne porte H17 ;
  passage sans condition d'heure ; clé non journalière ; comptes inactifs admis ; exclusions retirées ; résumé envoyé
  sans fait ; fenêtre fixe de 24 h.
- Rejeu complet, Postgres 16 local, base neuve à chaque fois : stub, les 778 migrations du dépôt (celles de `main` au
  19/12 après H27-BIS, puis celle-ci), les 287 scénarios de `ci.yml` dans leur ordre, puis celui-ci (288 en tout).
  - Premier passage : 2 rouges, `scenarios_messagerie_push.sql` et `scenarios_suivi_attente.sql`, qui affirmaient
    l'ancienne règle ; adaptés (point 12).
  - Deuxième passage : 1 rouge, le cas de mesure de temps de `scenarios_cy_s1.sql` (« la vitrine dépasse 1 s » :
    8 s). Ce cas est rouge aussi sur une base construite depuis `main` **sans** ce lot (9 s, deux fois de suite) et
    vert sur la base de ce lot au passage suivant (0,6 s) : il dépend de la charge de la machine (partagée avec
    d'autres agents) et de l'état de la base, pas de DIR-3, qui ne touche pas la vitrine. Non adapté.
  - **Troisième passage : 288 scénarios, 0 échec.**
  - La fusion de `main` faite ensuite (#1041, retour H19-G) ne touche ni la base, ni les fonctions, ni `ci.yml`.
- Deno : `deno test --allow-read supabase/functions/_shared/courriel/` : 110 réussis, 0 échec ;
  `deno check supabase/functions/courriels-envoi/index.ts` : vert.

## 5. Installer (pour le pilote)

1. Fusionner, puis déployer la fonction Edge `courriels-envoi` (le modèle doit exister avant le premier passage).
2. Vérifier que l'empreinte de `public.courriel_enfiler` en production est toujours `4a9c5defff9d2c589d02f05994e9fb0c`
   (le préflight refuse sinon), puis installer la migration.
3. Vérifier : `cron.job` porte `direction-resume-quotidien` ; les deux réglages valent 7 et 5 ; empreinte après
   `ef4ca4eb9a1793c5d808ba4546fa6696` ; aucun droit pour `anon` ni `authenticated`.
4. Le lendemain à 7 h (heure du foyer de la direction) : une ligne `direction_resume_quotidien` en file, envoyée.

## 6. Pour le directeur

**Ce qui change pour vous.** Vous ne recevez plus un courriel à chaque fois qu'un candidat écrit, qu'une candidature
arrive ou qu'une demande d'admission est reçue. À la place, chaque matin à 7 h, un seul courriel vous résume la journée passée :
une ligne par sorte de nouvelle, avec un nombre, par exemple « Séances reportées : 2 » ou « Candidatures à examiner :
4 », et à côté un lien « Ouvrir » qui mène à la page où vous agissez. Au-delà de cinq lignes, le courriel s'arrête et
« Lire la suite » ouvre vos notifications. S'il ne s'est rien passé, vous ne recevez rien.

**Ce qui ne change pas.** Les alertes urgentes (une séance qui commence sans enseignant, un enseignant qui sort de sa
salle, une séance reportée faute d'enseignant) vous arrivent tout de suite : sur votre téléphone si les notifications
de l'application y marchent, sinon par courriel. Le résumé ne contient jamais un montant, ni le nom d'un élève, ni un
signalement concernant un enfant. Il ne marque rien comme lu. Rien ne change pour les familles, les élèves et les
enseignants.

**À savoir aujourd'hui.** Votre compte est réglé sur l'heure de Paris : le résumé arrivera à 7 h à Paris. Et les
notifications de l'application n'arrivent pas encore sur votre téléphone : tant que ce n'est pas réglé, les messages
de candidats attendront le résumé du lendemain matin, sauf si vous ouvrez l'application.

**Ce que vous pouvez essayer, une fois le lot installé.** Le lendemain matin, ouvrez votre boîte : un courriel « Le
résumé du jour : … notifications ». Touchez « Ouvrir » sur une ligne : la bonne page s'ouvre. Si la liste est longue,
touchez « Lire la suite » : vos notifications s'ouvrent.

**Ce que vous pouvez décider.** L'heure du résumé (7 h aujourd'hui) et le nombre de lignes avant « Lire la suite » (5)
sont des réglages : dites la valeur voulue, un agent la change. Si vous voulez couper le résumé, dites-le aussi.
