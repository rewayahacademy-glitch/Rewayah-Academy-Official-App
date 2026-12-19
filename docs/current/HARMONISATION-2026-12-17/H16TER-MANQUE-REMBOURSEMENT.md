# H16-TER : la somme qui manque à un remboursement se voit, et se ferme par « J'ai remis la somme » (19/12/2026)

Lot confié par le pilote le 19/12/2026 (règle 8 de `CLAUDE.md` : décision du pilote, non reposée au directeur), suite
de H16-BIS (`H16BIS-REPRISE.md`, §0 troisième point et §5) et de la règle Q11 du directeur du 18/12
(`DIRECTEUR-2026-12-18-MATIN.md`). Interrompu par erreur puis repris le même jour sur ordre du directeur.

Branche `claude/h16ter-manque-remboursement` (partie de `main` après #1040 ; `main` après #1042, H27-BIS, puis après #1041, H19-G, fusionnés dedans).
Migration `supabase/migrations/20261221200000_h16ter_manque_remboursement.sql`. Scénario
`supabase/tests/scenarios_h16ter_manque_remboursement.sql`. Captures `docs/current/captures/E2E/H16TER/`.

## 0. Ce qui est faux, bloqué, inconnu ou non prouvé

- **Rien n'est installé, rien n'est prouvé en production.** Aucune PR n'est ouverte (le brief le réserve au pilote),
  la migration n'est pas installée. « Fait » attend la preuve du directeur.
- **Le directeur ne pourra pas l'essayer tout de suite.** En production, aucun remboursement n'a jamais manqué
  d'argent (lu le 19/12, lecture seule : 0 audit `tresorerie_remboursement_manque`, 0 transfert
  `h16bis_complement_remboursement`). La liste ne montrera une somme à remettre que le jour où un remboursement
  dépassera l'argent des familles et l'argent libre réunis. Aucune reprise de l'existant n'est donc nécessaire, et
  aucune n'est faite.
- **« J'ai remis la somme » ne change pas le solde de la trésorerie libre dans les comptes.** C'est la décision du
  pilote (le geste constate, il n'invente aucun mouvement d'argent) ; conséquence à connaître : après le geste, la
  trésorerie libre reste sous zéro dans les livres de l'application, et une trésorerie libre sous zéro ne complète
  jamais la paie d'une séance (`private.h16_couvrir` ne prend que sa part positive, H16-BIS). Elle ne remonte que par
  une vraie entrée d'argent dans ce coffre (aujourd'hui, seulement l'ancien calcul horaire des séances sans classe).
  Si le pilote veut que le geste écrive l'apport de la direction, c'est un mouvement d'argent nouveau, à décider
  à part : rien n'est codé dans ce sens. Le texte de l'écran le dit à la direction (« Ce geste ne déplace aucun
  argent et ne change pas le solde de la trésorerie libre dans les comptes »).
- **Aucune alerte n'annonce une somme à remettre.** Ni cloche, ni push, ni courriel : la direction la lit en
  ouvrant « Finance, Paie des enseignants » (le bloc « Séances à décider » s'affiche dès qu'une somme est ouverte,
  avec son résumé). Non demandé par le brief ; à décider à part si la direction veut être prévenue.
- **La comptabilité lit la ligne sans bouton.** Voulu : la liste est ouverte à la direction et à la comptabilité
  (capacité finance de cette liste) ; seule la direction décide (`peutDecider`, inchangé ; le serveur refuse le
  geste à tout autre compte, prouvé).
- **Deux scénarios de la CI sont modifiés** (§4) : `scenarios_h16bis_reprise.sql` (sa section 6.4 comptait la ligne
  de manque parmi les lignes que la reprise groupée doit fermer) et `scenarios_af_liste_blanche_volatiles.sql`
  (la nouvelle fonction du geste rejoint la liste blanche des fonctions qui écrivent). **Mon scénario n'est pas dans
  `ci.yml`** (fichier interdit aux agents) : le pilote l'ajoute.
