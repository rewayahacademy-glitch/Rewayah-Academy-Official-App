# « Reprendre » : la Bibliothèque sait où chacun s'est arrêté (24/12/2026)

Le directeur, le 24/12/2026 : « Il faut que la bibliothèque soit hyper intelligente… dire où la personne s'est arrêtée,
dernière visite, et où reprendre […] retenir le dernier document ouvert. »

## D'abord : ce qui n'est pas prouvé

- Personne ne l'a encore essayé sur un vrai téléphone. Les images viennent des tests de l'application : les vraies pages,
  les vraies polices, des personnes inventées.
- Deux petites migrations vont avec cette demande. **Elles ne sont pas installées.** Sans elles, l'application garde les
  places sur l'appareil, comme aujourd'hui ; elle ne montre ni les enfants d'un parent, ni « avec un parent » (« Pour
  l'installation », plus bas).
- La lecture suivie d'un appareil à l'autre est vérifiée par des essais, pas encore avec deux vrais appareils.

## Ce qui bouge par rapport à l'application actuelle

| N° | Où | Avant → après | Pourquoi | Image |
| :-- | :-- | :-- | :-- | :-- |
| 1 | Bibliothèque, tout en haut : l'élève, le parent, l'enseignant | Rien ne disait où l'on en était : une carte « Continuer » était écrite, mais rien ne la remplissait, personne ne l'a jamais vue (vérifié en base le 24/12 : aucune place gardée). → Une carte « Reprendre » : le dernier document, l'endroit en mots, la page, et depuis quand. Un toucher l'ouvre à cet endroit. Tant que rien n'est commencé, il n'y a pas de carte | « où reprendre » | `eleve-*` |
| 2 | Bibliothèque du parent | Un parent et ses enfants avaient la même place. → « Qui lit ? » : lui, ou l'un de ses enfants. La carte et les pages sous les couvertures sont alors celles de l'enfant. Sans enfant, rien ne s'ajoute | Une place n'a de sens que pour une personne | `parent-*`, `parent-avec-aicha-*` |
| 3 | Sous la couverture d'un document commencé | Rien. → « Page 34 sur 275 » | « où la personne s'est arrêtée » | `eleve-*` |
| 4 | Le Coran, hors d'un cours | Il s'ouvrait à la page 1 ; un petit bouton, quelques secondes, proposait la dernière page. → Il s'ouvre à la dernière page lue ; « Page 1 » et « Aller à » restent à un geste. **En séance, rien ne change** | Accordé par le pilote, le 24/12 | `coran-derniere-page-*` |
| 5 | Le Coran, au téléphone | Tourner une page au doigt ne gardait jamais la place. → Elle se garde | Un défaut d'aujourd'hui | le geste ne se voit pas sur une image |
| 6 | Un livre de classe | Il demandait « garçon ou fille ? », et un adolescent recevait la taille des enfants. → Il prend la taille et les dessins que dit le profil ; il ne demande que ce que le profil ne sait pas | « jamais redemander ce que le profil sait » (pilote, le 24/12) | `livre-avec-aicha-390` |
| 7 | « Aller à », dans un livre | La page quittée était perdue. → « Revenir où j'étais », dans les deux sens | Un saut n'est pas une lecture | `aller-a-revenir-390` |
| 8 | Une place avancée par un parent | Elle passait pour celle de l'enfant. → « lu avec un parent », sur la carte, sur la fiche de l'élève et dans le cahier de l'enseignant | « pour que l'enseignant ne la prenne pas pour une lecture de l'élève seul » (pilote, le 24/12) | `enseignant/*` |
| 9 | La place, l'affichage, la grille ou la liste | Gardés sur l'appareil. → Ils suivent la personne, d'un appareil à l'autre | « retenir le dernier document ouvert » | rien à voir |
| 10 | Un livre dessiné qui reçoit de nouvelles pages (#1131, #1132, #1133) | On le rouvrait quelques pages plus tôt. → On retrouve sa page, à son nouveau numéro ; une Classe aussi | Demandé par le pilote, le 24/12 | rien à voir |
| 11 | Changer de taille, fermer le livre, le rouvrir, revenir à sa taille | On pouvait revenir une page plus tôt : au milieu d'une sourate, ou quand un long verset tient sur deux pages. → On revient à sa page, la même. Essayé pour chaque page de chaque taille du Coran en grands mots et d'« Apprendre à lire » | Trouvé en relisant #1128, le 25/12 | le geste ne se voit pas sur une image |
| 12 | Quitter un livre, ou le Coran, juste après avoir tourné une page | La page tournée se perdait si on partait dans la seconde (dans les trois secondes pour le Coran). → C'est là qu'on s'arrête : elle se garde | Demandé par le pilote, le 25/12 | rien à voir |
| 13 | Lire sur deux appareils | Ouvrir un livre ici, sans rien tourner, pouvait effacer la page lue plus loin sur la tablette. → Ouvrir n'écrit rien, et le compte se relit à chaque ouverture : en ouvrant le livre, en revenant à l'application, en revenant à l'onglet | Demandé par le pilote, le 25/12 | rien à voir |
| 14 | Le compte répond tard | Le Coran restait page 1 sans rien dire, puis la page suivante effaçait la sienne. → Rien n'est tourné : le livre ou le Coran va à sa page. Une page est déjà tournée : il ne bouge pas, et une petite bande propose « Revenir page 9 » quelques secondes ; « Aller à » (le signet, dans le Coran) la garde. La page lue ailleurs ne s'efface pas tant qu'elle n'a pas été montrée | Demandé par le pilote, le 25/12 | `livre-lu-ailleurs-*` |
| 15 | La carte d'une sourate, sur l'accueil de l'élève | Elle ouvrait le Coran à la dernière page lue, pas à la sourate. → Il s'ouvre à la sourate et y reste ; la dernière page lue est à un geste | Trouvé en écrivant les essais, le 25/12 | rien à voir |
| 16 | Un parent, quand le compte n'a pas encore dit qui sont ses enfants | Ce qu'il lisait avec sa fille avançait sa place à lui. → Rien ne s'écrit avant que le compte l'ait nommée ; ensuite, c'est à elle | Demandé par le pilote, le 25/12 | rien à voir |
| 17 | Le réseau coupe, une seule fois | La page tournée sans réseau partait dès son retour, et effaçait celle lue sur la tablette. → L'appareil demande d'abord au compte ce qu'il garde. S'il y a mieux ailleurs, la petite bande le propose ; la page d'ici reste ici, et part avec la page suivante | Demandé par le pilote, le 25/12 (seconde relecture) | `livre-lu-ailleurs-*` |
| 18 | Le Coran, quand un parent lit avec son enfant | Rien ne le disait : arrivé par le suivi ou par un lien, un parent croyait lire pour lui et faisait avancer la place de sa fille. → « Avec Aïcha », sous le titre, comme dans un livre : même endroit, même texte. Au téléphone, l'en-tête ne grandit pas. On change de lecteur dans la Bibliothèque (« Qui lit ? »), comme pour un livre | Demandé par le pilote, le 25/12 (seconde relecture) | `coran-avec-aicha-*`, `livre-avec-aicha-*` |
| 19 | La carte, quand une page a été lue sur un autre appareil et pas encore vue ici | Elle ne le disait pas : on l'apprenait en ouvrant le livre. → « Lu ailleurs : page 9 » ; le livre, ouvert, propose d'y revenir | Demandé par le pilote, le 25/12 (14 h 27) | `eleve-lu-ailleurs-390-*` |

Rien d'autre ne change de place : la carte s'ajoute au-dessus, et part avec la page quand on descend.

## Trois règles

- **Regarder n'écrit rien.** Une page compte quand on l'a tournée ou choisie, et qu'elle est restée sous les yeux (une
  seconde dans un livre, trois dans le Coran), ou quand on quitte dessus. Celles qu'on passe ne comptent pas ; ouvrir un
  livre, changer la taille des lettres, ouvrir la Bibliothèque ou une carte non plus.
