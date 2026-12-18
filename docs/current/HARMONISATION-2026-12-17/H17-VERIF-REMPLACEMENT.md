# H17 : vérification indépendante « Remplacement et notifications, de bout en bout » (18/12/2026)

Directeur : « Assure-toi que les notifs marchent, les push, etc. Car une grande promesse est construite autour...
Comme les remplacements pour être sûr que l'élève ne manque jamais ses cours. »

Vérificateur indépendant : je n'ai écrit aucun des lots vérifiés (H2, H3, H13, H14, H15). Production lue en lecture
seule le 18/12/2026 (projet `gggmtelinlpseweouyav`). Rien n'a été écrit, installé ni envoyé en production.
Branche `claude/h17-verif-remplacement`, PR brouillon #1012.

## 0. Ce qui est faux, cassé ou non prouvé

1. **Cassé en production, corrigé dans cette PR (pas encore installé)** :
   - **F1, le remplaçant retenu n'est jamais prévenu.** Quand le serveur confie la séance, personne ne le lui dit. Cela vaut à l'échéance de la pré-alerte (étape c de `private.remplacement_auto_passer`) et à la fin de la fenêtre de priorité (`private.remplacement_fenetres_passer`). Le déclencheur `public.remplacements_seance_notifier_enseignants` l'excluait expressément de `remplacement_pris`. Son écran lui avait dit « Restez disponible ».
     - En production, 2 remplacements ont été pris en 30 jours (18/11 et 27/11). Dans les 2 cas, le remplaçant n'a jamais demandé de jeton de salle et n'est jamais entré.
   - **F2, une fausse alerte à toute l'équipe.** À la même échéance, l'absence automatique (origine `auto`) part à tous comme une proposition « Un remplacement vous est proposé » (push, cloche et, depuis H15, courriel de repli), alors que la séance est déjà confiée dans la même transaction. En production, le 27/11 : 7 courriels de proposition pour une séance déjà prise.
2. **Cassé, hors de ma zone (§5)** :
   - **ELV-2.** La salle de l'élève affiche une phrase fixe écrite dans l'application, « Votre enseignant arrive bientôt. ». Aucune phrase d'état ne vient du serveur, et « Un remplaçant arrive » n'existe pas dans la salle.
   - Quand personne n'est prêt, l'élève et sa famille ne reçoivent rien pendant 30 minutes, jusqu'au report. Scénario H17 : 0 notification de D+0 à D+29.
3. **Non fait** :
   - **H2 point 6, le remplaçant qui sort et ne revient pas.** Le circuit ne repart pas. La direction reçoit bien la sortie.
   - **Le rattrapage.** 15 séances reportées en 30 jours, 0 avec une nouvelle date. La nouvelle date est manuelle (« Fixer la nouvelle date »).
   - **La facture d'une séance reportée.** Elle ne change pas : aucune fonction de facturation ne lit `seances_reportees` ni `teacher_absent`.
   - **DIR-3, le « résumé quotidien » de la direction.** Il n'existe pas. Aucune fonction ni modèle ne l'écrit. Ce qui existe : un plafond d'un courriel automatique par 24 h, et le repli H15 qui le contourne pour qui n'a pas de push.
4. **Non prouvé en production** :
   - **H14-A, le push iPhone.** Aucun push n'est parti depuis le 17/12 à 14:03 UTC, et le seul iPhone abonné a échoué en 403 du 02/12 au 17/12.
   - **H15, le courriel de repli.** 0 courriel de repli à ce jour : aucun incident depuis l'installation.
   - **ENS-4, une ligne de paie le jour même.** 0 séance terminée depuis l'installation de H13. Les 10 séances terminées en 30 jours ont 3 motifs de paie et 0 part d'enseignant.
5. **NOT-3 non tenu** : taux d'échec des push sur 30 jours de 13 sur 54, soit 24 % (cible : sous 5 %). Toute la cause est une seule personne, un iPhone, qui a reçu `http 403` 13 fois.
6. **Écart de texte ENS-4.** « Le remplaçant est payé à 100 % de la séance » contredit H13, qui partage les minutes : titulaire 20 min et remplaçant 40 min donnent 63 et 127. Le remplaçant n'est payé en entier que s'il atteint seul le seuil de la séance. Lot H16 : signalé, pas touché.

## 1. Pour le directeur

