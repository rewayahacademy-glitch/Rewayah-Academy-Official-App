# H27-BIS : le choix de la personne, et le motif dans le courriel (19/12/2026)

Lot confié par le pilote le 19/12/2026 : deux restes de H27 (`H27-REMPLACEMENT-BOUT.md`, §0, points 5 et 13).

1. **Le choix de la personne est respecté.** Une offre de remplacement envoyée à toute l'équipe ne part plus par
   courriel chez qui a coupé ces alertes sur son téléphone alors que son téléphone les recevrait.
2. **Le courriel « séance annulée » dit pourquoi**, avec la phrase de l'application, dans les cinq langues écrites.

- Branche `claude/h27bis-choix-motif`, partie de `origin/claude/h27-remplacement-bout` à `f1e683d9b8` (PR #1040, H27).
  `origin/main` a été fusionné dans la branche après la fusion de #1040 (`411ea4a173`) : aucun changement de contenu
  (H27 y est la même tête `f1e683d9b8`), le rejeu du §3.3 vaut donc pour la tête finale.
- Production lue en lecture seule (projet `gggmtelinlpseweouyav`, 19/12). Rien n'y a été écrit, installé ni envoyé.

## 0. Ce qui est faux, bloqué ou non prouvé

1. **Rien n'est installé ni fusionné, rien n'est prouvé en production.** Les preuves sont locales (§3).
2. **La migration exige H27 installée d'abord.** Son préflight refuse tout autre corps de
   `private.courriel_repli_sans_push` que celui de H27 (`f8c400b0…`) ou le sien (`ffabb643…`). Relu en production le
   19/12, après la fusion de #1040 : le corps est `f8c400b0ff0a20d20b97db5cbad3ad91` (H27 installée),
   `private.push_marche(uuid,text)` existe, le réglage `courriels.repli_respecte_choix` n'existe pas encore : le
   préflight passera. Plus tôt le même jour, la production portait encore le corps de H15 (`c90fb302…`).
3. **Le pas `Scenario SQL h27bis_choix_motif` n'est pas dans `.github/workflows/ci.yml`** (`.github/` est interdit par
   le garde-fou) : au pilote de l'ajouter, **après** celui de H27 (`scenarios_h27_remplacement_bout.sql`, déjà dans
   `ci.yml`).
4. **Le scénario de H27 a été adapté exprès** (`scenarios_h27_remplacement_bout.sql`, deux assertions sur R4) : il
   prouvait qu'une pré-alerte coupée sur le téléphone part par courriel, ce que ce lot change sur décision du pilote.
   R4 lit maintenant : ni push ni courriel pour la pré-alerte, un courriel pour l'avertissement.
5. **Personne n'est concerné aujourd'hui par le point 1** : en production, le 19/12, aucune préférence de push n'est
   coupée (0 ligne `push_preferences` à `actif = false`).
6. **Le texte du courriel ne change qu'au déploiement des fonctions Edge** (`deploy.yml`, à la fusion dans `main`). Le
   motif n'arrive dans le courriel que si H27 est installée (c'est elle qui le pose sur la notification). L'ordre n'a
   pas d'importance : sans motif sur la notification, le courriel reste celui d'avant, mot pour mot (test Deno).
7. **« Lire la suite » ouvre la page des notifications de la personne, pas la notification elle-même** : l'application
   n'a pas d'adresse pour une notification seule. Sur cette page, la ligne « Une séance est annulée » s'ouvre et son
   détail donne le motif entier (`detail_notification.dart`, sans limite de lignes).
8. **Le texte de la direction est coupé au-delà de 160 lettres** (constante `MOTIF_ANNULATION_MAX`, décision de
   l'agent, règle 8 : « quelques lignes » de la règle 7, deux à trois lignes d'un courriel). Ses retours à la ligne
   deviennent des espaces, parce qu'il est cité dans une phrase ; ses mots ne changent pas.
9. **Les codes « aucun élève » et « accès suspendu » n'arrivent sans doute jamais dans ce courriel aujourd'hui.**
   D'après la lecture du code, une séance sans élève est annulée après son début (H18-TER), et l'avis « séance annulée »
   ne part que pour une séance pas encore commencée. Le courriel sait les dire quand même (tests Deno, scénario).
10. **Un enseignant dont le dernier push a échoué compte comme « push qui ne marche pas »** (règle de H15,
    `private.push_marche(uuid)`, inchangée) : il reçoit le courriel de repli d'une offre, même s'il a coupé la
    catégorie. C'est voulu (son téléphone ne recevrait rien de toute façon).
