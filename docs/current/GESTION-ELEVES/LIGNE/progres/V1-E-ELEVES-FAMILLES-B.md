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

## Bloque ou non fait
- **Notes internes (C3)** : aucune fonction serveur dans CONTRAT-V1 (seule la capacite `eleves.noter` existe). Rien
  n'est affiche : pas de faux champ. A decider : ajouter `ecrire_note_eleve` / `lire_notes_eleve` au contrat.
- **Signalements de la famille et de l'eleve adulte (C7)** : aucune source serveur. Seuls ceux des enseignants
  (`signalements_ouverts_direction`, filtre par matricule cote client) sont lus ; la page le dit.
- **K2 inverse (`retablir_profil_eleve`)** : un profil retire n'a plus de dossier ; aucun point d'entree.
- **Parametres de `apercu_correction`** : le contrat ne fixe ni les cles de `p_parametres` ni la forme de la reponse ;
  l'ecran envoie les noms du contrat sans `p_` et ne lit que `classesQuittees`, `facturesAnnulees`, `filsFermes`,
  `factureMoisCourant` et `blocages`. `p_profil` vaut le profil de l'eleve ouvert, meme pour K4 a (le foyer est dans
  `p_parametres.foyer`). A confirmer par V1-S-COMPTES.
- **Lien « Ouvrir la famille »** : va vers la page « Personnes » actuelle ; la route `/admin/familles/:foyerId` est
  posee par la PR des pages Elèves et Familles, le lien sera re-pointe par V1-MENAGE.
- Fusion avec la branche `...-e-eleves-familles` (pages) NON faite : ses `libelles_eleves.dart` ne compilent pas contre
  les enums du socle (`PhaseEleve.inconnue`, `SignalEleve` reserves, `EtatFamille.inconnu`) ; a corriger dans cette PR-la.
- Essai reel du renouvellement de session apres correction : non prouve.
