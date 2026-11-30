# Étude capacité enseignants, coûts et gains, 30/11/2026 (session « Combinaisons de classes par profil enseignant »)

Analyse, aucun code de l'application. Base de production lue en lecture seule le 30/11/2026. Script : `tool/etudes/capacite_enseignants_2026-11-30.py`
(entrée : une ligne par candidat `id|genre|étape|publics|classesSouhaitees|fuseau|debutPossible|ijaza|plages`, extraite de
`candidatures` + dernière `candidature_reponses` non brouillon).

## Périmètre « sérieux » (à valider par le directeur)
Candidats enseignants `issue = en_cours`, ni pause ni indisponible, questionnaire envoyé, étape `verifications` (entretien à planifier)
ou `confirmee` : **377 (311 hommes, 66 femmes)**. Exclus : 299 à compléter, 13 paiement non disponible, 11 en examen. 16 n'ont aucune
classe possible. Ce sont des disponibilités **déclarées** : aucun entretien fait sauf 4 confirmés.

## Règles du calcul
Classe = 3 séances/semaine, mêmes jours, même heure, même enseignant ; 60 min enfants, 90 min adultes (2 heures entières touchées) ;
un enseignant ne chevauche jamais deux classes et ne dépasse pas `classesSouhaitees`. Heures en GMT (fuseaux convertis, maille 15 min).
Les tranches ne s'additionnent pas (un enseignant compte dans chaque tranche qu'il accepte).

## Par semaine (max de classes distinctes, plafonné par classes souhaitées ; entre parenthèses sans plafond)
| | Hommes | Femmes |
|---|---|---|
| Toutes tranches | 753 (2 525) | 114 (381) |
| 6-9 | 352 | 57 |
| 10-13 | 538 | 84 |
| 14-17 | 618 | 74 |
| Adultes | 512 | 73 |
| **6-13 mixte (décision du 30/11)** : 258 enseignants (214 H, 44 F) | **642** | |

## Par jour (classes ayant une séance ce jour)
Hommes : lun 511, mar 502, mer 570, jeu 564, ven 517, sam 551, dim 453. Femmes : 70, 72, 85, 66, 72, 72, 67.
Heure de pointe : 19 h GMT (156 H, 25 F peuvent y commencer une classe au moins 3 jours). Creux 0-2 h GMT.

## Les 35 combinaisons de 3 jours (max si toutes les classes étaient sur ces jours)
| Jours | H total | H 6-9 | H 10-13 | H 14-17 | H adultes | F total | F 6-9 | F 10-13 | F 14-17 | F adultes |
|---|---|---|---|---|---|---|---|---|---|---|
| lun · mar · mer | 383 | 211 | 303 | 323 | 287 | 49 | 34 | 43 | 37 | 34 |
| lun · mar · dim | 352 | 200 | 288 | 293 | 272 | 47 | 33 | 44 | 38 | 33 |
| mar · mer · jeu | 357 | 202 | 290 | 312 | 275 | 39 | 29 | 39 | 31 | 27 |
| mar · mer · dim | 351 | 194 | 284 | 297 | 265 | 45 | 32 | 43 | 36 | 31 |
| lun · mer · dim | 345 | 195 | 282 | 289 | 261 | 48 | 31 | 42 | 39 | 33 |
| lun · mer · jeu | 351 | 206 | 291 | 307 | 276 | 36 | 28 | 36 | 28 | 26 |
| lun · mar · jeu | 346 | 202 | 285 | 301 | 271 | 36 | 28 | 36 | 28 | 26 |
| jeu · ven · sam | 349 | 188 | 272 | 295 | 260 | 30 | 24 | 27 | 20 | 18 |
| mar · jeu · sam | 338 | 184 | 275 | 291 | 251 | 37 | 25 | 31 | 27 | 27 |
| lun · mer · ven | 330 | 173 | 259 | 277 | 249 | 40 | 28 | 38 | 29 | 22 |
| mer · jeu · dim | 325 | 189 | 271 | 283 | 260 | 39 | 31 | 39 | 29 | 25 |
| mar · mer · sam | 324 | 181 | 262 | 273 | 233 | 38 | 25 | 36 | 29 | 25 |
| mer · sam · dim | 318 | 174 | 259 | 270 | 236 | 42 | 27 | 36 | 33 | 27 |
| mer · jeu · ven | 323 | 179 | 253 | 279 | 252 | 35 | 24 | 32 | 26 | 18 |
| lun · mer · sam | 315 | 180 | 259 | 268 | 236 | 40 | 24 | 33 | 32 | 27 |
| mar · jeu · dim | 316 | 185 | 264 | 272 | 252 | 39 | 30 | 38 | 30 | 25 |
| mer · jeu · sam | 323 | 181 | 265 | 284 | 251 | 32 | 25 | 31 | 23 | 19 |
| lun · jeu · dim | 318 | 183 | 265 | 275 | 256 | 36 | 28 | 36 | 28 | 25 |
| lun · sam · dim | 312 | 176 | 256 | 266 | 239 | 40 | 24 | 33 | 32 | 27 |
| mar · sam · dim | 310 | 175 | 252 | 263 | 235 | 36 | 25 | 34 | 29 | 24 |
| lun · mar · sam | 309 | 182 | 255 | 261 | 233 | 35 | 24 | 33 | 28 | 23 |
| ven · sam · dim | 300 | 158 | 235 | 250 | 225 | 36 | 26 | 33 | 24 | 19 |
| jeu · sam · dim | 294 | 163 | 244 | 255 | 235 | 31 | 24 | 30 | 23 | 18 |
| mer · ven · sam | 291 | 161 | 232 | 251 | 221 | 33 | 26 | 33 | 23 | 19 |
| lun · jeu · sam | 293 | 169 | 245 | 254 | 232 | 27 | 21 | 27 | 21 | 18 |
| mar · mer · ven | 282 | 155 | 222 | 241 | 216 | 32 | 22 | 32 | 24 | 21 |
| lun · ven · sam | 271 | 158 | 226 | 230 | 208 | 26 | 21 | 26 | 20 | 17 |
| mar · ven · sam | 266 | 153 | 214 | 225 | 198 | 31 | 23 | 31 | 22 | 20 |
| lun · mar · ven | 269 | 157 | 218 | 226 | 211 | 27 | 21 | 27 | 21 | 18 |
| mar · jeu · ven | 271 | 151 | 218 | 233 | 210 | 24 | 19 | 24 | 18 | 14 |
| lun · jeu · ven | 270 | 154 | 221 | 232 | 216 | 21 | 18 | 21 | 15 | 13 |
| mer · ven · dim | 256 | 140 | 207 | 217 | 206 | 29 | 24 | 29 | 21 | 18 |
| mar · ven · dim | 251 | 140 | 203 | 212 | 202 | 30 | 22 | 30 | 21 | 21 |
| jeu · ven · dim | 257 | 139 | 214 | 216 | 207 | 24 | 21 | 23 | 16 | 12 |
| lun · ven · dim | 254 | 146 | 211 | 215 | 203 | 26 | 21 | 26 | 20 | 17 |

