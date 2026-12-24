# Pour la page de relecture du directeur : « Les pages de Juz 'Amma »

24 décembre 2026. Vient de la PR #1120. **La session des supports est seule à publier cette page** (pilote, 24/12) ; ce dossier lui donne le texte exact, l'image, et le même ajout en code. À supprimer quand c'est intégré.

## Le plus court

`a-relire.patch`, dans ce dossier, fait tout ce qui suit sur la page telle qu'elle est à `7659026fe` (`claude/supports-vivants`). Essayé sur une copie : il s'applique, la page se construit, `essais/a-relire.js` passe.

```
git show origin/claude/juz-amma-ouverture:outils/supports-vivants/page/ajout-juz-amma/a-relire.patch > /tmp/a-relire.patch
git apply /tmp/a-relire.patch
git checkout origin/claude/juz-amma-ouverture -- outils/supports-classe/passages.json outils/supports-classe/livres/attendent.json outils/supports-classe/livres/suspens.json outils/supports-classe/livres/grands-mots-enfants.json outils/supports-classe/livres/grands-mots-adolescents.json outils/supports-classe/livres/grands-mots-adultes.json
```

L'image est tirée de la page que l'application sert : il faut aussi, dans `web/livres`, les trois fichiers `classe-coran-*` de #1120 à la place des trois anciens.

## Ce qu'il ne faut pas perdre : ses réponses

1. **La clé d'une ligne portait son rang dans la liste.** La liste passe de 14 à 19 : les rangs auraient glissé, et une remarque du directeur se serait retrouvée sur une autre ligne. Les treize lignes qui restent gardent donc leur clé d'aujourd'hui ; les six nouvelles prennent la suite. La ligne qui part (Al-Ghâshiya 20, clé `l-88-20-enfants-6`) laisse sa place vide.
2. **« J'ai vu ces lignes » et « J'ai relu ces points ».** S'il les a déjà touchés, il n'a vu ni les six lignes nouvelles, ni les trois textes corrigés. Les six lignes ont leur propre bouton. Pour les trois textes, à vous de les lui signaler.
3. **Clés nouvelles** : `q-rappel` (`garder` ou `enlever`), `p-79-5`, `p-84-5`, `p-102-5`, une clé `p-sourate-du-au` par passage, `relu-pages`, `relu-lignes-nouvelles`. Aucune n'existait.

## La section

**Les pages de Juz 'Amma**

Une page ne finit plus entre un serment, une condition ou une question, et ce qui vient après. C'est changé dans les trois tailles, sans toucher au texte. Voici ce qui attend votre avis.

### Une question : garder ce verset en gris ?

Deux passages sont une seule longue phrase : At-Takwîr, 1 à 14, et Ash-Shams, 1 à 9. Entiers sur une page, leurs mots seraient trop petits pour les plus jeunes. La page tourne donc une fois, et elle le dit en bas : « La phrase continue à la page suivante. » En haut de la page suivante, le premier verset est montré une seconde fois, en gris, sans numéro : l'élève voit où il en est. Le bas de cette page le dit : « Un rappel pour les yeux : on ne le récite pas. »

