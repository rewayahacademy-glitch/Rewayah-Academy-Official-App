# H19-E : passer d'un espace à l'autre, sans s'y perdre (18/12/2026)

Lot H19-E du pilote. Défauts graves des rapports H19 : enseignant S1-1, S1-2, S1-3 et STU-3 au téléphone ;
direction S1-1, S1-2 (les mêmes, côté collaborateur) ; famille S1-01 et S1-03 (ajoutés par le pilote le 18/12).
Branche `claude/h19e-espaces`. Compte rendu en cours d'écriture : la règle ci-dessous est posée en premier pour
l'agent H19-F, qui corrige les pages de la famille et de l'élève.

## 0. Faux, bloqué, non prouvé

En cours. Ce paragraphe est réécrit à la fin du lot.

## 1. LA RÈGLE (pour tous les rôles, et pour l'agent H19-F)

Un « espace » est un contexte de l'application : le bureau de la direction (`/admin`), l'espace enseignant
(`/enseignant`), comptable (`/comptable`), de contrôle (`/controleur`), l'espace de la famille (`/tuteur`) et
l'espace élève (`/eleve`) (`racinesDesContextes`, `lib/core/navigation/retour_ferme_feuille.dart`). Une page hors
de ces racines (le Compte, la salle, la recherche, la Bibliothèque) est une page commune.

1. **Le retour ne change jamais d'espace** (flèche, geste du bord, bouton du navigateur, Échap). Inchangé depuis H5.
   Nouveau : un retour refusé ne se tait plus. L'avis du haut dit où l'on est et porte « Revenir à … », le geste
   volontaire qui y mène.
2. **Ouvrir une page d'un autre espace est un geste volontaire** : lien, bouton, ligne de la cloche, alerte du
   téléphone touchée. Il ouvre la page en remplaçant (`go`, jamais `push`), sous la barre de cet espace.
   **L'application l'annonce elle-même**, une fois, dans le routeur : avis du haut « Vous êtes dans l'espace de la
   famille. » avec le bouton « Revenir à votre espace élève », qui ramène à la dernière page de l'espace quitté.
   Aucun écran n'a à l'écrire ; un écran qui empile (`push`) une page d'un autre espace crée une impasse.
3. **Un geste qui mène dans un autre espace le dit sur son libellé** quand il le peut : la cloche écrit
   « Ouvrir dans le bureau de la direction », « Ouvrir dans l'espace de la famille ». Toucher le reste de la ligne
   ouvre le détail sur place ; on ne quitte pas l'espace sans le bouton qui le dit.
4. **Une page commune reste dans l'espace d'où on l'a ouverte**, y compris après un rechargement de la page :
   l'espace ouvert est gardé dans l'onglet (stockage de l'onglet, jamais le serveur). Le Compte ouvert depuis
   l'espace élève par « Profil » reste sous la barre de l'élève (famille S1-01).
5. **Ce qui reste dans son espace ne change pas** : une notification de son propre espace s'ouvre comme avant
   (empilée sous la page, flèche et retour la retirent).

Pour H19-F (S1-02 recharge, S1-04 sortie de salle, S1-05, S1-06) : d'abord **rester dans l'espace** (l'origine
voyage en `?retour=` ou `?depuis=`, comme les autres entrées) ; si la page vit forcément dans l'autre espace,
l'ouvrir par `go` : l'annonce et « Revenir à … » viennent seules (règle 2).
