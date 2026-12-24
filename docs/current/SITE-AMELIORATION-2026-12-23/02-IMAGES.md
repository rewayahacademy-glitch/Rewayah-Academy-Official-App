# Lot 2 : des images qui disent ce que la page dit

> **Remplacée le 24/12/2026.** Le directeur a refusé les personnages dessinés : « Les personnages abstraits ici ne sont pas adaptés. » Les 45 dessins sont
> retirés du site et de son code ; seuls les vrais écrans de l'application restent. La fiche `12-SANS-PERSONNAGE.md` dit ce qui est montré maintenant. Celle-ci
> n'est gardée que pour l'histoire.

Suite de l'audit (`00-AUDIT.md`), partie « images ». Directeur, 23/12/2026 : « actuellement, les images sont pas bonnes ».

Le même rendu en trois dimensions, une porte violette et des personnages de synthèse, revenait sur toutes les pages : il ne montrait ni une classe
en ligne, ni l'application, ni ce que la page expliquait. Il y a maintenant une image par idée, dans le style Silhouette que le directeur a validé
pour les publications le 04/11, et de vraies captures de l'application, comme sur ses affiches du 29/11. Une famille qui vient de Facebook ou de
WhatsApp retrouve sur le site ce qu'elle a vu là-bas.

## D'où viennent les images

- **44 dessins**, faits pour ce lot avec les pièces et les règles du style Silhouette. Aucun logiciel d'images de synthèse, aucune photo, aucun
  visage : du trait, produit par le code du site (`site-public/dessins.py`). Un contrôle refuse tout ce que le style interdit.
- **8 écrans de l'application**, vrais, en français, en arabe et en anglais, avec des prénoms et des horaires de démonstration. Le site le dit sous
  la première capture de chaque page. Origine et marche à suivre : `captures-application/LIRE.md`.
- **Les photos des trois fondateurs** ne changent pas.

## Ce qui bouge par rapport au site actuel

| Page | Avant | Après | Pourquoi |
| :-- | :-- | :-- | :-- |
| Toutes | La même porte, des personnages de synthèse | Un dessin différent à chaque endroit | Directeur, 23/12 |
| Accueil, premier écran | Une mère et sa fille devant la porte, un tapis qui ondule et son bouton pause | Une mère et son enfant devant l'application ouverte sur un téléphone | On comprend en une seconde que le cours se suit en ligne |
| Accueil, en descendant | On passe la porte vers une classe assise | On passe l'arche, puis la petite classe s'ouvre : un enseignant, cinq élèves | Même mouvement ; le nombre d'élèves est celui du site |
| Accueil, trois chapitres | Trois rendus de la porte | Les profils de la famille, l'élève qui récite, le compte rendu | Le titre et l'image disent la même chose |
| Accueil, étapes et fin | Trois rendus, puis la porte | Une horloge, une place libre, un ordinateur ; puis la porte ouverte du logo | Même raison |
| Cours | Quatre rendus | Le Coran sur son pupitre, un enfant et une adulte, **la vraie salle de classe** (sans verset, à la demande du pilote), la semaine et ses trois jours | Montrer un cours |
| Familles | Un père et son fils devant la porte | Une maison où l'enfant suit sa classe, les profils, le vrai compte rendu, une porte qui s'entrouvre | Montrer la vie à la maison |
| Comment ça marche | Quatre rendus | Les vrais écrans : l'accueil avec Praxis, le choix de l'horaire, la classe annoncée | On voit ce qu'on va faire |
| Tarifs | La porte et un coussin vide | Un calendrier au-dessus d'une famille | Le prix est par élève et par mois |
| L'académie | Le tapis en boucle | Une arcade : le Coran passe de main en main, du plus âgé au plus jeune ; un escalier ; une maison | « Rewayah » veut dire transmission |
| Articles | Des ronds avec la porte ; une grande bande d'image | Une image par article, la même sur sa carte et sur sa page ; la bande est retirée | On reconnaît l'article ; la bande répétait la page de l'académie |
| Avis, Aide, Contact, Recrutement, Protection, Autres chemins | La porte | Une bulle, une enveloppe, une place libre à côté d'une enseignante, un bras étendu au-dessus des enfants, le chemin de la mosquée | Chaque page a son sujet |
| Pages légales et Accessibilité | La porte en haut | Aucune image | On y vient pour lire |
| Page introuvable et désinscription | Une porte dessinée en dégradé | Bab devant une porte fermée ; Bab qui dort sous une enveloppe | Même style partout |
| Arabe | La page se lisait en partie de gauche à droite, image à droite | Toute la page se retourne, et les dessins aussi : le livre et l'escalier avancent vers la gauche. La porte du logo ne se retourne jamais | Sens de lecture |
| Tablette | Une image prenait tout l'écran avant le texte | Le titre et l'image côte à côte | Pas un téléphone étiré |
| Mouvement réduit ou sans script, ordinateur | Les trois chapitres de l'accueil gardaient la même image | Chaque chapitre a la sienne | Défaut trouvé en vérifiant |
| Entrée des images | L'image se découvrait par bandes | Les silhouettes se lèvent l'une après l'autre, 0,4 seconde au plus | Sobre, et seulement si le visiteur accepte le mouvement |

