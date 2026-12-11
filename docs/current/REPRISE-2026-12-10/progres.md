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
| MUSHAF-FLUIDE (glisser, élastique, bornes) | #849 | fusionnée |
| LÈVRE (R-22) | #811 | fusionnée |
| C7 (R-21) | #806 | fusionnée |
| Courriels en anglais, arabe (R-09 en partie) | #852 | fusionnée ; annonces et message libre encore par Google (question au directeur) |
| Inscriptions P2 (R-01, R-03, R-04, R-05) | #851 | fusionnée ; migration `20261211100000` installée par le pilote |
| Petits restes (L1 clavier, L6 52 px) | #854 | fusionnée |
| Restes CL (notification, attente dépassée, minutes) | #855 | fusionnée ; migrations `20261211150000` et `150100` installées |
| PAIE-45-47 | #853 | fusionnée ; migration `20261211143000` installée ; politique `v2.3.0` au 01/01/2027 (date à confirmer) |
| L2 accueil famille | #856 | fusionnée |
| L3-L4 foyer, fiche enfant | #857 | fusionnée |
| 1B scène libre | #858 | fusionnée |
| 1C entrée | #859 | fusionnée |
| L5-L7-L8 historique, compte | #860 | fusionnée |
| 1D fin de séance | #861 | fusionnée |
| L9 espace élève | #862 | tests en cours, puis fusion |
| 1E défauts de la revue du parcours 1 (51, dont 12 bloquants) | `claude/salle-1e-revue` | en construction |
| L10-L13 espace enseignant | `claude/maquettes-l10-l13-enseignant` | en construction |
| C2 vidéo sobre (R-11), R-12, R-13 | à venir | après 1E (même zone) |
| R-35 fluidité, L0, L14-L20 | à venir | après 1E |
| Scénarios courriels et paie dans `ci.yml` | bloqué | `.github/` interdit au garde-fou : directeur |
| P6 (Praxis OAuth, GE, EV) | décision du directeur | liste groupée à la fin |

Non prouvé à ce jour : 1B, 1C, 1D n'ont aucune preuve dans un vrai navigateur ; le directeur fait les essais à la fin.

Agents lancés depuis le début : 1 audit, 1 relevé, 1 constructeur 1A, 2 correcteurs 1A, 1 preuve 1A (Sonnet) ;
1 mushaf (Opus) ; 1 relecteur #849 (Sonnet) ; 1B, inscriptions, C7 (Sonnet).
