# La structure de référence d'« Apprendre à lire »

24 décembre 2026. Relevé fait sur le web, pour les prochains agents. Ordre du directeur, le même jour : « Je veux exactement
la même structure que Nourul Bayan. La seule chose qui doit être différente […], c'est le nombre d'exemples. »

**La méthode** : « نور البيان », en entier « نور البيان لتعليم القراءة وترتيل القرآن », de طارق السعيد (Égypte). Un livre
pour l'élève, de 95 pages ; un livre pour l'enseignant, « الفوائد الحسان في شرح نور البيان », d'environ 136 pages.

**Le droit.** La méthode est protégée. On suit sa structure et son ordre. On ne reprend ni ses exemples, ni leur ordre, ni ses
textes, ni ses pages, ni son nom sur notre livre (décision du 14/10/2026 : « s'inspirer sans copier »).

**Ce qui n'est pas vérifié.** Le livre n'a pas été vu page par page : l'ordre vient de trois sources qui le décrivent, citées
en bas. Les numéros de page varient un peu d'une édition à l'autre.

## L'ordre, et ce que nous en avons fait

| La méthode (pages) | Ce qu'elle enseigne | Notre livre |
| :--- | :--- | :--- |
| 2 | Les lettres par leur nom | Leçon 1 |
| 3 à 5 | La fatha, lettre par lettre | Leçon 2 |
| 6 | La lettre au début, au milieu, à la fin du mot | Tout l'alphabet, leçon 3 |
| 7 | Les lettres qui se ressemblent, à l'œil puis à l'oreille | Leçon 4 |
| 8 à 12 | Des mots avec la fatha, puis de petites phrases | Leçons 5 et 6 |
| 13 à 17 | La kasra : la syllabe, des mots, des phrases | Leçons 7 à 9 |
| 18 à 21 | La damma : la syllabe, des mots | Leçons 10 et 11 |
| 22 et 23 | Révision | Révision 1 |
| 24 à 27 | L'alif qui allonge : la syllabe, des mots du Coran, l'écriture de tous les jours, le petit alif | Leçons 12 à 15 |
| 28 à 31 | Le ya qui allonge : les quatre mêmes temps | Leçons 16 à 19 |
| 32 à 35 | Le waw qui allonge : les quatre mêmes temps | Leçons 20 à 23 |
| 36 à 38 | Révision, puis deux textes | Révision 2, deux textes |
| 39 à 41 | Le soukoun : la syllabe, des mots | Leçons 24 et 25 |
| 42 | La hamza de liaison, le lam que l'on entend | Leçon 26 |
| 43 à 48 | Des mots de plus en plus longs, puis l'écriture de tous les jours | Leçons 27 et 28 |
| 49 | Deux textes | Révision 3, deux textes |
| 50 à 57 | Le tanwin : « an », puis « in », puis « oun » | Leçons 29 à 31 |
| 58 à 61 | Révision, phrases, deux textes | Révision 4, deux textes |
| 62 et 63 | La chadda avec la fatha et l'alif | Leçon 32 |
| 64 et 65 | Le lam que l'on n'entend pas | Leçon 33 |
| 66 à 69 | La chadda avec la kasra et le ya, puis deux textes | Leçon 34, deux textes |
| 70 à 74 | La chadda avec la damma et le waw, révision, deux textes | Leçon 35, révision 5, deux textes |
| 75 et 76 | La chadda avec le tanwin | Leçon 36, révision 6 |
| 77 à 79 | Les sortes d'allongement, et un exercice | Leçons 37 et 38 |
| 80 à 82 | Le noun sans voyelle et le tanwin, et un exercice | Leçons 39 et 40 |
| 83 et 84 | Le mim sans voyelle, le mim et le noun doublés, révision | Leçon 41, révision 7 |
| 85 | Deux lettres pareilles ou proches | Leçon 42 |
| 86 à 88 | La qalqala, le ra, le lam du nom d'Allah, révisions | Leçon 43, révision 8 |
| 89 | Les signes du Mushaf | Leçon 44 |
| 90 | Les lettres que l'on dit sans les écrire | Leçon 45 |
| 91 et 92 | La hamza au milieu, puis à la fin du mot | Leçons 46 et 47 |
| 93 à 95 | Révisions | Révisions 9 à 11 |

Notre livre ajoute une page d'ouverture, une annonce et une fin par chapitre, et une révision à la fin du soukoun et de la
dernière chadda. Après la révision 11 viennent « Les sourates courtes », qui ne sont pas dans la méthode.

## Sa manière

- **Un signe, quatre temps** : construire la syllabe ; lire des syllabes ; lire des mots du Coran ; lire les mêmes choses dans
  l'écriture de tous les jours. Pour un allongement, la petite lettre du Mushaf vient en dernier.
- **Une seule nouveauté à la fois** : « كل درس فيه كلمات وجمل على الحركة الجديدة فقط ». Une page par leçon, souvent de 15 à 40 mots.
- **La révision** ferme les voyelles, les allongements, le tanwin, la chadda, les règles et l'écriture.
- **Deux textes courts** (trois à sept phrases) ferment les allongements, le soukoun, le tanwin et chaque voyelle de la
  chadda. On les lit mot à mot, puis d'un trait.
- **À l'enseignant** : une courte révision en ouvrant le cours ; le son, puis la forme ; épeler seulement la règle nouvelle, et
  lire le reste d'un trait ; il lit seul, puis tous ensemble, puis chacun ; une faute se corrige en coupant le mot en
  syllabes, une faute à la fois ; on n'avance pas avant de savoir. Un cours compte cinq temps : « التهيئة، التمكين، التحليل،
  الدمج، التجميع ».

## La règle qui en découle

Aucune page ne montre un signe avant la leçon qui l'apprend. Deux contrôles la tiennent : `outils/supports-classe/progression.py`
sur le contenu, `test/core/livres_classe/progression_apprendre_test.dart` sur les pages servies.

## Les sources, lues le 24/12/2026

1. L'ordre page par page : https://ayakids.com/ar/arabic-learning/reading
2. La chaîne de la série, « سلسلة نور البيان التعليمية » (@Nooralbayaneg), cours « الدورة المجيدية فى شرح نور البيان » : même ordre,
   des lettres à la chadda avec le tanwin (cours 1 à 38 ; la suite n'a pas été trouvée).
3. La table du livre de l'enseignant : https://luqmanacademy.net/كتاب-الفوائد-الحسان-في-شرح-نور-البيان/
4. La manière : https://noorelbayanacademy.com/شرح-طريقة-نور-البيان/ ; et deux descriptions plus courtes,
   https://sabeelelquran.com/arabic/nour-albayan et https://bnanacademy.com/ar/blog/what-is-noor-al-bayan-ar

**Où elles se contredisent.** La quatrième met les deux lams à la fin de la chadda ; sabeelelquran met la damma avant la kasra ;
bnanacademy met le tanwin avant le soukoun, et dit que l'ordre change avec l'édition. L'ordre retenu est celui des trois premières.

**La Qâ'ida Nourâniyya**, relue pour recouper (https://firdawsacademy.com/noorani-qaida/,
https://alhafeezquran.com/noorani-qaida-lessons-in-order/, https://alkottab.org/ar/noorani-qaida) : même chemin, sauf le tanwin,
juste après les voyelles.
