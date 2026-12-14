# Carte des conséquences : les 16 gestes du domaine (lot 0, 13/12/2026)

Règle (`PLAN-MAITRE-2026-12-13.md` §1) : un geste se lit comme une chaîne complète. Ce fichier est le relevé de
l'existant au 13/12/2026 (lecture du code de `main`, rien de modifié), puis, pour chaque maillon cassé ou absent, la
ligne de `INVENTAIRE-ACTIONS-2026-12-13.md` et le lot qui le répare. Un lot qui touche un geste met à jour sa ligne
ici dans la même PR. Aucune donnée de personne.

Légende des maillons : **B** bouton · **S** serveur (fonction, dernière définition) · **J** journal · **N** notification
· **R** rafraîchissement (listes, compteurs) · **A** retour visible (avis) · **E** ce qui en découle.

Attention de lecture : depuis le 10/12, beaucoup de migrations **patchent** une fonction (`pg_get_functiondef` puis
`pg_temp.remplacer`) au lieu de la recréer. La définition en vigueur est le dernier `CREATE` plus tous les patchs
suivants. Un agent qui corrige une fonction lit toute la chaîne de patchs avant d'écrire.

## Maillons cassés communs à plusieurs gestes (à réparer une fois, au bon endroit)

| Constat | Conséquence pour l'utilisateur | Ligne | Lot |
| :--- | :--- | :--- | :--- |
| `compteursGestionProvider` (badges de la barre latérale) n'est invalidé que par `admin_inscriptions/etat_inscriptions.dart:112` ; aucun des 16 gestes ne le relance : il attend son relevé de 60 s | Un geste fait, le compteur ment pendant une minute | 53 | 2 |
| Après placement, création de classe, correction : les listes Élèves, Familles, Classes et le dossier de classe ne sont pas relancés depuis le dossier de l'élève | On revient sur la liste et l'élève est encore « à placer » | 53 | 2 |
| Les destinations `/admin/eleves/<id>`, `/admin/familles/<id>`, `/admin/equipe/collaborateurs/<id>` sont permises par le serveur (`20261210115500:79-87`) mais absentes de la liste blanche Flutter (`core/capacites/notifications_supabase.dart:139-207`) : la destination est effacée | Toucher la notification n'ouvre pas le dossier | 50 | 4 (correction immédiate permise en lot 2) |
| Trois retours différents : `LocalFeedback`, texte en ligne, rien du tout (feuille qui se ferme en silence) | L'utilisateur ne sait pas si c'est fait | 52 | 4 : **LOT 4 (14/12), codé, non prouvé** : un seul canal, l'avis en haut (`avis_ephemere.dart` : réussite 6 s suspendue au survol, au focus et onglet caché, croix, « Annuler » ; échec qui reste jusqu'à sa fermeture). `LocalFeedback` passe par l'avis dès que la couche est montée (toute l'application, `app.dart`). Les pages des demandes de créneaux n'ont plus de texte de retour en ligne. Depuis la relecture du 14/12, l'avis se pose sous la sous-navigation des domaines (`RepereNavigationHaut`). **Reste** : les textes de retour en ligne des autres écrans (dossier de l'élève, page Classe, feuilles), hors de la zone du lot 4 |
| Seuil : `demandes_creneaux.seuil_ouverture` = 2 en production, plus un « au moins 2 familles » écrit en dur dans trois lectures ; `cy_verifier_seuil` notifie sans la condition des familles ; `creer_classe_depuis_demandes` ne vérifie aucun seuil ; Flutter retombe sur 3 (`offre_horaire.dart:247`) et 2 (`port_demandes_creneaux.dart:406`) | Un bouton « créer la classe » et une notification à 2 élèves, contraires à la règle 4 / 5 | 1 | 1 |
| Plusieurs gestes n'écrivent pas `ge_journal` (ajout direct depuis la page Classe, transfert, pauses, niveau de classe, numéro WhatsApp) | Le journal du dossier est incomplet | 84 | 1 |

## Les gestes

### 1. Choisir un créneau (famille)
- **B** `parcours_offres/choisir_classe_page.dart:1058` · **S** `choisir_carte_vitrine` (`20261210190300` + 5 patchs jusqu'à `20261210209100`) · **J** oui, refus compris · **N** `cy_nouvelle_demande`, `cy_verifier_seuil` (seuil faux), famille `tc_notification_demande_horaire_famille` · **R** côté famille oui ; côté direction, seulement le relevé de 60 s · **A** passage à la page de suivi, aucun avis.
- **E** la demande entre dans « Par créneau » ; le compteur des demandes ; le seuil (faux aujourd'hui).
- À réparer : seuil 4 / 5 (1), classes de test exclues de la vitrine (2), tranche d'âge et genre (36), langue de secours (37), mixité par réglage (75).

### 2. Prendre en charge une demande
- **B** LOT 4 (14/12) : le bouton plein « Prendre en charge » de la page de la demande (le seul bouton plein tant que la demande est « À traiter »), et l'entrée « Prendre en charge » du menu de la ligne ; **ouvrir la page n'écrit plus rien** (l'appel à l'ouverture est supprimé) · **S** `prendre_en_charge` (`20261210207200:291`), inchangé · **J** oui · **N** famille `demande_prise_en_charge` · **R** la demande relit (une lecture), la liste relit, le badge par l'invalidation commune du lot 2 · **A** l'avis en haut (« Vous suivez cette demande… ») ; refus du serveur : avis d'échec qui reste ; pas de réponse : « Résultat inconnu » sur la page et « Vérifier », qui relit.
- **Objet** : la phrase « Prise en charge par <nom>, le <date> à <heure>. » sur la carte du créneau de la demande et dans la colonne « État » de la file (`phraseEtatDemande`), la même aux deux endroits.
- Reste : rien dans cette chaîne ; preuve du directeur en production à faire (40).

### 3. Regrouper des demandes
- Aucun geste : lecture serveur `demandes_par_creneau_direction` (`20261210207100` + `20261210210100`). `FeuilleClasseRegroupement` et `regroupements_conseilles` existent sans être appelés (code mort à reprendre, jamais à doubler).
- LOT 4 (14/12) : **la vue par créneau a son dossier** (maquette B) : une ligne de « Par créneau » ouvre, dans la même page, le dossier du créneau (`dossier_creneau.dart`) : la phrase d'état (la même que la pastille), le public, la langue, le seuil (lu du serveur, donc du réglage `groupe.minimum_lancement`), la taille de classe (réglage `groupe.capacite_*` via `cy_taille`), **ce qui manque** en mots (élèves sous le seuil, une seule famille, aucun enseignant libre), ses élèves (chaque nom ouvre la demande), **ses enseignants possibles** (lecture `enseignants_conseilles` du lot 1, bandes « conseillé » et « possible », candidats compris avec l'état de leur dossier, nombre de candidats à recevoir), Précédent / Suivant, retour à la liste. Lecture seule : ouvrir n'écrit rien.
- Reste : regroupements proposés et gestes de groupe (32) ; la position de défilement de la liste n'est pas gardée au retour du dossier.

### 4. Créer une classe depuis des demandes
- **B** `demandes_creneaux_page.dart:713`, `demande_creneau_page.dart:697` → `feuille_creer_classe.dart:141` · **S** `creer_classe_depuis_demandes` (`20261210207200:637` + `20261210216000`), **sans contrôle de seuil** · **J** oui · **N** `classe_validee` aux titulaires + déclencheurs de `groupe_membres` (premier paiement, séances, suivi) · **R** demandes seulement ; **non** : compteurs, Classes, dossier, Élèves, Familles · **A** texte ou `LocalFeedback`.
- **E** classe créée, élèves placés, premier paiement attendu, séances créées, enseignant (ou « en attente d'enseignant »).
- LOT 4 (14/12) : « Créer la classe avec ces demandes » aussi depuis le dossier du créneau (même feuille, même fonction), seulement quand le serveur rend `creer_possible` ; le retour est l'avis en haut (52).
- À réparer : seuil serveur (1), rafraîchissements (53).

### 5. Placer un élève
- **B** cinq chemins : dossier (`section_placement_dossier.dart:571`), demande (`demande_creneau_page.dart:176`), page Classe (`groupes_page.dart:1634`), inscriptions (`panneau_decision.dart:188`). · **S** `placer_eleve`, `accepter_et_placer`, `placer_plusieurs` (`20261210141000`), `placer_choix_classe` (`20261210195000`), `ajouter_eleve_groupe` (`20261031200000` + `20261210140200`) · **J** oui sauf le chemin de la page Classe · **N** seulement par les déclencheurs · **R** dossier seulement ; **non** : listes de classes, dossier de classe, compteurs, famille · **A** texte en ligne.
- **E** sortie de « À placer », entrée « En classe », demande fermée, effectif et places de la classe, premier paiement, séances, enseignant prévenu.
- À réparer : un seul chemin serveur journalisé (84), « où le placer » (29), photo exigée (87), rafraîchissements (53), retour (52).

### 6. Changer de classe
- **B** `section_placement_dossier.dart:316` → `FeuilleTransfert` · **S** `transferer_eleve` (`20261016100100` + 2 patchs) → `deplacer_membre_classe` · **J** non (`classe_mouvements` seulement) · **N** insertion directe dans `notifications` · **R** dossier seulement · **A** texte dans la feuille.
- À réparer : journal (84), transfert d'horaire ou de niveau (76), rafraîchissements (53).

### 7. Suspendre ou mettre en pause
- Suspension : **aucun geste**, calculée depuis `acces_suspensions_paiement`. Pause famille : `pause_demander` (`20261123910000`). Exception direction : `pause_exception_accorder`, `pause_decider` (garde par rôle, pas par capacité). **J** non · **R** file des pauses seulement · **A** la feuille se ferme sans message.
- À réparer : suspension par la direction (77), pause et vacances visibles dans les listes (20), garde par capacité (56), journal (84), retour (52).

### 8. Reprendre
- Fin de pause : `pause_exception_terminer`. Rétablir un profil : `GesteCorrection.retablir*`. `annuler_depart` existe **sans bouton**. Levée de suspension : automatique.
- À réparer : boutons « Reprendre » et « Annuler le départ » (34, 77).

### 9. Faire partir
- `enregistrer_depart` (`20261210141000:418`, journal, notification, échéance par tâche) existe **sans bouton**. Le plus proche : « retirer de la classe » (`retirer_de_classe`).
- À réparer : bouton de départ avec motif et date, liste « Partis » (34, 20).

### 10. Demander le numéro WhatsApp
- **Rien.** La direction lit seulement (`whatsapp_famille_direction`) ; sinon un courriel libre (`contacter_famille`).
- À faire : geste « Demander le numéro » qui pousse la tâche dans « À faire » de la famille (42), un seul composant WhatsApp (41), capacité par mission (91).
- **LOT 5A (14/12, CODÉ, NON PROUVÉ)** : **B** « Demander le numéro » dans `LigneWhatsappDirection`, le seul composant (admission, dossier, famille, demande de créneau, inscriptions), proposé seulement si `whatsapp_fiche_direction` rend `peutDemander` ; sinon la phrase vraie (`sans_demande_admission`, `sans_famille`) · **S** `demander_whatsapp_famille` (socle GE, une par jour de l'académie, en dur : aucun réglage de relance n'existe) · **J** cible foyer, jamais le numéro · **N** `whatsapp_demande`, dans l'application seulement, qui ouvre l'accueil ; la ligne « À faire » dit le jour de la demande (`mon_whatsapp.demandeLe`) · **O** « Numéro demandé par X, le … » sur le composant · **R** avis en haut, fiche relue. Capacité par mission (91) : non fait.

### 11. Ajouter le numéro
- Famille seulement : `definir_mon_whatsapp` (`20261201018500:146`), sans journal ; la feuille se ferme en silence ; la direction ne voit pas le changement sans recharger.
- À faire : « Ajouter le numéro » côté direction avec motif (42), journal (84), rafraîchir la vue direction (53), retour (52).
- **LOT 5A (14/12, CODÉ, NON PROUVÉ)** : **B** « Ajouter le numéro » ou « Corriger le numéro » (même composant, `peutAjouter`), feuille avec le champ de l'inscription (`ChampWhatsapp`) et un motif · **S** `ajouter_whatsapp_famille` (numéro normalisé, rangé dans `candidature_contacts`, refus `numero_illisible`, `sans_famille`, `sans_demande_admission`) · **J** cible foyer, md5 du numéro seulement · **N** `compte_corrige` (nature `whatsapp`) · **O** « Numéro ajouté par X, le … » ou « Numéro donné par la famille, le … » · **R** avis en haut, fiche relue.

### 12. Corriger une donnée ou la photo
- **B** `MenuCorrectionsDossier`, `MenuCorrections` (arbre), `BlocNomAVerifier` · **S** `corriger_identite` et voisins (`20261210120000`), `corriger_nom` (`20261210180000`) · **J** oui · **N** `compte_corrige`, responsables · **R** dossier, famille ; **non** : listes, compteurs.
- Photo : **aucun geste direction** (`poser_photo_eleve` réservé au titulaire).
- À faire : photo et langue de cours par la direction avec motif (47), rafraîchissements (53).
- **LOT 5A (14/12, CODÉ, NON PROUVÉ)** : **B** « Changer la photo » (en-tête du dossier) et « Corriger la langue de cours » (Détails, Identité), capacité `comptes.corriger`, feuille avec motif · **S** `preparer_photo_eleve_direction` (dépôt de dix minutes, politique `avatar_ecriture_direction` limitée au dossier de l'élève), `poser_photo_eleve_direction`, `corriger_langue_cours` · **J** cible élève · **N** `compte_corrige` (natures `photo`, `langue`) · **O** « Photo changée par X, le … », « Langue de cours corrigée par X, le … » (`faits_corrections_eleve`) · **R** avis en haut, dossier, photo et phrase relus ; listes et compteurs lisent la même clé de photo.

### 13. Définir le niveau
- Niveau de classe : `donner_niveau_classe` (`20261125700000`, rôle admin, sans journal). Promotion : `progression_promouvoir`. Niveau déclaré : `enregistrer_profil_apprentissage`.
- À faire : niveau de l'élève défini à la main depuis son dossier, relié au programme (48), journal (84).
- **LOT 5A (14/12, CODÉ, NON PROUVÉ)** : **B** « Définir l'étape » (section Progression du dossier, capacité `evaluation.evaluer`), seulement s'il existe un programme publié, sinon la phrase « Aucun programme n'est publié » · **S** `etapes_programme_publie`, `definir_etape_eleve` (étape d'une version publiée seulement, `etape_hors_programme` sinon) qui écrit `progression_historique` ; le déclencheur existant pose `eleve_etape_en_cours` · **J** cible élève · **O** « Étape définie par X, le … » et l'étape de la section Progression · **R** avis en haut, dossier relu.

### 14. Confier un geste à un collaborateur
- Capacités : `regler_capacites` (`20261210116000`), journal, notification, avis `BandeauAttention`. Dossiers : `attribuer_dossier` existe mais **l'écran ne sait que libérer** un dossier.
- À faire : attribuer un dossier, « Qui s'en occupe », « Mes dossiers » (86), gestes par mission et « Proposer à la direction » (56), WhatsApp par mission (91).

### 15. Imprimer ou partager une fiche
- **Rien** (ni impression, ni PDF, ni partage ; aucune bibliothèque dans `pubspec.yaml`, que les agents ne touchent pas).
- À faire au lot 7 (59-62) : impression par le navigateur depuis une page de fiche dédiée ; un ajout de bibliothèque demande l'accord du directeur.

### 16. Notification vers dossier
- **B** cloche `contenu_cloche.dart:808`, page `notifications_page.dart:98` · filtre Flutter qui efface les destinations des dossiers (voir le tableau commun).
- Liste blanche alignée sur le serveur : fait au lot 2. LOT 4 (14/12) : « La classe peut ouvrir » (`creneaux_classe_peut_ouvrir`, `params.cle` posé par `cy_verifier_seuil`) ouvre **le dossier de son créneau** (`?vue=par_creneau&creneau=<md5>`), plus la seule vue par créneau ; une clé illisible garde la vue. Toucher la notification ne fait que l'ouvrir (lecture).
- Reste (50) : un créneau hors de la première page lue (plus de 50 créneaux) n'est pas retrouvé : la liste s'affiche sans dossier ouvert.
