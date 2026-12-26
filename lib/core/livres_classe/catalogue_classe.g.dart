// GENERE par outils/supports-classe/livres-application.js : ne pas modifier a la main.
// Fichiers : web/livres/classe-*.json. Empreintes, tailles et nombres de pages
// relus sur les fichiers par test/core/livres_classe/catalogue_classe_test.dart.

import '../livres/ressource_livre.dart';
import 'livre_classe.dart' show FichierLivre, PartieLivre;

/// Les fichiers des livres de classe : un par partie et par taille ; pour un
/// livre dessine, un par taille et par personne.
const Map<String, FichierLivre> fichiersLivresClasse = <String, FichierLivre>{
  'coran-enfants': FichierLivre(
    premier: 1,
    pages: 139,
    ressource: RessourceLivre(
      id: 'classe/coran-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-coran-enfants-de3d60c8.json'),
      empreinte:
          'de3d60c835a15791da82789ae640be9ef15d1f7fdc9cc545cfb236607e0e6f4e',
      taille: 245591,
    ),
  ),
  'coran-adolescents': FichierLivre(
    premier: 1,
    pages: 113,
    ressource: RessourceLivre(
      id: 'classe/coran-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-coran-adolescents-d2d2952e.json'),
      empreinte:
          'd2d2952e64048647306dba48281ed7f25ba13611e6b1d3f0e168833f68fb788b',
      taille: 233319,
    ),
  ),
  'coran-adultes': FichierLivre(
    premier: 1,
    pages: 75,
    ressource: RessourceLivre(
      id: 'classe/coran-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-coran-adultes-56a9c4be.json'),
      empreinte:
          '56a9c4be88e1225b5889193c926094114597f3d1ff00ab2b11bc18b5f7001039',
      taille: 222804,
    ),
  ),
  'lettres-enfants': FichierLivre(
    premier: 1,
    pages: 32,
    ressource: RessourceLivre(
      id: 'classe/lettres-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lettres-enfants-e0bee9dd.json'),
      empreinte:
          'e0bee9dd17216390d7b38e8e22a292110d7d02af0f391e16e10ab6cd498af81e',
      taille: 103921,
    ),
  ),
  'lettres-adolescents': FichierLivre(
    premier: 1,
    pages: 28,
    ressource: RessourceLivre(
      id: 'classe/lettres-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lettres-adolescents-0cae3a7e.json'),
      empreinte:
          '0cae3a7ef0998bdd1622d623857f20d76ab12cba56891db6007c18a945900a03',
      taille: 101237,
    ),
  ),
  'lettres-adultes': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/lettres-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lettres-adultes-4b3fd398.json'),
      empreinte:
          '4b3fd39833bc9efbfe4185dddde90eacd189adcdd1dd7698b7e4c72c029baab4',
      taille: 96768,
    ),
  ),
  'voyelles-enfants': FichierLivre(
    premier: 33,
    pages: 79,
    ressource: RessourceLivre(
      id: 'classe/voyelles-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-voyelles-enfants-fd690659.json'),
      empreinte:
          'fd690659279b361f82e55b7f9d533e8e54ee086ceec522b850f2ad27cd999ea9',
      taille: 169564,
    ),
  ),
  'voyelles-adolescents': FichierLivre(
    premier: 29,
    pages: 73,
    ressource: RessourceLivre(
      id: 'classe/voyelles-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-voyelles-adolescents-7ad5142b.json'),
      empreinte:
          '7ad5142b8ce7b53e4d4e2ea9bb73cf240bdb3432b3d73200be112241d661986c',
      taille: 163130,
    ),
  ),
  'voyelles-adultes': FichierLivre(
    premier: 28,
    pages: 67,
    ressource: RessourceLivre(
      id: 'classe/voyelles-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-voyelles-adultes-3ad93565.json'),
      empreinte:
          '3ad93565c61f3eb5afbb6c896deb405f14a7c80884320f092a2aae3a93fd1c27',
      taille: 158508,
    ),
  ),
  'lecture-enfants': FichierLivre(
    premier: 112,
    pages: 42,
    ressource: RessourceLivre(
      id: 'classe/lecture-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-enfants-36ce9b24.json'),
      empreinte:
          '36ce9b24aead60940a300380d5de38fdba0c8aea1b4b6ee8e3216d9c79d612eb',
      taille: 78294,
    ),
  ),
  'lecture-adolescents': FichierLivre(
    premier: 102,
    pages: 38,
    ressource: RessourceLivre(
      id: 'classe/lecture-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-adolescents-9d51c1c2.json'),
      empreinte:
          '9d51c1c2abe59d9dbfe9e89b900ab4ee1374cf595f3f1d0de619ae8eaa89ec8a',
      taille: 77843,
    ),
  ),
  'lecture-adultes': FichierLivre(
    premier: 95,
    pages: 34,
    ressource: RessourceLivre(
      id: 'classe/lecture-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-adultes-c90d16df.json'),
      empreinte:
          'c90d16dfbf05d1fdb553c710058b656c59501adb1246b860380dfdea3fd266d0',
      taille: 76647,
    ),
  ),
  'sourates-enfants': FichierLivre(
    premier: 154,
    pages: 41,
    ressource: RessourceLivre(
      id: 'classe/sourates-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-enfants-6cee8ba0.json'),
      empreinte:
          '6cee8ba0420366c63dc938aee832cddcdfc1502bf5d620f80b451e95eabacc1b',
      taille: 85342,
    ),
  ),
  'sourates-adolescents': FichierLivre(
    premier: 140,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/sourates-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-adolescents-543c8b18.json'),
      empreinte:
          '543c8b1885fd3c2ddfbf7bad0bdf32788b3555ae96fb946a6c9cb1bd97ca9509',
      taille: 82650,
    ),
  ),
  'sourates-adultes': FichierLivre(
    premier: 129,
    pages: 30,
    ressource: RessourceLivre(
      id: 'classe/sourates-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-adultes-877f9378.json'),
      empreinte:
          '877f93782a62ef6b30c996bfde6c765e7dd80c8cc87051bbdd61edbae8b7c832',
      taille: 80405,
    ),
  ),
  'ablutions-enfants-h': FichierLivre(
    premier: 1,
    pages: 22,
    ressource: RessourceLivre(
      id: 'classe/ablutions-enfants-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-enfants-h-d10a97b4.json'),
      empreinte:
          'd10a97b406f52829af233e768120dc30a7f89eaefba8d5d1ed0182502dbaa0af',
      taille: 100432,
    ),
  ),
  'ablutions-enfants-f': FichierLivre(
    premier: 1,
    pages: 22,
    ressource: RessourceLivre(
      id: 'classe/ablutions-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-enfants-f-7c740592.json'),
      empreinte:
          '7c74059241c6e2ca417ccb8121487589d877faa34bbee4a4db8d9c2e86c67c64',
      taille: 101158,
    ),
  ),
  'ablutions-adolescents-h': FichierLivre(
    premier: 1,
    pages: 22,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adolescents-h-80247f77.json'),
      empreinte:
          '80247f776e38f43fea3715a1be71a09676c653cf5091101b6d1abc424de50bc7',
      taille: 98823,
    ),
  ),
  'ablutions-adolescents-f': FichierLivre(
    premier: 1,
    pages: 22,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adolescents-f-9e49b92d.json'),
      empreinte:
          '9e49b92d40036a53885b03aa67c4a96f6ea85bf30c8c189e61086420b873b678',
      taille: 99506,
    ),
  ),
  'ablutions-adultes-h': FichierLivre(
    premier: 1,
    pages: 22,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adultes-h-6c40ed8b.json'),
      empreinte:
          '6c40ed8be6ea0e05d8141943eb2b88632b70ad68b971c0887b083fe2fd8ac9af',
      taille: 97459,
    ),
  ),
  'ablutions-adultes-f': FichierLivre(
    premier: 1,
    pages: 22,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adultes-f-e09d6cbb.json'),
      empreinte:
          'e09d6cbb360adaa712a6b022bf8e3f12d665c4742b0022ee916cff6b3ac4a530',
      taille: 98164,
    ),
  ),
  'priere-enfants-h': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-enfants-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-enfants-h-db9ee543.json'),
      empreinte:
          'db9ee54309b31e5f7e424500d9dd5303f616d93046727d855f36b68b6ba8c8ee',
      taille: 147715,
    ),
  ),
  'priere-enfants-f': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-enfants-f-129efeef.json'),
      empreinte:
          '129efeef180325494021bccb7a0bdc713c1cc0cec641bacae3b550fd3f18a0c5',
      taille: 136731,
    ),
  ),
  'priere-adolescents-h': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adolescents-h-546847da.json'),
      empreinte:
          '546847da025b15210e8db7bec1f1d833dca6d02c9885fa7f699cd8da6d8217a3',
      taille: 144687,
    ),
  ),
  'priere-adolescents-f': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adolescents-f-7c7b4ff8.json'),
      empreinte:
          '7c7b4ff8aae5231bfe44ecd0ccd485a5a2fe1a6f33f5fb594d776010f32cc58e',
      taille: 133669,
    ),
  ),
  'priere-adultes-h': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adultes-h-bc840f0b.json'),
      empreinte:
          'bc840f0b095ddc9aab138ae206b9846e6a46c1956522588f1fc8599653b411bf',
      taille: 142090,
    ),
  ),
  'priere-adultes-f': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adultes-f-fbe34ee2.json'),
      empreinte:
          'fbe34ee2c7247d1885aa4ff47a7a863e921039cae2e3ddbddb6e1b447e890325',
      taille: 130768,
    ),
  ),
  'invocations-enfants-h': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-enfants-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-enfants-h-bd9a6bec.json'),
      empreinte:
          'bd9a6bec1ac5a03ef40678f4f2dc2c396933e073e462b6ec71ac362d0b7e39b8',
      taille: 126061,
    ),
  ),
  'invocations-enfants-f': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-enfants-f-a4e379c0.json'),
      empreinte:
          'a4e379c0e24c40d7fcb666f332825435e2fab7c5a5dac0b66acbc76c72a1f480',
      taille: 117803,
    ),
  ),
  'invocations-adolescents-h': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb(
        'livres/classe-invocations-adolescents-h-2bf3179a.json',
      ),
      empreinte:
          '2bf3179ac4968b62a0216e736ea34596d5f3f00512cbb145129953cdb5562962',
      taille: 124605,
    ),
  ),
  'invocations-adolescents-f': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb(
        'livres/classe-invocations-adolescents-f-21ea8b22.json',
      ),
      empreinte:
          '21ea8b223943477ce431ce2e6271a000a61dd3cf59a6ff5f7a3aeca886c8dc31',
      taille: 116353,
    ),
  ),
  'invocations-adultes-h': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-adultes-h-38a6265b.json'),
      empreinte:
          '38a6265b8da39c0e1a1dae6ce459afd0673aa58c1d250e62ded78f906ba7abc4',
      taille: 123130,
    ),
  ),
  'invocations-adultes-f': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-adultes-f-698e81cd.json'),
      empreinte:
          '698e81cd1b4e0236b64fdb0469ca8e6541db6f27185eb1bd8d3583a05be0e02b',
      taille: 114758,
    ),
  ),
};