- **Rejeu local sur Postgres 16** ; la CI tourne sur Postgres 17.
- **L'arabe et l'anglais n'ont pas été relus par une personne qui parle ces langues.**
- **Concurrence non prouvée en vrai** : le scénario tourne dans une seule session. Construit pour : deux personnes
  qui touchent le bouton au même instant se suivent (verrou de la ligne) ; la seconde lit la ligne déjà fermée et
  ne réécrit rien.
- **Hérité de H16-BIS, inchangé** : si le plancher est rejoué pour un même remboursement, un second audit
  `tresorerie_remboursement_manque` s'écrit (le transfert et la ligne de la file, eux, restent uniques). Inoffensif
  aujourd'hui : le déclencheur ne l'appelle qu'une fois par remboursement.
- **Un remboursement dont le portefeuille est illisible** (cas impossible par les circuits actuels) n'écrit pas de
  ligne dans la file ; la note du transfert et l'audit restent, le remboursement n'est jamais refusé, un
  avertissement va aux journaux du serveur.

## 1. Pour le directeur

**Ce qui change pour vous.** Quand une famille est remboursée et qu'il n'y a plus assez d'argent, ni dans l'argent
des familles ni dans l'argent libre de l'académie, le remboursement part quand même (c'était déjà le cas). Ce qui
est nouveau : la somme qui manquait apparaît maintenant dans « Finance, Paie des enseignants, Séances à décider »,
en tête de la liste, avant les séances. La ligne dit, par exemple : « Remboursement de 12 $ à la famille (son nom),
le samedi 19 décembre 2026 à 09:15 : il manquait 7 $ dans la trésorerie libre de l'académie. Somme à remettre. »

**Votre geste.** Quand vous avez remis cette somme, ouvrez la ligne et touchez « J'ai remis la somme », puis
confirmez. Le bouton montre qu'il attend la réponse ; rien n'est annoncé avant la réponse. Ensuite la ligne dit :
« Somme de 7 $ remise par (votre nom) le samedi 19 décembre 2026 à 11:30. », et elle sort de la liste au prochain affichage. Ce geste
ne déplace pas d'argent dans l'application : il écrit que vous l'avez fait, avec votre nom et l'heure. Si vous
touchez deux fois, ou si la réponse se perd et que vous réessayez, rien n'est écrit deux fois.

**Pour la comptabilité.** Elle voit les mêmes lignes, sans le bouton : seule la direction dit qu'une somme est
remise, avec la double vérification.

**Pour les familles, les élèves et les enseignants.** Rien de visible. Un remboursement accordé part toujours.

**Ce que vous pouvez essayer, une fois installé.** Aujourd'hui, aucune somme n'est à remettre : aucun remboursement
n'a jamais manqué d'argent. Le jour où une ligne « Somme à remettre » apparaît, remettez la somme, touchez « J'ai
remis la somme », et vérifiez que la ligne dit votre nom et l'heure, puis qu'elle disparaît de la liste.

**À savoir.** Après votre geste, l'argent libre de l'académie reste négatif dans l'application, parce que le geste
ne crée aucun mouvement d'argent. Tant qu'il est négatif, il ne sert pas à compléter la paie d'un enseignant.

## 2. La chaîne du geste (un seul corps)

| Maillon | Avant H16-TER | Après H16-TER | Preuve (scénario) |
| :--- | :--- | :--- | :--- |
| Le remboursement | sort des fonds clients engagés ; complété par la trésorerie libre ; s'il manque encore, part quand même, la trésorerie libre passe sous zéro ; le manque est écrit dans la note du transfert, l'audit `tresorerie_remboursement_manque` et une NOTICE | inchangé ; en plus, une ligne de `public.tresorerie_a_reprendre` : `source_type` `remboursement`, `source_id` le crédit remboursé, raison `remboursement_manque`, `manque_ref_minor` (USD, unité mineure), `manque_rembourse_minor` et `manque_devise` (le remboursement dans sa devise), `manque_foyer` (le foyer du portefeuille), `manque_constate_le` ; une seule par remboursement (clé unique de la file, `ON CONFLICT DO NOTHING`) ; jamais de refus à cause d'elle | §1, §2 (aucune ligne quand la caisse ou la trésorerie libre suffit), §3 (ligne exacte : 1200, USD, foyer, moment ; plancher rejoué : pas de seconde ligne), §4 (seconde famille, 300) |
| L'objet | — | la ligne porte la vérité : ouverte = « à remettre » ; fermée = `traite_le`, `traite_par`, `traite_motif` « Somme remise par (nom) le JJ/MM/AAAA à HH:MI. » (fuseau comptable, UTC dit s'il est illisible), `remise_cle` ; la contrainte `tresorerie_a_reprendre_manque_check` interdit tout autre état (décision, abandon, fermeture par le système, fermeture partielle) | §7, §8 (quatre violations refusées) |
| La liste | `public.paie_seances_a_regler()` : séances et examens | même fonction, une clé de plus, `manques` : les lignes ouvertes, de la plus ancienne à la plus récente ; même porte (direction et comptabilité ; `peutDecider` pour la direction seule) ; lire n'écrit rien | §5 (direction, comptabilité, direction en aal1 : lecture ; enseignant, famille, anonyme : refus 42501 ; aucune ligne, aucun audit écrits par la lecture) |
| L'écran | « Séances à décider » : séances | le bloc s'affiche s'il y a une séance **ou** une somme ; son résumé dit les sommes avant les séances ; la feuille montre les sommes en tête (phrase, aucun bouton plein sur la liste), puis les séances ; l'introduction des sommes ne s'affiche que s'il en reste une ouverte | test widget (bloc : sommes seules, sommes et séances, rien ; liste : ordre, phrase, aucun bouton plein ; comptabilité : sans geste) ; captures `h16ter_liste_*` |
| Le geste | — | `public.paie_remboursement_somme_remise(p_ligne, p_cle_idempotence)` : garde `private.h1s_garde_decision()` (direction, compte valide, double vérification aal2, sinon 42501) ; ligne verrouillée ; une ligne qui n'est pas une somme à remettre : 22023 `manque_introuvable` ; ligne déjà fermée : rend la ligne telle qu'elle est, n'écrit rien | §6 (direction en aal1, comptabilité, enseignant, famille, anonyme, paramètres absents, ligne inexistante, ligne de séance : tous refusés, rien n'est écrit) |
| L'attente | — | « J'ai remis la somme » ouvre la confirmation ; « J'ai remis 7 $ » montre son attente (`ActionPrincipale`, `libelleAttente`) ; aucun succès avant la réponse ; la même clé est reprise à chaque nouvel essai | test widget (Completer : attente, puis vérité) ; capture `h16ter_decision_*` |
| Le résultat | — | la phrase vraie s'affiche sur la ligne (« Somme de 7 $ remise par … le … ») ; la liste est relue ; la ligne sort de la file | test widget ; capture `h16ter_remise_*` ; §8 |
| L'audit | — | une ligne `tresorerie_remboursement_somme_remise` (montant, devise, remboursement, clé) ; rejouer n'en écrit pas une seconde | §7 |
| L'argent | — | aucun mouvement écrit (la trésorerie libre reste sous zéro) | §7 (0 mouvement de plus) |
| Les autres circuits | — | la reprise groupée de la direction ne ferme pas une somme à remettre ; « abandonner » est refusé par la contrainte (23514) ; les décisions de montant ne la visent pas (22023) ; une écriture directe par un compte n'aboutit pas (RLS, 0 ligne ou refus) : un seul circuit pour la fermer | §8 |
| Les échecs | — | réponse perdue : « Ce n'est pas confirmé : la demande n'est peut-être pas parvenue jusqu'à Rewayah. Réessayez : le même geste ne s'écrit jamais deux fois. » ; 42501 : « Seule la direction dit qu'une somme est remise, avec la double vérification… » ; 22023 : « Cette somme n'est plus à remettre… Revenez à la liste pour la relire. » ; jamais « la connexion » | test widget (trois cas) |
| Où l'on se retrouve | — | dans la même feuille « Séances à décider », sur la liste relue ; aucun changement de contexte | test widget |
| Réglage | — | aucun : rien n'est chiffré (aucun seuil, aucun délai) ; aucun réglage existant n'en parle, aucun n'est créé | — |

