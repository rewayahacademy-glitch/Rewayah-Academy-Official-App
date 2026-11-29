# V1-S-EQUIPE : progrès (29/11/2026)

Branche `claude/student-management-redesign-c8uhaq-s-equipe`. Plage `20261210116000` à `20261210118000`.

## Fait, prouvé sur un Postgres nu (socle + invitation #727 + ces trois migrations + `scenarios_ge_equipe.sql`)
- `…116000_ge_equipe_capacites.sql` : catalogue_capacites, lister_collaborateurs, lire_collaborateur, inviter_collaborateur,
  donner_capacite, retirer_capacite, regler_capacites ; table `private.invitations_capacites` et son déclencheur
  (capacités prévues posées à l'inscription, `inscrire_associe_invite` non touchée) ; élargissement des deux CHECK de `notifications`.
- `…117000_ge_equipe_dossiers.sql` : attribuer_dossier, mes_dossiers (curseur).
- `…118000_ge_equipe_notifications.sql` : `private.notif_routage`, corps de `private.ge_notifier_responsables` remplacé,
  lire_routage_notifications, regler_routage_notification.
- 11 gestes au catalogue des gestes (5 lectures `agir`, 6 gestes `jamais`).

## Écarts au contrat, à connaître (rien n'est caché)
1. `inviter_associe` reste réservée au rôle `admin` : un collaborateur qui aurait `equipe.inviter` reçoit `etat_incompatible`
   (`etat = invitation_reservee_super_admin`). Ouvrir cela demande de retoucher `inviter_associe` (hors de ce lot).
2. (RESOLU) Les CHECK de `notifications` sont élargis par `20261210115500` (socle) : ce lot n'en réécrit aucun, aucun DROP.
   Ancien texte : le CHECK `notifications_destination_check` n'admettait ni `/admin`, ni `/admin/familles/<foyer>`, ni
   `/admin/equipe/signalements-contact` : élargi (additif, lu dans la contrainte en place). Idem événements :
   `capacites_changees`, `dossier_attribue`, `fuite_signalee`, `depart_enregistre_equipe` ajoutés.
3. (RESOLU) `signalement_depose` et `paiement_en_retard` sont admis par 20261210115500 ; routage posé avec les noms du contrat.
4. `attribuer_dossier` est au catalogue sous `equipe.prendre_dossier` (la capacité par défaut) ; `equipe.attribuer_dossiers` est
   exigée en plus sauf prise d'un dossier libre. Un enseignant ou comptable qui n'aurait que `attribuer_dossiers` serait refusé.
5. `mes_dossiers` rend le repli `{id, nom, eleves, attribueLe}` (la fonction de ligne de PERSONNES n'existe pas).
6. Une capacité indisponible est tolérée à l'invitation (posée, sans effet) mais refusée par donner/retirer/regler.
7. La course réelle (deux sessions) n'est pas jouée : verrou consultatif par personne + index unique partiel, prouvé par l'écriture directe refusée.
8. Les clés `ge.codes.*` nouvelles à traduire : double_verification_requise, soi_meme, pas_collaborateur, capacite_inconnue,
   capacite_non_delegable, capacite_indisponible, courriel_invalide, deja_invite, compte_existant, responsable_invalide.
9. Rejoué avec le vrai socle (#729, 115000 + 115500) et #727 fusionnés dans la branche : 100 contrôles verts.

## Mots d'effacement
Zéro. Aucune donnée supprimée.
