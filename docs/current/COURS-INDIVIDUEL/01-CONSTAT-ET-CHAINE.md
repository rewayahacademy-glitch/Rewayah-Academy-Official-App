# Choisir « En classe » ou « Cours individuel » : constat, chaîne, image

23/12/2026. Demande du directeur : « c'est une lacune. Il faut instaurer sur l'inscription, l'onboarding, que les parents puissent choisir
leur type de cours, individuel ou par groupe […] tu fais en sorte que le cours individuel soit présenté comme du premium avec le prix qui va
avec. » **Rien n'est codé. Rien ne se code avant son oui.**

## 0. Ce qu'il faut savoir d'abord

- **Décidé le 23/12 au soir** : « 3 séances de 45 minutes max pour $79 pour enfants, 85 pour adultes » ; « proposer en premium, accessible sur
  demande à l'inscription. Sinon, par défaut, c'est les groupes ». Le site public le présente aussi, comme l'offre supérieure ; la classe y
  reste le choix par défaut. Réglages prêts, non installés : PR 1085. Source :
  `DECISION-TARIFS-2026-10-18.md`.
- **En ligne depuis le 22/12, avec d'autres valeurs** : 79 $ pour tous, 2 séances de 30 minutes. Écarts au §1 bis.
- **La direction peut en créer un. Une famille ne peut ni le voir, ni le demander.** C'est la lacune.
- Constat fait en lisant le code. Le chemin exact suivi par la mère n'est pas connu.

## 1. Le constat : où une famille peut croire à un cours individuel

Le site public dit « en petite classe », avec le nombre d'élèves. **Dans l'application, le nombre d'élèves au plus n'est écrit nulle part**
avant que l'élève soit dans sa classe. Une famille qui arrive par un lien vers l'application ne lit jamais le site.

| Étape | Ce qu'elle lit | Dit-on « à plusieurs » ? |
| :-- | :-- | :-- |
| Premier écran | « Cours de Coran en direct, en classe stable, avec le même enseignant. » | Le mot « classe », pas d'autres élèves |
| Pour qui, prénom, âge | « Qui va suivre les cours ? » ; « la durée prévue de son parcours » | Non |
| Genre | « Les classes sont formées par genre. » | À demi-mot |
| Niveau, objectif | « Avec un enseignant » ; « L'enseignant me conseillera » | Non |
| Langue | « Nous orientons vers une classe dans cette langue » | Le mot « classe » |
| Votre chemin | **« Vos jours et vos horaires, nous les choisirons ensemble après l'acceptation. »** | Non : cela ressemble à du sur mesure |
| Fin de l'inscription (plusieurs enfants) | **« Chaque enfant aura sa propre classe et son propre enseignant »** | Non : se lit « un enseignant pour mon enfant » |
| Attente | « L'académie réunit les élèves de la classe » | **Oui, la première phrase claire. La demande est déjà partie** |
| Choisir un créneau | « Choisissez trois jours où {prénom} est libre » ; « Place disponible » ; **« 3 enseignants disponibles pour ce créneau »**, avec le prix | On lit le nombre d'enseignants, jamais celui des élèves |
| Vérifier avant d'envoyer | « La direction confirme ensuite la classe et l'enseignant. » | Aucun rappel |
| Payer | **« Nous ne pouvons pas engager un enseignant pour un compte venu par curiosité. »** | Non |
| Courriels et avis | « votre classe est prête » | Le mot « classe » |

L'adulte lit les mêmes écrans. **Même sans cours individuel, ces phrases sont à corriger** : c'est la moitié du remède.

## 1 bis. Les écarts entre la décision et la production