## 3. Migration

`supabase/migrations/20261221200000_h16ter_manque_remboursement.sql`, md5 du fichier
`63c1411b37942c90c0f027f259457c10` ; ASCII ; aucun `BEGIN`/`COMMIT` de premier niveau ; rejouable (appliquée deux
fois de suite sans erreur) ; aucune ligne existante modifiée, ajoutée ni supprimée à l'installation.

**Mots d'effacement : exactement un, la réécriture d'un CHECK** (seule exception admise par `supabase/CLAUDE.md`) :

```
ALTER TABLE public.tresorerie_a_reprendre
  DROP CONSTRAINT IF EXISTS tresorerie_a_reprendre_raison_check,
  ADD CONSTRAINT tresorerie_a_reprendre_raison_check CHECK (raison = ANY (ARRAY[ ...les 9 raisons en place..., 'remboursement_manque']))
```

0 `DELETE`, 0 `TRUNCATE`, aucun autre `DROP`.

**Ajouts** : six colonnes nullables sur `public.tresorerie_a_reprendre` (`manque_ref_minor`, `manque_rembourse_minor`,
`manque_devise`, `manque_foyer` avec clé étrangère vers `households`, `manque_constate_le`, `remise_cle`) ; la
contrainte `tresorerie_a_reprendre_manque_check` ; RLS déjà active, politique de lecture finance inchangée.

