# H16-TER : la somme qui manque à un remboursement se voit, la direction en est avertie, et « J'ai remis la somme » écrit l'apport (19/12/2026)

Lot confié par le pilote le 19/12/2026 (règle 8 de `CLAUDE.md` : décision du pilote, non reposée au directeur), suite
de H16-BIS (`H16BIS-REPRISE.md`, §0 troisième point et §5) et de la règle Q11 du directeur du 18/12
(`DIRECTEUR-2026-12-18-MATIN.md`). Interrompu par erreur puis repris le même jour sur ordre du directeur.
Après le premier rendu, deux décisions du pilote le même jour (règle 8, même branche, même migration non
installée) : « J'ai remis la somme » **écrit** l'apport de la direction dans la trésorerie libre, une seule fois, et
la paie retenue faute d'argent se complète sans autre geste ; la direction reçoit un **avis** (cloche et push, jamais
de courriel, un seul par ligne) quand une somme à remettre naît.

Branche `claude/h16ter-manque-remboursement` (partie de `main` après #1040 ; `main` après #1042, H27-BIS, puis après #1041, H19-G, fusionnés dedans).
Migration `supabase/migrations/20261221200000_h16ter_manque_remboursement.sql`. Scénario
`supabase/tests/scenarios_h16ter_manque_remboursement.sql`. Captures `docs/current/captures/E2E/H16TER/`.

## 0. Ce qui est faux, bloqué, inconnu ou non prouvé

- **Rien n'est installé, rien n'est prouvé en production.** Aucune PR n'est ouverte (le brief le réserve au pilote),
  la migration n'est pas installée. « Fait » attend la preuve du directeur.
- **Le directeur ne pourra pas l'essayer tout de suite.** En production, aucun remboursement n'a jamais manqué
  d'argent (lu le 19/12, lecture seule : 0 audit `tresorerie_remboursement_manque`, 0 transfert
  `h16bis_complement_remboursement`). La liste ne montrera une somme à remettre, et l'avis ne partira, que le jour où
  un remboursement dépassera l'argent des familles et l'argent libre réunis. Aucune reprise de l'existant n'est donc
  nécessaire, et aucune n'est faite.
- **« J'ai remis la somme » écrit de l'argent sur la parole de la direction** (décision du pilote du 19/12, second
  message : « "J'ai remis la somme" ÉCRIT l'apport »). Le geste écrit, une seule fois, un mouvement entrant du montant
  exact de la ligne dans la trésorerie libre (grand livre existant `public.tresorerie_mouvements`, source
  `correction`, règle `h16ter_apport_direction`, sans table nouvelle ni CHECK réécrit pour cela). L'application ne
  voit pas la banque : si la direction touche le bouton sans avoir remis l'argent, les comptes de l'application
  disent un argent qui n'est pas là. Le texte de la confirmation dit ce que le geste écrit ; la double vérification
  est exigée.
- **L'apport ne remonte la trésorerie libre que du montant de la ligne.** Si elle était déjà sous zéro avant le
  remboursement (autres sommes ouvertes, ou ancien calcul horaire), elle peut le rester après le geste : les paies
  qui attendent repartent seulement quand sa part positive les couvre (`private.h16_couvrir`, H16-BIS, inchangé).
  Prouvé dans le sens où elle remonte (-4 $ + 7 $ : une paie de 1,90 $ s'écrit) ; le cas où elle reste sous zéro
  suit la même règle, sans scénario dédié.
- **La paie qui attendait s'écrit dans le geste même**, par la reprise de H16-BIS (la fonction du bouton
  « Réessayer »), et non « au passage suivant » d'une tâche planifiée : il n'existe aucune tâche planifiée qui
  reprenne les paies, la reprise ne partait qu'à l'arrivée d'un paiement de famille. Si la reprise échoue, l'apport
  et la fermeture de la ligne restent écrits, la séance garde sa cause et repart au prochain paiement d'une famille
  ou par le bouton de la direction (même règle que H16-BIS, sans scénario de panne propre à H16-TER).
- **L'avis à la direction : cloche et push, jamais courriel.** Chaque personne de la direction au compte actif (une
  seule en production le 19/12) reçoit un avis par ligne nouvelle, jamais deux (le plancher rejoué n'en écrit pas un
  second, prouvé). La comptabilité ne le reçoit pas (elle lit la liste, ne décide pas). Le push n'est envoyé qu'aux
  téléphones abonnés ; aucun courriel, ni par défaut ni en repli quand le push ne marche pas (l'événement n'est pas
  dans le réglage `courriels.repli_sans_push`, vérifié par le postflight). Le résumé quotidien de DIR-3 n'existe pas
  encore : rien n'y est branché.
