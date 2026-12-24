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
      source: SourceWeb('livres/classe-ablutions-enfants-h-80d887e0.json'),
      empreinte:
          '80d887e007897600bc720dcdb1ee38f02111862196b139504f7f0f483fc37b65',
      taille: 55691,
    ),
  ),
  'ablutions-enfants-f': FichierLivre(
    premier: 1,
    pages: 14,
    ressource: RessourceLivre(
      id: 'classe/ablutions-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-enfants-f-f6aab030.json'),
      empreinte:
          'f6aab030432bc3b7c3576bd39d687ab5708557f9acfbb9e50d57a99454a28e7a',
      taille: 56519,
    ),
  ),
  'ablutions-adolescents-h': FichierLivre(
    premier: 1,
    pages: 14,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adolescents-h-a352e774.json'),
      empreinte:
          'a352e774dc1b16c26d9a07b4ba9dfc9a811b97096061abcc429dd20365e6267e',
      taille: 55236,
    ),
  ),
  'ablutions-adolescents-f': FichierLivre(
    premier: 1,
    pages: 14,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adolescents-f-4d3a9a3b.json'),
      empreinte:
          '4d3a9a3bdd5ae673a2ac85562ab9923211f19045ce0732aa7a4df97a6cf1f61f',
      taille: 56017,
    ),
  ),
  'ablutions-adultes-h': FichierLivre(
    premier: 1,
    pages: 14,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adultes-h-26a6249c.json'),
      empreinte:
          '26a6249cf78cb88f9634de832950b2096a40107afc72af46ee5bc9c0b7543397',
      taille: 55217,
    ),
  ),
  'ablutions-adultes-f': FichierLivre(
    premier: 1,
    pages: 14,
    ressource: RessourceLivre(
      id: 'classe/ablutions-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-ablutions-adultes-f-a9042e78.json'),
      empreinte:
          'a9042e782077d7edff7ede25758a5373aa1eb4a4f2c0d3cf71e73927e30ff2b0',
      taille: 56024,
    ),
  ),
  'priere-enfants-h': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-enfants-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-enfants-h-544bd00a.json'),
      empreinte:
          '544bd00abd2d39323759d4fd7a4e629aca5df3050a9e1ae9fd3be685346427f7',
      taille: 87710,
    ),
  ),
  'priere-enfants-f': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-enfants-f-9119cd63.json'),
      empreinte:
          '9119cd6330f1d2ceda182a023149e57a27940597e43e42721d298db0bfc8e82d',
      taille: 77654,
    ),
  ),
  'priere-adolescents-h': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adolescents-h-78d5dd1c.json'),
      empreinte:
          '78d5dd1c64f99f87563927fff0aec26bc0780a2c478d381e32e9efbdeb82dfb2',
      taille: 86605,
    ),
  ),
  'priere-adolescents-f': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adolescents-f-48ebab56.json'),
      empreinte:
          '48ebab56840934ec69b5a0b038bd84172986efef7135afe1e84dfa50855edbb3',
      taille: 76515,
    ),
  ),
  'priere-adultes-h': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adultes-h-96c64608.json'),
      empreinte:
          '96c64608c447c678921cd4b92844b5230ac7f0fc30a02a1728ebdcb7097399b1',
      taille: 85536,
    ),
  ),
  'priere-adultes-f': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/priere-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-priere-adultes-f-aca2c9a0.json'),
      empreinte:
          'aca2c9a0a047d2317ea5ff7557b02e16620e8523ccda3da7936bb795cceb692d',
      taille: 75136,
    ),
  ),
  'invocations-enfants-h': FichierLivre(
    premier: 1,
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-enfants-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-enfants-h-4605a1b5.json'),
      empreinte:
          '4605a1b560bcffbc97a9d12d23b04cf0dab38a867f744a04521391e6154635b9',
      taille: 68383,
    ),
  ),
  'invocations-enfants-f': FichierLivre(
    premier: 1,
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-enfants-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-enfants-f-edfaac9e.json'),
      empreinte:
          'edfaac9ef461ded0cbda62cb0a8ebc1a5f123d29fb2936080293c78525ad2aa3',
      taille: 60208,
    ),
  ),
  'invocations-adolescents-h': FichierLivre(
    premier: 1,
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-adolescents-h',
      nature: NatureRessource.donnees,
      source: SourceWeb(
        'livres/classe-invocations-adolescents-h-966870e4.json',
      ),
      empreinte:
          '966870e434eb5d9fb1a976085b626ca142219e67cd265066a7e3246191881c5f',
      taille: 68146,
    ),
  ),
  'invocations-adolescents-f': FichierLivre(
    premier: 1,
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-adolescents-f',
      nature: NatureRessource.donnees,
      source: SourceWeb(
        'livres/classe-invocations-adolescents-f-37773ec8.json',
      ),
      empreinte:
          '37773ec8d4411c05560fbe1542073d5843b88d1412e0342a59e848180e65122c',
      taille: 59973,
    ),
  ),
  'invocations-adultes-h': FichierLivre(
    premier: 1,
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-adultes-h',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-adultes-h-7c15ae5e.json'),
      empreinte:
          '7c15ae5e73ff362c48419b6fcccd9426d80a55626ed3f356bf03259f3cadc252',
      taille: 67774,
    ),
  ),
  'invocations-adultes-f': FichierLivre(
    premier: 1,
    pages: 19,
    ressource: RessourceLivre(
      id: 'classe/invocations-adultes-f',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-invocations-adultes-f-239739e7.json'),
      empreinte:
          '239739e7e0e2b8e51433d328c095bd7d963fce306e3911946e4d96054fcb57ab',
      taille: 59484,
    ),
  ),
};
