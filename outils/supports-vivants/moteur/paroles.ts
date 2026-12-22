/**
 * Les paroles à dire, copiées telles quelles de `docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md` (page/construire.mjs vérifie que chaque
 * mot arabe s'y trouve, sinon la page ne se construit pas). Une seule par moment : on débute (directeur, 22/12/2026).
 */
export type Parole = { ar: string; tr: string; fr: string; fois: number };
export const PAROLES = {
  bismillah: { ar: "بِسْمِ اللَّهِ", tr: "Bismillâh", fr: "Au nom d'Allah.", fois: 1 },
  attestation: { ar: "أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، وَأَشْهَدُ أَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُولُهُ", tr: "Ash-hadu an lâ ilâha illa-llâhu wahdahu lâ sharîka lah, wa ash-hadu anna Muhammadan 'abduhu wa rasûluh", fr: "J'atteste qu'il n'y a de divinité digne d'être adorée qu'Allah, seul, sans associé, et j'atteste que Muhammad est Son serviteur et Son messager.", fois: 1 },
  takbir: { ar: "اللَّهُ أَكْبَرُ", tr: "Allâhu akbar", fr: "Allah est le plus grand.", fois: 1 },
  ruku: { ar: "سُبْحَانَ رَبِّيَ الْعَظِيمِ", tr: "Subhâna rabbiya-l-'azîm", fr: "Gloire à mon Seigneur, le Très Grand.", fois: 3 },
  leve: { ar: "سَمِعَ اللَّهُ لِمَنْ حَمِدَهُ", tr: "Sami'a-llâhu liman hamidah", fr: "Allah entend celui qui Le loue.", fois: 1 },
  louange: { ar: "رَبَّنَا وَلَكَ الْحَمْدُ", tr: "Rabbanâ wa laka-l-hamd", fr: "Notre Seigneur, à Toi la louange.", fois: 1 },
  sujud: { ar: "سُبْحَانَ رَبِّيَ الْأَعْلَى", tr: "Subhâna rabbiya-l-a'lâ", fr: "Gloire à mon Seigneur, le Très Haut.", fois: 3 },
  pardon: { ar: "رَبِّ اغْفِرْ لِي", tr: "Rabbi-ghfir lî", fr: "Seigneur, pardonne-moi.", fois: 3 },
  salut: { ar: "السَّلَامُ عَلَيْكُمْ وَرَحْمَةُ اللَّهِ", tr: "As-salâmu 'alaykum wa rahmatu-llâh", fr: "Que la paix soit sur vous, ainsi que la miséricorde d'Allah.", fois: 2 },
} as const satisfies Record<string, Parole>;
export type NomParole = keyof typeof PAROLES;
