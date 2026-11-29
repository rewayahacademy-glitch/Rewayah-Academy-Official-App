# V1-E-ELEVES-FAMILLES-B : progres (29/11/2026), dossier de l'eleve

## Fait (prouve : `dart analyze --fatal-infos` propre, tests du dossier verts, verifier_jetons / branchement / conversations propres)
- Dossier fusionne dans `lib/features/admin_personnes/fiche_eleve_direction_page.dart` (pas de seconde fiche) ; les
  sections vivent dans `lib/features/admin_personnes/dossier/`.
- Tete : phase, signaux, depart, « Fait partie de la famille X », freres et soeurs cliquables, ce qui manque.
- Placement : classes conseillees en trois bandes (ordre du serveur, rien de cache), placer, transferer (geste
  existant `transferer_eleve`), retirer, photo obligatoire pour un enfant, reserve confirmee, refus traduits.
- Corrections K1, K2, K3, K4 a et b, K5 : menu « Corriger le compte », apercu d'abord, motif, confirmation.
- Signalements (enseignants seulement), journal unique (20 lignes puis curseur), e-mail nomme « e-mail ».
- §4.6 : `lib/core/gestion_eleves/rafraichir_session.dart`, branche sur `notificationsTuteurProvider`.
- Cles `ge.codes.*` (snake_case, `phraseDuCode` du socle), `ge.comptes.*`, `ge.eleves.{phases,signaux,dossier}.*`.
- Captures R3 : `docs/current/captures/E2E/ge-dossier-eleve/`.

- (30/11) Notes internes (C3) : bloc « Notes internes » (PR #743 : `ajouter_note_eleve`, `lister_notes_eleve`,
  `retirer_note_eleve`), visible avec `eleves.voir` et `eleves.noter`, consigne fixe « Jamais d'information medicale »,
  `non_auteur` traduit. Non prouve en production (PR #743 non installee).
- (30/11) E-mail : `contacter_famille(p_foyer, ...)` (PR #741, capacite `messages.ecrire_familles`) ; `contacter_admission`
  n'est plus appele depuis le dossier.
- (30/11) Apercu des comptes aligne sur la migration COMPTES : reponse `{possible, blocage: {code, params}, effets}` ;
  pour K4 a le premier parametre de l'apercu est le foyer (`ge_comptes_verif_ajout(p_foyer, ...)`) ; nom facultatif ;
  annee de naissance obligatoire pour K5 vers adulte ; codes `seance_en_cours`, `est_tuteur`, `titulaire_sans_adresse`,
  `non_auteur` traduits. Textes : consigne 12 (typographie, ar_domaines, elision, erreur-sans-action) passes avec `-j 1`.

## Bloque ou non fait
- **Signalements de la famille et de l'eleve adulte (C7)** : aucune source serveur. Seuls ceux des enseignants
  (`signalements_ouverts_direction`, filtre par matricule cote client) sont lus ; la page le dit.
- **K2 inverse (`retablir_profil_eleve`)** : un profil retire n'a plus de dossier ; aucun point d'entree.
- **Lien « Ouvrir la famille »** : va vers la page « Personnes » actuelle ; la route `/admin/familles/:foyerId` est
  posee par la PR des pages Elèves et Familles, le lien sera re-pointe par V1-MENAGE.
- Fusion avec la branche `...-e-eleves-familles` (pages) NON faite : ses `libelles_eleves.dart` ne compilent pas contre
  les enums du socle (`PhaseEleve.inconnue`, `SignalEleve` reserves, `EtatFamille.inconnu`) ; a corriger dans cette PR-la.
- Essai reel du renouvellement de session apres correction : non prouve.

## G3 bis (directeur, 29/11/2026 : plus aucune surcouche), ajoute le 30/11
- La ligne d'un eleve (page « Comptes » et page « Personnes », ordinateur et telephone) ouvre le dossier en pleine page :
  `ouvreLeDossierEleve` et `ouvrirDossierEleve` dans `lib/features/admin_comptes/gestes_compte.dart`, branches dans
  `comptes_page.dart` (`_ouvrirLigne`) et `personnes_page.dart` (`toucherLigne`). Plus de feuille d'apercu pour un eleve ;
  `apercu_compte.dart` reste pour les familles et la direction.
- Suppression d'un compte d'eleve : « ... » de l'en-tete du dossier (`suppression_compte_dossier.dart`), meme geste
  `supprimerComptes` (confirmation et double verification), capacite `comptes.supprimer`.
- Aucun fichier supprime. Anciennes adresses : `/admin/personnes/eleves/:eleveId` reste servie par le dossier dans cette
  PR ; sa redirection vers `/admin/eleves/:eleveId` est dans `app_router.dart` de la PR #736, que je n'ai pas touche
  (memes lignes). Les liens du dossier et des lignes utilisent encore `Routes.adminPersonnesElevePour`, redirige par #736.
- Anciens menus de correction : aucun autre menu de correction d'eleve n'existait (la fiche d'avant n'avait que le paiement).