11. **Le push lui-même n'a pas changé** : il ne part jamais quand la catégorie est coupée
    (`private.push_depuis_notification`, relue ; seules elle et `push_essai` écrivent dans `push_sortants`).

## 1. La chaîne de chaque point (règle 2 : un seul corps)

### 1.1 Point 1 : l'offre à toute l'équipe respecte le choix de la personne

**Décision du pilote (19/12/2026, règle 8 de CLAUDE.md), écrite ici et dans la migration :**

| Alerte | Catégorie coupée, push qui marche | Push qui ne marche pas (aucun appareil, dernier envoi en échec) |
| :--- | :--- | :--- |
| Offre à toute l'équipe : `remplacement_pre_alerte`, `remplacement_propose` | **rien** : ni push ni courriel ; la cloche la garde | courriel de repli (H15, inchangé) |
| Alerte qui concerne la personne : `remplacement_avertissement`, `remplacement_pris:remplacant`, `remplacement_pris:remplacant_maintenant` | courriel de repli (H27, inchangé) | courriel de repli |
| Alerte de la direction : `remplacement_personne_en_salle`, `enseignant_sorti_salle`, `seance_reportee_direction` | courriel de repli (H27, inchangé) | courriel de repli |

Pourquoi : une offre à toute l'équipe ne vise personne en particulier ; qui a coupé ces alertes sur son téléphone a dit
qu'il n'en voulait pas, et l'application ne passe pas outre par un autre canal. Une alerte qui le vise lui-même (il est
averti, la séance lui est confiée) ou une alerte de la direction ne peut pas être manquée.

1. **Le geste.** Aucun geste nouveau. La personne coupe la catégorie « Remplacements » dans ses réglages de
   notification (`push_preferences`, existant). Le serveur envoie ensuite une offre (pré-alerte à D+3, ou proposition
   après une absence déclarée).
2. **L'écriture.** La notification est écrite comme avant (`public.notifications`) : la cloche la montre.
3. **Le push.** `private.push_depuis_notification` (inchangée) n'écrit rien dans `push_sortants` : catégorie coupée.
4. **Le courriel.** `public.courriel_depuis_notification` (inchangée) demande
   `private.courriel_repli_sans_push(evenement, destinataire)` (retouchée, seule fonction de la migration) :
   - modèle hors de `courriels.repli_sans_push` : non (inchangé) ;
   - personne qui n'est pas un enseignant ou un membre de la direction actif : non (inchangé) ;
   - **nouveau** : modèle dans `courriels.repli_respecte_choix` (réglage nouveau, `remplacement_pre_alerte`,
     `remplacement_propose`) : oui seulement si le push de la personne ne marche pas du tout
     (`NOT private.push_marche(p)`, H15) ;
   - sinon : oui si le push ne la joint pas, catégorie coupée comprise (`NOT private.push_marche(p, modèle)`, H27).

   La même fonction sert `public.courriel_enfiler` (inchangée) : la règle est la même par les deux portes.
5. **Ce que voient les autres.** Rien ne change pour la direction, les familles et les élèves. Le remplacement suit son
   cours (rang, « Je suis prêt », prise à D+8) : la personne qui a coupé l'offre peut toujours la prendre depuis la
   cloche ou la page Aujourd'hui.
6. **Où l'on se retrouve.** Inchangé.

Aucune liste en dur : la liste des offres est le réglage `courriels.repli_respecte_choix` (`INSERT … ON CONFLICT DO
NOTHING`) ; chacun de ses modèles doit appartenir à `courriels.repli_sans_push` (postflight).

### 1.2 Point 2 : le courriel « séance annulée » dit pourquoi

1. **Le geste.** La direction change l'horaire d'une classe (motif obligatoire) ou la ferme (motif ajouté) ; ou le
   serveur annule une séance sans élève. Inchangé.
2. **L'écriture sur l'objet.** `sessions.status = 'canceled'` et `sessions.motif_annulation` (inchangé), plus
   `seances_sans_eleve.motif` pour le code sans élève.
3. **La notification.** `private.notifier_classe` (H27) pose `motif_annulation_code` et `motif_annulation`
   (`private.seance_motif_annulation`), `portee` (`soi`, `foyer`, `classe`) et la destination.
4. **La file des courriels.** `public.courriel_depuis_notification` passe `params || destination` comme données du
   courriel `seance_annulee` : **rien à changer en base** (le scénario le prouve sur `courriels_sortants`).
