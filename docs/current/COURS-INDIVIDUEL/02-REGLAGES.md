# Le cours individuel : ses réglages (23/12/2026)

Directeur, 23/12/2026 : « C'est 3 séances de 45 minutes max pour $79 pour enfants, 85 pour adultes. »

**Rien n'est installé.** La migration attend le pilote ; tant qu'elle ne l'est pas, les Règles montrent un seul prix, comme avant.

## Ce qui change

- **Règles, « Paiement des familles »** : prix enfant (79 $), prix adulte (85 $), séances par semaine (3, de 1 à 7), durée (45 minutes, de 15 à 45).
- **Créer un cours individuel** : trois créneaux de 45 minutes ; le prix suit le public choisi, sauf si la direction en a choisi un autre.
- **Corrigé au passage** : à l'ouverture de cette feuille, « Classe » et « Enfants » étaient retenus sans se montrer cochés.
- **Le site et l'inscription** lisent l'offre sans compte : `tarifs_publics()`, clé `individuel` = `prixEnfantMineur`, `prixAdulteMineur`,
  `dureeMinutes`, `seancesParSemaine`. Montants en centimes, hors taxes, dans la devise de `courante`. Clé absente : migration pas encore installée,
  ne rien montrer.

## La migration

`20261226260000_cours_individuel_tarifs.sql`, md5 `dbfc7f8774a5c31a66ebe4539ee5b9ea`, ASCII, contrôles avant et après. Rejouée, elle ne touche plus aucun réglage. **0 DELETE, 0 DROP, 0 TRUNCATE.**
Un réglage ajouté (prix adulte) ; deux réglages changés (durée 30 vers 45, séances 2 vers 3) seulement s'ils ont encore leur valeur du 22/12.
Les quatre fonctions remplacées ont été relues en production le 23/12 : identiques à ce que la migration attend.

## Ce qui n'est pas fait

- **La création à la main d'un cours ne bloque pas une séance de plus de 45 minutes** : la limite tient dans le réglage, pas dans la feuille.
- La paie n'est pas touchée : avec ces valeurs, 3,65 $ l'heure pour un enfant et 4,10 $ pour un adulte. Question posée au directeur.
- La famille ne peut toujours pas demander un cours individuel : la page du choix (PR 1084) attend son oui.

Contrôles : `scenarios_cours_individuel.sql` (offre lue sans compte, 46 minutes refusées, les deux taux), `scenarios_pub_tarifs_publics.sql`,
`test/features/admin_groupes/cours_individuel_test.dart`. Images : `docs/current/captures/E2E/COURS-INDIVIDUEL-REGLAGES/`.