- **Le texte du push n'est lu qu'après le redéploiement de la fonction d'envoi des push** (`push-envoi`, qui lit
  `supabase/functions/_shared/push/textes.ts`) : avant, un avis `somme_a_remettre` part avec la phrase générale d'un
  événement inconnu. En espagnol et en portugais, le push et la cloche sont en français (le fichier des textes push
  et l'application ne portent que le français, l'arabe et l'anglais).
- **Le lien de l'avis ouvre « Finance, Paie des enseignants »**, pas directement la feuille « Séances à décider » :
  le bloc « Séances à décider » y est en tête, avec « Voir les sommes à remettre ». Aucune destination nouvelle n'est
  créée.
- **L'avis reste dans la cloche après le geste** : il informe (« une somme manquait »), il n'est pas une tâche « à
  faire » ; il ne se ferme pas tout seul quand la somme est remise. Le rendre « à faire » demanderait de remplacer
  `private.notification_geste_requis` : non fait, non demandé.
- **La comptabilité lit la ligne sans bouton.** Voulu : la liste est ouverte à la direction et à la comptabilité
  (capacité finance de cette liste) ; seule la direction décide (`peutDecider`, inchangé ; le serveur refuse le
  geste à tout autre compte, prouvé).
- **Deux scénarios de la CI sont modifiés** (§4) : `scenarios_h16bis_reprise.sql` (sa section 6.4 comptait la ligne
  de manque parmi les lignes que la reprise groupée doit fermer) et `scenarios_af_liste_blanche_volatiles.sql`
  (la nouvelle fonction du geste rejoint la liste blanche des fonctions qui écrivent). **Mon scénario n'est pas dans
  `ci.yml`** (fichier interdit aux agents) : le pilote l'ajoute.
- **Rejeu local sur Postgres 16** ; la CI tourne sur Postgres 17.
- **L'arabe et l'anglais n'ont pas été relus par une personne qui parle ces langues** (le pilote les relit).
- **Concurrence non prouvée en vrai** : le scénario tourne dans une seule session. Construit pour : deux personnes
  qui touchent le bouton au même instant se suivent (verrou de la ligne, puis verrou de la caisse) ; la seconde lit
  la ligne déjà fermée, reçoit « déjà remise » avec le nom et l'heure de la première, et n'écrit rien ; la clé unique
  du grand livre interdit de toute façon un second apport pour la même ligne.
- **Hérité de H16-BIS, inchangé** : si le plancher est rejoué pour un même remboursement, un second audit
  `tresorerie_remboursement_manque` s'écrit (le transfert, la ligne de la file et l'avis, eux, restent uniques).
  Inoffensif aujourd'hui : le déclencheur ne l'appelle qu'une fois par remboursement.
- **Un remboursement dont le portefeuille est illisible** (cas impossible par les circuits actuels) n'écrit pas de
  ligne dans la file ni d'avis ; la note du transfert et l'audit restent, le remboursement n'est jamais refusé, un
  avertissement va aux journaux du serveur.

## 1. Pour le directeur

