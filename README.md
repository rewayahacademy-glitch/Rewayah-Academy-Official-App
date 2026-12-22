# Rewayah Academy

Application d'une école de Coran en ligne : classes stables en visioconférence (groupe, horaire régulier, enseignant attitré), suivi pédagogique, inscriptions, paiements et paie des enseignants. Quatre profils l'utilisent : famille et élève, enseignant, direction, contrôle et comptabilité. Interface en français, arabe et anglais.

## Architecture

| Partie | Rôle | Dossier |
| :--- | :--- | :--- |
| Application (Flutter, web en production) | écrans et navigation ; Riverpod, go_router | `lib/` |
| Base et règles métier (Supabase, PostgreSQL) | sécurité ligne par ligne, fonctions SQL, calculs d'argent | `supabase/migrations/` |
| Fonctions serveur (Deno) | jetons de salle, paiements, courriels, notifications, fichiers | `supabase/functions/` |
| Visio | LiveKit, jetons délivrés par le serveur | `lib/core/video/`, `lib/features/salle*/` |
| Fichiers | Cloudflare R2, accès par adresses signées | `supabase/functions/` |
| Paiements | Stripe | `supabase/functions/` |
| Site public | pages statiques construites en Python | `site-public/` |
| Hébergement | Vercel, déployé par GitHub Actions | `.github/workflows/` |

Dans `lib/` : `core/` (domaine, accès aux données, composants partagés, thème, traductions) et `features/` (un dossier par écran ou parcours). Les données passent par des interfaces (`port_*.dart`) et leurs adaptateurs (`*_supabase.dart`).

Principes : toute autorisation est décidée par le serveur ; aucun secret ni calcul financier de référence dans l'application ; un écran a ses états chargement, contenu, vide, erreur et hors ligne.

## Lancer en local

Prérequis : Flutter 3.47.9 (la version de la CI).

```sh
flutter pub get
dart run slang
dart run tool/generer_textes_par_code.dart   # si un texte lu par code change
dart run build_runner build --delete-conflicting-outputs
cp dart_define.example.json dart_define.json   # renseigner l'adresse et la clé publique Supabase
flutter run -d chrome --dart-define-from-file=dart_define.json
```

Ne jamais pointer un poste de développement vers la base de production pour essayer une écriture.

Pile complète locale (Supabase, LiveKit, boîte courriel de test) : `tool/e2e/pile.sh`, voir `tool/e2e/README.md` (Docker et Node 22 requis).

## Tester

```sh
dart analyze --fatal-infos
flutter test
dart run tool/verifier_jetons.dart          # règles de design
dart run tool/verifier_branchement.dart     # aucun fichier sans écran
dart run tool/verifier_conversations.dart
(cd site-public && python3 -m unittest discover -s tests -p 'test_*.py')
```

La base se vérifie sur un PostgreSQL vierge : `supabase/tests/stub_auth.sql`, puis les migrations, puis les scénarios `supabase/tests/scenarios_*.sql` (la CI n'en rejoue qu'une partie).

## Déployer

- Toute fusion dans `main` qui touche l'application ou le site **déploie en production** (`.github/workflows/flutter-deploy.yml`).
- Une pull request avec l'étiquette `apercu` produit un aperçu Vercel.
- Les migrations ne sont pas appliquées par la CI : elles s'installent séparément, selon `supabase/CLAUDE.md`. Une migration installée ne se modifie plus.
- Les secrets vivent dans GitHub Actions et Supabase, jamais dans le dépôt.

## Documentation

Spécifications et décisions : `docs/current/` (point d'entrée `00_LIRE_D_ABORD.md`).

## Licences

Polices et drapeaux : voir les fichiers `LICENSE` et `LICENCE` sous `assets/`. Code : propriété de Rewayah Academy, tous droits réservés.