![Le haut de la page : en gris, le premier verset d'At-Takwîr ; dessous, les versets 7, 8 et 9.](verset-en-gris.png)

- **Le garder** : C'est ce que nous proposons. (`garder`)
- **L'enlever** : Aucun mot, aucune page ne bouge ailleurs. (`enlever`)

At-Takwîr : chez les enfants et les adolescents. Ash-Shams : chez les enfants. Ailleurs, ces deux passages tiennent entiers sur une page.

### Trois endroits laissés tels quels, à confirmer

En noir, le verset ; en gris, le suivant. Une page peut finir entre les deux.

| Clé | Le verset | Le suivant | La raison | Où |
| :--- | :--- | :--- | :--- | :--- |
| `p-79-5` | فَٱلۡمُدَبِّرَٰتِ أَمۡرࣰا | يَوۡمَ تَرۡجُفُ ٱلرَّاجِفَةُ | La sourate ne dit pas, en mots, ce que ces serments affirment. La page peut tourner après eux. | An-Nâzi'ât, 5. Une page finit là chez les enfants et les adolescents. |
| `p-84-5` | وَأَذِنَتۡ لِرَبِّهَا وَحُقَّتۡ | يَٰٓأَيُّهَا ٱلۡإِنسَٰنُ إِنَّكَ كَادِحٌ إِلَىٰ رَبِّكَ كَدۡحࣰا فَمُلَٰقِيهِ | Ce « quand… » n'a pas de réponse dite en mots. La page peut tourner après lui. | Al-Inshiqâq, 5. Une page finit là chez les enfants et les adolescents. |
| `p-102-5` | كَلَّا لَوۡ تَعۡلَمُونَ عِلۡمَ ٱلۡيَقِينِ | لَتَرَوُنَّ ٱلۡجَحِيمَ | À notre lecture, le verset 6 n'est pas la réponse du « si » du verset 5 : une phrase nouvelle commence. La page peut tourner entre les deux. | At-Takâthur, 5. Une page finit là chez les enfants et les adolescents. |

### Jamais coupés : 61 passages

En noir, le début du passage ; en gris, sa fin. Seules exceptions, les deux pages montrées plus haut. Huit autres passages se suivent de moins près : nous les gardons ensemble quand c'est possible. Un seul est encore sur deux pages : Al-Mutaffifîn, 10 à 11, chez les adolescents.

| Clé | Où | Le début | La fin | La raison |
| :--- | :--- | :--- | :--- | :--- |
| `p-78-1-2` | An-Naba', 1 à 2 | عَمَّ يَتَسَآءَلُونَ | عَنِ ٱلنَّبَإِ ٱلۡعَظِيمِ | La question, puis sa réponse. |
| `p-78-6-7` | An-Naba', 6 à 7 | أَلَمۡ نَجۡعَلِ ٱلۡأَرۡضَ مِهَٰدࣰا | وَٱلۡجِبَالَ أَوۡتَادࣰا | Une seule question, sur deux versets. |
| `p-78-24-25` | An-Naba', 24 à 25 | لَّا يَذُوقُونَ فِيهَا بَرۡدࣰا وَلَا شَرَابًا | إِلَّا حَمِيمࣰا وَغَسَّاقࣰا | La phrase, puis son exception. |
| `p-79-1-5` | An-Nâzi'ât, 1 à 5 | وَٱلنَّٰزِعَٰتِ غَرۡقࣰا | … فَٱلۡمُدَبِّرَٰتِ أَمۡرࣰا | Les serments qui ouvrent la sourate. |
| `p-79-6-8` | An-Nâzi'ât, 6 à 8 | يَوۡمَ تَرۡجُفُ ٱلرَّاجِفَةُ | … قُلُوبࣱ يَوۡمَئِذࣲ وَاجِفَةٌ | « Le jour où… », puis ce qui arrive ce jour-là. |
| `p-79-10-11` | An-Nâzi'ât, 10 à 11 | يَقُولُونَ أَءِنَّا لَمَرۡدُودُونَ فِي ٱلۡحَافِرَةِ | أَءِذَا كُنَّا عِظَٰمࣰا نَّخِرَةࣰ | Une seule question, sur deux versets. |
| `p-79-34-37` | An-Nâzi'ât, 34 à 37 | فَإِذَا جَآءَتِ ٱلطَّآمَّةُ ٱلۡكُبۡرَىٰ | … فَأَمَّا مَن طَغَىٰ | « Quand… », jusqu'à celui dont on parle alors. |
| `p-80-18-19` | 'Abasa, 18 à 19 | مِنۡ أَيِّ شَيۡءٍ خَلَقَهُۥ | مِن نُّطۡفَةٍ خَلَقَهُۥ فَقَدَّرَهُۥ | La question, puis sa réponse. |
| `p-80-33-37` | 'Abasa, 33 à 37 | فَإِذَا جَآءَتِ ٱلصَّآخَّةُ | … لِكُلِّ ٱمۡرِيࣲٕ مِّنۡهُمۡ يَوۡمَئِذࣲ شَأۡنࣱ يُغۡنِيهِ | « Quand… », puis ce qui arrive alors. |
| `p-81-1-14` | At-Takwîr, 1 à 14 | إِذَا ٱلشَّمۡسُ كُوِّرَتۡ | … عَلِمَتۡ نَفۡسࣱ مَّآ أَحۡضَرَتۡ | « Quand… », douze fois, puis la réponse : « chaque âme saura… ». |
| `p-81-15-19` | At-Takwîr, 15 à 19 | فَلَآ أُقۡسِمُ بِٱلۡخُنَّسِ | … إِنَّهُۥ لَقَوۡلُ رَسُولࣲ كَرِيمࣲ | Les serments, puis ce qu'ils affirment. |
| `p-82-1-5` | Al-Infitâr, 1 à 5 | إِذَا ٱلسَّمَآءُ ٱنفَطَرَتۡ | … عَلِمَتۡ نَفۡسࣱ مَّا قَدَّمَتۡ وَأَخَّرَتۡ | « Quand… », quatre fois, puis la réponse. |
| `p-82-6-7` | Al-Infitâr, 6 à 7 | يَٰٓأَيُّهَا ٱلۡإِنسَٰنُ مَا غَرَّكَ بِرَبِّكَ ٱلۡكَرِيمِ | ٱلَّذِي خَلَقَكَ فَسَوَّىٰكَ فَعَدَلَكَ | Une seule question, sur deux versets. |
| `p-82-17-19` | Al-Infitâr, 17 à 19 | وَمَآ أَدۡرَىٰكَ مَا يَوۡمُ ٱلدِّينِ | … يَوۡمَ لَا تَمۡلِكُ نَفۡسࣱ لِّنَفۡسࣲ شَيۡـࣰٔاۖ وَٱلۡأَمۡرُ يَوۡمَئِذࣲ لِّلَّهِ | La question, posée deux fois, puis sa réponse. |
| `p-83-1-3` | Al-Mutaffifîn, 1 à 3 | وَيۡلࣱ لِّلۡمُطَفِّفِينَ | … وَإِذَا كَالُوهُمۡ أَو وَّزَنُوهُمۡ يُخۡسِرُونَ | Une seule phrase : quand ils reçoivent, puis quand ils donnent. |
| `p-83-4-6` | Al-Mutaffifîn, 4 à 6 | أَلَا يَظُنُّ أُوْلَٰٓئِكَ أَنَّهُم مَّبۡعُوثُونَ | … يَوۡمَ يَقُومُ ٱلنَّاسُ لِرَبِّ ٱلۡعَٰلَمِينَ | « Ressuscités », puis pour quel Jour. |
| `p-83-8-9` | Al-Mutaffifîn, 8 à 9 | وَمَآ أَدۡرَىٰكَ مَا سِجِّينࣱ | كِتَٰبࣱ مَّرۡقُومࣱ | La question, puis sa réponse. |
| `p-83-13-14` | Al-Mutaffifîn, 13 à 14 | إِذَا تُتۡلَىٰ عَلَيۡهِ ءَايَٰتُنَا قَالَ أَسَٰطِيرُ ٱلۡأَوَّلِينَ | كَلَّاۖ بَلۡۜ رَانَ عَلَىٰ قُلُوبِهِم مَّا كَانُواْ يَكۡسِبُونَ | Un propos faux, puis ce qui lui répond. |
| `p-83-19-20` | Al-Mutaffifîn, 19 à 20 | وَمَآ أَدۡرَىٰكَ مَا عِلِّيُّونَ | كِتَٰبࣱ مَّرۡقُومࣱ | La question, puis sa réponse. |
| `p-84-1-5` | Al-Inshiqâq, 1 à 5 | إِذَا ٱلسَّمَآءُ ٱنشَقَّتۡ | … وَأَذِنَتۡ لِرَبِّهَا وَحُقَّتۡ | « Quand… », sur cinq versets. |
| `p-84-14-15` | Al-Inshiqâq, 14 à 15 | إِنَّهُۥ ظَنَّ أَن لَّن يَحُورَ | بَلَىٰٓۚ إِنَّ رَبَّهُۥ كَانَ بِهِۦ بَصِيرࣰا | Une pensée fausse, puis ce qui lui répond. |
| `p-84-16-19` | Al-Inshiqâq, 16 à 19 | فَلَآ أُقۡسِمُ بِٱلشَّفَقِ | … لَتَرۡكَبُنَّ طَبَقًا عَن طَبَقࣲ | Les serments, puis ce qu'ils affirment. |
| `p-84-24-25` | Al-Inshiqâq, 24 à 25 | فَبَشِّرۡهُم بِعَذَابٍ أَلِيمٍ | إِلَّا ٱلَّذِينَ ءَامَنُواْ وَعَمِلُواْ ٱلصَّٰلِحَٰتِ لَهُمۡ أَجۡرٌ غَيۡرُ مَمۡنُونِۭ | L'annonce, puis son exception. |
| `p-85-1-4` | Al-Burûj, 1 à 4 | وَٱلسَّمَآءِ ذَاتِ ٱلۡبُرُوجِ | … قُتِلَ أَصۡحَٰبُ ٱلۡأُخۡدُودِ | Les serments, puis la phrase qui les suit. |
| `p-85-17-18` | Al-Burûj, 17 à 18 | هَلۡ أَتَىٰكَ حَدِيثُ ٱلۡجُنُودِ | فِرۡعَوۡنَ وَثَمُودَ | La question, puis sa réponse. |
| `p-86-1-4` | At-Târiq, 1 à 4 | وَٱلسَّمَآءِ وَٱلطَّارِقِ | … إِن كُلُّ نَفۡسࣲ لَّمَّا عَلَيۡهَا حَافِظࣱ | Les serments, puis ce qu'ils affirment. |
| `p-86-5-6` | At-Târiq, 5 à 6 | فَلۡيَنظُرِ ٱلۡإِنسَٰنُ مِمَّ خُلِقَ | خُلِقَ مِن مَّآءࣲ دَافِقࣲ | La question, puis sa réponse. |
| `p-86-9-10` | At-Târiq, 9 à 10 | يَوۡمَ تُبۡلَى ٱلسَّرَآئِرُ | فَمَا لَهُۥ مِن قُوَّةࣲ وَلَا نَاصِرࣲ | « Le jour où… », puis ce qui arrive ce jour-là. |
| `p-86-11-13` | At-Târiq, 11 à 13 | وَٱلسَّمَآءِ ذَاتِ ٱلرَّجۡعِ | … إِنَّهُۥ لَقَوۡلࣱ فَصۡلࣱ | Les serments, puis ce qu'ils affirment. |
| `p-87-6-7` | Al-A'lâ, 6 à 7 | سَنُقۡرِئُكَ فَلَا تَنسَىٰٓ | إِلَّا مَا شَآءَ ٱللَّهُۚ إِنَّهُۥ يَعۡلَمُ ٱلۡجَهۡرَ وَمَا يَخۡفَىٰ | La promesse, puis son exception. |
| `p-88-1-2` | Al-Ghâshiya, 1 à 2 | هَلۡ أَتَىٰكَ حَدِيثُ ٱلۡغَٰشِيَةِ | وُجُوهࣱ يَوۡمَئِذٍ خَٰشِعَةٌ | La question, puis ce qu'elle annonce. |
| `p-88-17-20` | Al-Ghâshiya, 17 à 20 | أَفَلَا يَنظُرُونَ إِلَى ٱلۡإِبِلِ كَيۡفَ خُلِقَتۡ | … وَإِلَى ٱلۡأَرۡضِ كَيۡفَ سُطِحَتۡ | Une seule question, sur quatre versets. |
| `p-88-22-24` | Al-Ghâshiya, 22 à 24 | لَّسۡتَ عَلَيۡهِم بِمُصَيۡطِرٍ | … فَيُعَذِّبُهُ ٱللَّهُ ٱلۡعَذَابَ ٱلۡأَكۡبَرَ | La phrase, puis son exception, jusqu'au bout. |
| `p-89-1-5` | Al-Fajr, 1 à 5 | وَٱلۡفَجۡرِ | … هَلۡ فِي ذَٰلِكَ قَسَمࣱ لِّذِي حِجۡرٍ | Les serments, puis la question qui les ferme. |
| `p-89-16-17` | Al-Fajr, 16 à 17 | وَأَمَّآ إِذَا مَا ٱبۡتَلَىٰهُ فَقَدَرَ عَلَيۡهِ رِزۡقَهُۥ فَيَقُولُ رَبِّيٓ أَهَٰنَنِ | كَلَّاۖ بَل لَّا تُكۡرِمُونَ ٱلۡيَتِيمَ | Un propos, puis le « non » qui lui répond. |
| `p-89-21-23` | Al-Fajr, 21 à 23 | كَلَّآۖ إِذَا دُكَّتِ ٱلۡأَرۡضُ دَكࣰّا دَكࣰّا | … وَجِاْيٓءَ يَوۡمَئِذِۭ بِجَهَنَّمَۚ يَوۡمَئِذࣲ يَتَذَكَّرُ ٱلۡإِنسَٰنُ وَأَنَّىٰ لَهُ ٱلذِّكۡرَىٰ | « Quand… », puis ce qui arrive alors. |
| `p-89-27-28` | Al-Fajr, 27 à 28 | يَٰٓأَيَّتُهَا ٱلنَّفۡسُ ٱلۡمُطۡمَئِنَّةُ | ٱرۡجِعِيٓ إِلَىٰ رَبِّكِ رَاضِيَةࣰ مَّرۡضِيَّةࣰ | L'appel, puis ce qu'il demande. |
| `p-90-1-4` | Al-Balad, 1 à 4 | لَآ أُقۡسِمُ بِهَٰذَا ٱلۡبَلَدِ | … لَقَدۡ خَلَقۡنَا ٱلۡإِنسَٰنَ فِي كَبَدٍ | Les serments, puis ce qu'ils affirment. |
| `p-90-12-16` | Al-Balad, 12 à 16 | وَمَآ أَدۡرَىٰكَ مَا ٱلۡعَقَبَةُ | … أَوۡ مِسۡكِينࣰا ذَا مَتۡرَبَةࣲ | La question, puis toute sa réponse. |
| `p-91-1-9` | Ash-Shams, 1 à 9 | وَٱلشَّمۡسِ وَضُحَىٰهَا | … قَدۡ أَفۡلَحَ مَن زَكَّىٰهَا | Les serments, puis ce qu'ils affirment. |
| `p-92-1-4` | Al-Layl, 1 à 4 | وَٱلَّيۡلِ إِذَا يَغۡشَىٰ | … إِنَّ سَعۡيَكُمۡ لَشَتَّىٰ | Les serments, puis ce qu'ils affirment. |
| `p-92-19-20` | Al-Layl, 19 à 20 | وَمَا لِأَحَدٍ عِندَهُۥ مِن نِّعۡمَةࣲ تُجۡزَىٰٓ | إِلَّا ٱبۡتِغَآءَ وَجۡهِ رَبِّهِ ٱلۡأَعۡلَىٰ | La phrase, puis son exception. |
| `p-93-1-3` | Ad-Duhâ, 1 à 3 | وَٱلضُّحَىٰ | … مَا وَدَّعَكَ رَبُّكَ وَمَا قَلَىٰ | Les serments, puis ce qu'ils affirment. |
| `p-95-1-4` | At-Tîn, 1 à 4 | وَٱلتِّينِ وَٱلزَّيۡتُونِ | … لَقَدۡ خَلَقۡنَا ٱلۡإِنسَٰنَ فِيٓ أَحۡسَنِ تَقۡوِيمࣲ | Les serments, puis ce qu'ils affirment. |
| `p-95-5-6` | At-Tîn, 5 à 6 | ثُمَّ رَدَدۡنَٰهُ أَسۡفَلَ سَٰفِلِينَ | إِلَّا ٱلَّذِينَ ءَامَنُواْ وَعَمِلُواْ ٱلصَّٰلِحَٰتِ فَلَهُمۡ أَجۡرٌ غَيۡرُ مَمۡنُونࣲ | La phrase, puis son exception. |
| `p-96-9-10` | Al-'Alaq, 9 à 10 | أَرَءَيۡتَ ٱلَّذِي يَنۡهَىٰ | عَبۡدًا إِذَا صَلَّىٰٓ | « Celui qui empêche… », puis qui il empêche. |
| `p-96-11-14` | Al-'Alaq, 11 à 14 | أَرَءَيۡتَ إِن كَانَ عَلَى ٱلۡهُدَىٰٓ | … أَلَمۡ يَعۡلَم بِأَنَّ ٱللَّهَ يَرَىٰ | « Si… », puis la question qui suit. |
| `p-97-2-3` | Al-Qadr, 2 à 3 | وَمَآ أَدۡرَىٰكَ مَا لَيۡلَةُ ٱلۡقَدۡرِ | لَيۡلَةُ ٱلۡقَدۡرِ خَيۡرࣱ مِّنۡ أَلۡفِ شَهۡرࣲ | La question, puis sa réponse. |
| `p-99-1-4` | Az-Zalzalah, 1 à 4 | إِذَا زُلۡزِلَتِ ٱلۡأَرۡضُ زِلۡزَالَهَا | … يَوۡمَئِذࣲ تُحَدِّثُ أَخۡبَارَهَا | « Quand… », puis ce qui arrive alors. |
| `p-100-1-6` | Al-'Âdiyât, 1 à 6 | وَٱلۡعَٰدِيَٰتِ ضَبۡحࣰا | … إِنَّ ٱلۡإِنسَٰنَ لِرَبِّهِۦ لَكَنُودࣱ | Les serments, puis ce qu'ils affirment. |
| `p-100-9-11` | Al-'Âdiyât, 9 à 11 | أَفَلَا يَعۡلَمُ إِذَا بُعۡثِرَ مَا فِي ٱلۡقُبُورِ | … إِنَّ رَبَّهُم بِهِمۡ يَوۡمَئِذࣲ لَّخَبِيرُۢ | « Quand… », puis ce qui arrive alors. |
| `p-101-1-4` | Al-Qâri'a, 1 à 4 | ٱلۡقَارِعَةُ | … يَوۡمَ يَكُونُ ٱلنَّاسُ كَٱلۡفَرَاشِ ٱلۡمَبۡثُوثِ | La question, puis sa réponse : « le jour où… ». |
| `p-101-10-11` | Al-Qâri'a, 10 à 11 | وَمَآ أَدۡرَىٰكَ مَا هِيَهۡ | نَارٌ حَامِيَةُۢ | La question, puis sa réponse. |
| `p-103-1-3` | Al-'Asr, 1 à 3 | وَٱلۡعَصۡرِ | … إِلَّا ٱلَّذِينَ ءَامَنُواْ وَعَمِلُواْ ٱلصَّٰلِحَٰتِ وَتَوَاصَوۡاْ بِٱلۡحَقِّ وَتَوَاصَوۡاْ بِٱلصَّبۡرِ | Le serment, ce qu'il affirme, puis l'exception. |
| `p-104-5-6` | Al-Humaza, 5 à 6 | وَمَآ أَدۡرَىٰكَ مَا ٱلۡحُطَمَةُ | نَارُ ٱللَّهِ ٱلۡمُوقَدَةُ | La question, puis sa réponse. |
| `p-107-1-2` | Al-Mâ'ûn, 1 à 2 | أَرَءَيۡتَ ٱلَّذِي يُكَذِّبُ بِٱلدِّينِ | فَذَٰلِكَ ٱلَّذِي يَدُعُّ ٱلۡيَتِيمَ | La question, puis sa réponse. |
| `p-107-4-5` | Al-Mâ'ûn, 4 à 5 | فَوَيۡلࣱ لِّلۡمُصَلِّينَ | ٱلَّذِينَ هُمۡ عَن صَلَاتِهِمۡ سَاهُونَ | « Malheur à ceux qui prient » : jamais sans la suite. |
| `p-109-1-2` | Al-Kâfirûn, 1 à 2 | قُلۡ يَٰٓأَيُّهَا ٱلۡكَٰفِرُونَ | لَآ أَعۡبُدُ مَا تَعۡبُدُونَ | L'appel, puis ce qu'on dit. |
| `p-110-1-3` | An-Nasr, 1 à 3 | إِذَا جَآءَ نَصۡرُ ٱللَّهِ وَٱلۡفَتۡحُ | … فَسَبِّحۡ بِحَمۡدِ رَبِّكَ وَٱسۡتَغۡفِرۡهُۚ إِنَّهُۥ كَانَ تَوَّابَۢا | « Quand… », puis ce qui arrive alors. |
| `p-113-1-2` | Al-Falaq, 1 à 2 | قُلۡ أَعُوذُ بِرَبِّ ٱلۡفَلَقِ | مِن شَرِّ مَا خَلَقَ | La protection demandée, puis contre quoi. |
| `p-114-1-4` | An-Nâs, 1 à 4 | قُلۡ أَعُوذُ بِرَبِّ ٱلنَّاسِ | … مِن شَرِّ ٱلۡوَسۡوَاسِ ٱلۡخَنَّاسِ | La protection demandée, puis contre quoi. |

Bouton de fin : « J'ai vu ces pages » (`relu-pages`).

## Les lignes qui finissent sur un petit mot : dix-neuf, au lieu de quatorze

**Six nouvelles.** « Les pages finissent mieux qu'avant ; ces lignes-ci, un peu moins bien. »

| Clé | Où | La ligne | La suite | La raison |
| :--- | :--- | :--- | :--- | :--- |
| `l-83-2-enfants-14` | Al-Mutaffifîn, 83:2. 6 à 13 ans, page 41 | ٱلَّذِينَ | إِذَا ٱكۡتَالُواْ عَلَى ٱلنَّاسِ … | Sinon, la ligne d'après ne tiendrait pas. |
| `l-86-4-enfants-15` | At-Târiq, 86:4. 6 à 13 ans, page 63 | إِن كُلُّ | نَفۡسࣲ لَّمَّا عَلَيۡهَا حَافِظࣱ | Sinon, la ligne d'après ne tiendrait pas. |
| `l-88-18-enfants-16` | Al-Ghâshiya, 88:18. 6 à 13 ans, page 75 | وَإِلَى | ٱلسَّمَآءِ كَيۡفَ رُفِعَتۡ | Sinon, la ligne d'après ne tiendrait pas. |
| `l-88-19-enfants-17` | Al-Ghâshiya, 88:19. 6 à 13 ans, page 75 | وَإِلَى ٱلۡجِبَالِ كَيۡفَ | نُصِبَتۡ | Sinon, la ligne aurait un grand trou. |
| `l-86-4-adolescents-18` | At-Târiq, 86:4. 14 à 17 ans, page 51 | إِن كُلُّ | نَفۡسࣲ لَّمَّا عَلَيۡهَا حَافِظࣱ | Sinon, la ligne d'après ne tiendrait pas. |
| `l-81-5-adultes-19` | At-Takwîr, 81:5. Adultes, page 17 | وَإِذَا | ٱلۡوُحُوشُ حُشِرَتۡ | Sinon, la ligne aurait un grand trou. |

**Treize déjà sur la page.** Leur clé et leur raison ne changent pas ; leur page, si.

| Clé | Où | La ligne | La suite | La raison |
| :--- | :--- | :--- | :--- | :--- |
| `l-78-2-enfants-0` | An-Naba', 78:2. 6 à 13 ans, page 4 | عَنِ | ٱلنَّبَإِ ٱلۡعَظِيمِ | Sur la page que vous avez choisie. |
| `l-78-3-enfants-1` | An-Naba', 78:3. 6 à 13 ans, page 4 | ٱلَّذِي | هُمۡ فِيهِ مُخۡتَلِفُونَ | Sur la page que vous avez choisie. |
| `l-83-12-enfants-2` | Al-Mutaffifîn, 83:12. 6 à 13 ans, page 43 | وَمَا يُكَذِّبُ بِهِۦٓ إِلَّا | كُلُّ مُعۡتَدٍ أَثِيمٍ | « Sauf » reste avec ce qui est nié : l'élève entend que la suite vient. |
| `l-85-8-enfants-3` | Al-Burûj, 85:8. 6 à 13 ans, page 58 | وَمَا نَقَمُواْ مِنۡهُمۡ إِلَّآ | أَن يُؤۡمِنُواْ بِٱللَّهِ ٱلۡعَزِيزِ … | « Sauf » reste avec ce qui est nié : l'élève entend que la suite vient. |
| `l-86-8-enfants-4` | At-Târiq, 86:8. 6 à 13 ans, page 64 | إِنَّهُۥ | عَلَىٰ رَجۡعِهِۦ لَقَادِرࣱ | Sinon, la ligne finirait sur « sur », ce qui est pire. |
| `l-88-6-enfants-5` | Al-Ghâshiya, 88:6. 6 à 13 ans, page 73 | لَّيۡسَ لَهُمۡ طَعَامٌ إِلَّا | مِن ضَرِيعࣲ | « Sauf » reste avec ce qui est nié : l'élève entend que la suite vient. |
| `l-92-4-enfants-7` | Al-Layl, 92:4. 6 à 13 ans, page 92 | إِنَّ | سَعۡيَكُمۡ لَشَتَّىٰ | Sinon, la ligne aurait un grand trou. |
| `l-98-4-enfants-8` | Al-Bayyina, 98:4. 6 à 13 ans, page 109 | وَمَا تَفَرَّقَ ٱلَّذِينَ أُوتُواْ | ٱلۡكِتَٰبَ إِلَّا مِنۢ بَعۡدِ … | Un long verset, sur une seule page : partout ailleurs, la coupe serait pire. |
| `l-98-4-enfants-9` | Al-Bayyina, 98:4. 6 à 13 ans, page 109 | ٱلۡكِتَٰبَ إِلَّا مِنۢ بَعۡدِ | مَا جَآءَتۡهُمُ ٱلۡبَيِّنَةُ | Un long verset, sur une seule page : partout ailleurs, la coupe serait pire. |
| `l-88-6-adolescents-10` | Al-Ghâshiya, 88:6. 14 à 17 ans, page 58 | لَّيۡسَ لَهُمۡ طَعَامٌ إِلَّا | مِن ضَرِيعࣲ | « Sauf » reste avec ce qui est nié : l'élève entend que la suite vient. |
| `l-98-4-adolescents-11` | Al-Bayyina, 98:4. 14 à 17 ans, page 89 | وَمَا تَفَرَّقَ | ٱلَّذِينَ أُوتُواْ ٱلۡكِتَٰبَ إِلَّا … | Un long verset, sur une seule page : partout ailleurs, la coupe serait pire. |
| `l-98-4-adolescents-12` | Al-Bayyina, 98:4. 14 à 17 ans, page 89 | ٱلَّذِينَ أُوتُواْ ٱلۡكِتَٰبَ إِلَّا | مِنۢ بَعۡدِ مَا جَآءَتۡهُمُ … | « Sauf » reste avec ce qui est nié : l'élève entend que la suite vient. |
| `l-98-4-adultes-13` | Al-Bayyina, 98:4. Adultes, page 56 | وَمَا تَفَرَّقَ ٱلَّذِينَ أُوتُواْ ٱلۡكِتَٰبَ إِلَّا | مِنۢ بَعۡدِ مَا جَآءَتۡهُمُ … | « Sauf » reste avec ce qui est nié : l'élève entend que la suite vient. |

## Les textes corrigés

Trois textes de la page ne sont plus vrais avec #1120.

**1. Dans « Vos réponses du 23 décembre »** (clé `d-pauses`, qui ne change pas)

|  | Avant | Maintenant |
| :--- | :--- | :--- |
| Titre | Quatre pages qui finissent dans un verset | Trois pages qui finissent dans un verset |
| Réponse | À un signe d'arrêt du Mushaf | À un signe d'arrêt du Mushaf |
| Fait | Juz 'Amma en grands mots, chez les enfants : An-Naba' 38, Al-Burûj 9, Al-Fajr 23, Al-Bayyina 8. Partout ailleurs, une page finit avec un verset. | Juz 'Amma en grands mots, chez les enfants : An-Naba' 38, Al-Burûj 9, Al-Bayyina 8. Partout ailleurs, une page finit avec un verset. |

**2. Dans « Les sourates courtes »** (clé `d-tournent`, qui ne change pas)

|  | Avant | Maintenant |
| :--- | :--- | :--- |
| Titre | Six pages qui tournent entre deux versets liés | Six pages qui tournaient entre deux versets liés |
| Réponse | Rien n'est changé | Quatre sont corrigées |
| Fait | La page finit avec un verset, comme toujours, mais son sens continue au verset suivant : At-Takâthur 5, Az-Zalzalah 4, At-Târiq 9, 'Abasa 18, Al-Inchiqâq 14 et Al-Mutaffifîn 4. Les six chez les enfants ; deux chez les adolescents, deux chez les adultes. | At-Târiq 9, 'Abasa 18, Al-Inchiqâq 14 et Al-Mutaffifîn 4 sont maintenant sur la même page que leur suite. Deux finissent encore une page. Az-Zalzalah 4, chez les enfants : la phrase est complète, le verset 5 dit seulement pourquoi. Et At-Takâthur 5 : c'est à confirmer, dans « Les pages de Juz 'Amma ». |

**3. Dans « Les sourates courtes »** (clé `d-suites`, qui ne change pas)

|  | Avant | Maintenant |
| :--- | :--- | :--- |
| Titre | Deux suites trop longues pour une page | Deux suites trop longues pour une page |
| Réponse | La page tourne avant la réponse | Moins de coupes, et mieux placées |
| Fait | At-Takwîr, 1 à 14 : après le verset 6, dans les trois tailles. Ach-Chams, 1 à 9 : après le verset 5, dans les deux plus grandes. Partout ailleurs, « quand… » et sa réponse sont sur la même page. 'Abasa 11 et Al-'Alaq 9 ne finissent plus une page. | At-Takwîr, 1 à 14 : la page tourne après le verset 6, chez les enfants et les adolescents. Ach-Chams, 1 à 9 : après le verset 6 aussi, chez les enfants seulement. Dans les autres tailles, elles sont entières. L'image est dans « Les pages de Juz 'Amma ». |
