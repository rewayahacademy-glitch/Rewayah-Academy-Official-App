# H14-C : captures du lien « Installer l'application sur ce téléphone »

Rendu réel des écrans (vraies polices du dépôt), appareil simulé. Trois largeurs : 390 (iPhone), 1280 (iPad à l'horizontale, ou ordinateur), 1440 (ordinateur). Sur ordinateur, seul le candidat a une ligne, « Installer l'application sur votre téléphone » (H14, pilote, 18/12/2026), qui ouvre le QR code de `/installer` (captures `h14-installer`, 08 et 14 à 18). Reproduire (`CAPTURE_DIR=docs/current/captures/E2E/h14-liens`) :

- `flutter test --no-pub test/features/candidature/accueil_candidat_test.dart --plain-name 'captures H14-C'`
- `flutter test --no-pub test/features/installer/lien_installer_test.dart --plain-name 'captures R3'`
- `flutter test --no-pub test/features/accueil_famille/titulaire_sans_appareil_test.dart --plain-name 'captures H14-C'`
- `flutter test --no-pub test/features/journee_test.dart --plain-name 'captures H14-C'`

| Fichier | Ce qu'on voit |
| :--- | :--- |
| `01-candidat-390-iphone-fr.png` | Candidat, iPhone dans Safari : la ligne sous « À faire maintenant » et « Ensuite » |
| `01-candidat-390-iphone-ar.png` | idem en arabe (droite à gauche) |
| `02-candidat-390-application.png` | Candidat, dans l'application installée : pas de ligne |
| `02-candidat-1280-ipad.png` | Candidat, iPad à l'horizontale dans Safari : « Installer l'application sur cette tablette » |
| `02-candidat-1440-ordinateur.png` | Candidat, ordinateur : « Installer l'application sur votre téléphone », au même endroit (H14) |
| `02-candidat-1440-ordinateur-ar.png` | idem en arabe (droite à gauche) |
| `02-candidat-1280-ordinateur.png` | Candidat, ordinateur de 1280 : la même ligne |
| `03-eleve-adulte-390-iphone.png` | Élève adulte, iPhone : la ligne sous la salutation |
| `04-eleve-adulte-390-application.png` | Élève adulte, dans l'application installée : pas de ligne |
| `03-eleve-adulte-1280-ipad.png` | Élève adulte, iPad : la ligne « sur cette tablette » au-dessus de la prochaine séance |
| `04-eleve-adulte-1440-ordinateur.png` | Élève adulte, ordinateur : pas de ligne |
| `05-famille-390-iphone.png` | Famille, iPhone : la ligne sous « Utiliser un autre appareil » |
| `05-famille-1280-ipad.png` | Famille, iPad : la ligne « sur cette tablette » sous « Utiliser un autre appareil » |
| `06-famille-1440-ordinateur.png` | Famille, ordinateur : pas de ligne |
| `07-enseignant-390-iphone.png` | Enseignant, iPhone : la ligne en haut de « Aujourd'hui » |
| `07-enseignant-1280-ipad.png` | Enseignant, iPad : la ligne « sur cette tablette » en haut de « Aujourd'hui » |
| `08-enseignant-1440-ordinateur.png` | Enseignant, ordinateur : pas de ligne |