**Ce qui change pour vous.** Quand une famille est remboursée et qu'il n'y a plus assez d'argent, ni dans l'argent
des familles ni dans l'argent libre de l'académie, le remboursement part quand même (c'était déjà le cas). Ce qui
est nouveau :

- vous êtes prévenu : une notification dans la cloche et sur votre téléphone (jamais de courriel) dit « Une somme
  manquait pour rembourser une famille : elle est à remettre. Voyez-la dans Finance, Paie des enseignants. » Une
  seule par somme ;
- la somme apparaît dans « Finance, Paie des enseignants, Séances à décider », en tête, avant les séances. Elle dit,
  par exemple : « Remboursement de 12 $ à la famille (son nom), le samedi 19 décembre 2026 à 09:15 : il manquait
  7 $ dans la trésorerie libre de l'académie. Somme à remettre. »

**Votre geste.** Quand vous avez remis cette somme, ouvrez la ligne, touchez « J'ai remis la somme », lisez ce que
fait le geste, puis touchez « J'ai remis 7 $ ». Le bouton montre qu'il attend ; rien n'est annoncé avant la réponse.
Ce geste fait trois choses, une seule fois :

1. il écrit l'arrivée des 7 $ dans l'argent libre de l'académie : son solde remonte de 7 $ ;
2. la ligne dit « Somme de 7 $ remise par (votre nom) le samedi 19 décembre 2026 à 11:30 : apport écrit dans la
   trésorerie libre. », puis sort de la liste ;
3. si la paie d'un enseignant attendait faute d'argent, et que l'argent libre suffit maintenant, elle s'écrit tout
   de suite, sans autre geste : la séance sort de la liste et sa ligne dit « Paie de la séance écrite
   automatiquement le …, à l'arrivée d'un apport de la direction dans la trésorerie libre. »

Si vous touchez deux fois, si la réponse se perd et que vous réessayez, ou si une autre personne de la direction l'a
déjà fait, rien n'est écrit deux fois : l'écran dit « Cette somme était déjà remise : votre appui n'a rien écrit de
plus. », avec le nom et l'heure de la personne qui l'a remise.

**Pour la comptabilité.** Elle voit les mêmes lignes, sans le bouton et sans la notification : seule la direction dit
qu'une somme est remise, avec la double vérification.

**Pour les enseignants.** Une paie qui attendait l'argent de l'académie s'écrit dès que vous avez remis la somme.

**Pour les familles et les élèves.** Rien de visible. Un remboursement accordé part toujours.

**Ce que vous pouvez essayer, une fois installé.** Aujourd'hui, aucune somme n'est à remettre : aucun remboursement
n'a jamais manqué d'argent. Le jour où la notification arrive, ouvrez-la, remettez la somme, touchez « J'ai remis la
somme », puis vérifiez que la ligne dit votre nom, l'heure et l'apport, et qu'elle disparaît de la liste.

**À savoir.** Le bouton croit votre parole : l'application ne voit pas la banque. Ne le touchez qu'une fois la somme
vraiment remise.

## 2. La chaîne du geste (un seul corps)

| Maillon | Avant H16-TER | Après H16-TER | Preuve (scénario) |
| :--- | :--- | :--- | :--- |
| Le remboursement | sort des fonds clients engagés ; complété par la trésorerie libre ; s'il manque encore, part quand même, la trésorerie libre passe sous zéro ; le manque est écrit dans la note du transfert, l'audit `tresorerie_remboursement_manque` et une NOTICE | inchangé ; en plus, une ligne de `public.tresorerie_a_reprendre` : `source_type` `remboursement`, `source_id` le crédit remboursé, raison `remboursement_manque`, `manque_ref_minor` (USD, unité mineure), `manque_rembourse_minor` et `manque_devise` (le remboursement dans sa devise), `manque_foyer` (le foyer du portefeuille), `manque_constate_le` ; une seule par remboursement (clé unique de la file, `ON CONFLICT DO NOTHING`) ; jamais de refus à cause d'elle | §1, §2 (aucune ligne quand la caisse ou la trésorerie libre suffit), §3 (ligne exacte : 1200, USD, foyer, moment ; plancher rejoué : pas de seconde ligne), §4 (seconde famille, 300) |
| L'avis | — | à la naissance de la ligne, dans la même transaction : `private.notifier_direction('somme_a_remettre', {ligne}, '/admin/finance/paie', NULL, 'somme_a_remettre:<ligne>')`, la file existante (`private.push1_ajouter`, une seule notification ouverte par personne, événement et source) ; chaque personne de la direction au compte actif ; jamais la comptabilité ; ni nom ni montant dans l'avis ; push par le déclencheur existant (`private.push_evenements` : catégorie `paiements`, que la personne peut couper) vers les téléphones abonnés ; courriel coupé (`private.notification_courriel` à faux, hors du repli) ; un échec de l'avis n'empêche jamais le remboursement ni la ligne (journal `push1_journaliser`, avertissement) | §3 (deux personnes de la direction : une notification chacune, push en file pour celle dont le téléphone est abonné, `private.push_marche` vrai pour elle seule ; comptabilité, enseignant, famille : rien ; 0 courriel ; plancher rejoué : pas de second avis), §4 (seconde ligne, second avis), §7 (le geste n'en ajoute aucun) |
| L'objet | — | la ligne porte la vérité : ouverte = « à remettre » ; fermée = `traite_le`, `traite_par`, `traite_motif` « Somme remise par (nom) le JJ/MM/AAAA à HH:MI ; apport écrit dans la trésorerie libre. » (fuseau comptable, UTC dit s'il est illisible), `remise_cle`, `manque_apport_id` (le mouvement de l'apport) ; la contrainte `tresorerie_a_reprendre_manque_check` interdit tout autre état (décision, abandon, fermeture par le système, fermeture partielle, fermeture sans apport) | §7, §8 (cinq violations refusées) |
| La liste | `public.paie_seances_a_regler()` : séances et examens | même fonction, une clé de plus, `manques` : les lignes ouvertes, de la plus ancienne à la plus récente ; même porte (direction et comptabilité ; `peutDecider` pour la direction seule) ; lire n'écrit rien | §5 (direction, comptabilité, direction en aal1 : lecture ; enseignant, famille, anonyme : refus 42501 ; aucune ligne, aucun audit écrits par la lecture) |
| L'écran | « Séances à décider » : séances | le bloc s'affiche s'il y a une séance **ou** une somme ; son résumé dit les sommes avant les séances ; la feuille montre les sommes en tête (phrase, aucun bouton plein sur la liste), puis les séances ; l'introduction des sommes ne s'affiche que s'il en reste une ouverte | test widget (bloc : sommes seules, sommes et séances, rien ; liste : ordre, phrase, aucun bouton plein ; comptabilité : sans geste) ; captures `h16ter_liste_*` |
| Le geste | — | `public.paie_remboursement_somme_remise(p_ligne, p_cle_idempotence)` : garde `private.h1s_garde_decision()` (direction, compte valide, double vérification aal2, sinon 42501) ; ligne verrouillée ; une ligne qui n'est pas une somme à remettre : 22023 `manque_introuvable` ; ligne déjà fermée : rend la ligne telle qu'elle est (qui, quand) avec `deja` vrai, n'écrit rien, sans erreur | §6 (direction en aal1, comptabilité, enseignant, famille, anonyme, paramètres absents, ligne inexistante, ligne de séance : tous refusés, rien n'est écrit) |
| L'attente | — | « J'ai remis la somme » ouvre la confirmation ; « J'ai remis 7 $ » montre son attente (`ActionPrincipale`, `libelleAttente`) ; aucun succès avant la réponse ; la même clé est reprise à chaque nouvel essai | test widget (Completer : attente, puis vérité) ; capture `h16ter_decision_*` |
| Le résultat | — | la phrase vraie s'affiche sur la ligne (« Somme de 7 $ remise par … le … : apport écrit dans la trésorerie libre. ») ; la liste est relue ; la ligne sort de la file ; réponse `deja` : aucune réussite, la phrase « Cette somme était déjà remise : votre appui n'a rien écrit de plus. » et la vérité du serveur (qui, quand), plus de bouton | test widget (réussite ; « déjà remise ») ; capture `h16ter_remise_*` ; §8 |
| L'audit | — | une ligne `tresorerie_remboursement_somme_remise` (montant, devise, remboursement, clé, apport) ; rejouer n'en écrit pas une seconde | §7 |
| L'argent | — | dans la même transaction, une seule fois : un mouvement entrant dans `tresorerie_libre`, du montant exact de la ligne (`manque_ref_minor`, USD), source `correction`, règle `h16ter_apport_direction`, `source_id` le numéro de la ligne, motif et note, `cree_par` la personne ; la clé unique du grand livre `(source_type, source_id, regle, coffre, sens)` interdit un second apport ; aucun montant saisi | §7 (un apport de 700, par la direction, au moment du geste ; la trésorerie libre reçoit exactement avant + 700) ; §8 (seconde somme : avant + 300 exactement, aucune paie n'attend) |
| La paie qui attendait | une paie retenue faute d'argent ne repartait qu'à l'arrivée d'un paiement de famille dans les fonds clients engagés (déclencheur H16-BIS) | après l'apport, dans le même geste : `private.h16bis_reprendre_paies(apport, 'apport_direction')` (la reprise de H16-BIS, la fonction du bouton « Réessayer », de la plus ancienne à la plus récente, jusqu'au manque) ; sa ligne dit « Paie de la séance écrite automatiquement le …, à l'arrivée d'un apport de la direction dans la trésorerie libre. » ; une ligne d'audit `tresorerie_seance_reprise_auto` (origine : l'apport) ; son échec n'annule ni l'apport ni la fermeture ; la réponse du geste dit `seancesPayees` | §7 (trésorerie libre à -4 $ : la paie de 1,90 $ attend ; geste de 7 $ : la paie s'écrit, la trésorerie libre vaut -4 + 7 - 1,90 = 1,10 $ ; fonds clients engagés à 0) |
| Les autres circuits | — | la reprise groupée de la direction ne ferme pas une somme à remettre ; « abandonner » est refusé par la contrainte (23514) ; les décisions de montant ne la visent pas (22023) ; une écriture directe par un compte n'aboutit pas (RLS, 0 ligne ou refus) : un seul circuit pour la fermer | §8 |
| Les échecs | — | réponse perdue : « Ce n'est pas confirmé : la demande n'est peut-être pas parvenue jusqu'à Rewayah. Réessayez : le même geste ne s'écrit jamais deux fois. » ; 42501 : « Seule la direction dit qu'une somme est remise, avec la double vérification… » ; 22023 : « Cette somme n'est plus à remettre… Revenez à la liste pour la relire. » ; jamais « la connexion » | test widget (quatre cas, « déjà remise » compris) |
| Où l'on se retrouve | — | dans la même feuille « Séances à décider », sur la liste relue ; aucun changement de contexte | test widget |
| Réglage | — | aucun : rien n'est chiffré (aucun seuil, aucun délai) ; aucun réglage existant n'en parle, aucun n'est créé | — |

## 3. Migration

`supabase/migrations/20261221200000_h16ter_manque_remboursement.sql`, md5 du fichier
`7582766dc1121a96cf24746669563fa3` (la version poussée avant les décisions du pilote sur l'apport et l'avis,
`63c1411b…`, n'a jamais été installée : même numéro, fichier remplacé) ; ASCII ; aucun `BEGIN`/`COMMIT` de premier
niveau ; rejouable (appliquée deux fois de suite sans erreur, sur la base neuve et sur une base dont la contrainte
des notifications a l'ordre de la production) ; aucune ligne existante modifiée ni supprimée à l'installation.

**Mots d'effacement : exactement deux, chacun la réécriture d'un CHECK** (seule exception admise par
`supabase/CLAUDE.md`) :

```
ALTER TABLE public.tresorerie_a_reprendre
  DROP CONSTRAINT IF EXISTS tresorerie_a_reprendre_raison_check,
  ADD CONSTRAINT tresorerie_a_reprendre_raison_check CHECK (raison = ANY (ARRAY[ ...les 9 raisons en place..., 'remboursement_manque']))

-- dans un bloc DO, la contrainte en place relue (modele 20261218600100 et 20261219400000) :
'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = ANY (ARRAY[%L]))) NOT VALID'
-- puis VALIDATE CONSTRAINT
```

0 `DELETE`, 0 `TRUNCATE`, aucun autre `DROP`.

**Deux lignes de réglage ajoutées** (aucune donnée de personne ; `ON CONFLICT DO NOTHING`) :
`private.notification_courriel ('somme_a_remettre', '*', false)` (jamais de courriel) et
`private.push_evenements ('somme_a_remettre', 'paiements', NULL)` (le push, dans la catégorie des paiements).

**Ajouts** : sept colonnes nullables sur `public.tresorerie_a_reprendre` (`manque_ref_minor`,
`manque_rembourse_minor`, `manque_devise`, `manque_foyer` avec clé étrangère vers `households`, `manque_constate_le`,
`remise_cle`, `manque_apport_id` avec clé étrangère vers `tresorerie_mouvements`) ; la contrainte
`tresorerie_a_reprendre_manque_check` (une ligne fermée porte son apport) ; RLS déjà active, politique de lecture
finance inchangée. Aucune table nouvelle : l'apport passe par le grand livre existant (source `correction`, admise
avec un motif ; aucun CHECK du grand livre n'est réécrit).

**Trois fonctions remplacées, deux nouvelles.** Empreintes `md5(prosrc)` (« avant » relues en production le 19/12,
lecture seule, identiques à une base neuve rejouée depuis `main` ; le bloc 0 refuse d'installer sur un autre corps) :

| Fonction | Avant | Après |
| :--- | :--- | :--- |
| `private.h16bis_couvrir_remboursement(bigint,text)` (la ligne, puis l'avis) | `a4623897b8c0233175040bbca8c423ab` | `5599833a125806ad63e84107be45cc4c` |
| `private.h16bis_reprendre_paies(uuid,text)` (corps recopié ; une phrase de plus : « à l'arrivée d'un apport de la direction ») | `e9dc38cece07503eee3a5e30967a90f9` | `6fc7729d86d65168c81372cd0a103062` |
| `public.paie_seances_a_regler()` | `3aa8b424055e6859354d93dd2837fd6c` | `bb5b43428d983fd26b24a0c61273389b` |
| `private.h16ter_manque_json(bigint)` | (nouvelle) | `63c8bc37af61ecf7839674b04106042a` |
| `public.paie_remboursement_somme_remise(bigint,uuid)` (le geste : l'apport, la ligne, l'audit, la reprise) | (nouvelle) | `f4b4f0d73af9dfd86b673d08cbafd944` |

Fonctions appelées sans être touchées (préflight : présentes ; `notifier_direction` relue en production,
`3fc371bc5e3030368a30dee8c38e7352`) : `private.notifier_direction`, `private.push1_journaliser`,
`private.h16_fonds_actuel`, `private.h1s_traiter_seance`, `private.h1s_deja_payee`, `private.h1s_garde_decision`.

Contraintes, `md5(pg_get_constraintdef)` :

| Contrainte | Avant | Après |
| :--- | :--- | :--- |
| `tresorerie_a_reprendre_raison_check` | `eb7d258407803c5d9f934aefe25fb64d` (production et base neuve) | `69087b756887bd1634e202cb58afa6a8` |
| `tresorerie_a_reprendre_manque_check` | (nouvelle) | `c6dda4d5ad42086adc29634ff74b6719` |
| `notifications_evenement_check`, production | `0fb27b194a96ce35f06fd865492d2df8` | `d3d71c61bddbc49b15c644e7f79c85ab` (calculé sur une base locale dont la contrainte a été réécrite au texte exact de la production, puis la migration appliquée) |
| `notifications_evenement_check`, base neuve | `822a9f163a7e9fe1390e2ad2c85f3dd5` | `f661d5b7f0d68870f357a33a621fbced` |

Les deux « avant » de la contrainte des notifications diffèrent par l'ordre seulement (la production a reçu
`push_essai` avant les trois événements de H13) : mêmes 98 événements. La migration relit la contrainte en place et
n'exige que sa forme, pas son empreinte ; le postflight vérifie qu'elle contient `somme_a_remettre` et des
événements anciens.

**Droits** : les trois fonctions privées (`couvrir`, `reprendre`, `manque_json`) appartiennent à `postgres`, aucun
droit pour `PUBLIC`, `anon`, `authenticated`, `service_role` ; les deux fonctions publiques : `EXECUTE` pour
`authenticated` seulement (retiré à `PUBLIC` et `anon`). Le postflight vérifie chaque empreinte, les colonnes, les
trois contraintes, le routage de l'avis (push oui, courriel non, hors du repli), que la reprise à l'arrivée d'un
paiement reste branchée, et chaque droit par `has_function_privilege`.

## 4. Preuves locales

- **Rejeu complet** (Postgres 16, base neuve, lancé seul) : `stub_auth.sql` sans les `create role`, les 778
  migrations, les 287 scénarios de `ci.yml` dans l'ordre (`main` après #1041, H19-G), puis
  `scenarios_h16ter_manque_remboursement.sql` : **288 scénarios, 0 échec**. Le scénario H16-TER : 37 vérifications
  vertes et sa ligne finale ; rejoué aussi sur la base à la contrainte de production (37 vertes, et
  `scenarios_h16bis_reprise.sql` vert). Rappel : le cas « K-mesure » de `scenarios_cy_s1.sql` mesure des temps de
  réponse ; un rejeu lancé pendant les tests Flutter l'avait fait échouer une fois (machine chargée), il passe seul.
- **Ce que prouve le scénario, demandé par le pilote** : manque → trésorerie libre sous zéro (-4 $) et paie de la
  séance non écrite (1,90 $ dus, en attente) ; geste → un apport de 7 $ (le montant de la ligne), la trésorerie libre
  reçoit exactement avant + 7 $, la paie s'écrit dans le même geste (sa ligne le dit, audit d'origine « apport »),
  solde final 1,10 $ ; second geste avec la même clé, puis par une autre personne de la direction avec une autre clé
  → `deja` vrai, mêmes qui et quand (la première personne), aucun apport, audit, paie, ligne ni avis de plus ;
  seconde somme sans paie en attente → trésorerie libre avant + 3 $ exactement. L'avis : une notification par
  personne de la direction et par ligne, push en file seulement pour le téléphone abonné, rien pour la
  comptabilité, l'enseignant, la famille, 0 courriel, pas de second avis quand le plancher est rejoué.
- **Scénarios de la CI modifiés** (inchangés depuis le premier rendu) :
  - `scenarios_h16bis_reprise.sql`, section 6.4 : « la reprise groupée ferme les deux lignes » comptait toutes les
    lignes `remboursement` ouvertes ; elle compte maintenant celles qui ne sont pas des sommes à remettre
    (`AND q.raison <> 'remboursement_manque'`), puisque la reprise groupée ne doit jamais fermer une somme à remettre.
    Une affirmation H16-TER est ajoutée : les sommes ouvertes de ce scénario valent exactement `[440, 700]`.
  - `scenarios_af_liste_blanche_volatiles.sql` : `paie_remboursement_somme_remise(bigint,uuid)` ajoutée à la liste
    blanche des fonctions qui écrivent, avec un commentaire.
- **Textes push** : `supabase/functions/_shared/push/textes.ts` (`somme_a_remettre`, français, arabe, anglais ; ni nom
  ni montant) et la liste `H16TER` de `push_test.ts` : `deno test` 41 réussis, 0 échec (longueurs, mots interdits,
  chaque événement a son texte).
- **Flutter** : `dart analyze --fatal-infos` propre ; `h16ter_somme_a_remettre_test.dart` : 13 tests verts (dont
  « déjà remise » : aucune réussite, la phrase, la vérité du serveur, plus de bouton ; le décodage de `deja` et
  `seancesPayees` ; l'avis connu, sa page atteignable, son texte en français, anglais et arabe, sans montant) ;
  `test/features/admin_finance`, `test/features/notifications`, `test/features/finance_recette`,
  `test/features/comptable`, `test/capture/h13_contestation_capture_test.dart` et
  `test/core/reseau/etat_sans_donnees_test.dart` ensemble, sur l'arbre commité : 1066 réussis, 829 sautés (captures
  sans `CAPTURE_DIR`), 0 échec ; `verifier_jetons`,
  `verifier_branchement`, `verifier_conversations`, `trier_libelles_sources --verifier`, `verifier_revue` (règles de
  la CI) : sans remarque ; `dart run slang` stable.
- **Captures** (vraies polices, 1280 et 1440, français et arabe) : `docs/current/captures/E2E/H16TER/`,
  `h16ter_liste_*` (la liste), `h16ter_decision_*` (la confirmation, qui dit l'apport), `h16ter_remise_*` (la ligne
  fermée, « apport écrit dans la trésorerie libre » ; la séance qui attendait est payée et sort de la liste).

## 5. Fichiers

- `supabase/migrations/20261221200000_h16ter_manque_remboursement.sql` (nouveau)
- `supabase/tests/scenarios_h16ter_manque_remboursement.sql` (nouveau, hors CI, au pilote)
- `supabase/tests/scenarios_h16bis_reprise.sql`, `supabase/tests/scenarios_af_liste_blanche_volatiles.sql` (dans la
  CI, §4)
- `supabase/functions/_shared/push/textes.ts`, `supabase/functions/_shared/push/push_test.ts` (le texte du push ;
  la fonction `push-envoi` est à redéployer pour qu'il soit lu)
- `lib/core/capacites/port_reglages_paie.dart` (`SommeARemettre` : `deja`, `seancesPayees`), 
  `lib/core/capacites/reglages_paie_supabase.dart` (appel et décodage)
- `lib/core/capacites/notifications_supabase.dart` (événement connu, accès finance),
  `lib/features/notifications/contenu_notification.dart` (le texte de la cloche)
- `lib/features/admin_finance/somme_a_remettre.dart` (nouveau : la ligne et la confirmation, « déjà remise »),
  `lib/features/admin_finance/seances_paie_a_decider.dart` (le bloc et la feuille),
  `tool/nouveaux_fichiers_autorises.txt` (une ligne)
- `assets/i18n/{fr,en,ar}.i18n.json` (`admin.finance.seancesPaie.manque.*`, dont `deja` et `notification`),
  `lib/core/i18n/strings_*.g.dart` (régénérés), `tool/libelles_sources.json`
- `test/features/admin_finance/h16ter_somme_a_remettre_test.dart`, `test/features/admin_finance/h16ter_capture_test.dart`
  (nouveaux) ; faux ports complétés dans cinq tests existants (`remettreSomme`)
- `docs/current/captures/E2E/H16TER/` (12 captures), ce compte rendu, `docs/current/REGISTRE-LOTS.md`
