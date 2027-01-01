# RETOUR-EN-SALLE (01/01/2027)

`apres-jeton-refuse-telephone.png` : l'élève au téléphone, dans la salle, alors que son premier jeton a été refusé (401).
Copie locale, données fictives, caméras factices. Commande :
`CAPTURE=<fichier> node tool/salle/renegociation.mjs --perime --tours=0` ; deux jetons présentés, élève dans la salle.
Avant ce lot, la même commande s'arrêtait sur « La salle n'a pas pu s'ouvrir ».
- `apres-deux-refus-telephone.png` : tous les jetons refusés (`node tool/salle/renegociation.mjs --refus --tours=0`), 01/01/2027 ; deux jetons présentés, l'écran n'accuse pas la connexion.
