# Reprise du 11/12/2026 : ce que toute nouvelle session lit en premier

Le directeur, le 11/12/2026 : « quand je vais changer de session […] toutes ces specs, ces demandes, ces consignes
vont se perdre à jamais et je devrai recommencer encore et encore comme je le fais depuis septembre. »

Ce fichier existe pour que cela n'arrive plus. Une session qui reprend le travail le lit **avant toute autre chose**.
Elle reprend l'état décrit au §5 sans rien redemander au directeur de ce qui est écrit ici.

## 0. Ce qui est faux, bloqué ou non prouvé, d'abord

- Rien de ce qui est décrit ici n'est prouvé en production tant que le directeur ne l'a pas vu.
- Les maquettes du 03/12 n'ont **jamais** été appliquées à 100 %. Les lots L1 à L20 ont été codés sans comparer
  l'écran à sa maquette. La page Classes de l'enseignant en est l'exemple : c'était une liste refusée.
- La compétence « ponytail » citée par le directeur est introuvable : ni dans le dépôt, ni dans l'historique git,
  ni dans les compétences claude.ai. Elle est sans doute sur son ordinateur. La question lui est posée.
- La direction (administration) n'a pas de retour qui marche pour le directeur. On n'y touche pas pour l'instant.

## 1. Priorité du directeur (11/12/2026)

Livrer les rôles **enseignant** et **famille** finis et impeccables : les activités ont commencé. La direction attend.

## 2. Méthode obligatoire, en amont de tout code

Ordres du directeur du 11/12 : « interdit de tout recoder, tu corriges » ; « 99 % des choses sont déjà là » ;
« ma demande est en AMONT ».

1. **Partir de l'écran, pas du code.** Le texte visible mène à la clé i18n, puis au widget, puis au fichier. La
   correction se fait dans ce fichier.
2. **Chercher ce qui existe** : `tool/registre_composants.txt`, `docs/current/INVENTAIRE-NON-BRANCHE-2026-10-31.md`,
   `docs/current/REGISTRE-LOTS.md`.
3. **Inventaire écrit, puis arrêt.** Un tableau, une ligne par correction : ce qu'on voit ; ce qui existe déjà
   (`fichier:ligne`) ; la modification en une phrase et le nombre de lignes estimé ; ce qu'on ne touche pas ;
   « fichier neuf : non ». Le pilote valide **avant** la première ligne de code.
4. **Plafond.** Si une correction dépasse nettement son estimation ou exige un fichier neuf, l'agent s'arrête et
   rend compte.
5. **Critères d'acceptation exacts.** Ils sont numérotés et chacun devient un test (§4). Une ligne non faite est
   écrite « NON FAIT », jamais omise. Les briefs des petits modèles donnent le résultat attendu exact, pas
   seulement quoi corriger : sinon ils inventent.
6. **La maquette est le critère d'acceptation du layout.** L'application garde tous ses détails. Le pilote compare
   lui-même l'écran à sa maquette avant de le montrer au directeur.
7. **Captures avec les vraies polices** (`chargerPolicesDuDepot`). Une capture faite avec la police de test (Ahem)
   dessine des carrés noirs : publiée le 11/12, elle a fait croire à un écran cassé. Le pilote regarde chaque image
   avant de la montrer.
8. **Au directeur, des images, pas des pages de texte** : avant/après côte à côte, une ligne par image. Aucune PR
   qui touche un écran n'est fusionnée sans qu'il ait vu ses captures.