**La promesse n'est pas tenue aujourd'hui, à cause d'un défaut que cette correction répare.** Quand le titulaire n'entre
pas et qu'un collègue s'est dit prêt, l'application confie bien la séance à ce collègue, mais elle ne le lui dit pas.
Il attend, la classe attend. C'est arrivé les deux seules fois où un remplaçant a été trouvé ce mois-ci : il n'est
jamais entré. En même temps, toute l'équipe recevait « un remplacement vous est proposé » pour une séance déjà prise.

**Avec la correction** : le collègue retenu reçoit tout de suite « La séance vous est confiée : entrez dans la salle
maintenant, la classe vous attend. » sur son téléphone, et dans la cloche. S'il n'a pas les notifications du
téléphone, il le reçoit par courriel. Les autres ne reçoivent plus de fausse proposition.

**Ce qui reste faux, et ne dépend pas de cette correction** :

- dans la salle, l'élève lit toujours « Votre enseignant arrive bientôt », même quand un remplaçant arrive ou quand
  personne ne vient ;
- si personne ne se propose, la famille n'apprend rien pendant 30 minutes, puis la séance est reportée sans nouvelle
  date ;
- ce soir, sur 5 enseignants, 1 seul reçoit les notifications sur son téléphone ; les 4 autres et la direction ne
  sont prévenus que par courriel.

**À essayer vous-même, après l'installation** (deux téléphones, une classe d'essai qui commence dans quelques
minutes, avec un enseignant qui n'entre pas) :

1. Trois minutes après le début, le second enseignant reçoit « Un remplacement se prépare ». Il ouvre Remplacements et
   touche « Je suis prêt ».
2. Cinq minutes plus tard, son téléphone affiche « La séance vous est confiée : entrez dans la salle maintenant ».
   Aucun autre enseignant ne reçoit « Un remplacement vous est proposé ».
3. Il ouvre sa journée, rejoint la salle : elle s'ouvre.

Rien à décider pour cette correction.

## 2. Les maillons, un par un

| Maillon | Verdict | Preuve |
| :- | :- | :- |
| 1. Titulaire absent : pré-alerte | tenu | Scénario H17 : rien à D+2 ; à D+3, pré-alerte du cycle 1 et titulaire averti. Production : 23 séances pré-alertées en 30 jours |
| 1. Alerte à l'équipe, dans l'ordre de la règle | tenu | Scénario H17 : toute l'équipe recrutée et libre à l'heure, jamais le titulaire, un candidat ou un enseignant qui fait cours. Le rang (genre puis langue) départage à l'acceptation (`private.remplacement_rang`) |
| 1. Push à qui l'a, cloche | tenu (base) ; **non prouvé** (iPhone) | Scénario H17 : un push à chaque abonné, cloche pour tous. Production : 18 pré-alertes envoyées en 30 jours (Android) ; 13 refusées (iPhone, 403) ; aucun push depuis le correctif H14-A |
| 1. Courriel de repli, un par personne et par alerte, sous `notifications.seuil_diffusion` | tenu (base) ; **non prouvé** (production) | Scénario H17 (R2 sans abonnement, R3 iPhone refusé : un courriel chacun) ; plafond de 50 prouvé par `scenarios_h15_repli.sql` (60 enseignants). Production : 0 courriel de repli à ce jour |
| 1. Aucun courriel d'alerte pour qui a le push | tenu | Scénario H17 : 0 courriel hors repli pour les 8 modèles du remplacement |
| 2. « J'accepte » : la séance prend le remplaçant | tenu | Scénario H17 : pré-alerte (prêt, puis échéance à D+8 : rien à D+7:59) et absence déclarée (fenêtre de priorité, réglage lu : 8 s) ; `c29_enseignant_effectif_session` = le remplaçant |
| 2. Les alertes des autres se ferment, la cloche dit vrai | tenu | Scénario H17 : pré-alertes et propositions closes, « pris par un collègue » à l'écran, « attribué » dans la cloche |
| 2. Le remplaçant est prévenu | **cassé, corrigé (F1)** | Sans la migration, le scénario échoue à « F1 » ; avec : cloche et push (« entrez dans la salle maintenant »), courriel de repli s'il n'a pas de push |
| 2. Pas de fausse proposition | **cassé, corrigé (F2)** | Scénario H17 : 0 `remplacement_propose` pour une absence d'origine `auto` |
| 2. Jeton de salle dans la minute | tenu | La tâche minute confie la séance au plus 60 s après l'échéance ; le jeton est délivré au remplaçant dès la prise, refusé au titulaire une fois le remplaçant entré (scénario H17). Production : aucun des 2 remplaçants ne l'a demandé (F1) |
| 3. ENS-2 : entré 3 s, sorti | tenu | Scénario H17 : à D+4:30 rien n'est fermé ; à D+5:04 (61 s), cycle toujours ouvert, sortie signalée à la direction par le serveur seul (`private.tache_minute` appelle `private.as_sorties_enseignant(NULL)` chaque minute : vue même si l'application est tuée). Nouveau cycle après une vraie sortie : `scenarios_h2_presence.sql` |
| 4. ELV-2 : phrase d'état de la salle | **cassé** | `lib/features/salle/scene_classe.dart` l. 878-893 : phrase fixe `enseignantBientot` ; aucune lecture serveur ; `remplacant_arrive` n'est que dans la cloche (sans push) |
| 5. Personne n'accepte : famille et élève | **cassé** (rien avant T+30) ; tenu à T+30 | Scénario H17 : 0 notification de D+0 à D+29 ; à D+30, cloche pour l'élève et le tuteur, courriel « séance reportée » au tuteur |
| 5. Direction : push et cloche, pas de courriel par incident | tenu (avec push) ; courriel de repli (sans push) | Scénario H17 : ADM2 (push) n'a aucun courriel ; ADM (sans push) a un courriel par incident (repli H15). Résumé quotidien : **non fait** |
| 5. La séance : reportée ou rattrapée | reportée : tenu ; rattrapée : **non fait** | À D+30, `teacher_absent` et `seances_reportees` ; salle fermée (jeton refusé). Production : 15 reportées, 0 nouvelle date |
| 5. La facture de la famille | **inchangée** | Aucune fonction de facturation ne lit le report ; décision d'argent à prendre (lot HARMONISER-ARGENT) |
| 5. La paie | rien n'est dû | La paie ne compte que les séances terminées : 15 séances `teacher_absent` en 30 jours, 0 ligne de paie |
| 6. Paie (ENS-4) | tenu (base) ; **non prouvé** (production) | Le remplaçant devient l'enseignant de la séance (scénario H17) ; partage des minutes : `scenarios_h13_paie_juste.sql` (rejoué, PASS). Production : 0 séance terminée depuis H13 |

