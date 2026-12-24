# Les livres de classe dans l'application

État au 24/12/2026. **Codé et contrôlé, pas en ligne** : branche `claude/supports-bibliotheque`, une PR en brouillon, qui passe après celle du Moushaf et des signets (#1093). Personne ne l'a encore essayé sur un vrai téléphone.

Directeur, 23/12/2026 : « que l'enseignant puisse les partager en classe comme le Moussaf actuel » ; « normalement on clique sur une couverture et c'est ouvert ».

## Ce que chacun voit

| Qui | Ce qu'il voit |
|---|---|
| L'enseignant | Les cinq livres dans la Bibliothèque, après le Coran. Un toucher sur la couverture : le livre s'ouvre, à la dernière page lue. En salle, un toucher sur l'étagère : la classe voit la page. À côté de « Aller à » : « Taille des mots » (ou « Taille et dessins »), et « À dire », la feuille de l'enseignant |
| L'élève, sa famille | Les mêmes livres, dans « Apprendre » ou la Bibliothèque, quand la direction les a ouverts. En salle, la page de l'enseignant, à la même taille. Jamais la feuille « À dire » |
| La direction | Les cinq livres, même fermés. Sur la fiche de chacun : « Ouvrir le livre », et l'interrupteur « Ouvert aux élèves et aux enseignants ». Un livre retenu ne se voit de personne d'autre |

- **Trois tailles** : 6 à 13 ans, 14 à 17 ans, adultes. En salle, une classe d'adultes s'ouvre en « Adultes », les autres en « 6 à 13 ans » : la classe ne dit pas si ses élèves ont 14 ans. L'enseignant change la taille d'un toucher, une fois pour toutes dans cette classe ; on reste au même verset, à la même leçon.
- **Les dessins** des ablutions et de la prière : une fille ou une femme dans une classe de filles ou de femmes, un garçon ou un homme sinon ; ils se changent au même endroit.
- **« Apprendre à lire » est un seul livre**, ses pages comptées du début à la fin. La partie « Lire avec les voyelles » est fermée : ses pages comptent dans la numérotation, mais aucun fichier n'existe, et la table le dit.
- **Sans réseau**, un livre déjà ouvert sur l'appareil se relit.
- L'anglais des livres dessinés est fermé tant qu'il n'est pas relu.

## Rien en double

| Ce qui existait | Ce qu'on en fait |
|---|---|
| La table des documents et ses droits (`library_resource`) | Un livre est une ligne de plus. Le serveur dit qui le voit, comme pour tout document |
| Le moteur des livres (`lib/core/livres/`), celui du Coran | Il va chercher les pages (`web/livres/classe-*.json`), les vérifie par leur empreinte, les garde sur l'appareil |
| Le partage de la salle (`SupportDeSalle`) | Un livre est un support de plus : même message, même pointeur, même écriture, même place retenue par classe |
| Les couvertures du directeur (`couvertures_livres.dart`) | Prises telles quelles : les cinq identifiants sont les mêmes |
| La feuille « Aller à » et l'étagère | Les mêmes, avec la table de chaque livre |

**Une page n'est jamais recomposée par l'application** : elle est peinte, mot par mot, aux places calculées et contrôlées avant (`peintre_page_livre.dart`). La même page, donc, sur un téléphone et sur un ordinateur, et « ligne 5 » est la même pour tous.

Le code neuf : `lib/core/livres_classe/`, `lib/features/livres_classe/`. Les essais : `test/core/livres_classe/`, `test/features/livres_classe/`, `supabase/tests/scenarios_livres_classe.sql`. Les captures : `docs/current/captures/E2E/LIVRES-DE-CLASSE/`.

## Refaire les pages

Le texte, la mise en page et leurs contrôles sont sur la branche `claude/supports-vivants` (`outils/supports-classe/LISEZ-MOI.md`), qui n'est jamais fusionnée. Deux programmes écrivent dans l'application :

- `livres-application.js` : `web/livres/classe-*.json` et `lib/core/livres_classe/catalogue_classe.g.dart` ;
- `a-dire.py` : `web/livres/a-dire-*.json` et `lib/core/livres_classe/feuille_enseignant_donnees.g.dart`.

**Ces fichiers ne se corrigent jamais à la main.** Leurs deux noms en `.g.dart` n'ont pas de fichier source du même nom, exprès : sinon le générateur de code de l'application les efface.

## La base : deux migrations, dans cet ordre

1. `20261226280000_livres_de_classe.sql` : cinq documents de plus, **fermés**. À installer après la mise en ligne de l'application : avant, la direction verrait cinq fiches sans page à ouvrir.
2. `20261226280100_livres_de_classe_ouverts.sql` : elle les ouvre d'un coup aux inscrits. À installer une fois les livres regardés. La direction peut aussi les ouvrir un par un, sans elle.

Aucune fonction, aucune politique, aucun droit existant ne change. 0 DELETE, 0 DROP, 0 TRUNCATE. Rejouables.

## Ce qui bouge par rapport à l'application actuelle

| Écran | Avant, puis après | La phrase qui le demande |
|---|---|---|
| Bibliothèque, « Apprendre », étagère de la salle | Le Coran et les documents déposés ; puis cinq livres de plus | « que l'enseignant puisse les partager en classe comme le Moussaf actuel » (23/12) |
| Toucher la couverture d'un livre | Sans objet ; il s'ouvre, sans page intermédiaire | « on clique sur une couverture et c'est ouvert » (23/12) |
| Panneau du document ouvert, en salle | « Aller à », « Cacher la page », « Ranger » ; pour un livre, s'ajoutent la taille des mots et « À dire » | « des caractères adaptés aux différents âges » (23/12) ; la feuille de l'enseignant (pilote, 23/12, 22 h 21) |
| Étagère de la salle, sous une couverture dessinée (le Coran compris) | Le nom se lisait sur la couverture seulement, en petit ; il s'écrit aussi dessous, à la taille des textes | Aucune : choix de l'agent, sur un téléphone le nom de la couverture ne se lit pas. Une ligne à retirer si le directeur n'en veut pas |
| Fiche d'un livre, côté direction | « Ouvrir » un fichier ; « Ouvrir le livre », et l'interrupteur | « chaque livre s'ouvre ou se retient à part » (pilote, 23/12) |

**Ne bougent pas** : le lecteur du Coran, la barre de navigation, les boutons de la salle, les autres documents.

## Ce qui n'est pas fait, ou pas prouvé

- Rien n'a été vu sur un vrai téléphone ni en production.
- **Sur le téléphone de l'élève, la petite caméra de l'enseignant couvre le premier mot de la dernière ligne**, comme sur le Coran aujourd'hui. L'élève peut la déplacer. Une place libre reste au-dessus de la page : la poser en haut dégagerait le bas. Rien n'a bougé : c'est une décision du directeur.
- Les titres des cartes viennent de la base, en français dans toutes les langues ; les couvertures, elles, s'écrivent dans la langue de la personne.
- Une page en ligne se lit par qui connaît son adresse exacte, même si le livre est retenu dans l'application : les fichiers sont sur le site, comme ceux du Coran. C'est pour cela que « Lire avec les voyelles » n'a aucun fichier.
- Un livre demande un accès payé, comme tout document des cours ; seul le Coran complet reste ouvert sans paiement (règle du 04/11/2026). Juz 'Amma est du Coran : faut-il la même exception ? Rien n'a été changé.
- `scenarios_livres_classe.sql` n'est pas dans la liste de l'intégration continue (`.github/` est fermé aux agents).

## Ensuite, dans la base (un lot à part)

Pour que l'élève révise à l'endroit exact où sa classe s'est arrêtée, il manque trois choses :

1. **Le point de fin de séance retient l'arrêt exact** : le document, sa page et sa ligne ; pour le Coran, la sourate et le verset. Aujourd'hui, il ne connaît que les pages 1 à 604 du Mushaf.
2. **L'envoi et la lecture les portent** : `point_seance_envoyer`, l'état du point, et ce que lisent l'élève et sa famille.
3. **L'élève lit où sa classe s'est arrêtée**, sans jamais écrire. C'est cette lecture qui ouvrira « Réviser » et « Rattraper ce cours ».

La page à ouvrir à chaque séance (quatre étapes, quatre tranches d'âge, 312 séances) est déjà prête : `outils/supports-classe/livres/plages.json`, sur l'autre branche.
