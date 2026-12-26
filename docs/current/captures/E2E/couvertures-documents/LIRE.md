# Une vraie couverture pour chaque document (idée M, 25/12/2026)

Accord du pilote, 24/12/2026, 17 h 41 : « le même cadre à ornements que les livres, titre écrit dedans […] le titre long se coupe proprement sur trois lignes au plus puis s'abrège, il se lit dans les trois langues et en arabe de droite à gauche, et une couleur par type de document plutôt qu'au hasard. »

## D'abord : ce qui n'est pas prouvé

- **Aujourd'hui, personne ne verra la différence dans la Bibliothèque.** Le 25/12, elle ne contient qu'un document à côté des six livres, « Lettres », et il a son image. La nouvelle couverture se verra au premier document déposé sans image. Les titres des images ci-dessous sont inventés pour elles.
- Personne ne l'a vue sur un vrai téléphone. Les images viennent des essais de l'application, avec les vraies polices et les vrais cadres.

## Ce qui change

| Où | Avant → après | Image |
|---|---|---|
| Un document sans image, dans la Bibliothèque (élève, parent, enseignant) | Un carré d'une couleur tirée au hasard, avec une ou deux lettres. → Le cadre des livres, une couleur et un signe par sorte (document, image, audio, vidéo, lien), le titre écrit dedans | `documents-telephone`, `-tablette`, `-ordinateur`, `planche-171` |
| Le même, en petit (la liste, la carte « Reprendre ») | Le même carré, plus petit. → La couleur et le signe, sans mots : le titre est écrit à côté | `documents-telephone`, à droite |
| Le même, sur l'étagère de la salle | Un livre violet, différent de celui de la Bibliothèque. → La même couverture que dans la Bibliothèque ; le titre est aussi écrit dessous, à la taille des textes de la personne | |
| Le même, dans la liste de la direction | Une icône grise. → La même petite couverture | |
| Un document dont la direction a déposé l'image, avant qu'elle arrive | Le carré de couleur. → La couleur et le signe de sa sorte ; ni cadre à charger pour rien (41 à 52 Ko), ni titre qui disparaîtrait sous elle (pilote, 26/12/2026) | |
| Un livre de l'académie, pendant que son image arrive | Une couleur tirée au hasard, puis l'image. → La couleur du livre tout de suite : rien ne saute | |

## Les règles du titre

Aussi grand que le cadre le permet, trois lignes au plus, aucun mot coupé, des lignes à peu près égales. Plus long, il s'abrège en fin de mot : le titre entier est toujours écrit à côté. Un nom de fichier passe à la ligne après ses signes (« Compte_ / rendu_reunion_ / parents.pdf ») ; un mot sans signe et plus large que le cadre s'arrête où il peut (« a8f5f167f44f… ») ; jamais minuscule. Les retours à la ligne collés dans un titre ne comptent pas (pilote, 26/12/2026 ; troisième rangée de `planche-171`). Il ne suit pas l'agrandissement des textes, comme le nom d'un livre sur sa couverture. Le lecteur d'écran lit le titre écrit à côté, une seule fois.

`test/widgets/couverture_document_test.dart` relit dix titres (français, anglais, arabe, les deux mêlés, un mot plus large que le cadre), dans les deux sens de l'interface, à six largeurs ; il compare aussi la couleur posée avant l'image à celle de l'image. `test/teaching_core/b/bibliotheque_page_test.dart` garde la règle la plus importante : un document qui a une image la montre, dans la Bibliothèque, sur sa carte et sur sa page.

Les cadres se refont avec `outils/couvertures-documents/`, sur la branche `claude/supports-vivants`. Les images d'ici : `CAPTURE_DIR=<dossier> flutter test test/capture/couvertures_documents_capture_test.dart`.
