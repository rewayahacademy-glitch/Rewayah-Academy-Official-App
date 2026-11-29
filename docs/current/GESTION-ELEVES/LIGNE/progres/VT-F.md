# VT-F : écran de la famille, « Choisir la classe » (30/11/2026)

Branche `claude/student-management-redesign-c8uhaq-vt-f`. Cahier : `../../VITRINE.md` §2, §6, §7. Contrat serveur : `20261210190300_ge_vitrine_portes.sql`.

## Ce qui est faux, non prouvé ou bloqué

1. **L'écran n'existe pas.** `lib/features/parcours_offres/` est une zone interdite pour le garde-fou (`zones_apres.sh`, réserve K-64 jamais levée, bien que la décision du 17/10 la lève). Les deux fichiers d'écran écrits ont été annulés par le hook. Rien de VT-F visible n'est livré.
2. Rien n'est branché : `vitrine_supabase.dart` et `vitrine_demo.dart` ne le seront qu'avec l'écran (`lib/main.dart`, `mode_demonstration.dart`). `verifier_branchement` les signalera : ne pas les mettre dans la tolérance.
3. Aucun test d'écran, aucune capture R3, pas de `flutter test` complet : non faits.
4. Critère final : le directeur voit une carte en production. En production le 29/11 : 0 offre publiée, 1 brouillon. Il faut publier une offre, ou avoir une classe active avec enseignant et une place ; l'élève doit être officiel, sans classe, avec photo, sans dette de famille, genre connu.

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
