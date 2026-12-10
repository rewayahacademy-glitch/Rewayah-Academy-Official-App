# Référence UX de la reprise (check-liste)

Pilote, 10/12/2026. Chaque capture de preuve est relue contre cette liste, ligne par ligne. Une ligne non tenue = la
fonction ne passe pas.

## Sources

| Réf. | Source |
| :--- | :--- |
| HIG | Apple Human Interface Guidelines, « Accessibility » et « Layout » (cibles de 44 × 44 pt), developer.apple.com/design/human-interface-guidelines |
| M3 | Material Design 3, « Accessibility basics » (cibles de 48 × 48 dp), « Snackbar » (4 à 10 s, jamais sur le contenu principal), m3.material.io |
| MSID | Microsoft Inclusive Design Toolkit, « Persona spectrum » (permanent, temporaire, situationnel), inclusive.microsoft.design |
| NNG-K | Nielsen Norman Group, « Children's UX: Usability Issues in Designing for Young People » et « Designing for Kids » (rapport), nngroup.com |
| NNG-10 | Nielsen Norman Group, « 10 Usability Heuristics » (1 visibilité de l'état, 4 cohérence, 8 minimalisme) |
| MEET | Google Meet (Android, web) : une scène, commandes en bas, aperçu caméra et micro **dans** l'écran d'attente (« green room »), état de chaque participant sans ambiguïté |
| WCAG | WCAG 2.2 : 1.4.3 contraste 4,5:1 ; 2.5.8 taille de cible ; 4.1.3 messages d'état |
| MAISON | `DESIGN-GOV-2026-09-26.md`, `DECISION-DEFILEMENT-2026-11-01.md`, compétences `mots-rewayah` et `praxis-rewayah`, loi du mushaf (`SALLE-PLAN-2026-10-24.md`) |

## Check-liste, par capture

### A. Structure
- [ ] A1. Une seule action principale visible ; elle est sous le pouce au téléphone (moitié basse). (HIG, M3, MSID)
- [ ] A2. Cibles tactiles ≥ 44 pt (téléphone) / 48 dp ; jamais coupées par le bord. (HIG, M3, WCAG 2.5.8)
- [ ] A3. Rien ne couvre la scène (mushaf, support, élève qui récite) : ni toast, ni barre, ni carte flottante. (MEET, MAISON loi du mushaf)
- [ ] A4. Une seule barre de défilement, celle de la page ; aucun cadre de hauteur fixe qui défile. (MAISON)
- [ ] A5. Sur ordinateur (1280, 1440), aucune colonne de téléphone étirée sur toute la largeur. (MAISON)
- [ ] A6. Téléphone couché : la scène garde la plus grande part ; panneaux et flèches à leur taille normale. (MEET)

### B. États
- [ ] B1. Un même état (page, partage, présence, heure, phase) a **la même valeur sur tous les écrans** au même moment. (NNG-10 n° 1 et 4 ; `SOURCES-DE-VERITE.md`)
- [ ] B2. Aucun état interne montré à l'utilisateur (« l'heure du serveur ne se lit pas »). Une attente dit en mots ce qu'on attend. (NNG-10 n° 1, M3)
- [ ] B3. Chaque écran a ses états chargement, contenu, vide, erreur, hors ligne, dits en mots humains. (MAISON, M3)
- [ ] B4. Un message d'état : un seul à la fois, à une seule place, se retire seul (4 à 10 s) sauf ce qui empêche d'entendre. (M3, WCAG 4.1.3)
- [ ] B5. Aucun écran clair en plein thème sombre (pas d'éclair blanc). (MAISON)

### C. Personas (à jouer sur chaque capture : « que fait-il en premier, combien de touchers ? »)
- [ ] C1. **Enseignant en plein cours** : yeux sur l'élève, une main sur le mushaf ; l'état de chaque élève se lit sans ambiguïté ; aucune phrase qu'il ne comprend pas (« Visite de contrôle possible »). (MEET)
- [ ] C2. **Enfant de 6 à 10 ans** : presque rien à lire, icônes, grandes cibles, une seule chose à la fois, aucun piège. (NNG-K)
- [ ] C3. **Parent pressé** : une main, trois secondes, aucune saisie, entre en classe en un toucher depuis l'accueil. (MSID situationnel)

### D. Textes
- [ ] D1. Chaque mot passe par `mots-rewayah` ; aucun mot en double (« Obligatoire » deux fois) ; aucun nom technique d'appareil brut (« camera 1, facing front ») sans traduction. (MAISON)
- [ ] D2. Phrases courtes, sans leçon morale ; une consigne dit quoi faire en premier. (NNG-10 n° 8)

### E. Mouvement
- [ ] E1. Aucun chiffre qui se chevauche pendant une animation (chiffres à chasse fixe). (HIG)
- [ ] E2. Une barre qui grandit le fait **en largeur** (forme Dynamic Island : minimal, compact, déplié), jamais en hauteur sur la scène. (HIG Live Activities ; règle du directeur, §2.10 du brief)
