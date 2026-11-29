# V1-E-EQUIPE : progression (29/11/2026)

Branche `claude/student-management-redesign-c8uhaq-e-equipe`, partie de l'invitation corrigée (PR #727) ; socle Dart, `main` et branche du pilote fusionnés.

## Fait (testé localement, rien prouvé en production)

- Port, modèles, adaptateurs et faux de l'équipe de la direction et des contacts masqués : `lib/core/gestion_eleves/{port_equipe_direction,modeles_equipe_direction,equipe_direction_supabase,port_contacts_masques,contacts_masques_supabase}.dart`, `test/support/gestion_eleves/{faux_equipe_direction,faux_contacts_masques}.dart`. **Formes JSON relues dans les migrations des branches `s-equipe` (#732) et `s-antifuite` (#730)**, plus devinées. Gestes rendus en `ReponseGeste` du socle ; `42501` devient `CapaciteManquante` ; la double vérification rejoue le geste.
- `EquipeDirectionPage` (`/admin/equipe`) : collaborateurs, invitations en cours (révocation par la feuille existante de `admin_equipe`), inviter (courriel, nom, valeurs par défaut ou choix ligne par ligne, motif), « Mes dossiers » (`mes_dossiers`, pagination par curseur, modèle `MarqueFamille` du socle), réglage de qui reçoit quelle alerte (C8, avec la mention « Sans effet pour l'instant » quand `actif` est faux), liens vers les missions de recrutement et les contacts masqués.
- `CollaborateurPage` (`/admin/equipe/collaborateurs/:profilId`) : les 42 capacités du catalogue par rubrique, une case par capacité, valeur par défaut et décision (qui, quand) lisibles, « Bientôt » et « Réservée au super administrateur » sans case, changements accumulés puis UN `regler_capacites` avec motif ; ce que le super administrateur garde ; dossiers attribués (libérer) ; alertes reçues (seulement pour qui a `equipe.notifications`, le serveur refuse sinon) ; décisions récentes.
- `ContactsMasquesPage` (`/admin/equipe/signalements-contact`) : trois vues (à examiner, traités, tous), pagination par curseur, lire le message avec un motif (original et texte reçu par la famille), traiter (décision et note). Cinq états, une seule barre de défilement.
- Routes `RoutesGestionEleves.{equipe,collaborateur,contactsMasques}` dans `app_router.dart` ; ports équipe et contacts masqués dans `main.dart` ; un seul branchement de `CapacitesDirectionSupabase` (celui du socle).
- Clés `ge.equipe.*` et `ge.antifuite.*` (fr, en, ar), sources dans `tool/libelles_sources.json`, domaine `ge` dans `test/i18n/ar_domaines_test.dart`.
- Tests : `test/features/admin_equipe_direction/` (41 tests au total avec les captures, vrai routeur). Captures R3 : `docs/current/captures/E2E/GE-E-EQUIPE/` (équipe, collaborateur, contacts masqués : fr 1440, 1280, 390 ; ar 390 ; sombre 1440).

## Bloqué, non fait ou à savoir

- `lire_collaborateur.dossiers` ne rend que `{foyer, attribueLe}` : la page d'un collaborateur ne peut pas nommer la famille (« Dossier d'une famille »). À demander à V1-S-EQUIPE si le nom est voulu.
- `lire_fil_litige` et `echanges_enseignant_famille` (capacité `messages.lire_litige`, réservée au super administrateur) n'ont pas d'écran dans ce lot.
- Pages posées sous le domaine « Personnes » de la barre en attendant `AdminDomaine.equipe` (V1-E-BARRE-INSCRIPTIONS). Un `associe` voit encore la coquille restreinte tant que ce lot n'a pas remplacé le cas particulier de `app_router.dart`.
- Sans capacité, la page dit qu'elle est réservée et propose le retour, au lieu d'une redirection silencieuse.
- Ancienne page `/admin/personnes/equipe` gardée (ses missions de recrutement y vivent) ; pas de redirection posée (V1-MENAGE).
