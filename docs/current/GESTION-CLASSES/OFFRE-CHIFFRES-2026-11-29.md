# Ce que l'offre permet, chiffres de production

## Mise à jour du 30/11/2026, 19 h UTC : créneau par créneau, aujourd'hui et après les entretiens

Question du directeur (30/11, 18 h 50 UTC) : « combien de créneaux l'académie est en mesure d'assurer en ce moment, en
fonction des candidats, leurs créneaux, fuseaux horaires, compétences, tranches d'âge ? 24 heures sur 24 et 7 jours sur
7 ? Et pour chaque créneau, combien de cours ? » Le 29/11, le pilote avait répondu par heure (section plus bas), sans
le détail par créneau ni la différence entre aujourd'hui et après les entretiens : c'est ce qui manquait.

Calcul du pilote en lecture seule (SELECT seulement) sur la production, le 30/11 vers 19 h UTC. Mêmes règles que le
29/11 (section « Sur quoi porte le calcul ») : un créneau = un rythme (lundi-mercredi-vendredi, mardi-jeudi-samedi,
mercredi-samedi-dimanche) à une heure de début de La Mecque, soit 72 créneaux ; une personne compte pour un créneau si
elle a déclaré l'heure les trois jours (60 min pour les enfants, deux heures de suite pour les adultes, 90 min), pour
un public qu'elle a choisi ; une personne = une classe à la fois. Les chiffres de base n'ont pas bougé depuis le 29/11.

