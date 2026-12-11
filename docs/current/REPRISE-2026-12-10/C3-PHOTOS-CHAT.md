# R-20 (C3) : photos du chat, état au 11/12/2026

## 1. Ce que contient `main` (comparé fichier par fichier à la branche `claude/jolly-turing-urmofs-c3-photos`, PR #814)

Tout le code C3 de la branche est déjà dans `main` : secours d'affichage par octets, sondes, trace d'envoi,
fonctions `message-images-lecture` et `message-image-depot`, migration `20261210212000_c3_photos_octets_debit.sql`,
scénario SQL, tests Dart et Deno. Comparaison : tous ces fichiers sont identiques ; les seuls écarts sont dus à
l'avance de `main` (`main.dart`, `app_delais.dart`, `app_mouvement.dart`) et à la numérotation de
`RETOURS-TERRAIN-INSCRIPTIONS.md`. **Rien à reprendre de la PR #814** : la reprendre réintroduirait 111 fichiers
anciens et effacerait du travail plus récent. Elle peut être fermée.

Seule correction de ce lot : la ligne C3 de `RETOURS-TERRAIN-INSCRIPTIONS.md` portait le numéro R48, déjà pris par
la ligne L1-SESSION ; elle devient **R51** (renvoi corrigé dans `IMAGES-MESSAGERIE.md`).

## 2. La cause, ce qui est démontré

Source : journaux de production de `message-images-lecture` (lecture seule, 10/12 08:00 UTC au 11/12 08:00 UTC),
journal `images-secours sonde`, 13 lignes.

| Fait | Mesure |
| :--- | :--- |
| Le secours est déployé et appelé | 13 sondes dans les 24 h |
| Le **navigateur** ne lit pas l'adresse signée | 13 sur 13 : `diag = erreur:ClientException` (aucun `http:<statut>`) |
| Le **serveur**, qui rejoue la même signature avec l'origine `https://app.rewayahacademy.com` | 9 lignes avec sonde serveur : statut **206**, `code_r2` vide, `cors = https://app.rewayahacademy.com`, `type = image/jpeg` ; 0 ligne avec `cors` vide |

Conclusions démontrées :
1. La signature, le seau, la clé, la durée et l'objet sont bons : R2 rend l'image (206) à la même adresse.
2. R2 renvoie bien `Access-Control-Allow-Origin` pour l'origine de l'application, au moins sur une requête avec `Range`.
3. Le navigateur n'obtient aucun statut HTTP : l'échec se produit avant toute réponse lisible (refus CORS, réseau,
   ou domaine R2 injoignable depuis l'appareil). Ce n'est donc ni l'URL expirée (R2 aurait rendu un 403 lisible
   par le serveur), ni la fonction Edge, ni la lecture côté Flutter après réception.

Pas démontré (le dépôt ne le permet pas) : lequel de « CORS sur un GET simple sans `Range` » et « domaine R2
injoignable ou filtré depuis l'appareil » est la cause exacte. Aucun accès au vrai R2 ni à un navigateur
d'utilisateur depuis cette session. L'écart entre les deux sondes est que le serveur envoie `Range` et le navigateur non ;
une règle CORS qui n'ajoute l'en-tête que dans certains cas est une piste, non prouvée.

## 3. Pourquoi le secours doit suffire

Puisque le navigateur échoue et que le serveur lit R2 (206), le secours (octets lus par le serveur, `octets: true`)
est le bon contournement et il est actif en production. Ce qui reste à vérifier **par le directeur** : qu'une photo
s'affiche réellement dans le chat (non prouvé ici), et le réglage CORS du seau `R2_MESSAGING` dans Cloudflare
(AllowedOrigins `https://app.rewayahacademy.com`, AllowedMethods `GET`, `HEAD`, AllowedHeaders `*`).

## 4. Ce qui n'a pas changé

Aucun changement de `lib/`, d'Edge Function ni de migration : aucun DELETE, DROP ou TRUNCATE, aucune installation.
Pas de captures (aucun changement visible).
