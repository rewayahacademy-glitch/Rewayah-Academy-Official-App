# La suite des lots 1 à 5 : les visites, l'image des lettres, les autres langues

Les demandes du pilote du 24/12/2026, après la fusion de #1110. Une alerte du contrôle de sécurité, un défaut d'image et une phrase devenue fausse ont été trouvés en chemin.

## D'abord, ce qui est faux, bloqué ou pas prouvé

1. **La base ne donne pas encore la règle des visites.** Le site sait la lire ; en attendant, il garde la décision du directeur du 31/10 (deux visites de deux
   minutes, quatre minutes en tout), écrite à un seul endroit.
2. **La clé peut maintenant s'installer.** Cette version du site est en ligne depuis le 24/12 à 15 h 24 UTC (#1111), vérifiée : 302 fichiers sur 302 identiques. L'ancienne refusait
   toute clé inconnue et aurait repris son fichier de prix de secours. Dans la même demande, ajouter `observation`, `visitesParSeance`, `secondesParVisite` et `secondesParSeance` à la
   liste blanche de `supabase/tests/scenarios_pub_tarifs_publics.sql` (partie 4), sinon le contrôle de la base tombe.
3. **La nouvelle image des lettres attend l'accord du directeur.** Aucune lettre ne la montre, aucun envoi n'est préparé.
4. **Aucune personne dont c'est la langue n'a relu** l'arabe, l'anglais, l'espagnol ni le portugais.

## 1. Les visites d'un parent pendant une séance

Cinq pages par langue disaient « deux visites de deux minutes » à la main : l'accueil, Cours, Familles, les Conditions et l'article « Apprendre le Coran en groupe ».
Le jour où la direction aurait changé ce réglage, le site aurait menti dans cinq langues.

| | Avant | Maintenant |
| :-- | :-- | :-- |
| D'où viennent les nombres | Écrits à la main, 25 fois | Des réglages de la direction, lus à chaque mise en ligne du site |
| Ce que lit une famille aujourd'hui | « deux visites de deux minutes au plus par séance, soit quatre minutes au plus » | La même phrase, au mot près ; en anglais, une tournure plus légère, le même sens |
| Si la direction passe à trois visites d'une minute | Rien ne change, le site a tort | « trois visites d'une minute au plus par séance, soit trois minutes au plus », sur les cinq pages et dans les cinq langues |
| Si la direction ferme l'observation | Rien ne change, le site a tort | « quelques minutes par séance », sans aucun nombre, toujours après « quand la classe est ouverte à l'observation » |

**La clé attendue** à la racine de `tarifs_publics()`, à côté de `individuel` (forme acceptée par le pilote le 24/12) :

```json
"observation": {"visitesParSeance": 2, "secondesParVisite": 120, "secondesParSeance": 240}
```

- `visitesParSeance` : réglage `observation.max_visits_per_session` ; `secondesParVisite` : `observation.max_seconds_per_visit`, ou `null` s'il n'y a pas de limite par
  visite ; `secondesParSeance` : `observation.max_total_seconds`. Des entiers. Ce sont les réglages que l'application applique, et les deux premiers sont ceux que le
  contrat de la famille cite.
- `null` si `observation.activee` ou `observation.ouverture_parents` est faux.
- Le site relit ce réglage à chaque mise en ligne, pas en direct : un changement de la direction s'y voit à la mise en ligne suivante.
- Clé absente : la décision du 31/10. Clé illisible : aucun nombre, et les prix restent ceux de la base.

