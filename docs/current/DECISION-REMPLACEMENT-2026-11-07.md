# Décision du directeur, 07/11/2026 : qui obtient un remplacement

Le remplacement est le cœur de l'application : l'académie doit toujours assurer les cours qu'elle a
promis. Le directeur l'a dit le 07/11 : « il accepte et dans une minute max il est déjà dans la
classe » ; « ce système doit être le meilleur au monde ».

Ce fichier est **la seule règle** du remplacement. Il remplace les éléments dispersés le même jour
(plan des salles §2 bis, filtre de langue retiré, préférence de genre).

## Les mots du directeur (07/11)

> « tu ne dois pas exiger les langues […] le remplacement, c'est temporaire, c'est juste une heure ou
> 1h30 maximum. »
>
> « privilégier une femme pour les classes femmes et un homme pour les classes hommes. J'ai dit
> privilégier, j'ai pas dit de filtrer […] la seule alerte […] doit partir chez les hommes et chez
> les femmes […] Vu que c'est temporaire, c'est acceptable. […] le système doit attendre au moins
> 5 à 10 secondes avant d'accepter quelqu'un […] il faudra inscrire cela dans les informations de
> l'application. »
>
> « étends un peu ce paramètre de genre aux langues : les langues qui correspondent aux élèves
> passent en premier, sinon c'est le disponible qui remporte. »

Ces mots fondent une **exception datée** à la séparation femmes-hommes, valable pour le remplacement
seulement (une séance). Les classes stables et le recrutement restent séparés.

## La règle, en une phrase

**Tout le monde est alerté. Parmi ceux qui acceptent dans les premières secondes, le serveur retient
le mieux placé selon une liste de préférences ; à égalité, le premier arrivé.**

## Le détail

1. **Une seule alerte, envoyée à toute l'équipe** : tout enseignant actif, pièce approuvée, sans filtre
   de genre ni de langue. Elle arrive en notification sur l'appareil, avec « J'accepte ».
