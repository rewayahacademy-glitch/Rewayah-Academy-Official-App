# Lot 5 : être trouvé, bien partagé, plus rapide

Suite de l'audit (`00-AUDIT.md`), parties C et D. Directeur, 23/12/2026 : « Il doit regarder tous les domaines du site : SEO, performance, backlinks, rapidité,
conformité avec l'application, tout. »

Deux choses comptent ici pour une famille. Quand quelqu'un lui envoie le lien du site sur WhatsApp, elle voit une image dans sa langue, au lieu de rien. Et quand
elle ouvre le site, elle arrive tout de suite dans sa langue, sur une page qui s'affiche plus vite.

## D'abord, ce qui est faux, bloqué ou pas prouvé

0. **Mes lots 1 à 4 auraient bloqué la mise en ligne, application comprise : corrigé.** La mise en ligne passe tous les tests du site ensemble, avec les prix et les avis
   lus dans la base. Je les passais fichier par fichier et sans ces données. Dans les vraies conditions, ils échouaient dès le lot 1 (les mots des familles comptés comme
   des oublis de traduction). Rien n'a été cassé en ligne : rien n'était fusionné. Les cinq lots passent maintenant dans ces conditions, et aussi avec d'autres prix, sans
   avis, ou avec quarante avis. Au passage, ce contrôle a montré un défaut en ligne aujourd'hui : deux phrases de la page Tarifs restent en français dans les quatre
   autres langues. Le lot 1 les corrige.
1. **L'arrivée dans la bonne langue ne se prouve qu'une fois en ligne.** Vercel applique cette règle seulement sur `rewayahacademy.com`, donc pas sur un aperçu. Je
   l'ai vérifiée avec l'outil et le schéma officiels de Vercel, et dans un vrai navigateur, dans six langues, sur un serveur qui applique les mêmes règles. Après la
   fusion, trois commandes la prouvent (plus bas). Si elle ne jouait pas, une famille verrait la page des cinq langues, avec le français en premier.
