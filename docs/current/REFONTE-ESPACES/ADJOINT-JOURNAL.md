# Journal de l'adjoint du pilote, refonte des espaces (03/12/2026)

Rôle : relecture et surveillance des PR `claude/jolly-turing-urmofs-*`, propositions d'arbitrage au pilote.
Aucune fusion, aucun push sur un lot, aucune écriture en production. Un test vert n'est pas une preuve.

## 03/12/2026, vers 23 h : état des lieux (envoyé au pilote)

| PR | Lot | CI | Constat principal |
| :-- | :-- | :-- | :-- |
| #805 | C4 CANDIDATS | **échec réel** | `marquer_guide_lu()` hors liste blanche AF-LB (`scenarios_af_liste_blanche_volatiles.sql:916`) ; espace sécable avant « : » dans `guideCandidat.phrase` (`typographie_fr_test.dart:60`). Migration `20261210213000` : 0 mot d'effacement, RLS sans politique, définisseur à chemin vide |
| #804 | C2 VIDÉO | **échec réel** | R3 : `lib/` change sans capture ; AR-COMPLET-1 : domaine `videoSobre` absent de `_domaines`. Voix intacte. Onglet caché = caméra coupée (voulu, à dire) |
| #797 | C5 ICÔNES | verte | La planche porte une lèvre (`planche-familles.html:69`, `.reco`). Arbitrage proposé : Tabler 1,75 |
| #799 | D2 | verte | Règle morte de lèvre `.oblig` (`_style.css:191`, annulée à :344) à supprimer ; drapeau seulement dans le détail du profil : conforme |
| #798, #800, #801, #802, #806, #808, #795 | | verte ou en cours | rien de bloquant relevé |

Conflit prévu : #804 × #805 sur la fin des `assets/i18n/*.json` et `strings*.g.dart`.

Arbitrages proposés au pilote (consigne 34) : A1 Q1 à Q6, D4 §10 Q1 à Q6, D3 (témoin du micro, « +1 », « Ajouter 2 min »,
appui long), D2 (onglet Élèves, Communauté), PFS A6 à reporter dans `DECISION-TARIFS`. Détail dans le message au pilote ;
le pilote les écrit dans leurs sources.