## Coûts LiveKit (prix lus sur livekit.com/pricing le 30/11/2026)
Ship 50 $/mois : 150 000 min, 250 Go descendants, 1 000 connexions ; puis 0,0005 $/min et 0,12 $/Go. Scale 500 $/mois : 1,5 M min,
3 To, 5 000 connexions ; puis 0,0004 $/min et 0,10 $/Go. Le coût est porté par les **Go**, pas les minutes. Estimations (non mesurées) :
| Réglage vidéo | Classes pleines dans les 50 $ | Scale moins cher à partir de | 100 classes : Ship / Scale |
|---|---|---|---|
| Actuel (toutes les images, 720p simulcast) | ≈ 2 | ≈ 42 | 1 800 $ / 1 430 $ |
| Images réduites (prof 360p, élèves 180p) | ≈ 4 | ≈ 55 | 1 000 $ / 805 $ |
| Seul l'enseignant en vidéo + celui qui récite | ≈ 5 | ≈ 60 | 850 $ / 670 $ |
| Voix seule (≈ 70 kbit/s avec RED) | ≈ 13 | ≈ 100 | 500 $ / 500 $ |
Règle : rester sur Ship + dépassement tant que la facture < 500 $, puis Scale. Minutes autour de la séance : 0,0005 $/min, gain faible
(fenêtre actuelle `join_window_minutes` 20, `grace_after_end_minutes` 15). Hébergement propre écarté (directeur, 30/11 : maintenance,
plusieurs serveurs). Règles vidéo du directeur : `DECISION-VIDEO-SOBRE-2026-11-30.md`.

## Gains (DECISION-TARIFS, remises 5,4 %, présence 90 %, 47 %, carte 5 %, virement 2 %, charges fixes de la fiche du 19/10)
Marge par élève avant charges fixes : 25,66 $ enfant, 30,29 $ adulte. Classe pleine : 128 $ (5 enfants), 182 $ (6 adultes).
Net mensuel : 10 classes −450 à −200 $ ; 25 classes +1 300 à +1 900 $ ; 100 classes +10 000 à +12 400 $ ; 867 classes ≈ +100 000 à
+120 000 $ (plafond théorique, personnel et base non rechiffrés). Point mort ≈ 60 élèves (≈ 14 classes). Demande réelle au 30/11 :
9 apprenants en cours, 7 demandes de familles. Contradictions guide / règles (P1 45 %, P2 absent payé à moitié) : à trancher, elles
changent la marge (+1,10 $ / −1,30 $ par enfant).

## Leviers proposés (non décidés sauf mention)
Remplir chaque classe avant d'en ouvrir une ; favoriser les adultes (plus par classe) ; combinaisons de jours les plus fournies
lun·mar·mer, lun·mar·dim, mar·mer·dim, lun·mer·dim, mar·mer·jeu, 17-21 h GMT, éviter le vendredi ; frais de carte (≈ 5 %) supérieurs
à la vidéo ; R2 sans frais de sortie pour fichiers et photos ; notifications dans l'application plutôt qu'e-mails.
