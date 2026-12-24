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
      source: SourceWeb('livres/classe-coran-enfants-d5318a0a.json'),
      empreinte:
          'd5318a0ad4cccde2c70d1bcae5409a674040970124c3ff56d622cdcb7485402a',
      taille: 239280,
    ),
  ),
  'coran-adolescents': FichierLivre(
    premier: 1,
    pages: 113,
    ressource: RessourceLivre(
      id: 'classe/coran-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-coran-adolescents-d4b3a402.json'),
      empreinte:
          'd4b3a4024fbe323e85d46d7f563e7c59601c58b7744e671896d024bad5c80dcb',
      taille: 226814,
    ),
  ),
  'coran-adultes': FichierLivre(
    premier: 1,
    pages: 75,
    ressource: RessourceLivre(
      id: 'classe/coran-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-coran-adultes-0ec47b97.json'),
      empreinte:
          '0ec47b974b854ed8b85e99f811746eca31e5e0295eff49ad8c44a64b9c4fd9f7',
      taille: 216436,
    ),
  ),
  'lettres-enfants': FichierLivre(
    premier: 1,
    pages: 55,
    ressource: RessourceLivre(
      id: 'classe/lettres-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lettres-enfants-2dbb948e.json'),
      empreinte:
          '2dbb948e4398ac7df3cc5ccfba49a6a1c2bd7e0c5931322ddcc83c86d0bcd00b',
      taille: 217072,
    ),
  ),
  'lettres-adolescents': FichierLivre(
    premier: 1,
    pages: 55,
    ressource: RessourceLivre(
      id: 'classe/lettres-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lettres-adolescents-2651ae4a.json'),
      empreinte:
          '2651ae4a58d9564a70a0780a922ff266e738eb3c5cacc7695af7d7795ec7c03e',
      taille: 209458,
    ),
  ),
  'lettres-adultes': FichierLivre(
    premier: 1,
    pages: 30,
    ressource: RessourceLivre(
      id: 'classe/lettres-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lettres-adultes-61e05cb8.json'),
      empreinte:
          '61e05cb8db040bc92a20056eaa3c0403ddfab8fdda8539aeb8527b739da5cf96',
      taille: 195194,
    ),
  ),
  'voyelles-enfants': FichierLivre(premier: 56, pages: 129),
  'voyelles-adolescents': FichierLivre(premier: 56, pages: 126),
  'voyelles-adultes': FichierLivre(premier: 31, pages: 86),
  'lecture-enfants': FichierLivre(
    premier: 185,
    pages: 51,
    ressource: RessourceLivre(
      id: 'classe/lecture-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-enfants-488909af.json'),
      empreinte:
          '488909aff7136fb8ca780cee012e229f39fcc42c3edbdaee2b38545990742d68',
      taille: 90020,
    ),
  ),
  'lecture-adolescents': FichierLivre(
    premier: 182,
    pages: 46,
    ressource: RessourceLivre(
      id: 'classe/lecture-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-adolescents-807b0730.json'),
      empreinte:
          '807b07306ad709a261f8375eef06812464b1ee453be33fdfe6cea4d2bc856917',
      taille: 88171,
    ),
  ),
  'lecture-adultes': FichierLivre(
    premier: 117,
    pages: 36,
    ressource: RessourceLivre(
      id: 'classe/lecture-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-adultes-159356b1.json'),
      empreinte:
          '159356b15b2e1418459cf7fac925455e6292983bee697e1f25b223a73f3278cb',
      taille: 85990,
    ),
  ),
  'sourates-enfants': FichierLivre(
    premier: 236,
    pages: 40,
    ressource: RessourceLivre(
      id: 'classe/sourates-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-enfants-01c58a68.json'),
      empreinte:
          '01c58a6820c1b472f56390906dc670851adcaa19258694bd83a15859649e996d',
      taille: 81359,
    ),
  ),
  'sourates-adolescents': FichierLivre(
    premier: 228,
    pages: 36,
    ressource: RessourceLivre(
      id: 'classe/sourates-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-adolescents-a7d16647.json'),
      empreinte:
          'a7d1664765ef865ed2928fb5f47351069e4e46695596c029f100acfe0171c6ae',
      taille: 78661,
    ),
  ),
  'sourates-adultes': FichierLivre(
    premier: 153,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/sourates-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-adultes-528bc951.json'),
      empreinte:
          '528bc951483164d1b4b53702b153f94e998b50d2c42e8d96ec4e213dbdeb9544',
      taille: 76195,
    ),
  ),
  'ablutions-enfants-h': FichierLivre(
    premier: 1,
    pages: 14,
    ressource: RessourceLivre(
      id: 'classe/ablutions-enfants-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-enfants-h-e358d53f.json'),
      empreinte:
          'e358d53fa966fcf9c9976c484f5a7a4b59f24b4f26221866699bdec7f36335c2',
      taille: 55837,
    ),
  ),
  'ablutions-enfants-f': FichierLivre(
    premier: 1,
    pages: 14,
    ressource: RessourceLivre(
      id: 'classe/ablutions-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-enfants-f-24b7281e.json'),
      empreinte:
          '24b7281e0778b3bb071c77ffa819f9c0ff5e3606a4c10bb335f84ff653cea6c3',
      taille: 56592,
    ),
  ),
  'ablutions-adolescents-h': FichierLivre(
    premier: 1,
    pages: 14,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adolescents-h-620e8d41.json'),
      empreinte:
          '620e8d419f0b65cfc31bf569e509e27498b7a0ffde11567dc96e444dc4d8198f',
      taille: 55823,
    ),
  ),
  'ablutions-adolescents-f': FichierLivre(
    premier: 1,
    pages: 14,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adolescents-f-9a300dcd.json'),
      empreinte:
          '9a300dcd6bcccfe5e8fd378331e83208f1aa43d5a58b9d27da121f76d8bd7b45',
      taille: 56578,
    ),
  ),
  'ablutions-adultes-h': FichierLivre(
    premier: 1,
    pages: 14,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adultes-h-10d50304.json'),
      empreinte:
          '10d503040b7b353c7586bbd419241dc305035b6e0c28d7673bb5fd6379a4c990',
      taille: 55833,
    ),
  ),
  'ablutions-adultes-f': FichierLivre(
    premier: 1,
    pages: 14,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adultes-f-11acdd1b.json'),
      empreinte:
          '11acdd1b017033f112c3318cc20e2ba58a0b3118b04544e7f62ee7df3cfd3e3c',
      taille: 56588,
    ),
  ),
  'priere-enfants-h': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-enfants-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-enfants-h-a589b5a6.json'),
      empreinte:
          'a589b5a69aa50e78b6f500e592e81b14962e2c6c66a28f872609a86631f76a76',
      taille: 86022,
    ),
  ),
  'priere-enfants-f': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-enfants-f-3ea68cd2.json'),
      empreinte:
          '3ea68cd26481721ebcb32e9d07f8744310a65f13ac424d32d0cd01e7fd819741',
      taille: 75997,
    ),
  ),
  'priere-adolescents-h': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adolescents-h-b1ed29be.json'),
      empreinte:
          'b1ed29be7d51d61a72b3dcd05e1b54e8a32befccb6009adf2f5b86b9d7421b7d',
      taille: 85789,
    ),
  ),
  'priere-adolescents-f': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adolescents-f-4f44808c.json'),
      empreinte:
          '4f44808c70fced7e9bcb52cfdbaf0aa8a460c8be87738bd2d7db61fccaac4ea5',
      taille: 75764,
    ),
  ),
  'priere-adultes-h': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adultes-h-b6330c60.json'),
      empreinte:
          'b6330c60575efe4affb18d564404ce2593ca9a48f919c430b2da954c043deecb',
      taille: 85232,
    ),
  ),
  'priere-adultes-f': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adultes-f-fbb08590.json'),
      empreinte:
          'fbb0859099d934c8fe17d170894225c473e5c6000829460a0e5da6ed68a256b3',
      taille: 74832,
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
pagesDAvant = <PartieLivre, ({Set<String> empreintes, List<int> pages})>{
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
