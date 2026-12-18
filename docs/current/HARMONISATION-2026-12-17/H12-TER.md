# H12-TER : la ligne « Pays » de l'enseignant montre le nom du pays, jamais un code (18/12/2026)

Suite de H12-BIS §0.2. Décision du pilote (règles 1 et 8), décision du directeur du 03/12 (« un seul pays : celui du
fuseau horaire, écrit en toutes lettres ») et du 18/12 (« S'il y a des fonctionnalités doubles […] tu les supprimes »).
Branche `claude/h12ter-pays`, PR brouillon. **Aucune migration, aucun changement serveur.**

## 0. D'abord ce qui est faux, bloqué ou non prouvé

1. **Rien n'est prouvé en production.** Rien n'est fusionné. Les captures viennent de tests avec des données fictives.
2. **La suite complète `flutter test` n'a pas été menée à son terme** (trop longue pour la session). Passés : tout
   `test/features/profil_enseignant_test.dart`, `test/features/profil_enseignant/`, `test/features/ens_pays1/`,
   `test/features/ville/`, `test/features/compte/`, `test/features/drapeaux_enseignants/`, `test/core/i18n/`,
   `test/core/lieu/`.
3. **Les valeurs enregistrées en base ne sont pas réécrites.** Un ancien nom libre (« Qatar ») s'affiche tel quel ;
   un ancien nom des 19 pays (« France ») se lit dans la langue de l'écran ; un code (« GN ») se lit par son nom.
   Rien n'est migré.
4. **Le changement de la lecture touche aussi les autres endroits qui affichent le pays d'un enseignant**
   (`nomPaysDansLaLangue`, partagé) : un code à deux lettres y devient un nom partout. C'est voulu, mais non vérifié
   écran par écran hors des tests cités.
5. **Les cartes de `/ville`** : je n'ai pas pu reproduire l'inégalité signalée (à 1280 et 1440, mes captures montrent
   déjà des cartes de même largeur, car la colonne est étroite). Par sécurité les cartes passent en liste compacte
   (`compacte: true`, le mode « jamais de bento » déjà existant du composant) : même largeur à toutes les tailles
   d'écran, mais elles sont un peu plus basses qu'avant (écart visible sur les captures).
6. Sur les captures, la ligne « Langues » montre « francais » : c'est le faux référentiel de la capture (vide), pas
   l'application.

## 1. Ce qui change

- La ligne « Pays » de Identité professionnelle est une lecture : le nom du pays en toutes lettres, dans la langue de
  l'interface (« Guinée », « غينيا »), déduit du code enregistré par la ville ; jamais « GN ». Sans pays : « Non
  renseigné ».
- Toucher la ligne ouvre `/ville` (comme la ligne Fuseau). Hors ligne : lecture sans geste, jamais grisée.
- Le résumé de l'identité professionnelle suit la même lecture.
- Réutilisé, rien de nouveau : `nomPaysDansLaLangue` (`lib/core/widgets/pays_enseignant.dart`) apprend à lire un code
  ISO à deux lettres via `paysDuCode` de `lib/core/i18n/pays_iso.dart`.
- Doublon supprimé : la feuille « Pays » et sa liste de 19 pays. Elle n'avait aucun autre appelant dans `lib/`.
  Le champ `pays` de `maj_profil_enseignant` n'est plus envoyé par l'application (le service garde son paramètre,
  non touché).

## 2. Fichiers et clés supprimés

- Supprimés dans `lib/features/profil_enseignant/declaration_choix.dart` : `PaysPropose`, `paysProposes`,
  `paysOrdonnes`, `paysPreselectionne`, `paysDeLaReponse`, `FeuillePays`.
- Clés de texte supprimées (fr, en, ar) : `enseignant.profil.modifierPays`, `paysConsigne`, `paysDuFuseau`,
  `paysRequis`.
- Tests supprimés ou réécrits : groupe « Pays proposes » et test « le pays se choisit » de `form_l8_test.dart`
  (la feuille n'existe plus) ; les deux tests d'écriture du pays de `profil_enseignant_test.dart` sont refaits sur la
  feuille des langues ; `ens_pays1_test.dart` lit `codesIsoDesPays` au lieu de `paysProposes`.
- Ajoutés : tests H12-TER (Guinée en fr, nom en arabe, ancien nom libre, ancien nom des 19, sans pays, toucher
  ouvre `/ville`, hors ligne sans geste) ; capture `test/capture/h12ter_pays_capture_test.dart`.

## 3. Captures (R3, vraies polices)

`docs/current/captures/E2E/h12ter-pays/` : Identité professionnelle 1440 fr, 1440 ar, 390 fr ; `/ville` 1280 et 1440
fr. Regardées : « Guinée » / « غينيا », aucune lèvre, aucun code.
