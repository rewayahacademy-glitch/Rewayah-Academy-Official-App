# Ce que l'offre permet, chiffres de production du 29/11/2026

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
