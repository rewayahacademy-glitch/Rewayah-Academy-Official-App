# VT-F : écran de la famille, « Choisir la classe » (30/11/2026)

Branche `claude/student-management-redesign-c8uhaq-vt-f`. Cahier : `../../VITRINE.md` §2, §6, §7. Contrat serveur : `20261210190300_ge_vitrine_portes.sql`.

## Ce qui est faux, non prouvé ou bloqué (30/11/2026, fin du lot)

1. **Rien n'est prouvé en production.** Critère final : le directeur voit une carte, la choisit, voit « Demande envoyée » et la barre de suivi. En production le 29/11 : 0 offre publiée, 1 brouillon ; il faut publier une offre, ou une classe active avec enseignant et une place ; l'élève doit être officiel, sans classe, avec photo, sans dette de famille, genre connu. Les tests verts et les captures ne le prouvent pas.
2. **La carte n'a pas le nombre d'enseignants ni de langues** (D9, D10 du 30/11 : « N enseignants pour ce créneau », « N langues possibles »). `vitrine_pour_eleve` ne les rend pas (clés de la carte relues en production : `carte, etat, conseillee, creneaux, langue, cote, enseignant{titre_public}, raisons`). Ils viendront par OF-S4 et OF-E2 ; l'écran n'en calcule aucun. La carte montre donc une langue (nom) et, à l'état « place », « Avec Sayyida ».
3. **Le placement direct est éteint** : l'écran dit que la direction confirme ensuite la classe ; il ne promet jamais une place.
4. **La question « moments de la journée » du parcours ne sert plus à rien** : elle classait les offres côté client, ce qui est supprimé (P8). Elle est gardée pour ne pas changer le questionnaire sans ordre ; décision du directeur à prendre (la retirer, ou la faire servir comme voeu).
5. **L'éditeur jours et heure est long** (7 jours et 17 heures en cartes compactes) : la page défile, une seule barre. À revoir avec le directeur si c'est lourd.
6. **Clés i18n devenues mortes, gardées** (ajout seulement) : `parcours.offre*`, `offresQuestion/Raison/Autres`, `aucuneOffre*`, `refus*`, `finTitre` et suivantes, `accueilHoraire.*`. À retirer dans un lot de ménage des textes.
7. Arabe : le test de mesure vérifie le sens de droite à gauche, pas le texte arabe (les captures arabes le montrent).

## Fait (hors zone, commité)

| Fichier | Contenu |
| :--- | :--- |
| `lib/core/offres/vitrine.dart` | modèles + `ClesVitrine` (liste blanche) ; `depuisJson` ne lit que ces clés ; aucun rang, score, effectif, identifiant |
| `lib/core/offres/port_vitrine.dart` | `PortVitrine` (`lire`, `choisir`), `portVitrineProvider` (nul par défaut), `vitrineProvider(CleVitrine)`, `carteCreneauPersonnalise` |
| `lib/core/offres/vitrine_supabase.dart` | RPC `vitrine_pour_eleve`, `choisir_carte_vitrine` |
| `lib/core/offres/vitrine_demo.dart` | trois cartes, option `sansCarte` |
| `assets/i18n/*.i18n.json` namespace `vitrine` | fr, en, ar ; slang régénéré ; `test/i18n/ar_domaines_test.dart` : `'vitrine': 60` |

Vérifié : `dart analyze --fatal-infos lib/core/offres` propre ; les sept tests de texte de la consigne 12 verts ; `verifier_revue` (cinq règles) sans violation. Les clés `raisonNiveau` et `raisonEtape` n'ont pas de paramètre (règle d'élision).

## Conception de l'écran (à rebâtir)

Fichiers prévus : `lib/features/parcours_offres/choisir_classe_page.dart` (`ChoisirClassePage(eleveId)`) et `libelles_vitrine.dart` (phrases : état, côté, raisons, prérequis, refus, jours/heure).

**Où.** Le dernier pas de `ParcoursOffresPage` devient cet écran, même adresse `Routes.parcoursPour(eleveId)`. Aucune nouvelle route, donc aucune redirection. Dans `build` : si le profil est rempli et qu'aucune question n'est en cours (`_b.page == null`), rendre `ChoisirClassePage` ; après `_enregistrerProfil`, passer à l'écran au lieu de `_avancer`. Le recap garde « Voir/Changer les horaires » qui ouvre l'écran.

