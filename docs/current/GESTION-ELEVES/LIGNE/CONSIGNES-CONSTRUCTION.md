# Vague 1 : consignes communes aux agents de construction (29/11/2026)

À lire après `RUNBOOK-COMMUN.md` (sa check-liste reste obligatoire) et avant ton cahier (`CAHIERS-V1.md`).

1. **Ce qui fait foi** : `../CONTRAT-V1.md` (noms, paramètres, réponses, capacités, plages, qui retouche quelle
   fonction existante, §6.1), puis `../MOTEURS.md` pour les moteurs, puis `../DECISIONS-ARBITREES-2026-11-28.md`.
   Si le contrat est faux ou ambigu sur un point, choisis la solution la plus sûre, écris-la dans ton fichier de
   progrès et dans ta PR, et continue : ne t'arrête pas.
2. **Le socle** (migration `20261210115000_ge_socle.sql` et socle Dart du §4.2) est écrit **en même temps que toi**
   sur la branche `claude/student-management-redesign-c8uhaq-socle`. Code tout de suite contre les signatures du
   contrat. Avant de rejouer tes migrations ou de compiler : `git fetch origin claude/student-management-redesign-c8uhaq-socle`
   puis `git merge --no-edit FETCH_HEAD`. Si la branche n'existe pas encore, avance sur ce qui ne la demande pas, et
   réessaie toutes les 5 minutes (`git ls-remote origin claude/student-management-redesign-c8uhaq-socle`). Ne
   réécris jamais une fonction du socle dans ton lot ; si elle te manque, écris-le au pilote dans ton rapport.
3. **Flutter** est dans `/opt/flutter` : préfixe tes commandes par `export PATH=/opt/flutter/bin:$PATH &&`, et lance
   `flutter pub get` une fois dans ton espace de travail.
4. **Postgres nu** : `supabase/tests/stub_auth.sql`, puis toutes les migrations dans l'ordre, puis tes scénarios
   (regarde comment `tool/e2e/` ou les rapports précédents le font ; `psql` est installé). Colle les lignes clés de
   la sortie dans ton rapport.
5. **Production** : lecture seule (outil Supabase `execute_sql`, SELECT seulement, projet `gggmtelinlpseweouyav`),
   notamment pour **relire le corps installé d'une fonction avant de la retoucher par ancrage** (la production fait
   foi). Jamais `apply_migration`, jamais d'écriture.
6. **Écrans** : règles du contrat §4 ; mesures et captures R3 obligatoires (la CI refuse une PR qui change `lib/`
   sans capture dans `docs/current/captures/E2E/<lot>/` ; méthode : `docs/current/captures/E2E/whatsapp-famille/journal.txt`) ;
   après `dart run slang`, **commite les fichiers générés** (la CI « build web » compare). Données de test seulement.
7. **Ta branche** est nommée dans ton message de lancement. Commits fréquents ; push (4 essais si erreur réseau) ;
   messages de commit terminés par les deux lignes `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` et
   `Claude-Session: https://claude.ai/code/session_0163KjryLvNNNwVyBNHt4vqQ` (ou ton vrai modèle si la règle
   d'attribution l'exige).
8. **PR en brouillon** vers `main` (outil `mcp__github__create_pull_request`, owner `rewayahacademy-glitch`, repo
   `Rewayah-Academy-Official-App`, `draft: true`), titre `GE <LOT> : …`, description qui commence par « Ce qui est
   faux, non prouvé ou bloqué », puis ce qui est fait avec preuve, les migrations à installer dans l'ordre, les
   captures ; se termine par `🤖 Generated with [Claude Code](https://claude.com/claude-code)`. Ouvre-la dès ton
   premier envoi utile, puis pousse dessus.
9. **Fichier de progrès** `docs/current/GESTION-ELEVES/LIGNE/progres/<ID>.md` dans ta branche, tenu à jour.
10. **Rapport final au pilote** (moins de 500 mots) : chaque objectif de ton cahier coché ou bloqué (cause exacte),
    sorties clés des vérifications, PR, migrations à installer, ce que la CI doit encore dire.
