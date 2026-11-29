# V1-E-EQUIPE : progression (29/11/2026)

Branche `claude/student-management-redesign-c8uhaq-e-equipe`, partie de l'invitation corrigée (PR #727) et du socle Dart.

## Fait (testé localement, rien prouvé en production)

- Port, modèles, adaptateur et faux de l'équipe de la direction : `lib/core/gestion_eleves/{port_equipe_direction,modeles_equipe_direction,equipe_direction_supabase}.dart`, `test/support/gestion_eleves/faux_equipe_direction.dart`. Gestes rendus en `ReponseGeste` du socle ; `42501` devient `CapaciteManquante` ; la double vérification rejoue le geste.
- `EquipeDirectionPage` (`/admin/equipe`) : collaborateurs, invitations en cours (révocation par la feuille existante de `admin_equipe`), inviter (courriel, nom, valeurs par défaut ou choix ligne par ligne, motif), réglage de qui reçoit quelle alerte (C8), lien vers les missions de recrutement. Deux colonnes bornées dès 900 de large, une colonne en dessous.
- `CollaborateurPage` (`/admin/equipe/collaborateurs/:profilId`) : les 42 capacités du catalogue par rubrique (9 rubriques), une case par capacité, valeur par défaut et décision (qui, quand) lisibles sur chaque ligne, « Bientôt » et « Réservée au super administrateur » sans case, changements accumulés puis UN geste `regler_capacites` avec motif ; ce que le super administrateur garde ; dossiers attribués (libérer) ; alertes reçues d'après les capacités ; décisions récentes.
- Routes `RoutesGestionEleves.equipe`, `.collaborateur`, `.contactsMasques` (cette dernière sans page), enregistrées dans `app_router.dart` ; ports branchés dans `main.dart` (équipe, et capacités du socle).
- Clés `ge.equipe.*` (fr, en, ar) et `ge.antifuite.masque*` ; sources dans `tool/libelles_sources.json` ; domaine `ge` ajouté à `test/i18n/ar_domaines_test.dart`.
- Tests : `test/features/admin_equipe_direction/equipe_direction_test.dart` (15 tests, vrai routeur, états chargement, vide, erreur, hors ligne, droits). Captures R3 : `docs/current/captures/E2E/GE-E-EQUIPE/` (fr 1440, 1280, 390 ; ar 390 ; sombre 1440 ; liste entière).

## Bloqué ou non fait

- **`ContactsMasquesPage` non faite** : le contrat ne donne pas la forme JSON de `lister_signalements_contact` ni de `lire_signalement_contact` ; la route existe, sans page. Le serveur filtre quand même.
- `mes_dossiers` non branché (il rend des lignes de `LigneFamille`, modèle de PERSONNES) : la page d'un collaborateur lit ses dossiers dans `lire_collaborateur`.
- Formes JSON devinées (contrat muet) : `lire_collaborateur.dossiers` et `.historique`, `lire_routage_notifications` (liste, ou objet avec `routage` ou `evenements`). Lecture tolérante ; à confirmer sur le serveur.
- Pages posées sous le domaine « Personnes » de la barre en attendant `AdminDomaine.equipe` (V1-E-BARRE-INSCRIPTIONS). Un `associe` voit encore la coquille restreinte tant que ce lot n'a pas remplacé le cas particulier de `app_router.dart`.
- Pas de retour automatique à `/admin` sans capacité : la page dit qu'elle est réservée et propose le retour.
- Ancienne page `/admin/personnes/equipe` gardée (ses missions de recrutement y vivent) ; pas de redirection posée (V1-MENAGE).
