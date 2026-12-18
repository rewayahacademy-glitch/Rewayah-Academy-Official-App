# Supplément au mode d'emploi commun (harmonisation du 17/12/2026)

Base : `docs/current/GESTION-ELEVES/LIGNE/RUNBOOK-COMMUN.md`, à suivre en entier. Ce supplément le précise pour
l'harmonisation. En cas de contradiction, ce supplément prévaut.

## 1. Il n'y a plus de base de test

Tout ce qui est fusionné se voit en production, chez de vrais élèves. Donc :
- **lecture seule** en production (`execute_sql` en `SELECT` seulement ; le garde-fou refuse le reste) ; jamais
  `apply_migration` : le pilote installe ;
- les migrations sont **additives** ; tout `DROP` est nommé en tête de fichier avec sa raison ; jamais `DELETE` ni
  `TRUNCATE` de données ;
- avant de modifier une fonction, **recopier son corps depuis la production** (`select pg_get_functiondef(...)`) : le dépôt
  peut avoir une version de retard ; écrire dans le rapport si les deux différaient.

## 2. Outils de la machine

- Flutter 3.47.9 est dans `/opt/flutter/bin` : `export PATH=/opt/flutter/bin:$PATH`.
- Postgres 16 tourne en local (`PGPASSWORD=postgres psql -h localhost -U postgres`). La base modèle `base_nue` contient
  `stub_auth.sql` et **toutes** les migrations de `main` au 17/12. Pour ton lot : `createdb -h localhost -U postgres -T
  base_nue <lot>` (ex. `h2`), puis tes migrations, puis tes scénarios et les scénarios voisins. La CI rejoue sur
  Postgres 17 : n'utilise rien de propre à la 16.
- Dans un worktree : `flutter pub get --offline` avant `flutter test`, puis `git checkout pubspec.lock` avant chaque
  commit (`git diff origin/main --stat -- pubspec.lock` doit être vide).

## 3. Ce que tout lot rend

1. La **carte des conséquences** de chaque geste touché (modèle : `PLAN-MAITRE-2026-12-13.md` §1), dans la PR.
2. Les objectifs chiffrés de son cahier, un par ligne : « atteint » avec la preuve (test, scénario, mesure), ou
   « NON FAIT » avec la cause.
3. Une PR en brouillon vers `main`, branche `claude/h<n>-<sujet>`, dont la description commence par ce qui est faux, non
   prouvé ou bloqué, puis la carte, puis les objectifs, puis les migrations à installer **dans l'ordre**, avec le nombre
   de `DELETE`, `DROP`, `TRUNCATE`.
4. Une ligne au registre `docs/current/REGISTRE-LOTS.md` (à la fin du fichier, une seule ligne).
5. Le rapport final au pilote, court : d'abord ce qui n'est pas fait ou pas prouvé.

## 4. Interdits propres à l'harmonisation

- Toucher un fichier hors de sa zone (cahier, §« Zone ») : si c'est indispensable, s'arrêter et le dire au pilote.
- Créer un second circuit à côté d'un existant (paiement, remplacement, notifications) : on corrige l'existant.
- Une valeur réglable en dur (durée, seuil, montant) : elle se lit dans `app_config` ou la politique commerciale.
- Un écran qui relance à l'infini : trois essais espacés au plus, puis « Réessayer ».
- Un texte qui promet un délai, un montant ou une règle que le serveur ne tient pas.
- Tout nom réel de personne dans le dépôt.
