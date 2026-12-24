# « Ses élèves » : la grande carte de l'enseignant (23/12/2026)

Demande du directeur (23/12) : « rendre les cartes plus intéressantes ». Carte 3 des trois propositions, retenue par le pilote, **validée
le 24/12/2026** (le directeur a demandé au pilote d'arbitrer).

## 0. Ce qui n'est pas prouvé, d'abord

- La migration n'est pas installée. Tant qu'elle ne l'est pas, la carte montre les prénoms seuls, sans aucun fait.
- Rien n'a été essayé en production ni sur un vrai téléphone. Joué dans la vraie application, sur une copie locale.
- Le remplacement, plus de cinq élèves et une classe de femmes sont vérifiés par des tests, pas vus à l'écran.
- La maquette montrait « À renforcer : An-Nâs ». L'enseignant note aujourd'hui « à renforcer » sans dire quelle sourate : la carte dit donc
  « À renforcer », rien de plus.

## 1. Ce que la carte dit

| Moment | En tête | Au milieu |
| :-- | :-- | :-- |
| Avant le cours | L'heure, « Dans 3 min » | « On reprend : page 42, Al-Baqara · vu lundi », puis chaque élève et la seule chose à savoir |
| Commencé sans lui | « Depuis 4 min », en rouge | « Votre cours a commencé. Karim et Yanis vous attendent. », puis « En salle » ou « Pas encore arrivé » |
| En cours | « En direct », « Reste 35 min » | La page, puis la présence |
| Remplacement | « Remplacement » | La page et les prénoms, aucun fait |
| Annulée | L'heure barrée | Le motif, puis « Voir la classe » |
| Première séance | L'heure | Les prénoms |

**Un fait au plus par élève**, dans cet ordre : nouveau dans la classe ; absent la dernière fois ; à renforcer. Sinon, son prénom. Jamais le
paiement, la santé, la famille ni la conduite. Au-delà de cinq élèves : « Lire la suite : 2 autres élèves », qui déplie sur place ; ceux
qui ont un fait viennent d'abord. Dans une classe de femmes, les mots sont au féminin.

## 2. D'où vient chaque fait

- **Nouveau** : inscrit à aucune séance tenue de la classe, alors qu'elle en a déjà tenu une.
- **Absent la dernière fois** : la règle de présence de la paie, appliquée à la dernière séance tenue. Si la salle n'a enregistré
  l'entrée de personne ce jour-là, la présence est inconnue : rien ne s'écrit. Une absence excusée se dit aussi « absent », sans la raison.
- **À renforcer** : ce que l'enseignant a noté au point de fin de la dernière séance.
- **La page** : celle que la salle retient déjà. Si l'appareil en connaît une plus récente, elle prime, sans jour ni sourate.
- **La présence** : celle de la salle, relue toutes les 20 secondes. Inconnue, ou l'élève est sorti : rien ne s'écrit.

Qui lit : l'enseignant qui assure la séance, et lui seul. Un titulaire remplacé, un autre enseignant ou un élève : refusé.

## 3. Ce qui bouge par rapport à l'application actuelle

| Élément | Avant | Maintenant |
| :-- | :-- | :-- |
| Heure et temps qui reste | Cadre gris, puis une phrase | En tête, à côté du nom |
| Durée et heure de fin | Cadre gris | Dans « Ma journée », qui les disait déjà ; le cadre reste sur une séance finie |
| Genre et numéro de séance | Deux lignes | Une ligne |
| « Avant de rentrer », « 3 élèves » | En bas de la carte | Les élèves eux-mêmes ; la page « Avant la classe » ne change pas |
| « Rejoindre la salle » | Bouton clair | Bouton plein violet |
| « Signaler mon absence à cette séance » | Lien et phrase | « Signaler mon absence » ; la phrase se lit dans la feuille qui s'ouvre, avant de déclarer |
| « En direct » et le titre « Séance en direct » | Affichés dès l'heure du cours | Seulement quand le serveur dit l'enseignant dans la salle (cet appareil ou un autre). Sinon le titre dit « Séance commencée » : en retard, ou s'il vient de sortir. « Rejoindre la salle » reste dans tous les cas |
| « Yasmine n'a pas encore rejoint la salle » dans « Alertes utiles » | Sous la carte | Retiré quand la carte dit déjà « Pas encore arrivé » ; la lumière rouge passe autour de la carte. Un élève que la carte ne nomme pas garde son alerte |
| Annulée | Bouton « Voir la classe » | Lien |

Écart avec la maquette : pendant le cours, « Reste 35 min » au lieu de « jusqu'à 14:41 ». L'application disait déjà le temps restant, et
« Temps prévu écoulé » quand le cours déborde ; ces deux phrases restent.

## 4. Quand ça ne marche pas

| Cas | La carte |
| :-- | :-- |
| Chargement | La forme des lignes |
| Les faits ne se lisent pas | Les prénoms seuls |
| Les prénoms non plus | « 3 élèves », comme avant |
| Hors connexion | « Réessayer » à la place du bouton, et ce qui était déjà lu |

## 5. La migration

`20261226370500_seance_eleves_a_savoir.sql` : deux fonctions de lecture nouvelles, rien n'est remplacé : les élèves à savoir, et
« suis-je dans la salle ? » (la présence de la séance ne porte que les élèves ; sans cette réponse, « En direct » ne s'afficherait jamais). DELETE 0, DROP 0, TRUNCATE 0, INSERT 0,
UPDATE 0. Scénario : `supabase/tests/scenarios_seance_eleves_a_savoir.sql`, 17 cas.
Avant l'installation, « En direct » ne s'affiche pas et le titre dit « Séance commencée » : rien de faux.

Images : `docs/current/captures/E2E/SES-ELEVES/`.
