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