**Empreintes `md5(prosrc)`** (« avant » relues en production le 19/12, lecture seule, identiques à une base neuve
rejouée depuis `main` ; le bloc 0 refuse d'installer sur un autre corps) :

| Fonction | Avant | Après |
| :--- | :--- | :--- |
| `private.h16bis_couvrir_remboursement(bigint,text)` | `a4623897b8c0233175040bbca8c423ab` | `926e7d8a85ac66197d8067b0f7d5c56e` |
| `public.paie_seances_a_regler()` | `3aa8b424055e6859354d93dd2837fd6c` | `bb5b43428d983fd26b24a0c61273389b` |
| `private.h16ter_manque_json(bigint)` | (nouvelle) | `63c8bc37af61ecf7839674b04106042a` |
| `public.paie_remboursement_somme_remise(bigint,uuid)` | (nouvelle) | `6aed9c24327fd22f9b5113bbd5f544ff` |

Contrainte `tresorerie_a_reprendre_raison_check`, `md5(pg_get_constraintdef)` : avant
`eb7d258407803c5d9f934aefe25fb64d` (production et base neuve), après `69087b756887bd1634e202cb58afa6a8`.

**Droits** : les deux fonctions privées appartiennent à `postgres`, aucun droit pour `PUBLIC`, `anon`,
`authenticated`, `service_role` ; les deux fonctions publiques : `EXECUTE` pour `authenticated` seulement (retiré à
`PUBLIC` et `anon`). Le postflight vérifie chaque empreinte, les colonnes, les deux contraintes et chaque droit par
`has_function_privilege`.

## 4. Preuves locales

- **Rejeu complet** (Postgres 16, base neuve) : `stub_auth.sql` sans les `create role`, les 778 migrations, les
  287 scénarios de `ci.yml` dans l'ordre (`main` après la fusion de H27-BIS, #1042), puis
  `scenarios_h16ter_manque_remboursement.sql` : **288 scénarios, 0 échec**. Un rejeu précédent, lancé pendant les
  tests Flutter sur la même machine, avait un échec : le cas « K-mesure » de `scenarios_cy_s1.sql`, qui exige que la
  vitrine réponde en moins d'une seconde et la direction en moins de deux (mesure de temps, machine chargée) ; ce
  scénario ne touche à rien de ce lot, il passe seul (14 cas verts sur 14) et dans le rejeu complet relancé seul.
  Avant la fusion de H27-BIS : 287 scénarios, 0 échec. La fusion suivante de `main` (#1041, H19-G) ne touche aucun
  fichier de `supabase/` : ce rejeu reste celui de la base de la branche poussée.
- **Scénarios de la CI modifiés** :
  - `scenarios_h16bis_reprise.sql`, section 6.4 : « la reprise groupée ferme les deux lignes » comptait toutes les
    lignes `remboursement` ouvertes ; elle compte maintenant celles qui ne sont pas des sommes à remettre
    (`AND q.raison <> 'remboursement_manque'`), puisque la reprise groupée ne doit jamais fermer une somme à remettre.
    Une affirmation H16-TER est ajoutée : les sommes ouvertes de ce scénario valent exactement `[440, 700]`. Vérifié :
    la version d'avant échoue après H16-TER (« H16BIS ROUGE : la reprise groupee… »), la version adaptée passe.
  - `scenarios_af_liste_blanche_volatiles.sql` : `paie_remboursement_somme_remise(bigint,uuid)` ajoutée à la liste
    blanche des fonctions qui écrivent, avec un commentaire. Sans cela le scénario échoue (premier rejeu : 1 échec).
- **Flutter** : `dart analyze --fatal-infos` propre ; `test/features/admin_finance/h16ter_somme_a_remettre_test.dart`
  (11 tests) vert ; `test/features/admin_finance`, `test/features/finance_recette`, `test/features/comptable`,
  `test/capture/h13_contestation_capture_test.dart` et `test/core/reseau/etat_sans_donnees_test.dart` ensemble :
  847 réussis, 780 sautés (captures sans `CAPTURE_DIR`), 0 échec ; après la fusion de H19-G, les mêmes plus les cinq
  tests de H19-G (retour, historique, origines, parcours) : 887 réussis, 780 sautés, 0 échec ; `verifier_jetons`, `verifier_conversations`,
  `trier_libelles_sources --verifier` : sans remarque ; `verifier_revue` avec les règles de la CI : aucune violation ;
  `dart run slang` stable. `verifier_branchement` refusait le fichier nouveau `somme_a_remettre.dart` une fois suivi
  par git (règle corriger-pas-recreer) : sa ligne est inscrite dans `tool/nouveaux_fichiers_autorises.txt`, avec sa
  justification (comme `examen_paie_decision.dart` : `seances_paie_a_decider.dart` porte déjà son bouton plein) ;
  depuis, sans remarque.
- **Captures** (vraies polices, 1280 et 1440, français et arabe) : `docs/current/captures/E2E/H16TER/`,
  `h16ter_liste_*` (la liste), `h16ter_decision_*` (la confirmation), `h16ter_remise_*` (la ligne fermée, sa phrase).

## 5. Fichiers

- `supabase/migrations/20261221200000_h16ter_manque_remboursement.sql` (nouveau)
- `supabase/tests/scenarios_h16ter_manque_remboursement.sql` (nouveau, hors CI, au pilote)
- `supabase/tests/scenarios_h16bis_reprise.sql`, `supabase/tests/scenarios_af_liste_blanche_volatiles.sql` (dans la
  CI, §4)
- `lib/core/capacites/port_reglages_paie.dart` (`SommeARemettre`, `manques`, `remettreSomme`),
  `lib/core/capacites/reglages_paie_supabase.dart` (appel et décodage)
- `lib/features/admin_finance/somme_a_remettre.dart` (nouveau : la ligne et la confirmation),
  `lib/features/admin_finance/seances_paie_a_decider.dart` (le bloc et la feuille),
  `tool/nouveaux_fichiers_autorises.txt` (une ligne)
- `assets/i18n/{fr,en,ar}.i18n.json` (`admin.finance.seancesPaie.manque.*`), `lib/core/i18n/strings_*.g.dart`
  (régénérés), `tool/libelles_sources.json`
- `test/features/admin_finance/h16ter_somme_a_remettre_test.dart`, `test/features/admin_finance/h16ter_capture_test.dart`
  (nouveaux) ; faux ports complétés dans cinq tests existants (`remettreSomme`)
- `docs/current/captures/E2E/H16TER/` (12 captures), ce compte rendu, `docs/current/REGISTRE-LOTS.md`
