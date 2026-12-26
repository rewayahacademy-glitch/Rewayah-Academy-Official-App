/**
 * Les paroles à dire, copiées telles quelles de `docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md` (page/construire.mjs vérifie que chaque
 * mot arabe s'y trouve, sinon la page ne se construit pas). Une seule par moment : on débute (directeur, 22/12/2026).
 * `fois` : combien de fois on la dit dans le geste ; `quand` : à quel moment. Apprendre une parole, c'est la répéter autant qu'on veut : cela n'a
 * rien à voir avec `fois`, et l'écran le dit. « | » : là où une longue parole se coupe pour s'apprendre en deux morceaux (dans l'arabe, c'est la virgule).
 */
export type Parole = { ar: string; tr: string; fr: string; fois: number; quand: string; /** Comment on la nomme à l'enseignant, dans « À renforcer ». */ nom: string };
export const PAROLES = {
  bismillah: { ar: "بِسْمِ اللَّهِ", tr: "Bismillâh", fr: "Au nom d'Allah.", fois: 1, quand: "Au début des ablutions, une fois.", nom: "« au nom d'Allah »" },
  attestation: { ar: "أَشْهَدُ أَنْ لَا إِلَٰهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، وَأَشْهَدُ أَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُولُهُ", tr: "Ash-hadu an lâ ilâha illa-llâhu wahdahu lâ sharîka lah, | wa ash-hadu anna Muhammadan 'abduhu wa rasûluh", fr: "J'atteste qu'il n'y a de divinité digne d'être adorée qu'Allah, seul, sans associé, | et j'atteste que Muhammad est Son serviteur et Son messager.", fois: 1, quand: "À la fin des ablutions, une fois.", nom: "l'attestation" },
  tawwabin: { ar: "اللَّهُمَّ اجْعَلْنِي مِنَ التَّوَّابِينَ، وَاجْعَلْنِي مِنَ الْمُتَطَهِّرِينَ", tr: "Allâhumma-j'alnî mina-t-tawwâbîn, | wa-j'alnî mina-l-mutatahhirîn", fr: "Ô Allah, fais de moi l'un de ceux qui se repentent souvent, | et fais de moi l'un de ceux qui se purifient.", fois: 1, quand: "Après l'attestation, une fois.", nom: "« fais de moi l'un de ceux qui se repentent »" },
  takbir: { ar: "اللَّهُ أَكْبَرُ", tr: "Allâhu akbar", fr: "Allah est le plus grand.", fois: 1, quand: "Pour entrer dans la prière, une fois.", nom: "« Allah est le plus grand »" },
  ruku: { ar: "سُبْحَانَ رَبِّيَ الْعَظِيمِ", tr: "Subhâna rabbiya-l-'azîm", fr: "Gloire à mon Seigneur, l'Immense.", fois: 3, quand: "Quand on est incliné, trois fois.", nom: "la parole de l'inclinaison" },
  leve: { ar: "سَمِعَ اللَّهُ لِمَنْ حَمِدَهُ", tr: "Sami'a-llâhu liman hamidah", fr: "Allah entend celui qui Le loue.", fois: 1, quand: "En se redressant, quand on prie seul, ou qu'on est l'imam.", nom: "la parole du redressement" },
  louange: { ar: "رَبَّنَا وَلَكَ الْحَمْدُ", tr: "Rabbanâ wa laka-l-hamd", fr: "Notre Seigneur, à Toi la louange.", fois: 1, quand: "Une fois debout.", nom: "la louange" },
  sujud: { ar: "سُبْحَانَ رَبِّيَ الْأَعْلَى", tr: "Subhâna rabbiya-l-a'lâ", fr: "Gloire à mon Seigneur, le Très-Haut.", fois: 3, quand: "Quand on est prosterné, trois fois.", nom: "la parole de la prosternation" },
  pardon: { ar: "رَبِّ اغْفِرْ لِي", tr: "Rabbi-ghfir lî", fr: "Seigneur, pardonne-moi.", fois: 3, quand: "Assis entre les deux prosternations, souvent trois fois.", nom: "« Seigneur, pardonne-moi »" },
  salut: { ar: "السَّلَامُ عَلَيْكُمْ وَرَحْمَةُ اللَّهِ", tr: "As-salâmu 'alaykum wa rahmatu-llâh", fr: "Que la paix soit sur vous, ainsi que la miséricorde d'Allah.", fois: 2, quand: "Pour finir la prière : à droite, puis à gauche.", nom: "le salut" },
} as const satisfies Record<string, Parole>;
export type NomParole = keyof typeof PAROLES;