| | Décidé | Production | Comment le changer |
| :-- | :-- | :-- | :-- |
| Prix enfant | 79 $ | 79 $ | Rien à faire |
| Prix adulte | 85 $ | 79 $, un seul prix pour tous | Migration, et un second champ dans les Règles |
| Séances par semaine | 3 | 2 | La valeur existe, mais les Règles ne la montrent pas : migration, et un champ |
| Durée | 45 minutes au plus | 30 ; le réglage accepte jusqu'à 120 | Même chose, avec 45 pour limite |
| Élèves au plus, enfants | 5 | 5 pour toute nouvelle classe | Rien à faire |
| Élèves au moins | 3 | 4, pour les enfants et les adultes | La direction le change dans les Règles, sans migration |

- **Le minimum** : le même jour, le directeur a écrit « le minimum pour ouvrir une classe vaut 4 dans le réglage ». « Entre 3 et 5 enfants » dit 3.
  À lui confirmer. Le réglage est unique : le passer à 3 vaut aussi pour les adultes.
- **La paie, à regarder avant d'ouvrir l'offre.** Avec 3 fois 45 minutes, l'enseignant reçoit 3,65 $ l'heure pour un enfant et 4,10 $ pour un
  adulte (8,20 $ avec les valeurs d'hier). Dans une classe de 3 enfants présents, il reçoit 5,70 $ l'heure ; de 5, 9,50 $. **L'individuel lui
  rapporte moins qu'une classe de deux ou trois enfants** : le risque est de ne trouver personne.
- **La pause** : en 45 minutes, l'application prévoirait 5 minutes de pause pour un enfant, aucune pour un adulte. À décider.

## 2. La chaîne complète, maillon par maillon

| Maillon | Ce qui se passerait | Aujourd'hui |
| :-- | :-- | :-- |
| **1. Le choix** | Première étape de « Vos cours », une fois par enfant. La classe est le choix par défaut : « Continuer » suffit. Le cours individuel se demande dessous, sur sa propre page. Rappelé au récapitulatif, et modifiable en tête de « Choisir un créneau » pour les familles déjà inscrites | N'existe pas |
| **2. Les horaires** | Individuel : la famille propose ses trois jours (selon le réglage) et son heure. Elle ne voit pas les places des classes | L'écran ne montre que les places des classes |
| **3. La demande** | Elle porte « individuel », la durée et le prix montrés ce jour-là. Un élève n'a qu'une demande vivante, comme aujourd'hui | Rien ne l'écrit |
| **4. Le regroupement** | Une demande individuelle n'est jamais regroupée, ne compte pas dans le nombre qui ouvre une classe, et ne prend aucune place de la vitrine | **Elle serait mélangée** aux demandes de classe |
| **5. La direction** | Pastille « Individuel » et filtre dans la page des demandes. Un seul bouton : « Créer le cours individuel », rempli depuis la demande ; il crée le cours, y place l'élève et ferme la demande | La création existe, mais ne connaît ni l'élève ni la demande. **La demande resterait ouverte** après le placement |
| **6. Personne n'est libre** | La demande reste « Nous cherchons un enseignant », sans délai promis. La famille peut passer en classe d'un toucher, ou retirer sa demande. La direction voit depuis combien de jours elle attend ; un avis à la famille si l'attente dure (délai réglable) | Aucun avis pendant l'attente |
| **7. Le prix** | Montré au choix, au récapitulatif et avant de payer, lu dans le réglage | Avant le placement, la famille verrait et paierait **le prix de la classe** |
| **8. Le paiement** | Après avoir trouvé l'enseignant, une fois l'horaire et le prix acceptés. Le contrat le dit déjà : « sa durée, son rythme et son prix sont écrits avant que vous payiez » | L'application propose de payer dès la demande |
| **9. Changer ensuite** | De la classe à l'individuel ou l'inverse : au mois suivant, au nouveau prix. Aucun calcul au jour près | Pas de passage direct ; retirer puis replacer |
| **10. Les avis** | Les mêmes étapes, avec « votre cours individuel » au lieu de « votre classe », dans toutes les langues | Quatre avis disent « classe » |
| **11. L'emploi du temps** | Comme une classe : séances créées, enseignant jamais pris deux fois, salle, présence, remplacement | Existe |
| **12. La paie** | 45 % du prix pour un enfant, 47 % pour un adulte, ramené à l'heure. Élève absent : la moitié, si son mois est payé | Existe |
| **13. La pause** | À décider (§1 bis) ; la pause de prière garde sa règle | Existe |

Trois effets à régler en même temps :

- un cours individuel s'afficherait « sous le minimum d'élèves » chez la direction, comme une classe en difficulté ;
- il compte aujourd'hui pour une classe entière dans le nombre de classes au plus d'un enseignant ;
- une remise de fratrie s'applique au prix individuel, et un élève qui a un prix spécial le garderait en individuel.

## 3. L'image de l'étape

`images/05-choix-telephone.png` et `images/06-choix-1440.png`, avec les composants du questionnaire actuel. La classe occupe l'écran et porte le
bouton principal. Le cours individuel vient dessous, plus petit, avec la pastille « Sur demande », son prix et un lien. Sa page dit tout avant
la demande : prix, durée, recherche d'un enseignant, moment du paiement ; « Rester en classe » ramène au choix par défaut. Tous les chiffres
viendraient des réglages. « 3 à 5 élèves » reprend les mots du directeur ; le réglage dit 4 aujourd'hui.

### Ce qui bouge par rapport à l'application actuelle

| Élément | Aujourd'hui | Proposé |
| :-- | :-- | :-- |
| Questionnaire | « Vos cours » commence par la langue | Une étape de plus, avant la langue |
| « Choisir un créneau » | Commence par les jours | Rappelle le choix en tête, avec « Changer » |
| Le reste du questionnaire | | Inchangé |

## 4. À trancher

Pour le directeur :

1. **La paie de l'enseignant en individuel** : la garder à 45 et 47 %, soit moins qu'une petite classe, ou la relever pour trouver des
   volontaires ?
2. **Une classe s'ouvre-t-elle à 3 ou à 4 élèves ?**

Pour le pilote, avec ma recommandation :

3. Payer après avoir trouvé l'enseignant : **oui**, c'est ce que dit le contrat.
4. Le prix spécial d'un élève vaut-il en individuel ? **Non** par défaut ; la direction peut l'accorder.
5. La remise de fratrie : **oui**, comme aujourd'hui.
6. Un cours de 45 minutes compte-t-il comme une classe pour l'enseignant ? **Non** : compter ses heures.
7. La pause en 45 minutes : **aucune**, sauf la prière.

## 5. Proposé en deux temps

1. **Dire la vérité tout de suite**, sans serveur : « 5 élèves au plus » (ou 6) au premier écran, sur les places et avant l'envoi ; corriger
   les quatre phrases en gras du §1.
2. **Le choix complet**, avec une migration, une fois le oui du directeur obtenu.

## 6. Pour l'agent qui codera

- Questionnaire : `lib/features/inscription/questionnaire/` ; créneaux : `lib/features/parcours_offres/choisir_classe_page.dart` et
  `vitrine_carte.dart`. Demande : `demandes_horaires_famille`, écrite par `choisir_carte_vitrine`.
- Regroupement à protéger : `cy_cle`, `cy_vivantes`, `cy_cle_demande`, `demandes_creneaux_direction`, et `cy_demandes_par_jeton`, qui compte
  à part. `cl_par_horaire_minutes` pour le pilotage.
- `placer_eleve` et `creer_cours_individuel` ne touchent pas la demande (relu sur la base locale le 23/12). Il faut un geste unique et
  rejouable. `creer_classe_depuis_demandes` refuse sous le minimum.
- Aucun cours individuel n'est ouvert : changer les valeurs ne touche personne. Le prix de départ se choisira selon le public de la classe.
- Réglages : `individuel.prix_mensuel_mineur`, `individuel.duree_minutes`, `individuel.seances_par_semaine`. Prix d'un non-membre :
  `fac_tarif_profil_au` rend le prix de la classe.
- Une garantie payée au prix de la classe ne couvre pas une facture individuelle : ne jamais encaisser avant le bon prix.