11. **Conflit avec `main` après une fusion d'un autre lot** (règle du pilote, 29/11) : `git fetch origin main
    claude/student-management-redesign-c8uhaq && git merge origin/main`. Sous `docs/current/GESTION-ELEVES/` : prends la
    version de la branche du pilote (`git checkout origin/claude/student-management-redesign-c8uhaq -- <fichier>`).
    `assets/i18n/*.i18n.json` : garde les clés des deux côtés. Fichiers slang générés : ne pas résoudre à la main,
    relancer `dart run slang` et commiter. `supabase/tests/scenarios_af_liste_blanche_volatiles.sql` : garde les lignes
    des deux côtés dans `v_liste`. Tout autre conflit : garder les deux intentions et le dire au pilote.
12. **Textes : les cinq tests qui ont fait échouer les lots du 29/11** (pilote). Avant chaque push qui touche
    `assets/i18n/`, lance avec `-j 1` : `test/core/i18n/typographie_fr_test.dart` et `test/garde/ponctuation_fr_test.dart`
    (espace insécable U+00A0 avant « : ; ? ! », jamais d'espace normale), `test/i18n/ar_domaines_test.dart` (chaque clé
    française a sa traduction arabe), `test/features/com_annonces/com_rc7_lot_l_arabe_test.dart` (« رد » sans chadda),
    `test/core/communications/socle_communications_test.dart` (ne rien ajouter sous `com.socle.*` qui n'y appartient
    pas). Et la revue de la CI : `dart run tool/verifier_revue.dart --detail --regle=cartes-collees,bouton-recompose,libelle-ambigu,mot-interne,erreur-sans-action`
    (0 violation ; un message d’erreur nomme toujours une action, par exemple « Réessayez »). Et
    `test/core/reseau/etat_sans_donnees_test.dart` : un message d’erreur ne parle jamais de « connexion » ni de « hors
    ligne » (le hors-ligne a son bandeau) ; écrire « … n’a pas pu être lu. Réessayez. » Et `test/core/i18n/elision_test.dart` :
    jamais « de » ou « que » devant un paramètre de nom ({nom}, {prenom}). Paramètres arabes cernés par U+2068 et U+2069.
    Et `test/features/tb_recette/synchronisation_test.dart` : un succès ne dit jamais « enregistré », « sauvegardé », « حُفظ » ; il
    dit le résultat. Et `test/accessibilite/admin_ad11_test.dart` : aucun libellé coupé à 200 %. Et
    `test/tool/garde_fous_test.dart` : `dart run tool/verifier_revue.dart --detail` sur TOUTES les règles (pas seulement les cinq
    de la CI) ne doit rien ajouter au-dessus du socle (ex. `plein-multiple` : un seul bouton plein par écran ou feuille).
13. **Trois défauts vus en production le 29/11, à ne plus refaire** (pilote, après la vidéo du directeur).
    - **Une fonction qui écrit n'est jamais STABLE ni IMMUTABLE**, même pour une seule ligne de journal
      (`log_sensitive_access`, `ge_journal`, INSERT, UPDATE). PostgREST exécute une fonction STABLE en lecture seule :
      l'écriture lève 25006 et l'écran reçoit HTTP 405, en boucle. Nos scénarios ne le voient pas : ils appellent la fonction
      dans une transaction ordinaire. Le scénario de la liste blanche des volatiles (rejoué par la CI) le refuse désormais.
      Cas réel : `lire_famille`, la page d'une famille ne s'est jamais ouverte (correctif `20261210196000`).
    - **Aucun caractère non ASCII dans le code SQL exécutable d'une migration** (classes de caractères arabes, lettres
      accentuées dans un `translate`) : écrire `pg_catalog.chr(1611)` ou `\u064B` dans une expression régulière. Les commentaires
      restent libres. Cause : à l'installation, la recopie d'une classe arabe s'est inversée à l'affichage (`private.nom_mots`).
      L'installateur compare toujours le md5 de chaque fonction créée au fichier, et signale tout écart.
    - **Un lien vers une famille, un élève ou un dossier vise sa page, par son identifiant** (`RoutesGestionEleves.famillePour(id)`,
      `elevePour(id)`), jamais une ancienne adresse à paramètres (`/admin/personnes?onglet=…&element=…`) : la refonte redirige
      ces adresses vers la liste et perd l'élément. Avant de rendre, cherche dans tout `lib/` les anciennes adresses du domaine
      que tu remplaces.
