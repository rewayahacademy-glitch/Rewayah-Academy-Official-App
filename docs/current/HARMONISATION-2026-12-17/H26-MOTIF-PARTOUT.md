# H26 : la raison d'une annulation se lit partout (18/12/2026)

Lot H26 du pilote, suite d'ELV-2-BIS (`ELV2-SALLE-ATTENTE.md`, son « NON FAIT »). Branche `claude/h26-motif-partout`,
poussée ; la PR est à ouvrir par le pilote. **Aucune migration** : les deux colonnes du motif posées par ELV-2-BIS
(`motif_annulation`, `motif_annulation_code`, dernières colonnes de `mes_seances_v` et `mes_seances_enseignant_v`)
suffisent ; aucune vue n'est touchée. Captures avec les vraies polices :
`docs/current/captures/E2E/h26-motif-partout/` (24 images : 4 écrans, 390, 1280 et 1440, français et arabe).

## 0. Ce qui est faux, pas fait ou non prouvé

- **Rien n'est prouvé en production.** Le lot s'appuie sur ELV-2-BIS (fusionné dans `main` par la PR #1036, migration
  installée le 18/12) ; « fait » attend l'essai du directeur (§1).
- **La page Classe de l'enseignant ne montrait jamais une séance annulée, et ce n'était pas une valeur « figée » à
  brancher.** La carte de la prochaine séance lit l'horloge de la Classe, qui ne rend que les séances vivantes et
  saute un créneau déjà occupé par une séance, même annulée ; cette carte ne peut donc jamais être « annulée »
  (le drapeau `seanceAnnuleeProvider` reste à `false` parce que la donnée n'y arrive jamais). Brancher ce drapeau
  n'aurait rien changé. La correction ajoute, au-dessus de cette carte, les séances annulées qui tombent avant la
  prochaine séance vivante, lues dans les séances de l'enseignant (§2.2). Le drapeau et la phrase « Motif non
  communiqué » écrite en dur dans `CarteSession` restent du code mort : ils ne sont pas supprimés (hors de mon fichier,
  utilisés aussi par l'Espace Classe de la famille et par la démonstration).
- **Ce que je n'ai pas pu brancher, faute de donnée** (détail §3) : l'historique de l'élève adulte et l'historique des
  points de séance ne contiennent aucune séance annulée (le serveur ne rend que les séances tenues) ; la notification
  « séance annulée » ne porte pas le motif (elle part du serveur, zone `supabase/functions/` d'un autre agent ; et une
  notification informe, le motif se lit sur la séance) ; la page « Classes » de l'enseignant saute les séances
  annulées (elle montre la prochaine vivante).
- **La suite complète des tests n'a pas tourné d'un seul trait** (redémarrage de la machine) : tous les fichiers de
  tests qui importent un fichier touché sont verts, aucun échec ailleurs dans ce qui a tourné ; le reste est laissé à
  la CI de la PR (§5).
- **Les textes nouveaux n'ont été relus ni par le directeur ni par un arabophone** : une seule clé nouvelle,
  `historique.seances.etatAvecMotif` (« {état} : {motif} », lue par le lecteur d'écran), en français, anglais et
  arabe. L'application n'a pas d'espagnol ni de portugais.
- **Un texte libre de la direction reste dans sa langue d'origine** (règle d'ELV-2-BIS) : en arabe, un motif écrit en
  français s'affiche en français, replié de gauche à droite (captures `*_ar`).

## 1. Pour le directeur

**Ce qui change**

1. **Les familles, dans l'Historique** : sous « Cours annulé », la liste dit maintenant pourquoi, en quatre lignes au
   plus (par exemple « L'accès à cette classe était suspendu : pas de remplacement ni de report. »). Le texte entier
   reste dans le détail de la séance, qu'on ouvre en touchant la ligne. Sans raison connue, la ligne reste comme avant.
2. **Les élèves, dans « Ma classe »** : sous la pastille « Cours annulé », la raison, en deux lignes, puis « Lire la
   suite » si elle est longue. Un enfant (Interface guidée, ou élève connu comme mineur) lit la phrase qui le tutoie, sans mot
   d'argent.
3. **Les enseignants, sur la page d'une de leurs classes** : quand une séance à venir est annulée avant la prochaine
   séance, une carte grise « Annulée » apparaît au-dessus de la prochaine séance : le jour et l'heure barrés, et la
   raison, dans les mots de l'enseignant (« Aucun élève de la classe ne pouvait entrer (accès suspendu) : pas de
   remplacement ni de report. »). Sans raison écrite : « Motif non communiqué », ou, après une absence déclarée sans
   remplaçant, « Aucun remplaçant trouvé · séance non facturée » (la même phrase que dans Aujourd'hui). Si la classe
   est fermée, seule la plus proche s'affiche.
4. **Les enseignants qui ouvrent la salle d'une séance annulée** : au lieu de « Ce cours ne vous est pas ouvert en ce
   moment », ils lisent « Cette séance est annulée. » et la raison.

**Ce que vous pouvez essayer** (après fusion) : annulez une séance à venir d'une classe avec un motif écrit (réglages
de la classe), puis ouvrez la classe côté enseignant ; côté famille, regardez l'Historique d'une séance annulée passée.

**Rien à décider.**

## 2. La chaîne de chaque point

Règle 4 (la vérité d'un geste s'écrit sur l'objet, la même partout) : chaque écran lit la même phrase, choisie à un
seul endroit, `MotifAnnulation.phrase(pour:)` (`lib/core/seance_annulee/motif_annulation.dart`, ELV-2-BIS), selon
le lecteur (enseignant, famille, enfant). Règle 7 : un texte long se replie (`TexteToutLire.portion`).

### 2.1 Historique de la famille (liste)

Serveur `mes_seances_v` (colonnes du motif, ELV-2-BIS) → `Seance.motifAnnulation` (lecture `select()` existante) →
`SuiviFoyerPage._ligne` : pour une séance au statut « annulé », `phrase(pour: famille)` → `EntreeHistorique.raison` →
`LigneHistorique` pose la pastille puis `LigneRaisonSeance` (quatre lignes, comme une portion de la règle 7, points de suspension : une raison connue s'y lit en entier à 390) sous elle, dans les
trois mises en page (table à 1440, téléphone empilé, téléphone à droite). Le libellé du lecteur d'écran de la ligne
devient « Séance du …, …, Cours annulé : {raison} » (clé `historique.seances.etatAvecMotif`). Le détail (ELV-2-BIS)
garde le texte entier ; la ligne entière est le bouton qui l'ouvre, donc pas de « Lire la suite » dans la ligne
(jamais un bouton dans un bouton). Sans motif : rien de plus, comme le détail.

### 2.2 Page Classe de l'enseignant

Serveur `mes_seances_enseignant_v` (colonnes du motif) → `seancesEnseignantProvider` (déjà lu par la page) →
`seancesAnnuleesAvantProchaine` (pure : séances de la Classe, pas finies, annulées ou annulées tard, avant la
prochaine vivante ; sans vivante, la plus proche seule) → `SeancesAnnuleesClasse`
(`lib/features/fiche_groupe/seances_annulees_classe.dart`, nouveau, autorisé dans
`tool/nouveaux_fichiers_autorises.txt`) : une carte à surface enfoncée (`surfaceCarteSeance`), `PastilleEtatSeance`
« Annulée », puis pour chaque séance la date et l'heure barrées (`TexteHeureSeance`, une seule annonce) et
`LigneRaisonSeance` repliable. La raison : `raisonAnnulationEnseignant` (nouvelle, dans `motif_annulation.dart`) :
le motif d'abord, sinon « Aucun remplaçant trouvé · séance non facturée » si l'enseignant a déclaré son absence sans
remplaçant (`etatsAbsenceProvider`), sinon « Motif non communiqué » ; c'est la règle de la carte d'Aujourd'hui, que
je n'ai pas touchée (zone d'un autre agent). Posée dans `fiche_groupe_page.dart` en tête de la colonne de la Classe,
16 points au-dessus de la carte de séance (K-55) ; rien, ni carte ni écart, sans séance annulée.

### 2.3 Salle refusée à l'enseignant

Fonction de jeton → motif de refus `annulee` (`motif_refus_salle`, aussi pour l'enseignant de la séance) →
`SallePage._motifImpasse` : pour un compte enseignant, la séance est cherchée dans `seancesEnseignantProvider`, et la
phrase vient de `raisonAnnulationEnseignant` puis `phraseRaisonEtSuite` (une ligne) → `_Impasse._ditAcces`
(ELV-2-BIS) rend « Cette séance est annulée. » et la raison. L'attente de l'élève (`salle_etat_attente`, que le
serveur refuse à l'enseignant) n'est plus demandée pour lui. Séance absente de ses séances (une autre classe) : la
phrase d'avant.

### 2.4 « Ma classe » de l'élève

Serveur `mes_seances_v` → `Seance.motifAnnulation` → colonne « Présence » de `SuiviElevePage` : sous la pastille
« Cours annulé », `LigneRaisonSeance(repliable, deux lignes)`, avec « Lire la suite » si le texte est long (la ligne
n'est pas un bouton). Lecteur : enfant si Interface guidée ou âge à tutoyer (`portAgeEleveProvider`), sinon famille ;
la règle de l'Accueil de l'élève (ELV-2-BIS). La table à 1440 et les cartes au téléphone sont vérifiées par les tests.

### 2.5 Composants partagés

`TexteToutLire.portion(lignesRepliees:)` et `LigneRaisonSeance(lignesMax:)` : un nombre de lignes plus petit pour une
ligne de liste ; sans ce paramètre, rien ne change pour les écrans d'ELV-2-BIS.

## 3. Le ratissage : chaque écran qui dit « Annulée » ou « Motif non communiqué »

Recherche : `EtatPastilleSeance.annulee`, `motifNonCommunique`, `historique.etat.annule`, `estAnnulee`,
`SortDuCours.annule` dans `lib/`, et les textes « annulé(e) » de `assets/i18n/fr.i18n.json`.

| Écran | Rôle | État après H26 | Pourquoi |
| :--- | :--- | :--- | :--- |
| Aujourd'hui, carte de séance et cours annulé (`journee_page.dart`) | enseignant | branché par ELV-2-BIS | non touché (zone d'un autre agent) |
| Historique, liste (`suivi_foyer_page.dart`, `composants_historique.dart`) | famille | **branché (H26)** | §2.1 |
| Historique, détail (`detail_seance_page.dart`) | famille | branché par ELV-2-BIS | |
| « Ma classe » (`suivi_eleve_page.dart`) | élève | **branché (H26)** | §2.4 |
| Page Classe (`fiche_groupe_page.dart`) | enseignant | **branché (H26)** | §2.2 |
| Salle refusée (`salle_page.dart`) | enseignant | **branché (H26)** | §2.3 |
| Salle refusée, pancarte (`salle_page.dart`, `scene_classe.dart`) | élève, tuteur | branché par ELV-2-BIS | |
| Accueil, bloc séance, dernière séance (`bloc_seance.dart`, `ligne_derniere_seance.dart`) | famille | branché par ELV-2-BIS | |
| Classe, carte et planning (`carte_seance_classe.dart`, `planning_classe_page.dart`) | famille | branché par ELV-2-BIS | |
| Accueil (`accueil_eleve_page.dart`) | élève | branché par ELV-2-BIS | |
| Sélecteur de profils de l'accueil (marque « annulée » sur l'avatar) | famille | non branché | pas de place sous un avatar ; le bloc de séance juste dessous dit la raison |
| Carte de séance de l'Espace Classe (`carte_session.dart`), Accueil accessibilité, Accueil et Ma classe de l'élève adulte | tous | non branché | la carte lit l'horloge de la Classe, qui ne rend jamais une séance annulée ; « Motif non communiqué » écrit en dur y est du code mort |
| Historique de l'élève adulte (`historique_seances_adulte_page.dart`) | élève adulte | non branché | le serveur (`seances_passees_eleve_adulte`) ne rend que les séances tenues |
| Historique des points de séance (`historique_seances.dart`) | élève, famille, enseignant | non branché | le serveur ne rend que les séances qui ont un point |
| Page « Classes » de l'enseignant (`mes_classes_page.dart`) | enseignant | non branché | montre la prochaine séance vivante, saute les annulées ; la page de la classe dit la raison |
| Bloc d'observation de la classe (`bloc_observation_classe.dart`) | famille | non branché | dit « séance non tenue » ; la raison est dans la carte de séance, au-dessus |
| Notification « séance annulée » (`contenu_notification.dart`) | tous | non branché | le motif n'est pas dans ses paramètres (serveur, `supabase/functions/`, zone d'un autre agent) ; une notification informe, la raison se lit sur la séance |
| Déclaration d'absence, remplacement (`absence_remplacement_vue.dart`) | enseignant | non touché | zone d'un autre agent |
| Planning de la direction (`planning_libelles.dart`), dossier de la classe | direction | non branché | autre source (direction), hors du périmètre du lot ; la direction écrit le motif elle-même |
| Visite du contrôleur (`controle_page.dart`) | contrôleur | non branché | sa phrase couvre « annulée ou confiée à un autre contrôleur » ; sa source ne porte pas le motif |
| Galerie, démonstration (`catalogue_galerie.dart`, `classe.entree.demo`) | outils de développement | non branché | absents de la production |

## 4. Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase qui le demande |
| :--- | :--- | :--- |
| Ligne annulée de l'Historique (famille) | pastille seule → pastille, puis la raison en quatre lignes au plus | pilote, 18/12 : « Les listes de l'historique des séances […] affichent, en une ligne courte, la raison d'une séance annulée » ; directeur, 13/12 : « la vérité d'un geste s'écrit sur l'objet, la même partout » |
| Colonne « Présence » de « Ma classe » (élève) | pastille seule → pastille, puis la raison, « Lire la suite » si longue | idem ; directeur, 18/12 : « écrire une portion et proposer un lien pour lire le reste » |
| Page d'une classe (enseignant) | rien sur une séance annulée → carte « Annulée » au-dessus de la prochaine séance | pilote, 18/12 : « L'espace Classe de l'enseignant […] montre la raison sous chaque séance annulée » |
| Salle d'une séance annulée (enseignant) | « Ce cours ne vous est pas ouvert en ce moment » / « Cette séance est annulée. » → « Cette séance est annulée. » / la raison | pilote, 18/12 : « L'enseignant qui ouvre la salle d'une séance annulée lit pourquoi elle est annulée, pas un refus muet ou générique » |

Rien d'autre ne bouge : ni place, ni couleur, ni bouton. Aucune lèvre, aucun dégradé, aucune ombre nouvelle ; la carte
annulée de la page Classe reprend la surface et les composants de la carte annulée d'Aujourd'hui ; sur ordinateur elle
garde la largeur de la colonne de la classe (jamais étirée sur toute la largeur, vérifié à 1440 par un test).

## 5. Vérifications

- `dart run slang`, `dart run build_runner build --delete-conflicting-outputs` (aucun écart), `dart analyze
  --fatal-infos` : aucune remarque.
- `dart run tool/verifier_jetons.dart`, `verifier_branchement.dart`, `verifier_conversations.dart`,
  `trier_libelles_sources.dart --verifier` : verts.
- `dart run tool/verifier_revue.dart` sur les règles de la CI (cartes collées, bouton recomposé, libellé ambigu, mot
  interne, erreur sans action) et sur `etat-seance-pastille`, `plein-multiple`, `wrap-filtres`, `onglets-defilants`,
  `bouton-grise`, `avatar-recompose`, `nav-recomposee` : aucune violation. Sans `--regle`, l'outil sort en échec sur
  des violations anciennes (libellés sans source, etc.) que ce lot n'ajoute pas (la clé nouvelle a sa source).
- Tests nouveaux : `test/features/h26_motif_partout_test.dart` (22 tests : règle de l'enseignant, sélection pure des
  séances, page Classe à 390 et 1440, Historique à 390 et 1440 avec le lecteur d'écran, « Ma classe » à 390 et 1440
  en table et en cartes, enfant tutoyé, texte long replié puis « Lire la suite », salle de l'enseignant avec et sans
  motif, sans lecture de l'attente de l'élève).
- Tests voisins : texte replié, pastilles, Historique, suivi de la famille, suivi de l'élève, page Classe et ses
  sous-tests, salle (attente, téléphone, ordinateur, salle), motif côté famille, Aujourd'hui, accueil de l'élève,
  routeur, cartes collées, garde d'interface, galerie, accessibilité droite-à-gauche et texte agrandi : verts.
- Suite complète `flutter test` : **pas tournée d'un seul trait**. Un premier passage a été coupé par un redémarrage
  de la machine à 7 094 tests réussis, 3 021 sautés, aucun échec de test (trois fichiers en erreur à l'arrêt, « Cannot
  close sink while adding stream », relancés seuls : 245 réussis, 7 sautés, verts). Ensuite, les 383 fichiers de tests
  qui importent un fichier touché par ce lot (pastilles, texte replié, motif, Historique, suivi de l'élève, page
  Classe, salle, routeur) et que le premier passage n'avait pas atteints ont tourné : 5 768 réussis, 4 282 sautés
  (captures et tests réservés à la pile locale), aucun échec. Les autres fichiers de la suite, sans lien d'import avec
  ce lot, n'ont pas été relancés ; la CI de la PR les fera tourner.
- Captures : `test/capture/h26_motif_partout_capture_test.dart`, lancé avec `CAPTURE_DIR`.

## 6. NON FAIT

- Historique de l'élève adulte et historique des points de séance : aucune séance annulée n'y arrive (serveur). Les
  y faire entrer est une décision de produit (une séance annulée doit-elle compter dans un historique de séances
  tenues ?) et une migration : pas dans ce lot.
- Motif dans la notification « séance annulée » : serveur, zone d'un autre agent.
- Suppression du code mort `seanceAnnuleeProvider` et de la phrase en dur de `CarteSession` : à faire dans un lot qui
  touche l'Espace Classe (il sert aussi à la famille et à la démonstration).
- Espagnol et portugais : inexistants dans l'application.
