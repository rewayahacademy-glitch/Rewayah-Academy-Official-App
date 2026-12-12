# P6-MICRO-PAUSE : empêcher la réouverture du micro pendant la pause (12/12/2026)

## Inventaire (avant d'écrire)

- **Pause en base** : `pause_seances.statut = 'en_cours'` (migration `20261012061517`), démarrée et terminée par `pause_seance_demarrer` / `pause_seance_terminer` (enseignant seul). Cette table est révoquée à tous les rôles, `service_role` compris : aucune fonction Edge ne pouvait la lire.
- **Client** : `salle_page.dart` ferme le micro et la caméra de l'appareil au début de la pause (`_suivrePause`, L17) et `scene_pause.dart` l'annonce. Rien n'empêchait de rouvrir le micro : le droit de publier restait dans le jeton LiveKit.
- **Serveur LiveKit déjà en place** : `_shared/livekit.ts` pose et retire les droits de publication par `updateParticipant` (`poserPublication`, `fermerPublication`) pour trois règles : micro avant l'enseignant, récitation d'un camarade, fermeture après son départ. `retablirPublication` est le seul chemin qui rend un droit (webhook à chaque entrée et sortie, filet de l'élève, jeton). `create-room-token` signe un jeton sans droit de publier quand `doitDifferer`.
- **Client, droits vivants** : `DroitsPublicationVivants` relit la permission LiveKit du participant ; un droit retiré donne `publicationDifferee`, le bouton du micro n'est pas rendu et `texteMicroEnAttente` dit pourquoi.

## Ce qui est livré

1. Migration additive `20261213200000_p6_micro_pause.sql` : une fonction de lecture `public.pause_seance_en_cours(uuid)`, réservée à `service_role`. Vraie si la pause est `en_cours`, la séance en cours, et l'heure de reprise (début + durée prévue) non passée. Aucune table, aucune donnée touchée, zéro DELETE, DROP ou TRUNCATE.
2. `_shared/publication_differee.ts` : `doitDifferer(..., enPause)` et `elevesAFermerPourPause`. `_shared/livekit.ts` : `retablirPublication(route, cible?, enPause)` ; en pause, rien n'est rendu et tout élève resté ouvert perd micro et caméra.
3. Nouvelle fonction Edge `salle-pause` (`{ session_id }`, enseignant effectif seul, l'état est relu en base, le corps ne décide rien). Entrée dans `config.toml`.
4. `create-room-token` : un élève qui entre ou demande son jeton pendant la pause l'obtient sans droit de publier ; le filet n'y rend rien. `livekit-webhook` : chaque entrée ou sortie relit la pause.
5. Client : `PauseSeanceSupabase.demarrer` et `terminer` appellent `salle-pause` après la base (un échec ne défait pas la pause). L'élève lit « Pause : votre micro revient à la reprise. » à la place du bouton (fr, en, ar ; tutoiement ; Interface guidée).

## Limites dites

- Rien prouvé sur un vrai serveur LiveKit : les décisions sont testées en Deno (fonctions pures), l'appel `updateParticipant` est le même que celui des gestes de récitation (prouvé le 11/11 sur la pile locale). Le scénario `scenarios_micro_pause.sql` prouve les droits et la lecture seulement si la base de test contient une séance en cours.
- Fin de pause : à l'heure de reprise, la base dit « plus de pause » seule ; l'élève redemande son droit au filet existant (`retablir_publication`) à reprise + 1 s, puis une fois 5 s plus tard si la réponse est « différé » (`FiletPublication.reveillerApres`). Sans l'élève connecté à ce moment-là, le droit revient à l'entrée suivante ou à `terminer`.
- Les élèves ne sont pas déconnectés : seule la publication est retirée.

## Captures

`micropause_eleve_pause_{390,1024}_{light,dark}.png` : l'élève en pause, données de démonstration.
