# GESTION DES ÉLÈVES : cahiers des agents

Le pilote recopie le cahier d'un lot dans la consigne de l'agent qu'il lance, sans rien retirer. Un agent ne
lit que `LIRE_D_ABORD.md`, son cahier et les fichiers qu'il nomme. **Il ne rend la main que dans deux cas :
toutes ses cases sont cochées avec leur preuve, ou un blocage nommé (quoi, où, ce qui manque pour avancer).**
« Presque fini », « à faire plus tard » ou « non testé » ne sont pas des comptes rendus acceptés.

Règles communes : zone écrite (branche, dossiers, plage de migrations donnée par le pilote) ; clés i18n en
ajout seulement, préfixe `ge` ; routes dans `routes_gestion_eleves.dart` ; aucune écriture en production ;
PR en brouillon dont la description commence par ce qui est faux ou non prouvé ; lancer avant de rendre :
`dart run slang`, `dart run build_runner build --delete-conflicting-outputs`, `dart analyze --fatal-infos`,
`flutter test`, `dart run tool/verifier_jetons.dart`, `dart run tool/verifier_branchement.dart`,
`dart run tool/verifier_conversations.dart` ; côté base, les scénarios SQL du lot sur la pile locale.

## GE-1 · serveur · phase et listes

Objectif : une phase unique par personne, calculée par le serveur (`invite`, `interrompue`, `recue`,
`a_completer`, `refusee`, `sans_classe`, `en_classe`, `en_pause`, `parti`), et des listes à curseur qui la lisent.
- Partir de `candidatures` (etape, etat, issue), `profiles.account_status`, `groupe_membres`,
  `invitations_foyer`, `private.preinscription_*`. Aucune table nouvelle pour une population (décision du 27/10).
- `lister_arrivees(p_phase, p_recherche, p_filtres jsonb, p_curseur, p_taille)` et
  `lister_eleves(p_phase, p_classe, p_paiement, p_recherche, p_curseur, p_taille)` : 50 par page, recherche par
  nom, courriel, matricule et référence, total exact.
- `compteurs_gestion_eleves()` : un appel, tous les compteurs de la barre.
- Garde : `private.admission_garde` (direction seulement) ; SECURITY DEFINER ; RLS inchangée.
- Preuve : scénarios `supabase/tests/scenarios_ge1_*.sql` (une personne par phase, pagination, recherche),
  mesure du temps avec 2 000 personnes simulées.

## GE-2 · serveur · gestes

- `classes_conseillees(p_eleve)` : classes rangées par horaire souhaité, tranche d'âge, genre, langue, places
  libres, règle des frères et sœurs ; chaque ligne dit pourquoi elle convient ou non.
- `accepter_et_placer(p_candidature, p_classe)` : `accepter_admission` puis `ajouter_eleve_groupe` dans la même
  transaction ; refus clair si la classe est pleine.
- `noter_dossier(p_personne, p_texte)` (note interne, jamais montrée à la famille) et
  `tracer_contact(p_personne, p_canal)` (WhatsApp, courriel) : nouveaux types dans le journal existant.
- `relancer_invitation(p_invitation)`, `redemander_piece(p_candidature, p_piece)`.
- Preuve : scénarios SQL, dont classe pleine, frères et sœurs, double décision concurrente.

## GE-3 · écran 1 · Arrivées

- Liste des Arrivées par phase, selon la maquette retenue en GE-0 ; filtres en menus déroulants sur la ligne du
  titre ; au moins 10 lignes visibles à 1440 × 900.
- Dossier entier, sans fenêtre par-dessus : ce qui manque (ou badge vert « Dossier complet »), demande, famille,
  frères et sœurs, classes possibles, journal et note.
- Gestes : Accepter, Accepter et placer, WhatsApp, Courriel, Demander des précisions, Refuser (motif écrit,
  annulable 7 jours), Relancer l'invitation. Affichage immédiat avec retour arrière si échec ; accepter et
  refuser attendus avec animation (`DECISION-FLUIDITE`).
- Réutiliser `EspaceTravailAdaptatif` et les composants de liste ; jamais une adresse `eleve-…@eleves…`.

## GE-4 · écran 2 · Élèves

- Effectif par phase avec colonnes classe, paiement, présence ; filtres classe et paiement.
- Dossier : classe (ouvrir la classe), affecter à une classe conseillée en un geste, retirer, pause et reprise,
  paiement (réutiliser `section_paiement_fiche.dart`), famille, journal.
- Remplace l'onglet Élèves de `personnes_page.dart` et la feuille `apercu_compte.dart` pour les élèves.

## GE-5 · écran 1 · navigation

- Dans `admin_domaine.dart` et `admin_shell.dart` : Arrivées, Élèves, Classes ouvrent chacune leur page d'un
  clic, barre réduite comprise ; compteurs lus dans `compteurs_gestion_eleves`.
- Redirections des anciennes adresses ; un test qui échoue si deux routes mènent à deux pages pour la même
  fonction.