/// Une place gardee dans « Apprendre a lire » avant le plan du 24/12/2026 : la
/// partie et le rang de son ancienne lecon dans la table, puis ceux de la
/// nouvelle. On ouvre la premiere page de la nouvelle : le meme sujet, jamais
/// plus loin que ce que l'eleve a deja lu. Une partie absente n'a pas change de
/// rangs, ou n'avait aucune page ouverte.
const Map<PartieLivre, Map<int, (PartieLivre, int)>> placesDuPlanDAvant =
    <PartieLivre, Map<int, (PartieLivre, int)>>{
      PartieLivre.lettres: <int, (PartieLivre, int)>{
        1: (PartieLivre.lettres, 5),
        2: (PartieLivre.lettres, 3),
        3: (PartieLivre.lettres, 3),
        4: (PartieLivre.lettres, 3),
        5: (PartieLivre.lettres, 3),
        6: (PartieLivre.lettres, 3),
        7: (PartieLivre.lettres, 3),
        8: (PartieLivre.lettres, 3),
        9: (PartieLivre.lettres, 3),
        10: (PartieLivre.lettres, 3),
        11: (PartieLivre.lettres, 3),
        12: (PartieLivre.lettres, 3),
        13: (PartieLivre.lettres, 3),
        14: (PartieLivre.lettres, 3),
        15: (PartieLivre.lettres, 3),
        16: (PartieLivre.lettres, 3),
        17: (PartieLivre.lettres, 3),
        18: (PartieLivre.lettres, 3),
        19: (PartieLivre.lettres, 3),
        20: (PartieLivre.lettres, 3),
        21: (PartieLivre.lettres, 3),
        22: (PartieLivre.lettres, 3),
        23: (PartieLivre.lettres, 6),
        24: (PartieLivre.lettres, 7),
        25: (PartieLivre.lettres, 7),
      },
      PartieLivre.lecture: <int, (PartieLivre, int)>{
        1: (PartieLivre.voyelles, 21),
        2: (PartieLivre.voyelles, 21),
        3: (PartieLivre.voyelles, 21),
        4: (PartieLivre.voyelles, 5),
        5: (PartieLivre.lecture, 14),
        6: (PartieLivre.lecture, 14),
        7: (PartieLivre.lecture, 3),
        8: (PartieLivre.lecture, 3),
        9: (PartieLivre.lecture, 3),
        10: (PartieLivre.lecture, 9),
        11: (PartieLivre.lecture, 9),
        12: (PartieLivre.lecture, 9),
        13: (PartieLivre.lecture, 18),
        14: (PartieLivre.lecture, 10),
        15: (PartieLivre.lecture, 10),
      },
    };

