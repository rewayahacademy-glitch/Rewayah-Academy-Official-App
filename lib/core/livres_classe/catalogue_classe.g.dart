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
    pages: 32,
    ressource: RessourceLivre(
      id: 'classe/lettres-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lettres-enfants-b372da69.json'),
      empreinte:
          'b372da69b2f64bcacc773897cc10626a91aaea9d97126ada03cd4be3c0e16df6',
      taille: 104909,
    ),
  ),
  'lettres-adolescents': FichierLivre(
    premier: 1,
    pages: 28,
    ressource: RessourceLivre(
      id: 'classe/lettres-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lettres-adolescents-157d86bc.json'),
      empreinte:
          '157d86bcdb40841726d02c1760684660f9e7dbff1a9b9721cbaa9e270b8b2b5a',
      taille: 102278,
    ),
  ),
  'lettres-adultes': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/lettres-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lettres-adultes-b35ebd73.json'),
      empreinte:
          'b35ebd737688ccc197ad2636fada20dd9ee8a12ae7a818f31666c5f267ef02ca',
      taille: 97734,
    ),
  ),
  'voyelles-enfants': FichierLivre(
    premier: 33,
    pages: 79,
    ressource: RessourceLivre(
      id: 'classe/voyelles-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-voyelles-enfants-f3e0eec2.json'),
      empreinte:
          'f3e0eec290d3cc1c7d9a38becb4d49d00d58906342d860b003fcedde3ac43e02',
      taille: 170566,
    ),
  ),
  'voyelles-adolescents': FichierLivre(
    premier: 29,
    pages: 73,
    ressource: RessourceLivre(
      id: 'classe/voyelles-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-voyelles-adolescents-0ed7b414.json'),
      empreinte:
          '0ed7b414fe78c35c7e85b52bfcfaf4959ff3f96487e21a63159b6a2ac111e949',
      taille: 164050,
    ),
  ),
  'voyelles-adultes': FichierLivre(
    premier: 28,
    pages: 67,
    ressource: RessourceLivre(
      id: 'classe/voyelles-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-voyelles-adultes-1b656e29.json'),
      empreinte:
          '1b656e2966f4289169695c64f99a493ad57452d039cb9b8d804b7e760d41e100',
      taille: 158884,
    ),
  ),
  'lecture-enfants': FichierLivre(
    premier: 112,
    pages: 42,
    ressource: RessourceLivre(
      id: 'classe/lecture-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-enfants-9ca7e9db.json'),
      empreinte:
          '9ca7e9db7fb9d92526a3545c38e9fc695c6eab50ecff07bbf147af823c5fbeb1',
      taille: 78193,
    ),
  ),
  'lecture-adolescents': FichierLivre(
    premier: 102,
    pages: 38,
    ressource: RessourceLivre(
      id: 'classe/lecture-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-adolescents-5c26c8cc.json'),
      empreinte:
          '5c26c8cc799af2215da9f94f248fb738cee44063b08843e30d02080c3b4025ca',
      taille: 77769,
    ),
  ),
  'lecture-adultes': FichierLivre(
    premier: 95,
    pages: 33,
    ressource: RessourceLivre(
      id: 'classe/lecture-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-adultes-58a13971.json'),
      empreinte:
          '58a13971e42094fd6c5c6ca98370601d9c78472200f0623ebeef0fb277f2cbae',
      taille: 76252,
    ),
  ),
  'sourates-enfants': FichierLivre(
    premier: 154,
    pages: 40,
    ressource: RessourceLivre(
      id: 'classe/sourates-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-enfants-f218659e.json'),
      empreinte:
          'f218659ed9f3aa5e575bf9b4d02c8e9854389b78dd8c771b224ded7ba54ab51b',
      taille: 82394,
    ),
  ),
  'sourates-adolescents': FichierLivre(
    premier: 140,
    pages: 36,
    ressource: RessourceLivre(
      id: 'classe/sourates-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-adolescents-383cf841.json'),
      empreinte:
          '383cf8413959607abb7be155e6dfd71efe11acbab3153d789d40cdbe1d89f96d',
      taille: 79673,
    ),
  ),
  'sourates-adultes': FichierLivre(
    premier: 128,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/sourates-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-adultes-9741c7cf.json'),
      empreinte:
          '9741c7cf2151a6042e53bf9d18959de65deb41f4613b923b8be17c8afa2df2eb',
      taille: 77196,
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
      source: SourceWeb(
        'livres/classe-invocations-adolescents-h-e3112c4f.json',
      ),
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
      source: SourceWeb(
        'livres/classe-invocations-adolescents-f-08b928cf.json',
      ),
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
        23: (PartieLivre.lettres, 4),
        24: (PartieLivre.lettres, 4),
        25: (PartieLivre.lettres, 4),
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
};

/// Un livre dessine dont le plan a change : ses pages ont garde leur dessin et
/// leurs mots, pas leur numero. Pour chaque partie : le debut de l'empreinte de
/// ses fichiers d'avant, comme une place la retient
/// (« ablutions-enfants-h@e358d53f »), et la page d'aujourd'hui de chacune de
/// ses pages d'avant ; `pages[0]` est celle de l'ancienne page 1.
const Map<PartieLivre, ({Set<String> empreintes, List<int> pages})>
pagesDAvant = <PartieLivre, ({Set<String> empreintes, List<int> pages})>{};