9. **Garde-fou en aval** (PR #897, fusionnée) : la règle `corriger-pas-recreer` de `tool/verifier_branchement.dart`
   refuse tout nouveau fichier `.dart` sous `lib/` qui n'a pas sa ligne justifiée dans
   `tool/nouveaux_fichiers_autorises.txt`. Les autres règles sont `retour-en-dur`, `detail-sans-pile`,
   `etat-appel-unique`, `composant-non-registre`, `ombre-barre` et `claire-hors-theme`.
10. **Économie** (le directeur a vu la moitié du quota partir en 24 h) : plus d'audits larges ; les modèles moins
    chers pour les agents ; le plus petit pour le mécanique ; quatre agents au plus.
11. **Compléter sans attendre le directeur.** Ses commentaires sont des pistes, pas la liste entière. Le pilote
    complète lui-même : inventaire exhaustif des interactions tiré du code (§4).

## 3. Décisions du directeur du 11/12/2026 (prévalent sur les textes plus anciens)

| Sujet | Décision |
| :-- | :-- |
| Salle, un seul corps | Le support (mushaf) va bord à bord. Seule la ligne « Visite de contrôle possible » reste toujours visible (16 px au plus). L'île, la barre et la capsule flottent par-dessus et s'effacent **ensemble** au bout de 2 s ou au toucher de la page. L'île dépliée et la barre dépliée ne sont jamais ouvertes ensemble. Les enfants lisent surtout sur tablette : elle est traitée en portrait et en paysage. |
| Pilule « La classe voit la page N \| Cacher » | Supprimée d'entre la page et la barre. « Page N » passe dans l'île ; « Cacher » va dans le menu « Plus ». |
| Couleurs des boutons de la salle | **Pas de violet ni de rouge selon l'état** (le violet « ouvert » a été refusé : « choix ridicule »). Même fond pour tous les boutons, celui de la barre, adapté au thème. Actif = un signe animé sur le bouton (réutiliser un indicateur existant). Fermé = icône barrée. « Quitter » inchangé. |
| Étagère de la salle | La vignette se touche (pas de bouton « Ouvrir »). Un seul bouton « Partager ». Pas de filtres. La recherche est sur la ligne du titre. Le support en cours est en tête, une seule fois. Le Coran n'apparaît pas deux fois. |
| Barre de navigation | **On garde l'existante** (indicateur liquide, événements). La forme de barre des maquettes n'est **pas** appliquée. Le cercle Compte avec la photo reste. |
| Cercle Compte | Un engrenage en pastille en permanence, pour dire qu'il abrite le compte et les réglages. Quand un événement arrive (rejoindre, notification), son icône prend la pastille, sans alternance. L'icône passe au premier plan, entière, jamais coupée par le bord. Toucher l'icône de notification ouvre les notifications, comme « rejoindre la classe » ouvre la classe. |
| Barre de la famille | Pas d'ombre (« primitive, années 1990 »). Une teinte légèrement différente de la page. Deux variantes en image, le directeur choisit. |
| Onglets de la famille | Proposé et accepté (« Ok ») : Accueil · Messages · Suivi · Compte, avec Foyer rangé dans Compte. Montrer en image avant de coder. |
| Onglets de l'enseignant | Journée · Classes · Messages · Compte gardés. La cloche ne mène pas aux messages : « Messages » reste. Rendre la différence cloche / Messages évidente. |
| Page Classes de l'enseignant | La liste est **refusée**. La maquette `REFONTE-ESPACES/enseignant/maquettes/classes.html` s'applique : catalogue de cartes, bascule grille / liste, bandeau teinté pastel, mot « Classe » devant le nom, visages des élèves, étape. La couleur d'une classe est calculée (`teintePersonne` / `teintesIdentite`) : ce n'est pas un lot. |
| Retour et navigation | Les six lois de `PARCOURS-ENSEIGNANT/CONTRAT-NAVIGATION.md` s'appliquent à la famille et à l'enseignant. F-07 « jamais pop » est caduc. |
| Écran d'absence de l'enseignant | Correct avec les vraies polices. Seules les captures étaient fausses. |
| Fiche enfant | Le directeur trouve que les onglets de la barre ne reflètent plus les usages (voir la ligne « Onglets de la famille »). |

## 4. Critères d'acceptation : à tenir lot après lot

- **NAV-01 à NAV-19** (navigation famille et enseignant) et **SAL-01 à SAL-16** (salle) : envoyés aux agents le
  11/12. Recopiés dans le corps des PR concernées, chacun avec « passe » ou « NON FAIT ».
- **Inventaire exhaustif des interactions** : `docs/current/CONTRAT-INTERACTIONS-2026-12-11.md` (PR en cours). Il
  devient la liste de tests des rôles famille et enseignant.
- **Maquettes à côté de l'application** :
  - en images : https://claude.ai/artifact/3m1F5pVNKDeosu2zjiCKb1 ;
  - les 187 points des maquettes : `docs/current/REFONTE-ESPACES/LOTS-MAQUETTES-SUITE-2026-12-04.md`.

## 5. État au 11/12/2026, 23 h (heure de Paris)

| Lot | État |
| :-- | :-- |
| GARDE-FOUS-COHERENCE | #897 fusionnée |
| NAV-FAMILLE-ENSEIGNANT | Inventaire validé. Branche `claude/navigation-famille-enseignant`, en cours |
| SALLE-UN-SEUL-CORPS (intègre #896, la pancarte de Praxis) | Inventaire validé. Branche `claude/salle-un-seul-corps`, en cours ; contre-ordre sur les couleurs envoyé |
| COHERENCE-VISUELLE (pastille, ombre, couleurs des profils, captures d'absence, cercle Compte) | Inventaire validé. Branche `claude/coherence-visuelle`, en cours |
| CLASSES-ENSEIGNANT | #898, en reprise : carte « à la une » à aligner, teintes pastel, bascule compacte, étape partout, colonne « Commun » en capture, 4 tests CI, clé partagée `enseignant.classes.titreClasse` cassée en arabe |
| CONTRAT-INTERACTIONS | Branche `claude/contrat-interactions`, en cours |
| Pancarte de Praxis #896 | Ne pas fusionner seule : elle passe par SALLE-UN-SEUL-CORPS |

Ensuite, dans l'ordre :
1. Les écarts maquette / application de chaque écran de l'enseignant puis de la famille, par la méthode du §2.
2. Les onglets de la famille (image d'abord).
3. Les lots serveur :
   - âge et genre de la classe ;
   - « Séance x sur y » ;
   - empêcher la réouverture du micro pendant la pause.