5. **Le courriel** (`supabase/functions/_shared/courriel/`) : `avecMotifAnnulation` (`outils.ts`) ajoute une phrase
   juste sous « La séance du … est annulée. », avant le bouton « Voir le planning » :
   - `acces_suspendu` : la phrase de l'enseignant (portée `classe`) ou celle de la famille ;
   - `aucun_eleve`, `classe_fermee` : la phrase de l'application ;
   - `classe_fermee` avec le texte de la direction : « La classe est fermée : « … ». » ;
   - texte de la direction sans code : « Motif : « … ». » ;
   - le texte de la direction est isolé (U+2068 … U+2069, comme `isolerSens` de l'application) ; au-delà de 160
     lettres, il est coupé au dernier espace et suivi de « Le motif entier se lit dans l'application. Lire la suite »,
     lien vers `/#/tuteur/notifications`, `/#/enseignant/notifications` ou `/#/eleve/notifications` selon la portée
     (sinon la destination de la notification) ;
   - un code accompagné d'un texte garde la phrase du code (règle de l'application) ;
   - aucun motif : le courriel d'avant, mot pour mot.

   Les phrases sont celles de l'application (`assets/i18n`, `etat.motifs`) en fr, en, ar ; es et pt suivent le sens
   du français avec les mots déjà employés dans leurs modèles (alumno, clase ; aluno, turma, encerrada). Libellé
   « Lire la suite » : celui de l'application (`commun.texteLong.lireLaSuite`) en fr, en, ar.
6. **Ce que voient les autres.** La cloche et le push disent déjà la raison (H27) : les trois canaux disent la même
   chose. Un mineur ne reçoit jamais de courriel (inchangé) : la phrase de l'Interface guidée n'y sert pas.

## 2. La migration

`supabase/migrations/20261221100000_h27bis_choix_motif.sql` : ASCII, aucun mot d'effacement, sans `BEGIN`/`COMMIT` de
premier niveau, rejouable (appliquée deux fois de suite sans erreur).

