# Journal de la reprise

## 10/12/2026

- Phase 0 (lecture, plan, aucun code). Lus : brief, page de pause, `SALLE-PLAN-2026-10-24.md`, extraits de
  `CAHIER-SALLE.md` et de `salle/JOURNAL-DECISIONS.md` (île, D-007). Audit des sources de vérité confié à 1 sous-agent
  de lecture (Sonnet) : `SOURCES-DE-VERITE.md`.
- Écrits : `REFERENCE-UX.md`, `SOURCES-DE-VERITE.md`, `PLAN.md`, `fonctions.json` (22 fonctions, toutes à false).
- Bloqué : fusion de #845 refusée à l'intégration GitHub (403), sortie du brouillon aussi. Le directeur fusionne.
- Bloqué : pile locale `tool/e2e/` indisponible (pas de Flutter dans le conteneur). Preuve sur l'aperçu Vercel.
- Budget : 1 sous-agent de lecture (Sonnet, environ 190 000 jetons). 0 agent de construction.
- Suivant : PR 1A (une seule vérité), 1 agent Sonnet, branche `claude/salle-1a-verite`.
- Captures du directeur (09/12 soir, tablette) : 12 fautes relevées dans `PLAN.md` ; 8 fonctions T01 à T08 ajoutées.
  Ordre changé : 1A vérité, **1B scène libre**, 1C entrée, 1D fin. Tablette ajoutée aux tailles de preuve.
- **Leçon (directeur, 10/12 : « plus de 100 fois qu'on en parle »)** : la fusion se fait par `gh api`, **une commande à
  la fois**, avec le nom exact du dépôt `repos/rewayahacademy-glitch/Rewayah-Academy-Official-App/pulls/<n>/merge`
  (et `/ccr/ready_for_review`) : c'est la seule forme que le garde-fou laisse passer (`garde.py:604-612`).
  L'outil MCP `merge_pull_request` répond 403 : ne pas s'y acharner.
- Relevé des lots (1 sous-agent Sonnet) : `LOTS.md`, 35 PR ouvertes, 50 lots R-01 à R-50, lots perdus listés.
  Registre périmé sur une douzaine de lignes (lots fusionnés encore marqués « À LIVRER »).

## 10-11/12/2026, suite

- Fusionnées : #845 (reprise), #847 (LOTS.md), #848 (PLAN, spec du 01/12), **#846 (1A vérité : page unique,
  présence, fin à l'heure, cahier, S08 sur toutes les cartes)**, déployée en production le 11/12.
- Preuve 1A : deux contextes, 6 tailles, `docs/current/captures/E2E/SALLE-1A/LIRE.md`. Non prouvé : S06 (heure
  serveur illisible jamais provoquée) ; repli de 15 min tant que le délai de la classe n'est pas lu.
- **Ordre du directeur (11/12)** : « ne t'arrête que quand tu as fini tous les lots anciens et nouveaux » ; il ne
  fait que les essais à la fin. La passe de 5 minutes avant fusion est levée par cet ordre.
- Bloqué : fermer une PR remplacée (#825, #789) est refusé par le garde-fou (seuls les commentaires de PR sont
  permis). Liste à fermer donnée au directeur à la fin.

### Suivi des lots (mis à jour à chaque fusion)

| Lot | PR / branche | État |
| :-- | :-- | :-- |
| 1A vérité | #846 | fusionnée, en production |
| MUSHAF-FLUIDE (glisser, élastique, bornes) | #849 | tests en cours, puis fusion |
| LÈVRE (R-22) | #811 | main fusionné dedans, tests en cours, puis fusion |
| 1B scène libre (T01-T08, B01-B05, SPEC §0) | `claude/salle-1b-scene` | en construction (Sonnet) |
| Inscriptions P2 (R-01, R-03, R-04, R-05) | `claude/inscriptions-p2` | en construction (Sonnet) ; migration R-05 à installer par le pilote |
| C7 (R-21) | #806 | reprise (Sonnet) |
| 1C entrée, 1D fin | à venir | après 1B |
| C2 vidéo sobre (R-11), R-12, R-13 | à venir | après 1B (même zone) |
| P3 Google Traduction (R-09) | à venir | après P2 |
| P5 maquettes (R-34, L0-L20) | à venir | après salle |
| P6 (paie, Praxis OAuth, GE, EV) | décision du directeur | liste groupée à la fin |

Agents lancés depuis le début : 1 audit, 1 relevé, 1 constructeur 1A, 2 correcteurs 1A, 1 preuve 1A (Sonnet) ;
1 mushaf (Opus) ; 1 relecteur #849 (Sonnet) ; 1B, inscriptions, C7 (Sonnet).