## 3. La portée réelle ce soir (18/12/2026, nombres seulement)

| Qui | Total | Push qui marche | Courriel de repli seulement | Rien |
| :- | -: | -: | -: | -: |
| Enseignants actifs recrutés (validés) | 5 | 1 | 4 (dont l'iPhone en échec) | 0 |
| Direction | 1 | 0 | 1 | 0 |
| Candidats (`pending_kyc`) | 731 | non concernés (règle) | | |

- Abonnements push actifs dans toute la base : 2. Retirés : 17, dont 2 « expiré » (le service a répondu « mort » : retrait au premier refus définitif, observé le 17/11 et le 02/12) et 15 retirés par la personne. 0 erreur 404 ou 410 restée dans la file en 30 jours.
- Prochaines séances : 1 ce soir (18:00 UTC), 2 demain.

## 4. Mes correctifs

### Migration `supabase/migrations/20261219200000_h17_remplacant_prevenu.sql`

DROP 0, DELETE 0, TRUNCATE 0. Une seule mise à jour de réglage : `courriels.repli_sans_push` reçoit 2 lignes, sans aucune donnée de personne. Elle n'a ni BEGIN ni COMMIT de premier niveau.

- Le preflight vérifie le md5 de prosrc des 3 corps de production. Chacun est relu le 18/12 en production, identique au local : `b8989a9375a966fbf7c726110bf85974`, `79739103feb96b64253492d5f61ef9ce` et `25420281609459d03c3454b62d335d82`.
- Le postflight vérifie les droits, `search_path`, SECURITY DEFINER, les déclencheurs et le réglage.

| Fonction | Ce qui change | md5(prosrc) attendu | md5(pg_get_functiondef) attendu | proacl |
| :- | :- | :- | :- | :- |
| `public.remplacements_seance_notifier_enseignants()` | F2 : rien pour une absence `auto`. F1 : notification `remplacement_pris` au remplaçant, de portée `remplacant_maintenant` (séance commencée) ou `remplacant`, destination `/enseignant/journee`, sauf s'il a décidé dans son propre appel ; l'équipe garde la phrase générale, sans lui | `26b4dd2affe2d6f856f8d905f64894af` | `4782ee3760fe7208d7eed2e0adc53563` | `{postgres=X/postgres}` (inchangé, pas SECURITY DEFINER, comme avant) |
| `public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)` | Le repli lit aussi une ligne `modele:portee` du réglage | `4a9c5defff9d2c589d02f05994e9fb0c` | `102c1143d14dbf1731042be58701be92` | `{postgres=X/postgres}` (inchangé) |
| `public.courriel_depuis_notification()` | Même lecture, avant la porte | `50fcc127e5d1a1962228cca7ab0dbf13` | `86d43142bf0b398047d4ebb3ee298f00` | `{postgres=X/postgres}` (inchangé) |

Le md5 de `pg_get_functiondef` est mesuré sur Postgres 16.15. Avant la migration, il est identique entre le local et la production pour les mêmes corps : par exemple `dc2ccbfacc8fe79fba405515e4941620` et `28261417b9b0aac728f784ba52c1ab04`.

Décision prise au nom de la règle 8 : l'intérêt évident de l'élève.

- Le pilote avait décidé le 18/12 que `remplacement_pris` partirait « sans repli », parce qu'il « n'attend aucun geste ». Pour le remplaçant, il en attend un : entrer dans la salle. Le repli est donc ouvert pour lui seul, par les deux lignes du réglage, que la direction peut retirer.
- L'équipe ne reçoit toujours aucun courriel `remplacement_pris`.

### Fonctions Edge (code seulement, pas déployé)

- `_shared/push/textes.ts` : le push `remplacement_pris` lit la portée, en français et en arabe. Pour l'équipe, le texte est inchangé.
- `_shared/courriel/modeles_{fr,en,ar,es,pt}.ts` : `remplacement_pris` a deux variantes pour le remplaçant, qui mènent à `/enseignant/journee`.
- Tests Deno :
  - push : 33 passés, 0 échec, dont le nouveau test « H17 remplaçant retenu » ;
  - courriels : 86 passés, 0 échec, dont le nouveau test « H17 », la parité des 5 langues tenue ;
  - `deno check` des points d'entrée `push-envoi` et `courriels-envoi` : vert.
- Le déploiement des deux fonctions revient au pilote.
  - Si la migration est installée sans ce déploiement, le push du remplaçant dit « Le remplacement est attribué : consultez votre journée dans l'application ». La phrase est vraie, mais moins précise.
  - Si le courriel de repli part, son modèle existe déjà : il dit « Le remplacement est attribué ».

### Scénarios

- `supabase/tests/scenarios_h17_bout_en_bout.sql` : les maillons 1 à 6 sur une même matinée, à l'horloge simulée, avec des sorties « H17 OK », sous `ON_ERROR_STOP`.
  - Sans la migration, il échoue à « F1 ».
  - Les écarts connus (ELV-2, H2 point 6) sont écrits en « H17 ECART », sans échec.
  - Il n'est pas dans la liste de `ci.yml`, une zone interdite : au pilote de l'y ajouter.
- `supabase/tests/scenarios_notifications_classes.sql` (dans la CI) : le compte du cas 6.3 passe de 4 à 5 lignes. La cinquième est la notification du remplaçant ; l'assertion la vérifie.
- Rejeu, sur un Postgres nu : `stub_auth`, puis toutes les migrations jusqu'à `20261218900200`, puis la migration H17 appliquée deux fois sans erreur.
  - Avant la correction : 48 scénarios voisins sur 48 PASS.
  - Après la correction, deux passes sur 145 scénarios voisins (remplacement, présence, sorties, notifications, push, courriels, paie) : 144 PASS à chaque passe, dont `scenarios_h17_bout_en_bout`, `scenarios_notifications_classes`, `scenarios_h2_presence`, `scenarios_h3_canaux`, `scenarios_h14_push`, `scenarios_h15_repli`.
  - La seule ligne rouge, `scenarios_h1ter_facturation`, vient du dossier de lancement : ce scénario lit un fichier de migration et se lance depuis la racine du dépôt. Relancé depuis la racine, il passe, avec et sans la correction.

## 5. Ce qui revient à d'autres lots

1. **ELV-2 (salle, lot H11-TER, zone interdite ici)**
   - Où : `lib/features/salle/scene_classe.dart`, l. 878 à 893 (`texteDePancarte`, rôle élève).
   - Constat : la pancarte est une constante.
   - Proposition :
     - une lecture serveur de l'état d'attente de la séance, à écrire dans la plage du lot de la salle :
       - `attente_titulaire` (pas de pré-alerte) ;
       - `remplacant_cherche` (pré-alerte ouverte ou absence déclarée sans prise) ;
       - `remplacant_arrive` (dernier événement `remplacement_pris` ou `remplacement_designe_admin`) ;
       - `reportee` ;
     - la phrase « Un remplaçant arrive » existe déjà en i18n (`remplacantArrive`) ;
     - à relire à chaque changement de `remplacements_seance` ou de `remplacements_preparation` de la séance.
2. **Famille entre T+0 et T+30 quand personne n'est prêt (H2 et salle)**
   - `titulaire_en_retard` ne part qu'avec une absence. Or une absence automatique n'existe qu'avec un prêt.
   - À décider : une phrase à la famille à T+avertissement (« un remplaçant est recherché »), sans promesse de délai.
3. **H2 point 6, le remplaçant qui sort ou ne vient pas**
   - Le cycle de `remplacement_auto_passer` ne vise que le titulaire.
   - Scénario H17 : remplaçant sorti depuis 2 min, 0 nouveau cycle. La direction reçoit la sortie (2 sorties signalées).
4. **Rattrapage**
   - 0 nouvelle date sur 15 reports. `fixer_nouvelle_date_seance` est manuel.
   - Aucun rappel n'est fait à la direction après le premier avis.
5. **Facture d'une séance reportée** : inchangée. Décision d'argent à prendre (`A-HARMONISER-REGLES-ARGENT-ET-ARRET.md`).
6. **DIR-3, résumé quotidien** : non écrit (H3).
7. **NOT-3** : le 403 d'Apple du seul iPhone.
   - Il faut prouver H14-A par un essai réel (« Notification d'essai » depuis le compte de cet enseignant), puis relire la file.
8. **Cloche du remplaçant (Flutter, `lib/features/notifications/contenu_notification.dart`, l. ~251)**
   - Le cas `remplacement_pris` ne lit pas la portée : le remplaçant lit « Un remplacement de cours a été attribué. ». C'est vrai, mais imprécis.
   - Proposition : `remplacant_maintenant` et `remplacant` donnent « La séance vous est confiée en remplacement ».
   - Nouvelle clé i18n, à ajouter par le lot de la cloche.
9. **`private.push_marche`** ignore la préférence de catégorie du push.
   - Cas latent : quelqu'un qui a coupé « remplacements » sur son téléphone serait compté comme atteint. 0 cas aujourd'hui.
10. **ENS-4, texte « payé à 100 % »** contre le partage des minutes de H13 : lot H16.

## 6. Production, lue le 18/12/2026

- **Réglages (`app_config`)**
  - remplacement :
    - avertissement 3 min, perte d'accès 8, début du remplaçant 11 ;
    - alerte de la direction 3, séance non tenue 30, séance tardive 15 ;
    - fenêtre de priorité 8 s, préférences `["genre","langue"]`.
  - `salle.sorties.delai_secondes` 60, `notifications.seuil_diffusion` 50.
  - `courriels.modeles_jamais` : 8 modèles du remplacement.
  - `courriels.repli_sans_push` : 6 modèles.
  - `presence.seuil_present_pourcentage` 50, `session_paid_minimum_minutes` 45.
- **Tâche minute** : la tâche `tache-minute` (job 22) est active ; 1 440 passages réussis en 24 h, en 0,04 s en moyenne et 0,18 s au plus.
  - Journaux Postgres sur 24 h : aucun avertissement « tache-minute : » ni « impossible ».
  - Les tâches `remplacement_auto`, `remplacement_fenetres`, `push-envoi` et `courriels-envoi` sont inactives elles-mêmes et lancées par `private.tache_minute()`.
  - La même tâche minute appelle `private.as_sorties_enseignant(NULL)`.
- **30 jours de séances de classe** : 61 passées, dont 36 annulées, 15 `teacher_absent` et 10 terminées.
  - Sur les 25 non annulées :
    - 23 ont eu une pré-alerte (3 à 4 enseignants chacune), et aucune n'est allée au cycle 2 ;
    - 3 prêts, 6 remplacements inutiles (titulaire revenu), 2 absences automatiques, 2 prises (27/11 à T+8, 18/11 à T+22) ;
    - 15 reportées à T+30.
- **Push sur 30 jours** : 54 envois.
  - 41 réussis : pré-alerte 18, candidatures 8, messages de candidat 6, pièces d'identité 7, proposition 1, report 1.
  - 13 échecs `http 403`, tous chez une seule personne sur iPhone.
- **Fonctions Edge déployées = dépôt** :
  - `push-envoi` v77 (5 fichiers identiques) ;
  - `courriels-envoi` v121 (16 fichiers identiques).
  - Le chemin iPhone (`sujetVapid`, un jeton par service et par heure) et le retrait des abonnements morts (404 et 410, jamais 403 d'Apple) sont couverts par `_shared/push/push_test.ts`.
