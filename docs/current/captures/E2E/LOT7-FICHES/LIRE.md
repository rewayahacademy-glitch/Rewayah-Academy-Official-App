# LOT 7 : fiches imprimables et story (13/12/2026, revu le 14/12)

Branche `claude/lot7-fiches-1214`. Données **fictives** (Maryam, 9 ans, classe « An-Nour »), vraies polices du dépôt.
Produites par `test/features/fiche_partage/fiche_partage_capture_test.dart` avec `CAPTURE_DIR`.

| Fichier | Ce qu'on voit |
| :--- | :--- |
| `a4-1-en-classe.png` … `a4-4-suspendu.png` | La feuille A4 (595 × 842 points, rendu ×2) des quatre situations : en classe, sans classe, en pause, accès suspendu |
| `story-1-en-classe.png` … `story-4-suspendu.png` | La story 1080 × 1920 des quatre situations ; jamais le paiement ni le mot de l'enseignant |
| `a4-1-en-classe-ar.png`, `-en.png`, `story-1-en-classe-ar.png`, `-en.png` | La même fiche en arabe (miroir) et en anglais |
| `a4-5-noms-longs-fr.png`, `-en.png`, `-ar.png`, `story-5-noms-longs-*.png` | Textes très longs (directeur, 13/12) : prénom « Abdourahmane-Mouhamadou-Alimou » (arabe « عبد الرحمن محمد عليمو »), classe « Al-Mounawwara Al-Fajr Al-Moubarak », niveau « Mémorisation avancée : sourates longues et révision du Juz' Amma », mot de l'enseignant ; retour à la ligne entre les mots, jamais au trait d'union d'un nom composé quand un espace est disponible ; prénom de 36 à 22 points selon sa longueur |
| `a4-6-pire-cas-fr.png`, `-en.png`, `-ar.png`, `story-6-pire-cas-*.png` | Pire cas (vérificateur, 14/12) : accès suspendu, prénom de 60 signes, classe de 60 signes, niveau long, cinq horaires, six séances, mot long, garçon (« Present », « حاضر »). L'A4 n'est jamais réduite : texte à 12 points au moins sur papier (test `fiche_partage_taille_test.dart`, échoue sous 9 points) ; horaires sur deux paires de colonnes à partir de trois ; la page liste au plus quatre séances et en liste moins si elles ne tiennent pas (ici quatre en français et en anglais, deux en arabe) ; le mot long se replie (points de suspension) seulement s'il déborde |
| `a4-7-photo-fr.png`, `-en.png`, `-ar.png`, `story-7-photo-*.png` | Le portrait de l'élève dans la porte en arc du logo (directeur, 14/12), avec une photo **fictive** (aplats, aucune personne) ; toutes les autres captures montrent l'élève **sans photo** : ses initiales sur sa couleur stable, dans le même arc. L'arc est le contour intérieur du symbole livré (`assets/brand/logo/violet/symbole-plein.svg`, lu par `lireTraceSvg`, jamais redessiné), avec un liseré fin ; à la fin de la ligne du prénom, à gauche en arabe ; aucun drapeau |
| `page-1440.png`, `page-390.png` | La page de la direction (`/admin/eleves/:id/fiche`) à l'écran : choix du format, ce que la fiche porte, gestes, aperçu |

Mise en page (coordinateur, 14/12, deuxième passage) : présence et mot de l'enseignant côte à côte, sous l'horaire et les repères (deux rangées de deux colonnes) ; marges du haut et écarts resserrés. La page liste autant de séances (quatre au plus) que la place réelle le permet ; dans les cas ordinaires (fr, en, ar ; sans photo, avec photo, noms longs), au moins deux, vérifié par `fiche_partage_taille_test.dart`. En arabe, le corps de l'A4 passe à 14 points (le Naskh à 12 se lit plus petit que le latin à 12) : heures, en-têtes des tableaux et résumé « ⁨7⁩ حصص من ⁨8⁩ » ; les chiffres des heures gardent la police latine du français ; le test vérifie qu'ils ne sont jamais plus petits qu'en français, ni sous 12 points.

Micro design (14/12) : le petit arc du logo en trait devant chaque titre de section, un filet neutre très fin entre les lignes des tableaux et entre la carte d'identité et les tableaux. Les en-têtes de tableau en petites capitales n'ont **pas** été faits : `DECISION-ANTI-GENERIQUE-2026-12-03.md` §2 interdit les petites étiquettes en capitales.

Pied de page repris des affiches du 13/12 (bande violet profond, médaillon, réseaux, mention légale) ; silhouette lointaine de mosquée dessinée en code, très fondue, sur l'A4 seulement (retirée de la story le 14/12 : la consigne la réserve aux imprimables).

Story (vérificateur, 14/12) : plus aucune réduction d'ensemble. Quand les lignes ne tiennent pas, l'horaire passe sur deux colonnes (à partir de trois créneaux), un nom long se replie (points de suspension), puis la présence, le niveau et la classe s'effacent, dans cet ordre ; l'horaire et son fuseau restent toujours. Mesuré par `fiche_partage_taille_test.dart` : aucun texte sous 24 pixels sur la story exportée de 1080 de large (8 points logiques sur 360), hors pied de page ; le pied, repris des affiches à ses mesures sur 1080, garde sa mention légale à 20 pixels (22 en arabe), jamais moins. Dans le pire cas (prénom de 60 signes, cinq horaires, accès suspendu), seuls l'horaire et son fuseau restent.

Initiales arabes (14/12) : un mot qui commence par l'article « ال » donne la lettre qui le suit (« عبد الرحمن » : « ع‌ر », plus « اع »), dans le composant commun `AvatarTile` ; noms latins inchangés.

Mesure de taille corrigée (vérificateur, 14/12) : l'échelle d'un texte se lit dans le plan (x et y), plus par `getMaxScaleOnAxis`, qui comptait l'axe z (toujours 1). Contre-épreuve faite : une réduction remise sur le milieu de l'A4 et sur les lignes de la story fait échouer 12 tests de l'A4 (jusqu'à 6,3 points) et 9 de la story ; le code est ensuite restauré.

Non prouvé : l'impression réelle sur papier depuis un navigateur et le partage sur téléphone ; à faire par le directeur en production.
