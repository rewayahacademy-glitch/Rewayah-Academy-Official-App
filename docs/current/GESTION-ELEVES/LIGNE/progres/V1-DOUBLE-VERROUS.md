# V1-DOUBLE-VERROUS : progrès (29/11/2026)

Petit lot serveur demandé par le pilote après une relecture indépendante du geste « Profil en double » (K11,
`20261210198100`, en production) : un interblocage avec le webhook de recharge et avec la facturation, et un
`rangARevoir` incomplet. Branche `claude/student-management-redesign-c8uhaq-double-verrous`, sur `main` cadd0ab826.
Migration `20261210198200_ge_double_verrous.sql` ; aucun écran touché.

## Ce qui est faux, non prouvé ou bloqué

- **Rien n'est installé ni prouvé en production.** Le pilote installe ; « fait » attend la preuve du directeur.
- **Écart à la consigne, assumé (ordre des verrous).** L'ordre « commandes du double, facturation, puis foyer et
  élèves » corrige les deux interblocages trouvés, mais en crée deux autres, reproduits avec deux sessions (variante
  jetable, hors dépôt) : un placement de la direction dans la même famille (`ajouter_eleve_groupe` tient le verrou du
  foyer, puis le déclencheur `groupe_membres_premier_paiement` prend la facturation du mois), et un webhook sur une
  **autre** commande de la famille (celle du seul gardé : il touche le profil du gardé avant la facturation). La
  migration prend donc d'abord le **verrou consultatif** du foyer seul (la clé de `ge_verrouiller`, que ni le webhook
  ni la facturation ne prennent), puis **toutes les commandes en cours de la famille**, du double et du gardé, puis la
  facturation, puis les lignes du foyer et des profils (`ge_verrouiller`). Les quatre cas passent.
- **Écart à la consigne, assumé (code de refus).** Le refus après un état changé rend `etat_incompatible` avec
  `params.etat = 'etat_change'`, pas un code `etat_change` : le contrat (§1.2) a une liste fermée de codes, et l'écran
  traduit un code inconnu par « Cette version de l'application ne sait pas lire la réponse du serveur », ce qui serait
  faux. Avec `etat_incompatible`, il dit « Ce geste ne vaut pas dans l'état actuel. Rouvrez la page pour voir l'état. »
- **Le refus `etat_change` n'est pas exercé par un test** : une seule session ne peut pas changer l'état entre deux
  verrous du même appel, et le script à deux sessions ne vise pas cette fenêtre. Sa présence est vérifiée dans le code
  (postflight et scénario).
- **Risque restant, non corrigé (socle).** Un chemin hors gestes qui pose une clé étrangère sur le profil du double ou
  du gardé (`FOR KEY SHARE`), puis prend la facturation du mois dans la même transaction, peut encore s'interbloquer
  avec le geste : une saisie de paiement de la direction pour le gardé (`enregistrer_paiement`), ou une entrée en
  classe du gardé par `creer_classe_depuis_regroupement` ou `deplacer_membre_classe` quand
  `paiement.premier_avant_cours` est vrai (il vaut `false` en production le 29/11). C'était déjà le cas avant ce lot.
  La victime est annulée en entier, sauf dans le déclencheur, qui avale l'erreur (`EXCEPTION WHEN OTHERS`) : la facture
  du premier paiement n'est alors pas émise, avant comme après ce lot. Cause : le `FOR UPDATE` de
  `private.ge_verrouiller` (socle) heurte toute clé étrangère ; un `FOR NO KEY UPDATE` l'éviterait, mais c'est une
  décision de socle, pour le pilote.
- **Vu en passant, non prouvé, hors périmètre** : `private.fac_emettre_facture` lit le profil (non retiré) **avant**
  de prendre son verrou de facturation. Une émission commencée pendant le geste pourrait, après sa fin, émettre une
  facture neuve pour le double retiré du mois dont la facture vient d'être annulée. Non reproduit.
- `rangARevoir` garde sa forme (liste de mois), car l'écran (`menu_corrections_dossier.dart`, ligne 944) ne lit que des
  chaînes de date. Les profils concernés sont dans la **nouvelle** clé `rangARevoirProfils`, que l'écran n'affiche pas
  encore (`lib/` hors de portée). Le texte de l'écran, « La remise de fratrie du profil gardé reste à revoir pour
  {mois} », est désormais un peu étroit : un mois peut venir d'un troisième enfant.
- Rejeu sur **Postgres 16** nu (le seul de la machine), pas sur le Postgres 17 de la CI. `ci.yml` ne rejoue ni les
  scénarios GE ni les scripts `concurrence_*.sh` (dette connue de la ligne).

## Ce qui est fait, avec preuve (Postgres 16 nu, 29/11)

- Relevé de l'ordre réel des autres écrivains (définitions finales, md5 identiques à la production, lus en lecture
  seule) : le webhook prend la commande (`FOR UPDATE`), écrit le portefeuille (`wallets`, `wallet_entries` : clés
  étrangères vers le foyer et le profil), puis appelle `fac_emettre_facture`. Celle-ci prend le verrou de facturation,
  puis écrit la facture. L'ordre décrit par le pilote est exact.
- **Avant** (base `main`, sans 198200), `supabase/tests/concurrence_ge_double_verrous.sh` : cas 1 et 2 en
  `deadlock detected`. La victime est le webhook (`FOR KEY SHARE` sur `households` dans `fac_portefeuille`), puis la
  facturation (le geste attend le verrou de facturation en tenant les lignes du foyer et des profils).
- **Ordre prescrit seul** (variante jetable) : cas 1 et 2 verts, cas 3 (placement) et 4 (autre commande) en
  `deadlock detected`.
- **Après** (198200) : les quatre cas verts, aucun interblocage. Pendant l'attente, le geste ne tient aucune ligne du
  foyer ni des profils, et attend la commande (cas 1 et 4), la facturation (cas 2) ou le verrou consultatif du foyer
  (cas 3).
- Scénarios : `scenarios_ge_famille_gestes.sql`, section 3 bis (ordre des verrous lu dans le code ; trois enfants sur
  deux mois : gardé et troisième enfant signalés, ni l'enfant de rang 1, ni la facture annulée, ni une autre famille ;
  rien de recalculé). Échoue avant 198200, passe après (164 vérifications).
- Rejeu complet : stub, 639 migrations dont 198200, mes scénarios, puis les 202 fichiers de `ci.yml` : 203 sur 203.
  Autres scénarios GE hors CI : tous verts.
- Migration : préflight (md5 de production des deux fonctions, forme du webhook, de `fac_emettre_facture` et de
  `ge_verrouiller`), postflight (attributs, droits, ASCII, ancres, ordre des verrous). Mots d'effacement : 0.
- md5(prosrc) après 198200 : `public.retirer_profil_double` = `629eadad6e096c05e72cdaf7bda825f6`,
  `private.ge_double_effets` = `1f7125814343c225e62284b8bd7c1c04`.

## Migration à installer

1. `20261210198200_ge_double_verrous.sql` (après `20261210198100`, déjà en production).
