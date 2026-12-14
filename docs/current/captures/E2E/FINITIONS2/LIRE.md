# FINITIONS2 (14/12/2026) : les restes de #963 et #960

**État : codé, non prouvé.** Aucune migration. « Fait » ne se dira qu'après la preuve du directeur en production.

## 1. Hors connexion, la vraie raison d'une ligne sans geste

`volet_eleve.dart` et `tete_dossier.dart` disaient « Ce geste sera possible quand la connexion reviendra. » dès qu'on
était hors connexion, même pour un compte sans le droit du geste : le retour du réseau n'y aurait rien changé. Désormais :

| Compte | En ligne | Hors connexion |
| :--- | :--- | :--- |
| A le droit (`classesPlacer` pour la classe, `comptesCorriger` pour la photo) | Le bouton | « Ce geste sera possible quand la connexion reviendra. » |
| N'a pas le droit | « Ce geste n'est pas ouvert à votre compte. » | « Ce geste n'est pas ouvert à votre compte. » |

Chaque ligne suit son propre droit (un compte qui place sans corriger voit la connexion sur la classe, le refus sur la
photo). Tests : `test/features/admin_eleves/manques_gestes_test.dart` (volet), `test/features/admin_personnes/dossier_eleve_test.dart`
(tête du dossier, hors connexion avec et sans les droits ; la ligne hors connexion n'y avait aucun test).

## 2. « Relancer la famille » hors connexion, rien de lu

Avant : « La famille pourra être relancée quand la connexion reviendra. » (affirmatif : on ne sait pas si elle pourra
l'être). Désormais, sur le modèle de la phrase de lecture : « Hors connexion : le bouton apparaîtra quand la connexion
reviendra, si la famille peut être relancée. » (fr, en, ar).

## 3. Le gabarit de la ligne d'un élève, gardé par un test

`panneau_decision.dart` : un test (fr et ar) échoue si la ligne « Prénom : résultat » est écrite en dur au lieu de
`ge.placement.ligneEleve` (contre-épreuve faite : une chaîne en dur fait échouer le cas arabe).

## 4. « Refusé avec le paquet » sur la ligne d'un seul élève

« Refusé avec le paquet : cet élève n'a pas été placé, il attend toujours une classe. » (au lieu de « rien n'a été
placé »). Anglais aligné ; l'arabe disait déjà « لم يُوضع ».

## 5. Au téléphone, l'avis du geste ne couvre plus la première ligne

Après un placement par lots puis « Fermer », l'avis (« Placement fait en partie… », un échec qui reste jusqu'à sa croix)
se posait sous la file, la recherche et les filtres, donc sur le nom et la case de la première demande. La règle
(CONTRAT-COMPORTEMENT §2) : l'avis en haut, par-dessus, jamais sur le contenu, et il ne pousse rien.

Correction : la couche des avis mesure la hauteur de l'avis à l'écran (`HauteursAvis`, `MesureAvis`), et la page des
inscriptions, au téléphone, garde juste sous ses contrôles la place de l'avis de **son propre** geste (`PlaceAvis`)
tant qu'il est affiché ; elle se referme avec lui. Un avis venu d'ailleurs (nouveau message, réseau coupé) n'y prend
aucune place. Au bureau, rien ne change (l'avis reste dans la bande du haut).

Ce qui reste vrai : la liste descend de la hauteur de l'avis quand il apparaît (au retour de la page du placement, au
même moment que la liste) et remonte quand il part (croix, ou six secondes pour une réussite). Si la page a défilé,
l'avis remonte en haut de l'écran et couvre ce qui y est, comme partout ailleurs. La page des demandes de créneaux a
le même défaut au téléphone et n'est pas touchée ici.

Test : `inscriptions_page_test.dart`, groupe « avis du placement par lots au téléphone » (390, LTR et RTL : l'avis ne
couvre ni le nom ni la case de la première ligne ; la croix referme la place). Contre-épreuve faite : sans `PlaceAvis`,
les deux cas échouent.

## 6. `famille_manques` reçue par l'élève adulte : RETIRÉ de cette PR (pilote, 14/12)

Le vérificateur indépendant a trouvé deux défauts bloquants à la version d'abord écrite (migration `portee`), retirée :
1. La phrase à la deuxième personne promettait « Vous pouvez la terminer depuis votre accueil » en ouvrant `/eleve` ;
   or l'accueil de l'élève adulte (`accueil_adulte_page.dart`) n'offre aucun chemin vers le questionnaire
   (`/tuteur/parcours/<id>`) qui termine la fiche (`onboarding_fait_le`). Promesse fausse.
2. Un adulte inscrit pour lui-même garde `profiles.role = guardian` (0052) : il est prévenu comme tuteur, `portee` restait
   `foyer`, et la troisième personne aussi. Le cas habituel n'était pas corrigé.

À reprendre dans un lot à part, dans l'ordre : d'abord donner à l'accueil de l'élève adulte (ou au titulaire adulte) le
chemin réel vers sa fiche ; puis fonder la portée sur le destinataire (le titulaire adulte lui-même, même `guardian`) ;
enfin seulement écrire la phrase. Même défaut : `whatsapp_demande` (LOT 5A) envoie aussi `/tuteur` à l'élève adulte.

## 7. Captures (R3)

Polices réelles, données fictives (« Famille Exemple », Yasmine, Adam, Sara, Nour Exemple), 390 et 1280, français et
arabe.

| Fichier | Produit par | Ce qu'il montre |
| :--- | :--- | :--- |
| `finitions2_avis_avant_{fr,ar}_{390,1280}.png` | `test/features/admin_inscriptions/inscriptions_page_test.dart`, avant la correction (`--dart-define=ETAPE_CAPTURE=avant`) | À 390, l'avis couvre le nom et la case de la première ligne |
| `finitions2_avis_apres_{fr,ar}_{390,1280}.png` | idem, après | À 390, la ligne commence sous l'avis ; à 1280, rien ne change |
| `finitions2_hors_ligne_droits_{fr,ar}_{390,1280}.png` | `test/features/admin_eleves/manques_gestes_test.dart` | Hors connexion, tous les droits : la photo et la classe disent la connexion ; la relance, la phrase conditionnelle |
| `finitions2_hors_ligne_sans_droit_{fr,ar}_{390,1280}.png` | idem | Hors connexion, sans droit : la photo et la classe disent le refus de droit |

Commandes : `CAPTURE_DIR=<ce dossier> flutter test --no-pub test/features/admin_inscriptions/inscriptions_page_test.dart
--plain-name "captures FINITIONS2"` et `CAPTURE_DIR=<ce dossier> flutter test --no-pub
test/features/admin_eleves/manques_gestes_test.dart --plain-name "captures FINITIONS2"`. Une capture prouve le rendu
d'un état simulé, pas le geste en production. Sur les captures du volet à 390, l'avis « Réseau coupé » couvre le haut du
volet monté seul dans le banc de test (sans les contrôles d'une page) : hors du périmètre de ce lot.
