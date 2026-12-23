# Lot 1 : lire sans effort, ne rien promettre de faux

Suite de l'audit (`00-AUDIT.md`), lignes A1, A4 à A9, A11, B2, B4 et D3. Aucune image, aucune page, aucun bouton n'est ajouté ni retiré.

## Ce qui bouge par rapport au site actuel

| Où | Avant | Après | Pourquoi |
| :-- | :--- | :--- | :--- |
| Tout le texte courant (fr, en, es, pt) | Les mots se touchent (« Unjour ») | Un vrai espace entre les mots ; quelques lignes passent à la suivante | Directeur, 23/12 : « il y a certains textes, c'est difficile de les lire » |
| Titres arabes et grandes lignes arabes | Koufi, une police d'ornement où « نحفظ » se lit presque « نغفظ » | Uthman Taha Naskh, l'arabe des affiches validées le 29/11 ; les petits titres en Noto gras. La koufi reste aux lettres des arches de Cours | Même phrase du 23/12. Le directeur ne veut pas de la police d'interface en grand (06/11) : elle n'y revient pas |
| Titres de section, en descendant | Ils pâlissent jusqu'au gris | Ils s'atténuent à peine et restent sombres | L'effet a été demandé le 04/11, « mais lisible » |
| Accueil, sous les boutons | Quatre lignes grises, en partie sur le tapis violet | Une phrase, au-dessus du tapis : « Le premier mois se paie avec la demande ; il vous est rendu en entier si la classe n'ouvre pas. » | Illisible en arabe. Les 14 jours restent dits à côté des prix et dans les questions |
| Accueil, sur ordinateur | L'arche passe sous le menu à 1366 et à 1920 | La scène suit aussi la hauteur de l'écran | Le menu et le logo se lisaient mal |
| Accueil, grande phrase | « Vous ne tenez plus le rythme seul. » ; en anglais : « You can no longer keep up the pace on your own » | « Le rythme ne repose plus sur vous. » ; « The routine no longer depends on you alone. » | L'anglais disait au parent qu'il n'arrivait plus à suivre ; le français se lisait des deux façons |
| Prix (accueil, Tarifs) | « 55 $ par mois, hors taxes » | « 55 $ par mois », et une ligne : « Prix en dollars américains, hors taxes. » | Au Canada, « 55 $ » se lit en dollars canadiens |
| Accueil, ce que le prix comprend | Quatre colonnes ; une condition sur neuf lignes | Deux colonnes | Colonne trop étroite |
| Accueil et description de Tarifs dans Google | « Le paiement d'avance » | Retiré | Un mois à la fois depuis le 18/12 (H22) |
| Tarifs, simulateur | Un menu « Paiement » avec une seule réponse | Le menu ne se montre que s'il y a un choix | Même décision |
| Tarifs, « À savoir » | La première condition en lettres de titre (46 px) | 28 px au plus | Un pavé juridique plus gros que les titres |
| Cours, Académie | « Nos enseignants et nos enseignantes se comptent par centaines » | « Nous choisissons nos enseignants et nos enseignantes parmi des centaines de candidatures » | L'application compte des centaines de candidatures, pas des centaines d'enseignants acceptés |
| Téléphone | Le fil violet passe à 8 px des lettres | Il suit le bord de l'écran | Il gênait la lecture |
| Tarifs en arabe | Les deux prix collés à gauche | À droite, comme le reste de la page | Sens de lecture |
| Bouton de langue | Lu « Choisir la langue » | Lu « Choisir la langue, FR » | Accessibilité : on entend ce qu'on voit |
| Tarifs en arabe, anglais, espagnol et portugais | Deux phrases en français : « Ces tarifs s'appliquent à partir du 1er janvier 2027 », « Ces dates s'appliquent… » | Écrites dans la langue de la page | Le contrôle qui devait les voir ne lisait aucune langue ; il est réparé |

## À trancher par le pilote

« Des centaines d'enseignants et d'enseignantes » est aussi sur les affiches validées le 29/11. Le site dit maintenant ce que l'application
peut confirmer ; si le directeur préfère garder la phrase des affiches, elle revient en une ligne (`pages*.json`, Cours et Académie).

## Preuves

- Captures avant et après : `captures/lot-1/`.
- 207 tests du site réussis, tous ensemble comme à la mise en ligne, avec les vrais prix et les vrais avis de la base, puis sans. Deux nouveaux gardent les promesses : aucun paiement d'avance annoncé tant qu'un seul mois se paie, et les
  centaines sont des candidatures. Un troisième, qui devait refuser une phrase française oubliée dans une autre langue, ne vérifiait rien en
  intégration continue (un autre fichier limitait tout au français) : il vérifie de nouveau les quatre langues.
- axe, huit pages (téléphone et ordinateur, quatre langues) : aucune violation. Avant, une seule : le bouton de langue.
- Vitesse au téléphone, site servi en local, même machine : accueil français 96 puis 99, arabe 99 puis 99 ; image principale à 2,0 s dans les
  quatre mesures. La page arabe pèse 73 Ko de plus (le naskh, 83 Ko compressé, remplace la koufi).
- **Pas prouvé** : un vrai téléphone, et la lecture par une personne arabophone.

## Corrigé après la relecture du pilote (23/12)

- **Les 14 jours pour arrêter se lisent toujours près des prix** : sur l'accueil, dans le bloc des tarifs et dans les questions ; sur Tarifs, à deux
  endroits ; sur Cours et Familles, sous chaque prix. Ce lot n'a retiré qu'une répétition, sous le titre de l'accueil (voir la dernière capture).
- **« Dans plusieurs langues »** pouvait se lire comme des candidatures en plusieurs langues. On lit maintenant que les enseignants donnent cours en
  plusieurs langues. En anglais, « Each class has its own teacher ».
- **Les langues de cours** : la page Cours disait « parmi ceux que nous publions » devant six langues, alors que les horaires publiés sont en français et en
  poular. Elle dit maintenant qu'une classe ouvre dans une langue quand assez d'élèves la demandent.

## Captures

**Premier écran**

![Premier écran](captures/lot-1/1-premier-ecran-fr.jpg)

**Premier écran en arabe**

![Premier écran en arabe](captures/lot-1/2-premier-ecran-ar.jpg)

**Les mots séparés**

![Les mots séparés](captures/lot-1/5-mots-separes.jpg)

**Le prix sur l’accueil**

![Le prix sur l’accueil](captures/lot-1/3-prix-accueil.jpg)

**Les titres restent sombres**

![Les titres restent sombres](captures/lot-1/4-titres-qui-restent-sombres.jpg)

**Les conditions sur Tarifs**

![Les conditions sur Tarifs](captures/lot-1/6-conditions-tarifs.jpg)

**Les questions en arabe**

![Les questions en arabe](captures/lot-1/7-questions-en-arabe.jpg)

**Au téléphone, après**

![Au téléphone, après](captures/lot-1/8-telephone-apres.jpg)

**Les 14 jours, près des prix**

![Les 14 jours, près des prix](captures/lot-1/9-quatorze-jours.jpg)