| Fonction | Avant H27 (production, 19/12 au matin) | Après H27 (production, 19/12 après #1040) | Après H27-BIS |
| :--- | :--- | :--- | :--- |
| `private.courriel_repli_sans_push(text,uuid)` | `c90fb302b094c20c864d9251b13d8db4` (H15) | `f8c400b0ff0a20d20b97db5cbad3ad91` | `ffabb6432301df9cc24787e23182af8e` |

Relues et inchangées (production = base locale, 19/12) : `private.push_depuis_notification` `e13f855d9afee00917a0d3f3dc74c38b`,
`public.courriel_depuis_notification` `50fcc127e5d1a1962228cca7ab0dbf13`, `public.courriel_enfiler`
`4a9c5defff9d2c589d02f05994e9fb0c`.

- **Préflight** : `private.push_marche(uuid)`, `private.push_marche(uuid,text)`, `private.app_config_liste`,
  `private.seance_motif_annulation` existent ; `courriels.repli_sans_push` est une liste ; le corps remplacé est
  `f8c400b0…` (H27) ou `ffabb643…` (ce lot).
- **Réglage** : `courriels.repli_respecte_choix` = `["remplacement_pre_alerte", "remplacement_propose"]`
  (`ON CONFLICT DO NOTHING`).
- **Postflight** : corps `ffabb643…` ; aucun `EXECUTE` pour `anon`, `authenticated`, `service_role`, `agent_ro` ;
  `SECURITY DEFINER` et `search_path` vide ; les deux portes des courriels l'appellent toujours ; le réglage n'est pas
  vide et chacun de ses modèles est dans `courriels.repli_sans_push`.

## 3. Les preuves (locales)

### 3.1 Base

Postgres 16 nu (cluster dédié), `supabase/tests/stub_auth.sql`, puis toutes les migrations, puis les 286 scénarios
nommés dans `.github/workflows/ci.yml`, dans leur ordre, puis `scenarios_h27bis_choix_motif.sql` : voir §3.3.

`supabase/tests/scenarios_h27bis_choix_motif.sql` (BEGIN … ROLLBACK, `RAISE` au premier écart), 23 assertions :

- point 1, règle directe : E1 (catégorie coupée, push qui marche) n'a de repli ni pour la pré-alerte ni pour la
  proposition, mais en a un pour l'avertissement, la séance confiée et l'alerte de la direction ; E2 (aucun appareil)
  et E4 (dernier envoi en échec) ont le repli de la pré-alerte ; E3 (rien de coupé) n'en a aucun ;
- point 1, en vrai (horloge avancée, `private.remplacement_auto_passer`) : à D+3, E1 ne reçoit ni push ni courriel pour
  la pré-alerte, E2 et E4 reçoivent le courriel, E3 le push seul ; T (catégorie coupée) reçoit l'avertissement par
  courriel ; la direction reçoit son alerte par courriel ; à D+8, la séance confiée à E1 lui part par courriel ;
  « le remplacement est attribué » à l'équipe : la cloche seule ; après une absence déclarée, la proposition suit la
  même règle que la pré-alerte ;
- point 2 : le texte de la direction (portées `classe` et `foyer`), la classe fermée avec son texte, le code
  `acces_suspendu` de `seances_sans_eleve` arrivent tels quels dans les données du courriel `seance_annulee` ; sans
  motif, rien de plus ; aucun courriel nouveau.

Contre-épreuve : sur la base sans la retouche de la fonction (réglage ajouté à la main), le scénario s'arrête à
« point 1 : E1 … aucun courriel pour une offre ».

`scenarios_h27_remplacement_bout.sql` (adapté, §0 point 4) : vert sur la base qui porte H27-BIS.

### 3.2 Courriels (Deno)

`deno test --allow-read --allow-env supabase/functions/_shared/courriel` : **102 réussis, 0 échec** (95 avant ce lot,
7 nouveaux dans `h27bis_motif_test.ts`) ; parité des cinq langues verte ; `deno check` des modules des courriels et de
`courriels-envoi/index.ts` sans erreur ; `supabase/functions/_shared/push` : 41 réussis, 0 échec (inchangé).

`h27bis_motif_test.ts` : sans motif, courriel identique ; chaque code dans les cinq langues, phrase de l'enseignant ou
de la famille ; texte court cité et isolé, sans lien ; texte long coupé (au plus 160 lettres, au dernier espace,
« … »), suivi de « Lire la suite » vers la page des notifications de la bonne portée ; courriel composé (HTML et
texte) avec le lien.

### 3.3 Rejeu complet

Postgres 16 nu, cluster neuf (la CI tourne sur Postgres 17) : `stub_auth.sql`, **777 migrations sans erreur**, puis
les **286 scénarios de `ci.yml` dans leur ordre** (dont `scenarios_h27_remplacement_bout.sql` adapté), puis
`scenarios_h27bis_choix_motif.sql` : **287 scénarios, 0 échec**. Rejoué deux fois, la seconde sur le commit
`7d2fe4d499` (fichier de migration final, md5 `27a0f99c89277b8c5f3462ffe840510a`) : même résultat. Sur cette base, la
migration appliquée une seconde fois passe, la fonction a le corps `ffabb643…`, sans droit pour `anon` ni
`authenticated`, et les scénarios de H27 et de H27-BIS repassent.

### 3.4 Application

Aucun fichier de `lib/` ni d'`assets/i18n` touché : aucune vérification Flutter à refaire pour ce lot.

## 4. Pour le directeur (en mots simples, à reprendre par le pilote)

- **Ce qui change pour les enseignants.** Un enseignant qui a coupé, sur son téléphone, les alertes de remplacement ne
  reçoit plus les offres de remplacement envoyées à toute l'équipe, ni sur son téléphone ni par courriel : il les
  retrouve dans la cloche de l'application. S'il est lui-même concerné (on l'avertit qu'il est en retard, ou une
  séance lui est confiée), il reçoit toujours un courriel. Un enseignant dont le téléphone ne reçoit rien du tout
  reçoit toujours les offres par courriel, comme avant.
- **Ce qui change pour les familles et les enseignants quand une séance est annulée.** Le courriel dit maintenant
  pourquoi, avec la même phrase que l'application (par exemple « La classe est fermée. »). Si vous avez écrit la
  raison vous-même, elle est recopiée telle quelle ; si elle est longue, le courriel en montre le début et un lien
  « Lire la suite » ouvre l'application.
- **Aujourd'hui, aucun enseignant n'a coupé ces alertes** : rien ne change pour personne tant que ce n'est pas le cas.
- **À essayer une fois installé.** Changez l'horaire d'une classe d'essai en écrivant une raison : la famille et
  l'enseignant reçoivent un courriel « Une séance est annulée » qui donne cette raison.
- **Rien à décider.**
