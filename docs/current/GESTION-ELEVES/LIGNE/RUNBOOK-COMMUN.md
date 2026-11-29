# Ligne de production GESTION-ELEVES : mode d'emploi commun à tout agent

Directeur, 28/11/2026 : « pour chaque agent il faut lui donner son run book et sa checklist d'objectifs à atteindre
qu'il ne laissera jamais » ; « aucune étape ni tâche ne se perde en cours de route ».

## Avant d'écrire une ligne

1. Lire, dans cet ordre : `../DECISIONS-ARBITREES-2026-11-28.md`, `../ETUDE-DOMAINE.md`, `../CONTRAT-V1.md` (dès qu'il
   existe), puis **seulement** les fichiers que ton cahier nomme. `supabase/CLAUDE.md` si tu touches au serveur,
   `lib/CLAUDE.md` si tu touches à un écran.
2. Chercher dans le dépôt ce qui fait déjà la chose (`grep`), et le réutiliser. Ne jamais écrire une seconde
   version d'une fonction ou d'une page qui existe.
3. Ta tâche porte un identifiant dans `taches.json` (exemple `V1-S-COMPTES`). Tu ne modifies pas `taches.json` :
   le pilote le tient.

## Pendant

- Une branche par lot, nommée par le pilote ; des commits petits et fréquents, chacun avec un message clair.
- Serveur : migrations **additives seulement** (aucune donnée existante supprimée : « la plupart sont des élèves
  réels »), dans ta plage de numéros ; `SECURITY DEFINER`, `SET search_path = ''`, garde de capacité, réponse
  uniforme, clé d'idempotence, motif pour tout geste qui change un état (voir `CONTRAT-V1.md`) ; un fichier de
  scénarios `supabase/tests/scenarios_<lot>.sql` qui prouve chaque geste, ses refus et sa concurrence.
- Écran : réutiliser `lib/core/widgets/` (listes, `EspaceTravailAdaptatif`, menus) ; clés i18n en ajout seulement,
  sous ton préfixe, en français, arabe et anglais ; routes dans `lib/core/router/routes_gestion_eleves.dart` ; cinq
  états (chargement, contenu, vide, erreur, hors ligne) ; une seule barre de défilement ; aucune carte de téléphone
  étirée sur ordinateur ; vocabulaire de `.claude/skills/mots-rewayah` (« classe », jamais « groupe » ; « la
  direction », jamais « admin »).
- Le dépôt est public : **aucun nom réel** de personne dans le code, les tests, les documents ou les captures.
- Tu tiens à jour, dans ta branche, `docs/current/GESTION-ELEVES/LIGNE/progres/<ID>.md` : ce qui est fait, ce qui
  reste, ce qui bloque, avec l'heure.

## Avant de rendre la main : ta check-liste, sans exception

- [ ] Chaque objectif de ton cahier est atteint, ou nommé comme bloqué avec la cause exacte et ce qu'il faut.
- [ ] Serveur : la migration passe sur un Postgres nu après toutes les autres (`supabase/tests/stub_auth.sql`, puis
      toutes les migrations dans l'ordre, puis tes scénarios) ; sortie collée dans ton rapport.
- [ ] Écran : `dart run slang`, `dart run build_runner build --delete-conflicting-outputs`,
      `dart analyze --fatal-infos`, `flutter test` (au moins les tests touchés), `dart run tool/verifier_jetons.dart`,
      `dart run tool/verifier_branchement.dart`, `dart run tool/verifier_conversations.dart` : sorties collées.
- [ ] Une PR en brouillon vers `main`, dont la description commence par ce qui est faux, non prouvé ou bloqué.
- [ ] Ton rapport final au pilote : ce qui est fait (avec preuve), ce qui ne l'est pas, les fichiers touchés, le
      numéro de PR, les migrations à installer.

« Presque fini », « à faire plus tard », « non testé » ne sont pas des comptes rendus acceptés. Si tu ne peux pas
finir, tu dis exactement où tu t'arrêtes et pourquoi.

## Ce que tu ne fais jamais

Fusionner une PR ; installer une migration en production ; écrire en production (lecture seule seulement) ;
toucher `.github/`, `pubspec.yaml`, `vercel.json`, `.claude/settings*.json`, `.claude/hooks/` ; toucher la paie des
enseignants ; supprimer une donnée existante.

## Dettes connues de la ligne (pilote, 29/11)
- `.github/workflows/ci.yml` ne rejoue pas les scénarios des lots GE (`scenarios_ge_*.sql`, `scenarios_equipe_invitation.sql`,
  `scenarios_paiement_plusieurs_mois.sql`) : `.github/` est hors de portée des agents. Le pilote les rejoue sur Postgres nu
  avant chaque installation ; l'ajout à `ci.yml` est à faire par le directeur ou sur son ordre.

## Modèles (directeur, 29/11 : « Attention à Fable, il consomme beaucoup »)
- Fable seulement pour une relecture où une erreur coûte de l'argent, ouvre un droit, ou abîme de vraies données ou de vrais
  messages (paiement, remboursement, droits, placement, filtre des messages). Jamais pour concevoir une page, inventorier,
  fusionner ou corriger des textes : Sonnet. Une relecture Fable porte sur un diff précis, pas sur tout un lot déjà relu.

## Machine partagée (pilote, 29/11)
- Plusieurs agents testent sur la même machine. **Jamais de `pkill`, `killall` ni `kill` d'un processus que tu n'as pas lancé**
  (`flutter_tester`, `dart`, `postgres`) : tu arrêtes les tests d'un autre agent. Arrête seulement tes propres processus, par leur
  numéro, que tu as noté au lancement.
- Une base Postgres de test se supprime dès la fin du rejeu ; un dossier de captures ou de journaux temporaire aussi.
