// GENERE par outils/supports-classe/livres-application.js : ne pas modifier a la main.
// Fichiers : web/livres/classe-*.json. Empreintes, tailles et nombres de pages
// relus sur les fichiers par test/core/livres_classe/catalogue_classe_test.dart.

import '../livres/ressource_livre.dart';
import 'livre_classe.dart' show FichierLivre;

/// Les fichiers des livres de classe : un par partie et par taille ; pour un
/// livre dessine, un par taille et par personne.
const Map<String, FichierLivre> fichiersLivresClasse = <String, FichierLivre>{
  'coran-enfants': FichierLivre(
    premier: 1,
    pages: 145,
    ressource: RessourceLivre(
      id: 'classe/coran-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-coran-enfants-4c1e1eda.json'),
      empreinte:
          '4c1e1edad856b5a8a3cf1f146b63e50106bb32ef231b3d7e3618d330b7624ab3',
      taille: 241612,
    ),
  ),
  'coran-adolescents': FichierLivre(
    premier: 1,
    pages: 114,
    ressource: RessourceLivre(
      id: 'classe/coran-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-coran-adolescents-7373463b.json'),
      empreinte:
          '7373463b61075d9c77b8457d6e355ccb037212e3e6bded5e7e1f67f82a25af28',
      taille: 227208,
    ),
  ),
  'coran-adultes': FichierLivre(
    premier: 1,
    pages: 74,
    ressource: RessourceLivre(
      id: 'classe/coran-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-coran-adultes-1f4b5869.json'),
      empreinte:
          '1f4b586982cf9c0802c6889295a386085982790b335d2c5bccb73760835e1363',
      taille: 216312,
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
      source: SourceWeb('livres/classe-lecture-enfants-811ba401.json'),
      empreinte:
          '811ba401a35250486d0201f54e240eac18a1197aeb15f6d008c269ad38ff228c',
      taille: 90063,
    ),
  ),
  'lecture-adolescents': FichierLivre(
    premier: 182,
    pages: 46,
    ressource: RessourceLivre(
      id: 'classe/lecture-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-adolescents-db69a211.json'),
      empreinte:
          'db69a211722601e37e530fbc3e17e9c22584a7360889ccbe557fb2dd959f0124',
      taille: 88196,
    ),
  ),
  'lecture-adultes': FichierLivre(
    premier: 117,
    pages: 37,
    ressource: RessourceLivre(
      id: 'classe/lecture-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-adultes-e2885d4d.json'),
      empreinte:
          'e2885d4d6ae71f7b03f9d42357674456da42ae0753e48b0643936b2c7bc97b45',
      taille: 85974,
    ),
  ),
  'sourates-enfants': FichierLivre(
    premier: 236,
    pages: 43,
    ressource: RessourceLivre(
      id: 'classe/sourates-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-enfants-334d682c.json'),
      empreinte:
          '334d682cda05faadb74df191577341fceb54859edfb076ff93220b938e0ecd34',
      taille: 82867,
    ),
  ),
  'sourates-adolescents': FichierLivre(
    premier: 228,
    pages: 36,
    ressource: RessourceLivre(
      id: 'classe/sourates-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-adolescents-1fda8c01.json'),
      empreinte:
          '1fda8c014b5d2274625f743af022e91f9fea8e2a07d86e28493d3ae55ddba772',
      taille: 78581,
    ),
  ),
  'sourates-adultes': FichierLivre(
    premier: 154,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/sourates-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-adultes-7ff2bef2.json'),
      empreinte:
          '7ff2bef2dfc82a3ec37b0afaec629ea3d2aa20ce35b750e5bb5a4aff809a8d33',
      taille: 76208,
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
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-enfants-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-enfants-h-5a841b1a.json'),
      empreinte:
          '5a841b1a609fe137f3508f29adb6ff3c6f866cdb4d6cc5fa4ad8d80ab5fd6954',
      taille: 66435,
    ),
  ),
  'invocations-enfants-f': FichierLivre(
    premier: 1,
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-enfants-f-5e8b5d77.json'),
      empreinte:
          '5e8b5d77efeaf80c856d97397ea9b7e57ab1af18682074ff0e8f8ccd655c6e0c',
      taille: 58241,
    ),
  ),
  'invocations-adolescents-h': FichierLivre(
    premier: 1,
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-adolescents-h-e3112c4f.json'),
      empreinte:
          'e3112c4f891915bc343c25b3f355069e59fa4e05ff936c9b7564fc6204de9e13',
      taille: 66343,
    ),
  ),
  'invocations-adolescents-f': FichierLivre(
    premier: 1,
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-adolescents-f-08b928cf.json'),
      empreinte:
          '08b928cfd4626ef0a8ae4768b3ee6c2808a48803cb2897e2d67f307a599002bf',
      taille: 58145,
    ),
  ),
  'invocations-adultes-h': FichierLivre(
    premier: 1,
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-adultes-h-a5f51b26.json'),
      empreinte:
          'a5f51b263ebb16667db3e65ea88419577c20ed67ddaab3744b62182e7c2acd34',
      taille: 66263,
    ),
  ),
  'invocations-adultes-f': FichierLivre(
    premier: 1,
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-adultes-f-9d00fdfb.json'),
      empreinte:
          '9d00fdfb68be35c5b9b0f08a4980f5740507d69fdbb2210e5af8d6219a1c4809',
      taille: 57912,
    ),
  ),
};