/// Le debut de l'empreinte des fichiers de ce plan-la, comme une place la
/// retient (« lettres-enfants@2dbb948e »).
const Set<String> empreintesDuPlanDAvant = <String>{
  '2dbb948e',
  '2651ae4a',
  '61e05cb8',
  '488909af',
  '807b0730',
  '159356b1',
  'f3f32609',
  'a19199c5',
  '3a08cffa',
  '01c58a68',
  'a7d16647',
  '528bc951',
};

/// Un livre dessine dont le plan a change : ses pages ont garde leur dessin et
/// leurs mots, pas leur numero. Pour chaque partie : le debut de l'empreinte de
/// ses fichiers d'avant, comme une place la retient
/// (« ablutions-enfants-h@e358d53f »), et la page d'aujourd'hui de chacune de
/// ses pages d'avant ; `pages[0]` est celle de l'ancienne page 1.
const Map<PartieLivre, ({Set<String> empreintes, List<int> pages})>
pagesDAvant = <PartieLivre, ({Set<String> empreintes, List<int> pages})>{
  PartieLivre.ablutions: (
    empreintes: <String>{
      'e358d53f',
      '24b7281e',
      '620e8d41',
      '9a300dcd',
      '10d50304',
      '11acdd1b',
    },
    pages: <int>[3, 4, 5, 6, 9, 10, 11, 12, 13, 14, 17, 18, 19, 21],
  ),

  PartieLivre.priere: (
    empreintes: <String>{
      'a589b5a6',
      '3ea68cd2',
      'b1ed29be',
      '4f44808c',
      'b6330c60',
      'fbb08590',
    },
    pages: <int>[
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      22,
      23,
      24,
      25,
      26,
      29,
      30,
      31,
      32,
      33,
      34,
      36,
    ],
  ),

  PartieLivre.invocations: (
    empreintes: <String>{
      '5a841b1a',
      '5e8b5d77',
      'e3112c4f',
      '08b928cf',
      'a5f51b26',
      '9d00fdfb',
    },
    pages: <int>[
      3,
      4,
      5,
      8,
      9,
      10,
      11,
      12,
      15,
      16,
      17,
      18,
      19,
      20,
      23,
      24,
      25,
      26,
      27,
    ],
  ),
};
