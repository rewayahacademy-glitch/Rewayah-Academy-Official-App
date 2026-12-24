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
      source: SourceWeb('livres/classe-coran-enfants-99e29ce1.json'),
      empreinte:
          '99e29ce173094ba94ac97418061824ff75f89ecc530b407cdadd85fa24108f04',
      taille: 280588,
    ),
  ),
  'coran-adolescents': FichierLivre(
    premier: 1,
    pages: 113,
    ressource: RessourceLivre(
      id: 'classe/coran-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-coran-adolescents-1aeac721.json'),
      empreinte:
          '1aeac7219fe874be336a9d7e16d2eb13ff652f3ba79450e1d4778c02a43007c2',
      taille: 251519,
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
      source: SourceWeb('livres/classe-sourates-adolescents-5b10d4bb.json'),
      empreinte:
          '5b10d4bbedff4688fa8bb2610c3cf350bbad74ac823f7d34ac87b4f10b3ebaa6',
      taille: 82581,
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
      source: SourceWeb('livres/classe-ablutions-enfants-h-bd99bced.json'),
      empreinte:
          'bd99bcede5a0559fd319b5cbfe6dc5381fba48b76b1b035d5db57f476f0f1a33',
      taille: 100329,
    ),
  ),
  'ablutions-enfants-f': FichierLivre(
    premier: 1,
    pages: 22,
    ressource: RessourceLivre(
      id: 'classe/ablutions-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-enfants-f-ab480d0d.json'),
      empreinte:
          'ab480d0db14e2715f94758ae36f2288da6c2ce530a64f73c1f6bf956fa2859d7',
      taille: 101035,
    ),
  ),
  'ablutions-adolescents-h': FichierLivre(
    premier: 1,
    pages: 22,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adolescents-h-cf7dac1e.json'),
      empreinte:
          'cf7dac1e13929ff318322b4244760aa1b378026111fe968e53dcc346fb0b23ad',
      taille: 98697,
    ),
  ),
  'ablutions-adolescents-f': FichierLivre(
    premier: 1,
    pages: 22,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adolescents-f-e583f39f.json'),
      empreinte:
          'e583f39f2524e5551947d4abe67fb7c827e2a03dd0140b1565c65d3ede14791a',
      taille: 99358,
    ),
  ),
  'ablutions-adultes-h': FichierLivre(
    premier: 1,
    pages: 22,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adultes-h-ca5d0bf3.json'),
      empreinte:
          'ca5d0bf30bfafddd3b6182e5e477d4e7b0e07fa3c414c286e1f1c227848abc5f',
      taille: 97424,
    ),
  ),
  'ablutions-adultes-f': FichierLivre(
    premier: 1,
    pages: 22,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adultes-f-b328c1df.json'),
      empreinte:
          'b328c1df38b73519e3d1d649095c64296215754a639b064a746ed435161ab7eb',
      taille: 98109,
    ),
  ),
  'priere-enfants-h': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-enfants-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-enfants-h-7ec5020d.json'),
      empreinte:
          '7ec5020d6b4d2506c4a135efaae4cc486b6d42a4522ec29e1c449c689b8cfbb6',
      taille: 148009,
    ),
  ),
  'priere-enfants-f': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-enfants-f-dd8c0c6f.json'),
      empreinte:
          'dd8c0c6f7d5b04f93204ccb09d302318e836dac8563816209fde1221a55035df',
      taille: 137025,
    ),
  ),
  'priere-adolescents-h': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adolescents-h-6396739e.json'),
      empreinte:
          '6396739ec1ed6304b7d44d116ad80a3aeb504613f3f2084ddefc3e17fa56cc5a',
      taille: 144961,
    ),
  ),
  'priere-adolescents-f': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adolescents-f-98464d02.json'),
      empreinte:
          '98464d028e64083bfda08eeeca6fdbbc7785b017b0804e610ff015d7ac0a370f',
      taille: 133943,
    ),
  ),
  'priere-adultes-h': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adultes-h-fbe0c1cc.json'),
      empreinte:
          'fbe0c1cc31643597b7c0cafac0b47d958dafc7508601ee91b94bcc19ac53c2ec',
      taille: 142204,
    ),
  ),
  'priere-adultes-f': FichierLivre(
    premier: 1,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/priere-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adultes-f-ce780a51.json'),
      empreinte:
          'ce780a5130f527f312b60b07e6b7e697350dce49ce8634a154f7919eba7a6517',
      taille: 130882,
    ),
  ),
  'invocations-enfants-h': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-enfants-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-enfants-h-2d1f8c36.json'),
      empreinte:
          '2d1f8c361ddabcc0d7ca59def960dd2d884343d27309b4f300cc96cac3e0e7c4',
      taille: 126314,
    ),
  ),
  'invocations-enfants-f': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-enfants-f-57b7b34d.json'),
      empreinte:
          '57b7b34d02568bbc3c79e93924ee4b6e4019e4c0ff9ee0e42605562b502bd2da',
      taille: 118056,
    ),
  ),
  'invocations-adolescents-h': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb(
        'livres/classe-invocations-adolescents-h-1f3b68b3.json',
      ),
      empreinte:
          '1f3b68b36d09c88b63d3ee0a13e2504f6b6555719f5c81e340b49939a6d30683',
      taille: 124885,
    ),
  ),
  'invocations-adolescents-f': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb(
        'livres/classe-invocations-adolescents-f-3318d7a7.json',
      ),
      empreinte:
          '3318d7a7cee1539d2eb4ff034d735dd583dbe10a91ecd384d28394f5d12f8fa7',
      taille: 116633,
    ),
  ),
  'invocations-adultes-h': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-adultes-h-8c7be2b9.json'),
      empreinte:
          '8c7be2b90ee7d328d81f0a30618408ec263f880668aafe8c2afcab72a77c43d4',
      taille: 123348,
    ),
  ),
  'invocations-adultes-f': FichierLivre(
    premier: 1,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/invocations-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-adultes-f-8af37d0d.json'),
      empreinte:
          '8af37d0d154e9da3507ebbb4f0da534a518bc38bc26f5caed70ebe57d5818f33',
      taille: 114976,
    ),
  ),
};

/// Un livre dessine dont le plan a change : ses pages ont garde leur dessin et
/// leurs mots, pas leur numero. Pour chaque partie : le debut de l'empreinte de
/// ses fichiers d'avant, comme une place la retient
/// (« ablutions-enfants-h@e358d53f »), et la page d'aujourd'hui de chacune de
/// ses pages d'avant ; `pages[0]` est celle de l'ancienne page 1.
const Map<PartieLivre, ({Set<String> empreintes, List<int> pages})>
pagesDAvant = <PartieLivre, ({Set<String> empreintes, List<int> pages})>{};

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