**Aujourd'hui, avec les seuls enseignants recrutés : non, pas 24 heures sur 24.** 5 enseignants recrutés, tous des
hommes : 1 importé sans candidature (tient 3 classes, aucune heure déclarée dans l'application) et 4 candidatures
confirmées (l'un tient 1 classe ; à eux quatre, ils veulent tenir 6 classes, donc 5 nouvelles au plus). Ils couvrent
les créneaux de 15 h à 2 h (La Mecque), 1 à 3 par créneau, et **aucun de 3 h à 14 h**. Aucune femme recrutée : **aucune
classe de filles ni de femmes ne peut s'ouvrir aujourd'hui.** Un seul entretien a été tenu, au total.

**Après les entretiens des 263 personnes qui n'attendent que lui (227 hommes, 36 femmes, arabe seul exclu) :**

- Chaque heure des 7 jours a au moins 16 hommes et 1 femme qui peuvent enseigner.
- Créneaux : les 72 ont des hommes (13 à 45 classes en même temps) ; 71 sur 72 ont des femmes (1 à 9). Seul trou :
  mardi-jeudi-samedi à 16 h, aucune femme.
- Sur la semaine : 681 classes au plus (595 tenues par des hommes, 86 par des femmes), plafond des classes que chacun
  veut tenir (le réglage `enseignant.classes_max` vaut 6, personne n'en demande plus). **Correction du 30/11, 20 h UTC :**
  la première version disait « 3 400 à 4 000 élèves à 5 ou 6 par classe » ; les réglages de production sont 4 pour une
  classe de débutants, 5 pour des enfants, 6 pour des adultes, et presque tous les nouveaux élèves sont débutants. Le
  bon ordre de grandeur est **2 700 à 3 400 élèves**.
- **Seconde correction du 30/11, 20 h 15 UTC : les classes qu'une personne peut vraiment tenir.** Le total de 681
  additionnait les classes souhaitées, sans regarder si les heures déclarées le permettent. Une classe d'enfants occupe
  la même heure trois jours de suite d'un rythme ; une personne peut tenir, au plus, le nombre de créneaux de ce type
  que ses heures couvrent sans chevauchement (lun-mer-ven et mar-jeu-sam se cumulent à la même heure ; mer-sam-dim
  chevauche les deux). Classes tenables = le plus petit de ce nombre et du souhait. Résultat : **405 classes** (361
  tenues par des hommes, 44 par des femmes), soit **1 600 à 2 000 élèves** ; la moitié des 263 : environ 200 classes,
  **800 à 1 000 élèves**. 125 personnes (107 hommes, 18 femmes) n'ont aucun créneau : leurs heures ne tombent jamais
  trois jours d'un même rythme à la même heure (un autre rythme, ou deux séances par semaine, les rendrait utiles).
  En français : 48 hommes, 113 classes souhaitées, **51 tenables** (26 n'ont aucun créneau) ; 4 femmes, **6 tenables**
  (l'une peut tenir 5 classes de filles de 6 à 13 ans, une autre 1, deux n'ont aucun créneau). En peul : 6 hommes,
  **7 tenables** (3 n'ont aucun créneau). Les paragraphes ci-dessous qui disent 681, 2 700 à 3 400 et 1 400 à 1 700
  sont remplacés par ces chiffres.
- **Si la moitié seulement des 263 est confirmée** (question du directeur, 30/11) : environ 130 enseignants (113 hommes,
  18 femmes), 340 classes (297 de garçons ou d'hommes, 43 de filles ou de femmes), soit **environ 1 400 à 1 700
  élèves**. En français seulement : environ 57 classes de garçons ou d'hommes (230 à 280 élèves) et 4 ou 5 de filles ou
  de femmes (une vingtaine) ; en peul : 6 classes (25 à 30 garçons ou hommes, aucune fille). Une moitié choisie (les
  francophones et les candidates d'abord) ferait mieux qu'une moitié au hasard.
- Par langue de famille : **français**, hommes sur les 72 créneaux (1 à 11 par créneau), femmes sur 28 seulement (1 ou
  2 ; 4 enseignantes francophones en tout) ; **peul**, 6 hommes, 36 créneaux (de 15 h à 2 h), aucun de 3 h à 14 h,
  **aucune femme** ; **anglais**, hommes sur les 72, femmes sur 58.
- Compétences (déclarées) : 249 sur 263 ont déjà enseigné à des débutants, 218 enseignent le tajwid, 206 savent tout
  le Coran, 132 ont une ijaza (99 de plus se disent prêts à la passer). Personne n'est écarté pour une classe de
  débutants ; pour un niveau qui exige l'ijaza, compter à peu près la moitié des nombres ci-dessous.

Nombre de classes qui peuvent tourner **en même temps** à chaque créneau (H = enseignants hommes, pour garçons et
hommes ; F = enseignantes, pour filles et femmes ; dernière colonne : les recrutés d'aujourd'hui seulement). Heure de
Dakar = La Mecque − 3 h ; heure de Paris en hiver = La Mecque − 2 h.

| Heure de début (La Mecque) | Lun-Mer-Ven H / F | Mar-Jeu-Sam H / F | Mer-Sam-Dim H / F | Recrutés aujourd'hui (LMV · MJS · MSD) |
| :-: | :-: | :-: | :-: | :-: |
| 00 h | 39 / 7 | 43 / 7 | 39 / 8 | 2 · 1 · 1 |
| 01 h | 26 / 2 | 37 / 3 | 26 / 4 | 2 · 1 · 1 |
| 02 h | 23 / 2 | 31 / 3 | 23 / 4 | 3 · 1 · 1 |
| 03 h | 13 / 2 | 22 / 1 | 16 / 1 | 0 |
| 04 h | 13 / 2 | 18 / 1 | 15 / 1 | 0 |
| 05 h | 14 / 1 | 18 / 2 | 16 / 1 | 0 |
| 06 h | 19 / 3 | 22 / 2 | 23 / 2 | 0 |
| 07 h | 19 / 2 | 25 / 3 | 23 / 2 | 0 |
| 08 h | 24 / 2 | 31 / 4 | 27 / 2 | 0 |
| 09 h | 24 / 1 | 30 / 4 | 27 / 2 | 0 |
| 10 h | 23 / 3 | 29 / 5 | 24 / 3 | 0 |
| 11 h | 23 / 2 | 27 / 4 | 21 / 3 | 0 |
| 12 h | 20 / 4 | 19 / 4 | 18 / 4 | 0 |
| 13 h | 23 / 4 | 25 / 3 | 25 / 4 | 0 |
| 14 h | 25 / 6 | 30 / 3 | 29 / 4 | 0 |
| 15 h | 25 / 4 | 33 / 2 | 28 / 4 | 1 |
| 16 h | 29 / 2 | 29 / **0** | 25 / 2 | 1 |
| 17 h | 23 / 3 | 24 / 1 | 22 / 3 | 1 |
| 18 h | 31 / 4 | 29 / 3 | 25 / 4 | 1 |
| 19 h | 31 / 4 | 27 / 4 | 23 / 6 | 1 |
| 20 h | 32 / 3 | 33 / 4 | 28 / 6 | 1 |
| 21 h | 37 / 5 | 38 / 4 | 36 / 6 | 1 |
| 22 h | 45 / 5 | 43 / 6 | 42 / 7 | 1 |
| 23 h | 41 / 5 | 41 / 7 | 38 / 9 | 1 |

La demande reste la limite : 15 élèves, 4 en classe, 11 sans classe ; une seule classe possible tout de suite (les
garçons de 12 et 13 ans en peul), et seulement si le directeur accepte d'ouvrir une classe à 2 élèves (D13).

Ce qui n'est pas prouvé : les heures sont déclarées au questionnaire, jamais vérifiées ; le décalage d'été n'est pas
compté ; les 310 candidatures en préqualification ne sont pas comptées ; un fuseau à demi-heure est arrondi à l'heure
inférieure.

## Chiffres du 29/11/2026 (par heure)

Question du directeur (29/11, 19 h 30 UTC) : « selon les données, combien de classes on peut avoir, combien de
combinaisons, peut-on couvrir toute la journée ? »

Calcul du pilote, en lecture seule sur la production (SELECT seulement), le 29/11/2026 vers 19 h 40 UTC. Aucun nom.

## Sur quoi porte le calcul

- **Les personnes comptées** : les candidatures d'enseignant en cours à l'étape `verifications` (369 : 306 hommes, 63
  femmes, celles qui n'attendent que l'entretien) et `confirmee` (4 hommes), avec leur dernier questionnaire. Décision
  du directeur du 29/11 (`ETUDE-DOMAINE.md` §7 D9) : elles comptent comme enseignants sur la carte. L'enseignant importé
  sans candidature n'est pas dans ces chiffres (1 personne de plus).
- **L'arabe n'est pas une langue de cours** (décision du 22/10, D6). 110 personnes ne déclarent que l'arabe (83 hommes,
  27 femmes) : elles ne comptent pas. Restent **263 personnes** (227 hommes, 36 femmes).
- **Les heures** : les disponibilités déclarées (jour ISO, heures entières, fuseau de la personne), ramenées à l'heure de
  La Mecque avec le décalage d'hiver de chaque fuseau (un fuseau à demi-heure est arrondi à l'heure inférieure).
- **Un créneau** : un des trois motifs de jours retenus (lundi-mercredi-vendredi, mardi-jeudi-samedi,
  mercredi-samedi-dimanche, D14) à une heure de début (0 à 23 h, La Mecque) : 72 créneaux possibles. Une personne
  couvre un créneau si elle a déclaré l'heure les trois jours (et l'heure suivante aussi pour un cours d'adultes de 90
  minutes).
- **Une combinaison** : créneau × public (garçons 6-9, 10-13, 14-17, filles 6-9, 10-13, 14-17, hommes, femmes) ×
  langue, avec au moins une personne du bon genre (une femme pour les filles et les femmes), qui a déclaré ce public et
  parle cette langue.

## Les réponses

1. **Peut-on couvrir toute la journée ? Oui pour les garçons et les hommes, presque pour les filles et les femmes.**
   À chaque heure de la semaine, au moins 16 hommes et au moins 1 femme déclarent pouvoir enseigner (hors arabe). Les
   72 créneaux sont tous couverts pour les garçons et les hommes ; 70 ou 71 pour les filles, 69 pour les femmes. Les
   heures les plus fournies : 21 h à 0 h à La Mecque (60 à 78 hommes, 10 à 13 femmes) ; les plus creuses : 3 h à 5 h
   (16 à 25 hommes, 1 ou 2 femmes).
2. **Combien de combinaisons ? 2 804** (créneau × public × langue). Par langue de famille :
   - français : garçons et hommes sur les 72 créneaux (sauf garçons 6-9 : 65) ; filles 6-9 et 10-13 sur 28 créneaux,
     filles 14-17 sur 14, femmes sur 12 (4 femmes francophones) ;
   - peul : garçons sur 36 créneaux, hommes sur 33 (6 hommes) ; **filles et femmes : aucun créneau (aucune femme ne
     déclare le peul)** ;
   - anglais : garçons et hommes sur les 72 ; filles sur 51 à 58, femmes sur 50.
3. **Combien de classes ? Jusqu'à 680 en même temps côté enseignants** (somme des classes que chacun souhaite tenir :
   594 pour les hommes, 86 pour les femmes), soit de l'ordre de 3 400 à 4 000 élèves à 5 ou 6 par classe. En français :
   122 classes (113 hommes, 9 femmes) ; en peul : 12 (hommes) ; en anglais : 493.
4. **Aujourd'hui, la limite est la demande, pas l'offre.** 11 élèves attendent une classe, âges lus dans la demande
   d'inscription (aucune année de naissance n'est remplie dans le profil) :
   - garçons en peul : 6 ans (français en seconde langue), 9 ans, 12 ans ;
   - garçon en français avec le peul en seconde langue : 13 ans ;
   - garçon de 12 ans, langue inconnue ;
   - filles en français avec le peul en seconde langue : 7 ans et 12 ans ;
   - 4 sans âge, genre ni langue connus (2 enfants, 2 adultes, dont un homme).

   Avec le seuil d'ouverture à 2 (D13) et l'écart d'âge de 2 ans au plus (D14), **une seule classe est possible tout de
   suite** : les garçons de 12 et 13 ans en peul (2 ; 3 si le garçon de 12 ans sans langue connue parle peul). Les deux
   filles (7 et 12 ans) ne peuvent pas être réunies ; les garçons de 6 et 9 ans non plus. Correction du pilote le même
   soir : un premier relevé, sans les âges, annonçait à tort une classe de deux filles.

## Ce qui n'est pas prouvé

- Les disponibilités sont déclarées, pas vérifiées ; elles datent du questionnaire.
- Le décalage d'été n'est pas compté (calcul fait avec les décalages du 29/11).
- 309 candidatures sont encore en préqualification : elles ne sont pas comptées.
- La langue « autre » (47 personnes) n'est pas une langue nommée : elle est comptée dans les combinaisons mais ne sert
  à aucune famille tant qu'elle n'est pas précisée.
