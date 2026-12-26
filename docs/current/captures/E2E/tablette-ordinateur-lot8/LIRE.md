# Tablette et ordinateur, lot 8 : « lu », c'est quand on l'a vu (26/12/2026)

> **EN COURS, NON FINI (26/12/2026)**, arrêté sur ordre du pilote. Ce qui reste est en tête de
> `docs/current/UX_REVIEW_TABLETTE-ORDINATEUR-8.md`. Les images datent d'avant les deux dernières corrections de la liste.

Ordre du pilote (25/12/2026) : un message compte comme lu quand il a été à l'écran, pas quand la conversation était ouverte. Le défaut
a été trouvé en vérifiant le lot 6. Il vaut pour tous les appareils.

## D'abord : ce qui est faux aujourd'hui, et ce qui n'est pas prouvé

- **Aujourd'hui, en ligne, un message compte comme « lu » sans avoir été vu.** On relit le haut d'une conversation, l'autre personne
  écrit : son message arrive plus bas que l'écran, et il est lu aussitôt.
- **Le plus grave : son alerte se ferme.** La cloche ne le rappelle plus, la liste des conversations ne compte rien. Si l'on quitte la
  conversation sans redescendre, plus rien dans l'application ne rappelle ce message. Et la personne qui l'a écrit lit « Lu » dessous.
- **Rien n'est prouvé en production, et personne n'a encore essayé ce lot sur un vrai appareil.** L'application a été ouverte dans un
  vrai navigateur (Chromium, la base de Chrome), avec des messages inventés et un faux serveur. La base n'a pas changé : c'est elle qui
  ferme l'alerte, et seulement quand l'application lui dit « lu ».

## Ce qui bouge par rapport à l'application actuelle

Aucun mot, aucune place, aucune couleur ne change. Seul change le moment où un message devient « lu ».

| N° | Où | Avant → après | Phrase du directeur |
| :-- | :-- | :-- | :-- |
| 1 | Une conversation ouverte, partout où l'on en ouvre une, quand on lit plus haut et qu'un message arrive | Lu aussitôt. → Il reste non lu tant qu'il n'a pas été à l'écran : la liste le compte, la cloche le rappelle. On descend jusqu'à lui : il est lu | Aucune : défaut trouvé en vérifiant le lot 6, corrigé sur l'ordre du pilote |
| 2 | La même conversation, sous une autre page ou dans un onglet caché | Une conversation ouverte dans un onglet caché, ou sous une autre page, pouvait compter comme lue. → Elle l'est au retour | Aucune, même raison |

**Quand on est en bas de la conversation, rien ne change :** le message qui arrive se voit, il est lu tout de suite.

## Ce qui reste imparfait

- **On ouvre une conversation qui a trente messages non lus : elle s'ouvre sur les derniers, et les trente comptent comme lus**, même
  ceux du dessus, comme aujourd'hui. Le serveur ne retient qu'une heure, « lu jusqu'à maintenant », pas chaque message.
- Un message qui arrive à la seconde même où l'application dit « lu » peut encore compter comme lu. Régler ces deux cas demande de
  changer la base : seulement si c'est nécessaire.
- Une fenêtre visible à côté d'une autre compte comme vue, même si la personne regarde l'autre.
- **L'alerte déjà affichée sur l'écran d'un téléphone n'est pas retirée** quand on lit le message : aujourd'hui, rien ne la retire, et ce
  lot n'y change rien.
- Tant que le premier message n'a pas été vu, les suivants ne font plus sonner le téléphone un par un : une seule alerte par
  conversation, comme prévu le 22/12. Lu dans le code, pas vérifié sur un vrai téléphone.

## À essayer, une fois le lot en ligne

1. Deux personnes, deux téléphones. La première ouvre une longue conversation et remonte un peu. La seconde écrit. La première quitte
   la conversation **sans redescendre** : la liste compte un message non lu, et la cloche garde son alerte.
2. Elle rouvre la conversation, ou redescend jusqu'au message : le nombre s'en va, l'alerte de la cloche aussi, et la seconde lit « Lu ».

## Les images

`avant/` montre l'application avec les demandes précédentes (#1161 et le lot 6), qui attendent encore ; `apres/`, la même avec ce lot.
Dans les deux, on lisait plus haut, et deux messages viennent d'arriver.

**À regarder d'abord : `lu-avant-apres.png`.** Un téléphone et une tablette, sans le lot puis avec lui.

| Images | Ce qu'on y voit |
| :-- | :-- |
| `famille-390-liste-apres-etre-partie`, `famille-390-liste-arabe`, `famille-390-liste-accessibilite`, `enseignant-768-liste-apres-etre-parti` | On est sorti de la conversation sans redescendre. Avant, la liste ne compte rien ; après, elle compte les deux messages |
| `enseignant-1024-on-lit-plus-haut`, `direction-1440-on-lit-plus-haut` | On lit encore plus haut : la liste, à côté, les compte. Ce qu'on lit n'a pas bougé |

## Pour les agents

- **Le moment** (`lib/core/widgets/fil_discussion.dart`, `onVu`) : la fin du dernier message a été à l'écran, ou la conversation, déjà
  en bas, descend vers lui ; la page de la conversation au-dessus, l'application vue (`portVisibiliteProvider`). Dit une fois à
  l'ouverture, puis une fois par arrivée ; ce que l'on écrit soi-même ne compte pas.
- **Les pages** : `messages_page.dart` (Messages, quatre rôles), `fil_en_place.dart` (conversation ouverte sur place : candidat,
  dossier d'un candidat) et `fil_profil_paiement_page.dart` (comptable) ne marquent plus rien d'elles-mêmes ; elles attendent `onVu`.
  Un message vu pendant qu'une lecture part encore est lu à son tour. Dans Messages, la liste relue attend que la conversation ouverte
  se soit affichée, deux secondes au plus : un message vu n'y passe pas pour non lu, le temps d'une image.
- **La base** : inchangée. `com_marquer_lu` écrit l'heure de l'appel, et le déclencheur `com_lectures_z_clore_candidat` ferme la ligne
  « message reçu » de la cloche ; son scénario est `supabase/tests/scenarios_messagerie_push.sql`, pas rejoué ici. Tant que cette ligne
  est ouverte, `private.push1_ajouter` n'en crée pas d'autre pour la même conversation, donc pas d'autre alerte de téléphone.
- Les essais : `test/features/com_messages/lu_quand_vu_test.dart`. La revue : `docs/current/UX_REVIEW_TABLETTE-ORDINATEUR-8.md`.
