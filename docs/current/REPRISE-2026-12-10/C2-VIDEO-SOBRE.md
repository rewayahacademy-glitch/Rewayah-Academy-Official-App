# C2, vidéo sobre : état vérifié au 11/12/2026 (lot R-11)

Résultat en une phrase : **#804 a tout livré, dans `main`, avec ses tests et ses captures ; la branche brouillon est une
version plus ancienne du même travail et n'apporte rien. La contradiction de `LOTS.md` R-11 est levée : le lot est livré
côté code, jamais prouvé sur un vrai LiveKit.** Aucun code n'a donc été écrit pour ce lot.

## Ce que contient la branche brouillon

`origin/claude/student-management-redesign-c8uhaq-video-sobre-brouillon` : un commit (`be4aee2d2`, « NON TESTÉ »), parti de
`b388bda26` (01/12), 4 fichiers, +558 / -50 : `video_sobre.dart` (297 lignes), `livekit_session_provider.dart`,
`video_camarades.dart`, `video_session_provider.dart`. Les mêmes fichiers sont ceux que #804 (`e2daaa690`, puis `2a62d0879`,
revue adverse du 04/12) a repris, étendus (1712 lignes, files, voyant, reprise, tests) et fusionnés. Le brouillon n'a pas de
test, pas de captures, et date d'avant les arbitrages du 03/12 et du 04/12 : **à ne pas reprendre ; la branche peut être
supprimée sur ordre du directeur** (je ne l'ai pas fait).

## Les quatre points

| Point | État | Où dans `main` | Test |
| :--- | :--- | :--- | :--- |
| 540p | **déjà dans main** | `lib/core/video/livekit_session_provider.dart:27` (`debitMaxVideo` 600 kbit/s), `:43` (`h540_169`), `:83-84` (`adaptiveStream`, `dynacast`), `:97-104` (simulcast, couches 180p et 360p) | `test/core/video/reglages_salle_test.dart` |
| Caméra coupée au partage du mushaf (et du tableau, et hors de l'écran) | **déjà dans main** | règle `lib/core/video/video_sobre.dart:197` (`coupureCamera`), pilote `:627` (`PiloteCameraSobre`), application `livekit_session_provider.dart:1631-1655`, scène posée par `lib/features/salle/salle_page.dart:332` et `:1014` | `test/core/video/video_sobre_test.dart` (groupe « la camera locale », « le voyant dit la verite ») ; `test/features/salle/video_sobre_salle_test.dart` |
| En récitation, seule la vidéo de l'élève qui récite est reçue | **déjà dans main** | `lib/core/video/video_sobre.dart:100-141` (`aLaParole`, `qualiteVideoRecue`, étapes 3 et 6) | `video_sobre_test.dart` « faire reciter : seule la video du recitant » ; `video_sobre_salle_test.dart` (récitation, `SallePage` réelle) |
| Pistes cachées désabonnées | **déjà dans main** | `livekit_session_provider.dart:1776-1806` (`_accorderVideosMaintenant` → `accorderAbonnementsVideo`), adaptateur SDK `:2476-2486` (`subscribe()`, `unsubscribe()`, `setVideoQuality`) ; cache de rendus oublié quand la qualité est « aucune » | `video_sobre_test.dart` (« qui recoit quelle video », « le moteur ») ; `test/features/salle/video_sobre_vignettes_test.dart` |

API vérifiée dans `livekit_client` 2.12.0 (`pubspec.lock`) : `RemoteTrackPublication.subscribe()`, `unsubscribe()`,
`setVideoQuality(VideoQuality)` existent (`publication/remote.dart:304`, `:347`, `:355`) ; il n'y a pas de `setSubscribed` dans
cette version, le code utilise les deux méthodes.

## Contrôle du 11/12

`flutter test` sur `video_sobre_test`, `video_camarades_test`, `reglages_salle_test`, `video_sobre_salle_test`,
`video_sobre_vignettes_test` : 120 réussis, 30 sautés (captures, sans `CAPTURE_DIR`). Captures existantes :
`docs/current/captures/E2E/C2-VIDEO-SOBRE/`.

## Ce qui reste faux, non prouvé ou non fait

- **Rien n'est prouvé sur un vrai LiveKit** : tout repose sur un faux moteur. Le volume réel en Go (tableau de bord LiveKit,
  une semaine de séances, avant et après) n'a jamais été lu : les chiffres de la décision restent des estimations.
- **Vignettes défilées hors de l'écran** (Meet, Zoom) : pas de code propre. Seul `adaptiveStream: true` (réglage du SDK, qui
  suspend une vidéo dont le rendu n'est pas visible) joue ce rôle ; non vérifié en réel. Si la grille d'une classe pleine déborde
  de l'écran, c'est le point à mesurer d'abord.
- Les deux limites déjà écrites dans `DEFAUTS-PARCOURS-1.md` (item 12, libellés de la barre) ne dépendent pas de ce lot.
