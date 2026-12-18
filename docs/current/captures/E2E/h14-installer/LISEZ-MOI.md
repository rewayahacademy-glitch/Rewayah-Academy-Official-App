# H14-B : captures de la page « Installer l'application »

Rendu réel de l'écran (vraies polices du dépôt), appareil, navigateur et serveur simulés.
Reproduire : `CAPTURE_DIR=docs/current/captures/E2E/h14-installer flutter test --no-pub test/capture/h14_installer_capture_test.dart`

| Fichier | Ce qu'on voit |
| :--- | :--- |
| `01_fr_390_android_installer.png` | Android, Chrome : « Installer l'application » en un geste |
| `02_fr_390_iphone_safari.png` | iPhone, Safari : premier écran |
| `03_fr_390_iphone_safari_page_entiere.png` | iPhone, Safari : les quatre gestes et la phrase de secours |
| `04_ar_390_iphone_safari_page_entiere.png` | idem en arabe (droite à gauche) |
| `05_fr_390_iphone_autre_navigateur.png` | iPhone, autre navigateur ou application : « Copier le lien de cette page » dans le premier écran |
| `06_fr_390_iphone_autre_navigateur_page_entiere.png` | idem, page entière |
| `07_fr_390_android_menu_du_navigateur.png` | Android sans demande du navigateur : le menu, et « ouvrir dans Chrome » |
| `08_fr_1440_ordinateur.png` | Ordinateur (H14) : le QR code du lien, à viser avec l'appareil photo du téléphone, au-dessus du lien en texte ; puis « rien de nécessaire » pour l'ordinateur |
| `09_fr_1440_ordinateur_chrome_installer.png` | Ordinateur, Chrome (H14) : le QR code et le lien d'abord, puis « Installer sur cet ordinateur », seul bouton plein, en bas |
| `10_fr_390_application_ouverte_sans_connexion.png` | Dans l'application installée, sans connexion : « Se connecter » |
| `11_fr_390_application_ouverte_connecte.png` | Dans l'application installée, connecté : « Recevoir les notifications sur cet appareil » |
| `12_ar_390_application_ouverte_connecte.png` | idem en arabe |
| `13_en_390_iphone_safari.png` | iPhone, Safari, en anglais |
| `14_ar_1440_ordinateur.png` | Ordinateur, en arabe : le QR code au bord de début (à droite), le lien lu de gauche à droite |
| `15_fr_1280_ordinateur_chrome_installer.png` | Ordinateur de 1280, Chrome : le QR code, puis « Installer sur cet ordinateur » |
| `16_ar_1280_ordinateur_chrome_installer.png` | idem en arabe |
| `17_fr_1280_ordinateur.png` | Ordinateur de 1280, autre navigateur |
| `18_fr_1440_ordinateur_application_ouverte_connecte.png` | Dans l'application de l'ordinateur, connecté : « installée sur cet ordinateur », le QR code du téléphone reste |
