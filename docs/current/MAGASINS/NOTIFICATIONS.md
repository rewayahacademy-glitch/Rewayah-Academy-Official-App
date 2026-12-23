# Les notifications du téléphone : ce qu'il faut, et dans quel ordre

**Pas commencé.** Il faut un compte Firebase, que l'académie n'a pas. D'ici là, l'application installée montre la cloche et les
courriels partent comme aujourd'hui. Une famille ne reçoit donc **aucune alerte sur l'écran du téléphone** avec cette version :
un cours qui commence, un enseignant remplacé, un message. L'application installée depuis le navigateur, elle, les reçoit déjà.

## Ce que le directeur crée

1. Un projet Firebase au nom de l'académie (gratuit, avec le compte Google de l'académie) : console.firebase.google.com.
2. Dans ce projet, une application Android nommée `com.rewayahacademy.rewayah_academy`. Firebase donne un fichier
   `google-services.json`.
3. Une clé de compte de service (Paramètres, Comptes de service). **C'est un secret** : il se pose dans les secrets de Supabase,
   jamais dans le dépôt, qui est public, ni dans une conversation.
4. Pour l'iPhone, plus tard : une clé APNs du compte Apple Developer, déposée dans Firebase.

## Ce que l'agent fait ensuite

1. Demander l'accord du directeur pour deux paquets : `firebase_core` et `firebase_messaging`.
2. Appareil : `lib/core/push/navigateur_push_memoire.dart` devient l'implémentation du téléphone (demander l'accord de la
   personne, lire le jeton, le renouveler, le retirer à la déconnexion). `VersionMagasin.notificationsAppareil` passe à vrai : les
   réglages reviennent, avec des phrases qui parlent du téléphone et non du navigateur.
3. Android : la permission `POST_NOTIFICATIONS` (demandée après une explication, jamais au premier écran), un canal par sorte
   d'alerte, l'icône blanche `symbole_blanc.xml` (déjà dessinée).
4. Base : la table des abonnements accepte une seconde sorte d'appareil. L'ancienne ne change pas.
5. Serveur : la fonction qui envoie choisit la voie selon l'appareil. Un jeton refusé par Google est effacé.
6. **Le texte envoyé au téléphone passe par les phrases de cette version** : « Un accès est en pause. Un message vous a été
   envoyé. », jamais un montant ni « payer ». C'est le serveur qui l'écrit : la règle doit donc y être aussi.
7. Toucher une alerte ouvre la page par le routeur, qui ferme déjà les adresses de l'argent.
8. `FICHES.md` : ajouter l'identifiant d'appareil aux données déclarées.

## La preuve

Un vrai Android, écran éteint : un cours dans dix minutes, un message reçu, un accès mis en pause. Puis la déconnexion : plus
aucune alerte.