2. **Je n'ai pas vu les nouveaux aperçus dans WhatsApp ni dans Facebook** : il faut que la page soit en ligne. Pour un lien déjà partagé, Facebook peut garder
   l'ancienne image jusqu'à 30 jours ([Meta, « How to Change the Metadata for an Existing Link »](https://developers.facebook.com/docs/sharing/webmasters/getting-started/change-link)).
3. **Google mettra des jours ou des semaines** à remplacer l'accueil anglais par le français. Personne ne peut le garantir ni donner de date.
4. **Les cinq images de partage sont nouvelles** : à regarder avant la fusion. Elles suivent le style du lot 2, donc elles attendent le même accord du directeur.
   L'ancienne image reste dans le site : y revenir, c'est changer un nom dans `build_site.py`.
5. **Le titre arabe arrive après la page** : l'accueil arabe se montre en 0,7 s, mais son titre prend sa vraie police à 1,6 s (2,3 s avant). C'est la police du
   Complexe du Roi Fahd, 81 Ko, et sa licence interdit de la modifier, donc de l'alléger. Le navigateur la garde ensuite un jour.
6. **Les vitesses sont mesurées sur ma machine**, avec un téléphone et un réseau simulés, pas sur un vrai téléphone ni sur le site en ligne.

## Ce qui bouge par rapport au site actuel

Aucune page ne change d'aspect, sauf la page introuvable et deux phrases de la page Tarifs. Aucun texte d'article ni de page juridique ne change.

| Où | Avant | Après | Pourquoi |
| :-- | :-- | :-- | :-- |
| `rewayahacademy.com` | Une page choisissait la langue par un script. Le robot de Google, réglé en anglais, était envoyé vers l'accueil anglais et l'a retenu, même en France | Le serveur envoie chacun tout de suite vers sa langue. Un robot, qui n'annonce aucune langue, reste sur la page des cinq langues. Une langue que le site ne parle pas : la suivante que la personne lit, sinon le français, comme avant | Audit, C1 |
| WhatsApp et Facebook, le nom du site | **Aucune image** : la page qu'ils lisent n'avait pas de balise de partage | L'image, le titre et la phrase de l'accueil | C'est le lien le plus envoyé |
| WhatsApp et Facebook, une page | La même image pour tous, en français, avec l'ancien rendu en trois dimensions | Une image par langue : le titre de l'accueil et une petite classe, avec les dessins du site. La même pour toutes les pages d'une langue, comme décidé le 06/11 | Audit, C2 |
| Page introuvable | En français pour tout le monde | Dans la langue de l'adresse (`/ar/…`, `/en/…`) | Une famille arabe tombait sur du français |
| Titres et phrases dans Google, six pages françaises | « À propos de Rewayah Academy », « Recrutement », « Contacter Rewayah Academy », « Conseils et articles »… | Voir le tableau suivant | Audit, C4 |
| Données lues par Google et Bing | L'académie et le site, sans date de création, ni TikTok ni X. Un article traduit se disait en français | La date de fondation, les quatre comptes officiels, la vraie langue de chaque article, et les deux cours avec leur âge, leur rythme et leur prix, lus dans la politique des tarifs. Jamais d'avis ni de note | Des faits justes pour les moteurs et les assistants. Google a [retiré la fiche « cours » en juin 2025](https://developers.google.com/search/blog/2025/06/simplifying-search-results) : je n'en promets aucune |
| Affichage d'une page | Le navigateur attendait toute la mise en forme du site (69 Ko en ligne aujourd'hui), dont une page n'emploie que le cinquième | Chaque page porte seulement la sienne. Avant de se montrer, l'accueil français attend environ 32 Ko, au lieu de 70 avec les lots 1 à 4 et de 83 en ligne aujourd'hui | Audit, D2 |
| Polices et images | Redemandées à chaque page | Gardées un jour par le navigateur | Les pages suivantes s'affichent tout de suite |
| Page suivante | Demandée au clic | Demandée quand la personne s'arrête sur le lien ou le touche (Chrome et Edge ; les autres font comme avant) | Le clic paraît instantané |
| Images dans Google | Google choisissait la taille | Google peut les montrer en grand | Mention `max-image-preview:large` |
| Anglais | Déclaré américain pour le partage | Déclaré britannique, comme les textes | Cohérence |
| Tarifs | « Ces tarifs s'appliquent à partir du 1er janvier 2027 », puis les mêmes prix « jusqu'à cette date » ; et les dates de paiement « à partir du 1er janvier », alors qu'elles valent déjà | Ces phrases ne paraissent que si quelque chose change pour les familles | La politique du 1er janvier 2027 change la paie des enseignants, pas les prix |
| Construction du site | 9,4 s | 2,5 s ; l'accélération n'a pas changé un octet des pages | Moins de minutes GitHub à chaque contrôle |

Les titres et les phrases que Google affiche :

| Page | Avant | Après |
| :-- | :-- | :-- |
| L'académie | À propos de Rewayah Academy | Rewayah Academy : qui nous sommes et ce que nous enseignons |
| Recrutement | Recrutement \| Rewayah Academy | Enseigner le Coran en ligne \| Rewayah Academy |
| Contact | Contacter Rewayah Academy | Contacter Rewayah Academy : WhatsApp et e-mail |
| Articles (la liste, cinq langues) | Conseils et articles \| Rewayah Academy | Apprendre le Coran : conseils et articles \| Rewayah Academy |
| Familles, en portugais | 68 signes, coupé par Google | 63 signes |
| La page des cinq langues | Rewayah Academy | Rewayah Academy \| أكاديمية الرواية |
| Phrases sous le titre | L'académie, Contact, Recrutement, Aide et Avis, vagues ou très courtes | Ce que la page contient vraiment |

## Mesures

Un navigateur de téléphone, sur un réseau 4G lent, processeur ralenti quatre fois ; valeur du milieu de trois passes. « Avant » est le site avec les lots 1 à 4.

| Page | Se montre, avant | Se montre, après | Note Lighthouse | Poids de la première visite |
| :-- | --: | --: | --: | --: |
| Accueil | 1,36 s | 0,59 s | 97, puis 98 | 212 Ko, puis 173 |
| Tarifs | 1,19 s | 0,57 s | 98, puis 99 | 169 Ko, puis 129 |
| Cours | 1,21 s | 0,61 s | 98, puis 99 | 170 Ko, puis 134 |
| Aide | 1,14 s | 0,49 s | 98, puis 100 | 165 Ko, puis 121 |
| Accueil arabe | 1,58 s | 0,68 s | 90, puis 94 | 344 Ko, puis 307 |
| Un article | 1,19 s | 0,52 s | 85, puis 89 | 402 Ko, puis 359 |

- Une visite de trois pages pèse autant qu'avant (219 Ko, contre 221). Ensuite, chaque page de plus pèse 15 à 20 Ko de plus qu'avant, mais elle se montre plus tôt.
- Référencement, accessibilité et bonnes pratiques : 100 sur 100 aux cinq pages essayées (accueils français et arabe, Cours, Tarifs en anglais, page des langues).
- L'article est lourd à cause de la police des versets (Complexe du Roi Fahd), que sa licence interdit aussi de modifier.

## Comment la mise en forme d'une page est choisie, et comment je l'ai prouvée

`feuille.py` lit chaque page et ses scripts, puis garde toute règle qui peut y jouer, maintenant ou après un geste. Dans le doute, la règle reste.

- **Aucune règle écartée ne vise quoi que ce soit** : essayé dans un navigateur sur 117 pages, au téléphone et sur ordinateur, à l'ouverture, en défilant, volets
  ouverts, puis après chacun des boutons et des choix. Pour vérifier l'essai lui-même, j'ai retiré exprès deux règles utiles : il les a signalées toutes les deux.
- **Chaque élément garde la même mise en forme** : 208 vues, en français et en arabe, comparées avec la feuille entière, 64 000 éléments. Les seules variations relevées (la rubrique marquée
  dans un sommaire, la marge d'un dessin hors de l'écran) apparaissent aussi quand on compare la feuille entière à elle-même.
- Douze tests nouveaux gardent les règles du tri, le poids de chaque page et les classes de chaque page. Huit autres gardent l'arrivée par langue, les images de partage, la
  page introuvable, les données et la durée de garde des polices. En tout, 258 tests du site réussis, tous ensemble, avec les vraies données de la base, sans elles, et avec deux jeux de
  réglages inventés.

## Après la fusion, pour le pilote

1. **L'arrivée par langue**, trois commandes ; la réponse attendue est `/fr/`, `/ar/`, puis `/langue` :

   ```
   curl -sI -H 'Accept-Language: fr-FR' https://rewayahacademy.com/ | grep -i location
   curl -sI -H 'Accept-Language: ar' https://rewayahacademy.com/ | grep -i location
   curl -sI https://rewayahacademy.com/ | grep -i location
   ```
2. **L'aperçu** : s'envoyer `rewayahacademy.com` puis `rewayahacademy.com/ar/` sur WhatsApp. Pour un lien déjà partagé sur Facebook, l'outil
   [Sharing Debugger](https://developers.facebook.com/tools/debug/) rafraîchit l'image tout de suite, avec un compte Facebook : à faire par le directeur ou le pilote.
3. **Search Console** (je n'y touche pas) : demander l'indexation de `https://rewayahacademy.com/langue` et de `https://rewayahacademy.com/fr/`, puis regarder quelle page
   sort pour « Rewayah Academy » en France.

Deux propositions, pour décision, rien n'est fait :

- **Bing** : déclarer le site dans Bing Webmaster Tools. Il reprend les réglages de la Search Console en quelques clics. Bing alimente aussi l'assistant de Microsoft.
- **IndexNow** : prévenir Bing à chaque mise en ligne. Il faut une ligne dans le fichier de mise en ligne (`.github/`, hors de ma zone).

## Origine des cinq images

**Refaites le 24/12, sans personnage** (fiche `12`) : le titre, et la vraie salle de classe de l'application sur un ordinateur. Ce qui suit décrit la première version.

Aucune photo, aucune image fabriquée par une machine. Le dessin vient des pièces du style Silhouette déjà employées par le site (`silhouettes.py`) : un enseignant et
quatre élèves dont Bab, chacun devant son Coran posé sur un pupitre. Le contrôle du style le relit (un seul Bab, le plus petit ; de l'air entre les personnes ; les
couleurs de la marque). Le logo est le fichier officiel. Les polices sont DM Sans et, pour l'arabe, la police du Complexe du Roi Fahd, telle quelle. En arabe, le
dessin se lit de droite à gauche. Le titre est celui de l'accueil : s'il change, un test demande de refaire les images (`python3 site-public/partage.py`).

## Captures

**Les images de partage, aujourd'hui et proposées**

![Les images de partage, aujourd'hui et proposées](captures/lot-5/1-partage.jpg)

**La page introuvable**

![La page introuvable](captures/lot-5/2-page-introuvable.jpg)