**Page.** `PageShell(titre « Choisir la classe », sousTitre contexte avec prénom, onRetour → accueil)`. Corps dans `BlocAsynchrone<PageVitrine>` sur `vitrineProvider(CleVitrine(eleveId, fuseau, voeu))`. Fuseau : fuseau du foyer ou `fuseauSuggere` (comme l'ancien `_fuseauVu`). Clé d'idempotence `Uuid().v4()` gardée tant que l'envoi n'a pas de réponse définitive.

**États.** Chargement : `Skeleton.liste`. Contenu : grille. Vide : `EmptyState` « Les créneaux ouvrent bientôt » + lien d'un autre créneau. Erreur : `EtatSysteme(echecServeur)` + « Réessayer ». Hors ligne : `EtatSansDonnees` si rien lu ; si des cartes sont lues, boutons de choix non rendus et phrase `attenteReseau` (jamais « connexion »). Port absent (`VitrineIndisponible`) : « Le choix n'est pas encore ouvert ».

**Grille.** `LayoutBuilder` + `Wrap`, écart 16 : 1 colonne sous 600, 2 de 600 à 960, 3 au-delà. Jamais une colonne de téléphone étirée. Une seule barre de défilement (la page). Pagination : lien « Voir plus de créneaux » avec `curseur_suivant` ; échec du curseur : relire depuis le début.

**Carte (un créneau, sans chiffre).** « Nous vous conseillons » si `conseillee` ; état en mots (place / ouvre bientôt / en formation) ; jours en toutes lettres (`t.disponibilites.joursLongs`), heure chez la famille, durée ; note d'heure d'été si `varie_selon_saison` ; côté (filles, garçons, femmes, hommes, rien pour mixte) · langue (nom via `languesCoursProvider`) · « Avec Sayyida » seulement à l'état « place » ; au plus deux raisons. Bouton « Choisir ce créneau » en `NiveauAction.secondaire` (K-56 : aucun bouton plein dans la liste). Aucune phrase « réservé aux filles ».

**Prérequis.** Dits **une fois en tête** (`AppCard(contourFort)` + `LienFleche`). Premier prérequis seulement. Photo : phrase + « Ajouter la photo » → `Routes.ficheEleveSousPage(id, 'informations')` ; le bouton des cartes porte le même libellé et mène au même geste ; **aucun appel serveur**. Dette : « Voir les paiements » → sous-page `finances`. Fiche à compléter (genre inconnu) : → `informations`. Compte non validé, dossier à vérifier, non accepté, fuseau : phrase seule, pas de bouton de carte. Déjà en classe : lien vers l'accueil.

**Éditeur jours et heure.** Deux `ChoiceCardGroup` : jours (multiple, 7) et heure (6 h à 22 h). Sert à la question initiale (`voeu.mode == inconnu` et pas encore répondu) et au créneau personnalisé. Question initiale et « Changer mes jours et mon heure » : voeu simulé, rien d'écrit. Créneau personnalisé (« Aucun de ces créneaux ne me convient ») : jour et heure obligatoires ; bouton actif, message en ligne « Choisissez au moins un jour et une heure » sans appel ; sinon `choisir(carte: 'personnalise', voeu)`. Notice « il ne s'ouvrira que si d'autres familles… », sans nombre.

**Choix.** Succès : invalider `parcoursFoyerProvider` et `suivisAttenteProvider`, afficher « Demande envoyée » + « Suivre ma demande » (accueil, où la barre de suivi existe). Refus : une phrase par code (`phraseRefusVitrine`), qui dit quoi faire ; `carte_perimee`, `place_prise`, autre : relire les cartes. Erreur réseau : « Votre choix n'a pas été confirmé. Réessayez », clé gardée. Un seul bouton plein par écran (éditeur, confirmation).

**Tests à écrire.** Liste blanche : une `Map` espion qui enregistre chaque lecture, assert ⊆ `ClesVitrine.toutes`, avec des clés piégées (`classe_id`, `effectif`, `score`) dans le JSON ; cinq états ; photo sans appel ; créneau personnalisé sans jour/heure ; ordre = ordre du serveur ; 320 px, texte ×2, arabe RTL, 1280, 1440 ; `verifierUnSeulBoutonPlein`.

## Liste d'impact (grep) : à supprimer ou adapter dans la même PR

- `lib/core/offres/service_offres.dart` : `offresCompatibles`, `choisirOffre`, `CleOffres`, `offresCompatiblesProvider` (garder regles, langues, cohortes, parcours, enregistrerProfil, renoncer si encore utilisés ; `signalerHoraireInsatisfait` n'est plus appelé après la suppression de `_Repli`).
- `lib/features/parcours_offres/parcours_offres_page.dart` : `_Question.offres`, `_pageOffres`, `_pageAucuneOffre`, `_pageFin`, `_choisir`, `_signalerRefus`, `_doitRenoncer`, `_CarteOffre`, `_Repli`, champs `_fini` et `_demandeEnregistree`.
- `lib/features/parcours_offres/libelles_parcours.dart` : `classerOffres` (le client ne classe plus).
- **Supprimer** `lib/features/accueil_famille/carte_horaire.dart` ; remplacer par une carte statique « Choisir la classe » sans lecture réseau (masquée quand `suivisAttenteProvider` montre une demande vivante pour l'élève).
- `lib/features/accueil_famille/accueil_famille_page.dart` : imports et lignes 32, 79, 358-372 (`_lecturesCarteHoraire`), 574 (`CarteHoraireAccueil`).
- `lib/core/fraicheur/veille_fraicheur.dart` ligne 12 : import de `demandesHoraireProvider`.
- Tests : `test/features/accueil_famille_test.dart` (groupe ACCUEIL-HORAIRE, l. 1570-1850, `demandesHoraireProvider`, `etatCarteHoraire`), `test/parcours/parcours_offres_test.dart`, `test/parcours/faux_service_offres.dart`, `test/features/coupe_mots_4/parcours_coupe_mots_4_test.dart`, captures `test/capture/la4_*`, `foyer_parcours_*`, `profil_titulaire_*`, `horloge_lieu_ecrans_*`, et les tests de navigation qui comptent `ParcoursOffresPage`.
- i18n devenus morts : `parcours.offre*`, `offresQuestion/Raison/Autres`, `aucuneOffre*`, `refus*`, `accueilHoraire.*` (fr, en, ar ; retirer aussi du compte de `ar_domaines_test`).
- `lib/main.dart` : `portVitrineProvider.overrideWithValue(VitrineSupabase(...))` ; `mode_demonstration.dart` : `VitrineDemo()`.
- Redirection : aucune (même adresse).


## Livré le 30/11/2026

- `lib/features/parcours_offres/choisir_classe_page.dart` : l'écran (`ChoisirClassePage`), cinq états, grille 1/2/3 colonnes, prérequis dit une fois en tête, éditeur jours et heure, créneau personnalisé, pagination par curseur (échec : relecture depuis le début), clé d'idempotence gardée jusqu'à la réponse.
- `lib/features/parcours_offres/libelles_vitrine.dart` : les phrases (état, côté, raisons de la liste fermée du serveur, refus).
- `ParcoursOffresPage` : la dernière question est remplacée par `ChoisirClassePage` ; même adresse (`Routes.parcoursPour`), donc aucune redirection.
- `lib/features/accueil_famille/carte_choisir_classe.dart` : carte statique, sans lecture réseau, masquée quand une demande vit pour l'enfant.
- `lib/main.dart` : `portVitrineProvider` ; `lib/features/demo/vitrine_demo.dart` (déplacé de `core/offres` : outil de démonstration, hors branchement de production) et `mode_demonstration.dart`.
- Supprimés : `lib/features/accueil_famille/carte_horaire.dart`, `lib/core/widgets/schedule_option.dart`, `lib/core/tc_horloge/apercu_offre.dart` (sans adaptateur, plus aucun écran), `test/core/tc_horloge/apercu_offre_test.dart`, `offresCompatibles`, `choisirOffre`, `renoncer`, `signalerHoraireInsatisfait`, `CleOffres`, `classerOffres`.
- Tests : `test/parcours/choisir_classe_page_test.dart` (liste blanche par espion, cinq états, photo sans appel, créneau personnalisé, ordre du serveur, 320/390/1280/1440, texte x2, RTL), `test/capture/vt_f_capture_test.dart`.
- Captures : `docs/current/captures/E2E/VT-F/` (42 images).


## Refonte du 30/11/2026 (soir) : l'écran suit la maquette

Le directeur a refusé la première version (« tu as jeté les maquettes des vitrines »). Référence : `classes.html` (écran Vitrine, v2 du 29/11), 14 cas. Captures de la maquette (Playwright, 1440 et 390, français et arabe) : `docs/current/captures/E2E/VT-F/reference/`. Captures de l'application : `.../app/`. Comparaisons côte à côte : `.../comparaison/<cas>_<largeur>_<langue>.png`.

Fait : accueil (un seul bouton plein), recherche animée de 3 s (étapes qui se cochent, semaine qui s'allume, balayage, « Passer »), cartes qui montent une à une (la conseillée en dernier), carte à panneau teinté par moment de la journée, heure en grand, jours en puces, état, lignes d'information, « Choisir » sombre au bord de fin, détail dans la carte, « Envoyer mes choix » sous le corps, « Vos choix » conduit par le suivi du serveur (frise, bandeaux 7 et 14 jours, créneau disparu, « Sa classe »), « réduire les animations » (fondu court, résultats directs). Jetons ajoutés : `AppPalette.moment` (4 teintes, clair et sombre), icônes de moment, durées `AppMouvement.vitrine*`, `ActionPrincipale(sombre:)`.

### Écarts restants avec la maquette, et leur raison

1. **Cas « Sorti » et « Deux enfants » : pas d'écran.** Le serveur ne rend pas la fermeture d'une classe ; le choix de l'enfant vit à l'Accueil.
2. **Rechanges (« Choisir en rechange », « Vos rechanges », « Rechange 1 », « Rechanges : 1 sur 2 ») : absents.** `choisir_carte_vitrine` ne garde qu'une demande vivante par élève (VT-8 reporté). Le bouton du bas dit « Envoyer mes choix » mais un seul choix part.
3. **Nombre d'enseignants et de langues : prévus, non servis.** Champs nullables `nbEnseignants`, `nbLangues` (clés `nb_enseignants`, `nb_langues`, noms à confirmer avec OF-S4 et OF-E2). Sans eux, pas de ligne. Les captures montrent des valeurs de démonstration.
4. **« Plus rapide en français », « Dans votre seconde langue », « Même heure que… », créneaux voisins à 7 jours, heure de La Mecque, noms de langues dans le détail : absents** (non servis).
5. **La photo manquante ne laisse pas « déjà choisir puis envoyer » comme la maquette** : on peut retenir une carte, mais l'envoi dit la photo et n'appelle pas le serveur, qui refuserait.
6. **Barre d'envoi** : sous le corps (page à défilement propre), pas `sticky` ; ombre plus légère. Le défilement de la page reste unique.
7. **Heure** : 36 points (style chiffre du thème), la maquette dit 48. **Pastilles de jour** : « Mer. », arabe en toutes lettres. **Lueur violette** de la carte conseillée : bordure d'accent, pas de halo (aucun jeton de lueur d'accent).
8. **Étapes de la recherche** : coche vert doux (`surfaceSuccess`), la maquette a un vert foncé plein ; pas de compteur animé ; « Vos heures à Conakry » devient « Vos heures, chez vous » (la ville n'est pas servie) ; l'étape « enseignants » n'a pas de compteur.
9. **« Tous les détails »** : sans chevron (le bouton tertiaire du cœur n'a pas d'icône) ; **sélecteur de cas, menu latéral et en-tête de la maquette** : hors périmètre (la page s'ouvre dans la coquille de l'application).
10. **Éditeur « donner mes heures »** : cartes de choix (`ChoiceCardGroup`, règle des jetons) au lieu de puces et d'une liste déroulante.
11. **Fond arabe** : les noms propres de la maquette (« بوكار ») sont des prénoms de démonstration latins dans les captures.