2. **Les préférences, dans l'ordre** :
   1. **le genre** de la classe (femme pour une classe de femmes ou de filles, homme pour une classe
      d'hommes ou de garçons) ;
   2. **la langue** de la classe, parmi les langues d'explication de l'enseignant.
   Chaque personne qui accepte reçoit ainsi un rang : genre et langue (1), genre seul (2), langue
   seule (3), ni l'un ni l'autre (4).
3. **La fenêtre** : elle s'ouvre au premier « J'accepte ».
   - Si ce premier est **au rang 1**, il est retenu tout de suite : personne ne peut faire mieux.
   - Sinon, le serveur attend la fin de la fenêtre (8 s par défaut, réglable de 5 à 10). Il retient
     alors le meilleur rang reçu et, dans ce rang, le premier arrivé. Si un rang 1 arrive pendant la
     fenêtre, il est retenu aussitôt, sans attendre la fin.
4. **Le serveur tranche une seule fois**, sous verrou. Aucun écran ne choisit. Les autres reçoivent
   aussitôt : « Un autre enseignant a pris ce cours. Merci. »
5. **La minute reste la règle**, fenêtre comprise, de l'alerte à l'entrée en classe. Pendant la
   fenêtre, la personne voit « Vous êtes en tête, confirmation dans quelques secondes », avec un
   compte à rebours vivant (DECISION-FLUIDITE §2).
6. **Les réglages** se changent sans toucher au code (`app_config`) :
   - `remplacement.preferences` : la liste ordonnée des critères, `["genre", "langue"]` par défaut ;
     liste vide pour « le premier arrivé, sans préférence » ;
   - `remplacement.fenetre_priorite_secondes` : 8 par défaut, de 5 à 10.
   Tout nouveau critère s'ajoute à cette liste et à une seule fonction serveur. Il n'y a jamais de
   second circuit.
7. **L'information dans l'application** : dans l'alerte, la page des remplacements et l'accueil de
   l'équipe. Une phrase : « Priorité à un enseignant du même genre que la classe, puis qui parle sa
   langue ; sinon, le premier disponible, car un remplacement est temporaire. »

## Ce que le serveur fait aujourd'hui, et ce qui change

- Aujourd'hui, `remplacements_seance_notifier_enseignants` **filtre** sur le genre de la classe : il
  faut l'élargir à toute l'équipe.
- Il ne regarde pas la langue : c'est conforme, la langue n'est qu'une préférence.
- Le choix d'un remplaçant passe aujourd'hui par le premier qui accepte. Il passe désormais par la
  fonction unique de rang et de fenêtre.

## Proposition des pilotes, à valider par le directeur

Un troisième critère, placé avant le genre : **« connaît déjà cette classe »**, c'est-à-dire un
enseignant qui l'a déjà remplacée ou qui y a déjà enseigné. Pour les élèves, la continuité compte
plus que tout. Le critère tient dans la même liste de réglages. Il n'est **pas** activé tant que le
directeur ne l'a pas dit.

## Propositions des pilotes, suite (à valider par le directeur)

- **Si personne n'accepte** : relancer l'alerte avec un son plus insistant 2 minutes après la
  première, et prévenir la direction en même temps. Si personne n'a accepté 10 minutes avant
  l'heure, prévenir la famille avec un message honnête et la date du cours de rattrapage. Une classe
  ne reste jamais sans nouvelles.
- **Le « remplaçant prêt » existe déjà** : un enseignant peut se déclarer disponible à l'avance pour
  un créneau, et le serveur le prévient en premier (pré-alerte). Il faut l'afficher en clair dans
  l'accueil de l'équipe : c'est le meilleur moyen de tenir la minute.

## Dette d'harmonisation (garde-cap, 07/11 vers 21:50 UTC)

- **La pré-alerte « remplaçant prêt »** (`se_declarer_pret_remplacement`) retient encore le premier
  qui se déclare prêt, sans rang ni fenêtre. C'est un second circuit au sens de la règle ci-dessus.
  Il est gardé pour la livraison du 07/11 et passe à la fonction unique de rang lors de
  l'harmonisation globale du 08/11.
- **Le journal de pg_cron** (`cron.job_run_details`) grossit d'environ 17 000 lignes par jour avec
  la tâche des fenêtres (toutes les 5 s) : une purge est à prévoir lors de la même harmonisation.

## Le guide de l'enseignant prime (directeur, 11/12/2026, lot GUIDE-PRIME)

> « le guide et l'application. Le guide est déjà en vigueur. Il est déjà en vigueur côté enseignant. Donc, il prime. » (directeur, 11/12/2026)

Ce que le guide (`CANDIDATURES/LETTRE-CANDIDATS/LETTRE-fr.md`, partie 6) ajoute à cette règle, et ce que l'application fait depuis la migration `20261211212000_guide_prime_assiduite.sql` (branche `claude/guide-prime`, **non installée**) :

- **Avertissements avant la perte d'une classe** (« Être remplacé une fois ne vous enlève pas votre classe. [...] si cela se répète, vous recevez des avertissements. Et si cela continue, la classe passe à quelqu'un d'autre. ») : sur 90 jours, le premier remplacement non prévenu ne donne rien ; du deuxième au troisième, un avertissement à l'enseignant ; au quatrième, la direction est prévenue que la classe est à confier à un autre enseignant (geste de la direction, jamais automatique). Une absence déclarée avant la séance ne compte pas. Le guide ne fixe aucun nombre : 2 avertissements et 90 jours sont des réglages de la direction (`assiduite.avertissements_avant_perte`, `assiduite.fenetre_jours`), valeurs posées par l'agent du lot.
- **La paie de la séance remplacée va au remplaçant, à 100 %** : déjà vrai, la paie suit l'enseignant effectif (`private.c29_enseignant_effectif_session`).
- **Hors de la salle plus de 30 secondes pendant son cours** (partie 10) : l'application sort l'enseignant de la salle et le serveur prévient la direction (`signaler_sortie_enseignant`, notification `enseignant_sorti_salle`). Cette règle remplace, pour les cours, celle de HORS-SALLE-1 (12/11/2026 : l'enseignant n'était jamais coupé) ; un entretien reste sans coupure.
- **La visite d'une enseignante est faite par une femme** (partie 10) : l'attribution des missions de contrôle et l'entrée de la direction en observation le respectent.
- **L'absence annoncée avec une date de départ et une date de retour** (partie 6, lot ABSENCE-PERIODE, migration `20261211295000_absence_periode.sql`, branche `claude/absence-periode`, **non installée**) : **aucun second circuit**. L'enseignant annonce la période (« Mes absences », depuis son Compte) ; chaque séance de ses Classes dans la période reçoit l'évènement `absence_declaree` du circuit existant (acteur = le titulaire, comme `declarer_absence_seance`) `absence_periode.ouverture_heures` (48) heures avant elle ; tout le reste est la règle ci-dessus (alerte à toute l'équipe, rang, fenêtre, paie au remplaçant ; l'absence prévenue ne compte pas dans les avertissements). Il peut avancer son retour (jamais dans le passé) ou annuler avant le départ ; une séance déjà confiée reste au remplaçant. À la première séance d'une Classe après la date de retour, si le circuit constate son absence (absence déclarée, remplaçant désigné, séance reportée), la direction est prévenue que la Classe est à confier (alerte de A2, motif `non_retour`) ; rien n'est retiré (A4). **Arbitrages de l'agent (11/12/2026, aucun texte ne tranche ; réglables)** : préavis 1 jour (`absence_periode.preavis_jours`, 0 à 30 ; le jour même, on déclare séance par séance), 30 jours au plus (`absence_periode.duree_max_jours`, 1 à 120), annonce au plus 180 jours avant (`absence_periode.anticipation_max_jours`), 48 h (`absence_periode.ouverture_heures`, 1 à 336 : ouvrir tout à l'annonce rendrait impossibles l'écourtement et l'annulation, l'évènement étant en ajout seul).
- **Pas encore fait (lots suivants)** : la salle ouverte 20 minutes avant pour l'enseignant (aujourd'hui l'avant-salle à 20 minutes, la salle à 5 minutes, décision du 03/12 sur le coût de LiveKit).
- **Montant minimum versé au remplaçant** (partie 6, « Ils vous sont envoyés quand ils atteignent un montant minimum fixé par la direction ») : migration `20261211261000_paie_suite_minimum_remplacant.sql` (lot PAIE-SUITE, branche `claude/paie-suite`, **non installée**). Les gains de remplacement d'un mois (séances dont l'enseignant effectif n'est pas l'attitré de la Classe) plus ce qui a été gardé avant sont versés s'ils atteignent le minimum du mois ; sinon tout est gardé et reporté au mois suivant, jamais perdu. Le relevé de la direction (`releve_paie_mensuel`, `releve_paie_seances`) et le total à recevoir de l'enseignant en tiennent compte, avec le motif (`remplacement`). **Aucun montant n'est fixé** : sans réglage, le minimum vaut 0 et rien n'est gardé ; la direction le fixe par `fixer_minimum_remplacement` (aucun écran pour le faire).