Rien d'autre ne change de place : titres, textes, boutons, prix et menus sont les mêmes. Une phrase est ajoutée, sous la première capture.

## À trancher, avant la fusion

1. **L'encre des silhouettes.** Voir la dernière capture. Deux règles se contredisent : le style Silhouette des publications (04/11) impose l'encre pleine
   `#110E20` et interdit de recolorer une pièce ; la règle des illustrations du site (M-32, 23/10) veut l'encre « en petits détails ; aucun noir ». Les
   dessins suivent la plus récente. La capture montre la page Familles avec les deux encres ; rien n'est changé sur le site.
   Ce qu'on y voit : le violet profond est plus doux sur les fonds lavande et violet, mais une silhouette disparaît sur un fond violet profond (trois
   dessins). Le choisir demande donc de changer ces trois fonds.
2. **Les anciens rendus** avaient été fournis par le directeur le 21/10. Ils sont retirés du site, pas perdus : ils restent dans l'historique et dans le
   Drive. L'aperçu de partage (WhatsApp, Facebook) montre encore l'ancienne porte ; il change au lot 5, avec une image par langue.
3. **Une ligne à ajouter aux Mentions légales, par la session Application** : « Les écrans de l'application sont de vraies captures ; les prénoms, les
   classes et les horaires qu'on y lit servent à la démonstration. » Décision M-30 : une seule mention, à cet endroit. Je l'avais écrite moi-même ; je l'ai
   retirée, ces pages ne sont pas les miennes.
4. **Pièces nouvelles**, à ajouter à la bibliothèque des figurines si vous les gardez : l'arcade, le calendrier au premier du mois, la semaine de sept
   jours, l'ordinateur et le téléphone qui reçoivent une vraie capture.

## À signaler dans l'application (hors de ma zone)

L'écran « Demande envoyée » annonce encore « Premier mois à payer : à venir » après l'enseignant. La règle en vigueur, et le site, disent que le premier
mois se paie avec la demande. Je ne montre pas cet écran.

## Preuves

- Captures avant et après : `captures/lot-2/` (accueil, huit pages, arabe, téléphone).
- 216 tests du site réussis, dont onze nouveaux pour les images : le style de chaque dessin, un geste de Bab différent d'une image à la suivante (le
  contrôle a trouvé deux fautes, corrigées), une capture dans la langue de la page, aucune image sans description, aucun ancien fichier.
- Accessibilité (axe), seize pages, téléphone et ordinateur, cinq langues : aucune violation.
- Poids de l'accueil au téléphone, page descendue jusqu'en bas : 701 Ko avant, 355 Ko après. Articles : 478 puis 164 Ko.
- Vitesse simulée, ancien et nouveau site mesurés à la suite sur la même machine (accueil arabe) : 91 puis 90 sur 100, texte affiché au même moment
  (3,3 s). Ce lot allège la page mais ne l'accélère pas : ce qui retient l'affichage, c'est la feuille de style et les polices. Lot 5.
- **Pas prouvé** : un vrai téléphone, le site en production, et la lecture de l'arabe par une personne arabophone.

## Fichiers retirés

- Les 104 fichiers `site-public/assets/scene-*.webp` des anciens rendus, à toutes leurs tailles (3,2 Mo). Seuls restent les portraits
  (`scene-portrait-*`).
- `site-public/scene_porte.py`, la porte dessinée des pages d'état, remplacée par deux dessins.
- Dans `styles/motion.js` et `styles/site.css`, l'animation du tapis, son bouton pause, les mains, et les règles des anciens cadres.

## Captures

**Accueil, avant et après**

![Accueil, avant et après](captures/lot-2/1-accueil.jpg)

**Huit pages, avant et après**

![Huit pages, avant et après](captures/lot-2/2-huit-pages.jpg)

**En arabe**

![En arabe](captures/lot-2/3-arabe.jpg)

**Au téléphone**

![Au téléphone](captures/lot-2/4-telephone.jpg)

**Cours : la salle, sans verset (corrigé après la relecture du pilote)**

![Cours : la salle, sans verset](captures/lot-2/6-salle-sans-verset.jpg)

**À trancher : l’encre des silhouettes, page Familles**

![L’encre des silhouettes, comparaison](captures/lot-2/5-encre-comparaison.jpg)
