# WHATSAPP-FICHE : captures (15/12/2026)

Données fictives. Produites par `test/features/fiche_partage/fiche_partage_capture_test.dart`
(groupe « Captures WHATSAPP-FICHE », vraies polices, `CAPTURE_DIR`).

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `whatsapp-1440-fr.png`, `whatsapp-1440-ar.png` | Ordinateur : « Envoyer par WhatsApp » après « Imprimer » et « Enregistrer l'image », rien déplacé |
| `whatsapp-390-fr.png`, `whatsapp-390-ar.png` | Téléphone (Android, partage d'image possible) : « Envoyer par WhatsApp », puis « Ouvrir la conversation (texte seul) » |

Non capturé ici : l'avis en haut après le toucher (il vit dans la coquille de l'application, absente du
banc de capture) ; il est vérifié par les tests de `fiche_partage_test.dart`.

**Non prouvé** : la copie de l'image dans le presse-papiers (`ClipboardItem`) n'a jamais tourné dans un
vrai navigateur ; elle est à prouver par le directeur sur son ordinateur (Chrome), avec Ctrl+V dans
WhatsApp Web. Le partage sur téléphone (le texte suit-il l'image dans WhatsApp ?) aussi.