Dans le code : `bloc_tarifs.py` lit et vérifie la règle, `bloc_visites.py` l'écrit dans chaque langue (accords, duel de l'arabe), les textes portent `{visites}` ou
`{visites_article}` (la tournure de l'article dans les quatre autres langues). Le journal de la mise en ligne dit d'où vient la règle.

**À savoir** : une classe peut avoir sa propre limite dans l'application ; le site dit la règle générale. Et les Conditions portent une date de version : le jour où ce
réglage change, leur phrase suit toute seule, la date non.

## 2. L'image en tête des lettres aux organisations

![Avant et maintenant](captures/lettres/1-avant-apres.jpg)

![Dans la vraie lettre](captures/lettres/2-dans-la-lettre.jpg)

| | Avant | Maintenant |
| :-- | :-- | :-- |
| L'image | Une mère, un enfant et la petite porte vers une place vide | La vraie salle de classe de l'application, sur un ordinateur, sous l'arche. Des prénoms de démonstration, aucune personne |
| Le texte | Le même | Le même : la phrase, le hadith, son sens, sa source |
| La taille du hadith en français, dans la lettre | 11 points à l'ordinateur, 7 au téléphone | 19 points à l'ordinateur, 12 au téléphone |
| Les contacts en bas | Cinq, à 5 points et demi : illisibles | Retirés : la lettre les porte déjà. Le logo signe l'arche |
| L'arabe | Dans la police de l'application | En Uthman Taha Naskh, comme le veut la marque |
| Le poids | 83 à 93 Ko | 32 à 36 Ko |

Fichiers : `site-public/assets/courriel-organisations-{fr,en,ar}.png`, faits par `site-public/image_lettre.py`, qui porte aussi le texte de remplacement de chaque langue.
Origine : l'écran `app-salle-*.webp` déjà publié (fiche `12`), l'arche et le logo officiels. Le hadith et son numéro (at-Tirmidhî, 2670) sont ceux de la lettre d'origine,
vérifiés alors sur dorar.net.

**Un nouveau nom, exprès** : les anciennes images restent à leur adresse, parce que des lettres déjà reçues les affichent. Pour employer la nouvelle après l'accord du
directeur : `docs/prospection/LISEZ-MOI.md`. L'ancien fabricant de l'image, `tool/prospection/images_courriel.js`, est hors du site ; le pilote dira s'il s'efface.

## 3. Ce que le contrôle de sécurité avait signalé sur #1110

Un essai lisait le script d'une de nos pages avec une expression sensible aux majuscules. Aucun danger, mais seize lectures du même genre. Elles passent maintenant par un vrai
analyseur (`tests/balises.py`), et un essai refuse qu'on en réécrive une.

## 4. Un fin trait gris sur les ordinateurs dessinés

À certaines largeurs, un trait gris apparaissait entre l'écran et le socle de l'ordinateur, sur l'accueil et sur Cours. Il a disparu aux 132 largeurs et aux cinq finesses
d'écran essayées.

## 5. L'anglais, l'espagnol et le portugais relus phrase par phrase

Une cinquantaine de phrases réécrites, chacune avec l'avant, l'après et la raison : `relecture/2-RETOUCHES-24-DECEMBRE.md`. Le plus important : en espagnol et en portugais, la
question « L'élève est-il seul avec l'enseignant ? » s'entendait comme une inquiétude pour l'enfant. Elle demande maintenant si les cours sont individuels. Les articles du
directeur n'ont pas été relus, exprès.

## 6. Une mention légale redevenue vraie

Les mentions légales disaient que les images du site sont des illustrations. Il n'y en a plus depuis #1110. Elles disent maintenant, dans les cinq langues, que les photos sont celles
des fondateurs et que les écrans sont de vraies captures de l'application (version 2026-12-v1, registre de marque M-30 et M-37).

## 7. Le site réel, comparé aux planches de #1110

**Il est identique.** Ce qui diffère des planches envoyées au pilote : les cinq vrais avis à la place des avis inventés pour la mise en page. Rien d'autre.

| Contrôle, le 24/12 | Résultat |
| :-- | :-- |
| Les 301 fichiers de la version fusionnée, lus un par un sur le domaine (14 h 19 UTC) | 299 identiques octet pour octet, aucun différent. Les deux autres, la page d'erreur et les réglages de l'hébergeur, n'ont pas d'adresse : c'est normal |
| Les 120 pages de cette version, à 360, 1280 et 1440 points | Aucun débordement, aucune image manquante |
| Le vrai site ouvert depuis un autre réseau que le mien : les cinq accueils au format téléphone, l'arabe à 1280, le français à 1440 (14 h 36 UTC) | Tout s'ouvre, aux mêmes dimensions que mes planches, au point près |

**À savoir.** Le navigateur automatique qui prend mes vues est maintenant refusé par l'hébergeur : un écran blanc, « Point de contrôle de sécurité Vercel ». Il a ouvert des centaines
de pages en deux jours. Je n'ai pas cherché à passer outre. À la même minute, un client simple passe depuis la même adresse, et un navigateur passe depuis un autre réseau : la barrière
vise mon robot, pas les visiteurs. Ce n'est pas prouvé sur un vrai téléphone. Si une famille dit avoir vu cet écran, il faut nous le dire tout de suite.

## Ce qui bouge par rapport au site actuel

| Page | Ce qui bouge | Pourquoi |
| :-- | :-- | :-- |
| Accueil et Cours, cinq langues | Le trait gris de l'ordinateur disparaît | Un défaut |
| Vingt-trois pages en anglais, en espagnol et en portugais | Des phrases, jamais leur place | Elles suivaient l'ordre du français |
| Vérifier un document, en français, en espagnol et en portugais | « Code carré » devient « QR code » (« código QR ») | Le mot de l'application, et le seul que l'on emploie |
| Vérifier un document, cinq langues | L'exemple de code ne se coupe plus en fin de ligne sur un téléphone | Un code se recopie d'un bloc |
| Mentions légales, cinq langues | Une phrase et la date de version | Elle était devenue fausse |
| Annulation et remboursement, en français | « Une place manquée » devient « une séance manquée » | On manque une séance ; les autres langues le disaient |
| Tout le reste, dont le français et l'arabe | Rien | |

## Preuves

- Avant la relecture des langues, le site construit était identique octet pour octet à celui de #1110, au trait gris près (dix pages) : lire la règle dans les réglages ne change
  aucun mot.
- Avec trois visites d'une minute, puis l'observation fermée : 25 pages changent, les bonnes, dans les cinq langues, et aucune ne garde l'ancienne phrase.
- L'ancienne version refusait bien la clé, celle-ci l'accepte : essayé sur les deux.
- Avec une base imitée qui donne déjà la clé, les 315 essais du site passent dans les trois cas (règle d'aujourd'hui, règle changée, observation fermée) : la clé ne peut pas bloquer
  une mise en ligne. L'application lit la même fonction et ignore les clés qu'elle ne connaît pas.
- L'image des lettres a été montée dans la vraie lettre, avec le gabarit des courriels de l'application, à l'ordinateur et au téléphone, avant et après.
