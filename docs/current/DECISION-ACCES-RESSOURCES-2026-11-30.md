# Accès aux ressources gardées sur l'appareil : comptes suspendus, impayés, ressources payantes

Décision d'architecture du pilote, sur délégation du directeur du 30/11/2026 : « à toi de voir comment on fait pour ne
pas que les comptes suspendus aient un accès illimité aux ressources. après il va y avoir des ressources payants […] si
on ne les paye pas on doit pas y accéder. mais c'est de l'architecture que tu peux étudier pas moi. »

## 1. Ce que fait déjà le serveur (relu en production le 30/11/2026)

- **Ouvrir un document de la Bibliothèque** passe par `autoriser_lecture_version`, à chaque ouverture. Elle refuse :
  - un compte suspendu, supprimé ou dont l'accès est échu (`app_account_valid` : statut `active` ou
    `provisional_active`, `access_until` non dépassé) ;
  - un élève ou un tuteur sans accès payé (`private.acces_paye_appelant`) ;
  - un document hors de sa tranche d'âge, retiré, archivé, sans droits approuvés, ou réservé à une classe dont la
    personne n'est plus membre.
  Elle rend ensuite une adresse signée valable **60 s** (fonction Edge `bibliotheque-lecture`).
- **Catalogue et vignettes** : compte valide exigé, pas d'accès payé exigé. Le catalogue est donc une vitrine pour un
  compte actif non payé. Un compte suspendu ne voit même pas le catalogue.
- **Jeton vidéo de la salle** : compte valide exigé, sur le profil pour lequel le jeton est demandé, et accès payé.
- Le statut est relu **en base à chaque appel**, jamais dans le jeton de session : une suspension prend effet à
  l'appel suivant, sans attendre l'expiration de la session.

Donc, aujourd'hui, un compte suspendu ou impayé **ne peut pas ouvrir un nouveau document**. Ce qui reste ouvert :

1. Un PDF déjà ouvert dans un onglet peut être enregistré par la personne. C'est vrai de toute application : ce qui
   s'affiche à l'écran peut être copié. On peut rendre la copie peu pratique et traçable, jamais impossible.
2. Les copies gardées par l'application. Aujourd'hui, sur le web, elles ne durent que le temps de la page ouverte
   (`CacheMediaFichiers` garde en mémoire). Le jour où la Bibliothèque est gardée sur l'appareil pour le hors ligne
   (gain 3 de `LIVRES-MOTEUR.md`), une copie gardée sans règle deviendrait un accès illimité. D'où la règle ci-dessous,
   **obligatoire avant ce lot**.

## 2. Trois classes de ressources

| Classe | Exemples | Gardée sur l'appareil ? | Contrôle |
| :--- | :--- | :--- | :--- |
| **A. Libre et permanente** | Texte du Coran, mise en page de Médine, polices | Oui, sans limite de durée | Aucun : texte public, sans droit à protéger (LIVRES-1, LIVRES-2) |
| **B. Comprise dans l'inscription** | Documents actuels de la Bibliothèque | Oui, **sous bail** | Le serveur accorde et renouvelle un bail ; sans bail valide, la copie ne s'ouvre plus et elle est effacée |
| **C. Payante à l'unité** (à venir) | Livre, cours ou pack vendu à part | **Non, jamais en clair** | Achat vérifié par le serveur à chaque ouverture, adresse signée de 60 s, filigrane au matricule du lecteur |

## 3. Le bail (classe B)

- **Accordé par le serveur** au téléchargement : `{version du document, compte, expire_le}`. Durée : **7 jours**.
  C'est aussi la durée maximale de lecture hors ligne.
- **Renouvelé en silence** quand l'appareil est en ligne, **au plus une fois par jour et par appareil**, pour tous les
  documents gardés en un seul appel. La future RPC `bibliotheque_baux(uuid[])` rend, pour chaque document : permis ou
  non, nouvelle échéance, version courante. Elle reprend la porte de `autoriser_lecture_version`, sans en dupliquer la
  logique : la même fonction privée sert aux deux. Coût : un appel par jour et par lecteur qui garde des documents,
  jamais un appel par page.
- **Refus du serveur** (compte suspendu ou supprimé, accès échu, impayé, droit retiré, sortie de la classe, document
  retiré ou archivé) : la copie est **effacée de l'appareil tout de suite**. **Nouvelle version** : l'ancienne copie
  est remplacée au téléchargement suivant.
- **Hors ligne au-delà de l'échéance** : la copie ne s'ouvre plus (« Connectez-vous pour continuer à lire ce
  document »), puis elle est effacée au retour du réseau si le serveur refuse.
- **Par compte** : chaque copie porte le compte qui l'a obtenue. Un autre compte sur le même appareil ne l'ouvre
  qu'avec son propre bail, accordé par le serveur. Le changement de compte reste libre, et un compte n'hérite jamais
  des documents d'un autre.
- **Déconnexion volontaire** : les copies de classe B de ce compte sont effacées. Un appareil partagé dans une famille
  ne garde rien après la sortie.

**Limite, dite telle qu'elle est.** Sur le web, le bail est vérifié par l'application. Une personne technique peut
toujours extraire un fichier déjà téléchargé. Le bail empêche l'accès illimité **dans l'usage normal** : un compte
suspendu ou impayé perd ses documents au plus tard 7 jours après, et tout de suite s'il se connecte. C'est pour cette
raison que la classe C n'est jamais gardée en clair.

## 4. Les ressources payantes (classe C)

- **Droit d'accès porté par le serveur** : une table d'achats (ou de droits) par compte et par ressource, lue par la
  même porte que la Bibliothèque. Pas d'achat valide, pas d'adresse signée.
- **Lecture en ligne seulement** au départ. Pas de bouton de téléchargement, adresse signée de 60 s comme aujourd'hui.
- **Filigrane au matricule** du lecteur (`RA-26-4817`), dans la page affichée : une copie qui circule désigne son
  auteur. Jamais le nom ni le courriel.
- **Lecture hors ligne d'un contenu payant** : seulement si un besoin réel apparaît, par un lot dédié (copie chiffrée,
  clé délivrée par le serveur pour la durée du bail). On ne la promet pas d'avance.
- **Remboursement ou annulation** d'un achat : le droit tombe, et l'ouverture suivante est refusée. Cela suit les règles
  d'argent encore à harmoniser (`A-HARMONISER-REGLES-ARGENT-ET-ARRET.md`) : aucun code de remboursement sans cette
  décision.

## 5. Ordre des lots

1. **LIVRES-2** (en cours) : classe A seulement.
2. **LIVRES-3**, la Bibliothèque gardée sur l'appareil sous bail (classe B). Il comprend la RPC `bibliotheque_baux`,
   le dépôt du moteur des livres par compte, l'effacement à la déconnexion et au refus, l'état « bail échu », et les
   tests de suspension, d'impayé et de changement de compte. Il démarre après LIVRES-2 (même zone,
   `lib/core/livres/`).
3. **Ressources payantes (classe C)** : quand le directeur décidera de vendre une première ressource, avec son prix
   écrit dans `DECISION-TARIFS`.