- **La lecture la plus récente gagne, mais rien ne s'efface sans avoir été montré.** Avant chaque envoi, on demande au
  compte où en est la personne, sans rien lui envoyer. Une page lue ailleurs se propose ; celle d'ici reste sur l'appareil,
  et rien ne part tant qu'une page n'a pas été tournée après cela. Sans réseau, la place attend sur l'appareil.
- **Sur un appareil partagé, ni le prénom ni l'identifiant d'un enfant ne sont écrits.** Un autre compte ne voit rien.

## Pour l'installation

L'application se met en ligne, et les deux migrations s'installent aussitôt (pilote, 25/12/2026).

- **Entre les deux, aucun écran ne montre d'erreur, et la page gardée sur l'appareil reste.** Essayé avec la vraie connexion,
  qui répond ce que la base répond aujourd'hui : la Bibliothèque de l'élève, du parent et de l'enseignant, un livre, le Coran,
  la fiche de l'élève et le point de fin de séance montrent les mêmes mots, avec ou sans les deux fonctions. Le jour où elles
  sont là, la page de l'appareil part au compte (`test/features/tc_catalogue/sans_les_deux_fonctions_test.dart`).
- **Trois élèves ont déjà une page du Coran gardée sur leur compte.** Sans la fonction, l'application ne peut pas la lire :
  leur Coran s'ouvre au début. Leur page ne s'efface pas, même s'ils en tournent d'autres entre-temps : après
  l'installation, leur Coran la propose. Essayé, en regardant et en tournant une page. La mise en ligne prend quelques
  minutes : installer pendant ce temps-là, et personne ne passe par cet état.
- **Lu en production le 25/12/2026 à 8 h 35 UTC, sans rien écrire.** `private.cahier_c1_peut_lire_classe(uuid)` :
  `2d884d815e696c98f82ff2aeb0adb9a1` ; `public.mes_donnees_export()` : `e965dc9ae2a2f61881ec701f60537e0b`. Ce sont les deux
  empreintes que la première migration attend ; la phrase où elle s'accroche y est une seule fois. Aucun des objets à créer
  n'existe, les deux numéros sont libres.

## À savoir, pas corrigé ici

- Deux appareils qui gardent une page du même document presque en même temps : si l'un envoie la sienne entre la question
  de l'autre au compte et son envoi, la dernière tournée gagne, sans que la première ait été montrée. Cela dure le temps d'un
  aller-retour, plus sur un réseau lent. Seule la base pourrait le fermer, en lisant et en écrivant d'un seul appel ; ce
  serait aussi un appel au lieu de deux par page gardée.
- Une horloge en retard : les pages lues sans réseau sur cet appareil-là passent pour plus anciennes que celles des autres.
- Au téléphone, si une taille arrive pendant qu'une page glisse sous le doigt, le glissement s'arrête : on reste à la page
  d'avant, et on recommence le geste. Rien ne se perd.
- Sans réseau, un parent qui lit avec un enfant que le compte n'a pas encore nommé : la place attend, et se perd si
  l'application se ferme avant le retour du réseau.
- Quelqu'un qui change la taille des lettres sans tourner de page : la Bibliothèque dit encore le numéro de page de
  l'ancienne taille. Le livre se rouvre à la bonne ligne.

Les images se refont avec
`CAPTURE_DIR=<dossier> flutter test test/capture/reprendre_capture_test.dart test/capture/projection_eleves_capture_test.dart`.
