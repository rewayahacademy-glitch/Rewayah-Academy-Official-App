# L'application Android installée se met à jour seule

Directeur, 25/12/2026 : « fais en sorte que l'app ait les mises à jour sans toujours devoir générer un nouveau fichier et
l'installer manuellement à chaque fois », puis « oui, prépare l'application Android avec Shorebird ».

**État : écrit, jamais lancé.** Rien n'est prouvé tant que le directeur n'a pas installé un fichier puis vu arriver une mise à
jour sur son téléphone.

## Ce que fait Shorebird

Un service qui envoie le nouveau code d'une application Flutter aux téléphones où elle est déjà installée. À l'ouverture,
l'application cherche une nouvelle version, la télécharge pendant qu'on s'en sert, et l'applique à l'ouverture suivante.
Gratuit jusqu'à 5 000 mises à jour installées par mois, tous téléphones confondus ; au-delà, elles s'arrêtent jusqu'au mois
suivant, sauf abonnement (20 $ par mois, décision du directeur). Un envoi par soir au plus : environ 160 téléphones.

**Ce qui demande encore un fichier** : une image, un son, une police, une nouvelle fonction du téléphone, une nouvelle version
de Flutter. Le travail du soir échoue alors en le disant ; il n'envoie jamais une version incomplète.
**Après un nouveau fichier, seuls les téléphones qui l'ont installé reçoivent les mises à jour suivantes** ; les autres restent sur
leur dernière version.

## Ce que le directeur fait, une fois

1. **Compte Shorebird** : [console.shorebird.dev](https://console.shorebird.dev), offre gratuite. Réglages de l'organisation,
   « Service accounts », en créer un nommé « GitHub » avec le rôle « App Manager », puis « Create key ». Durée : la plus longue
   proposée (un an par défaut), et noter la date de fin : passé ce jour, les mises à jour s'arrêtent. La clé ne se montre
   qu'une fois.
2. **Signature**, sur l'ordinateur, une fois ce lot dans `main` : ouvrir PowerShell et coller cette ligne.

   ```
   irm https://raw.githubusercontent.com/rewayahacademy-glitch/Rewayah-Academy-Official-App/main/tool/android/creer_signature.ps1 -OutFile $env:TEMP\signature.ps1; powershell -ExecutionPolicy Bypass -File $env:TEMP\signature.ps1
   ```

   Un dossier `Rewayah-signature-Android` s'ouvre. Le copier sur une clé USB. **Perdue, elle oblige tout le monde à
   désinstaller puis réinstaller. Jamais envoyée à un agent.**
3. **Trois secrets** dans GitHub (Settings, Secrets and variables, Actions) :
   - `SHOREBIRD_TOKEN` : la clé de l'étape 1 ;
   - `ANDROID_SIGNATURE_BASE64` et `ANDROID_SIGNATURE_MOT_DE_PASSE` : le contenu des deux fichiers du même nom.
4. **Le fichier de lancement** : le contenu de [`android.yml`](android.yml), posé dans le dossier des travaux GitHub sous le nom
   `android.yml`. Ce dossier est réservé au directeur (`DECISION-AUTONOMIE-2026-10-29.md`) : le pilote donne un lien déjà rempli.
5. **Le premier fichier** : GitHub, Actions, « Application Android », « Run workflow », « Nouveau fichier a installer ». Le lien
   de téléchargement est dans le résumé. Désinstaller d'abord l'ancienne application : sa signature était provisoire. Android demande
   d'autoriser le navigateur à installer une application : accepter.

Ensuite, plus rien à faire : l'envoi part chaque soir vers 21 h 41 UTC s'il y a du nouveau. Le même bouton, « Mise a jour
silencieuse », l'envoie tout de suite.

## Pour les agents

- Tout le travail est dans `tool/android/publier.sh`. Le lancer depuis un poste ou une session est interdit : il vise la base
  de production.
- L'identité Shorebird et le dernier envoi sont gardés avec le fichier publié (Releases, étiquette `android-…`). Supprimer
  cette publication couperait les mises à jour.
- Un essai raté après l'envoi à Shorebird se reprend par un nouveau « Run workflow », jamais par « Re-run » : le numéro resterait
  le même et Shorebird le refuse.
- L'application installée reste la version magasin (`MAGASIN=true`) : ni prix ni paiement.
- **Changer de version de Flutter** : `FLUTTER_VERSION` dans `publier.sh` et `android.yml`, puis un nouveau fichier.
- **À faire avant de donner ce fichier à des familles** : la page de confidentialité doit citer Shorebird (il reçoit un numéro
  d'installation anonyme) ; l'application doit dire elle-même qu'un nouveau fichier est nécessaire.
- Sources lues le 25/12/2026 : docs.shorebird.dev, pages « release », « patch », « faq », « plans », « scripting ».
