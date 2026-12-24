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
      source: SourceWeb('livres/classe-lettres-enfants-ca87cd0a.json'),
      empreinte:
          'ca87cd0a1d1bac1813802676f1f749b6eca10cf23c311ba49e68efeb460728a9',
      taille: 104069,
    ),
  ),
  'lettres-adolescents': FichierLivre(
    premier: 1,
    pages: 28,
    ressource: RessourceLivre(
      id: 'classe/lettres-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lettres-adolescents-3adbe8cd.json'),
      empreinte:
          '3adbe8cdf681074d1d0e6050e56fc5977417262ca23247da99957067ead4c3e9',
      taille: 101406,
    ),
  ),
  'lettres-adultes': FichierLivre(
    premier: 1,
    pages: 27,
    ressource: RessourceLivre(
      id: 'classe/lettres-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lettres-adultes-07acc3d1.json'),
      empreinte:
          '07acc3d12cceb992179f68f7c725b3ed224c946557f564edd2c006831a1f5d98',
      taille: 97515,
    ),
  ),
  'voyelles-enfants': FichierLivre(
    premier: 33,
    pages: 79,
    ressource: RessourceLivre(
      id: 'classe/voyelles-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-voyelles-enfants-d7d51218.json'),
      empreinte:
          'd7d512184d7737512daa120a02cc39fca3b3314bbabf010bd176a9be96bb1165',
      taille: 170489,
    ),
  ),
  'voyelles-adolescents': FichierLivre(
    premier: 29,
    pages: 73,
    ressource: RessourceLivre(
      id: 'classe/voyelles-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-voyelles-adolescents-6099fa14.json'),
      empreinte:
          '6099fa143f29922ee4028df52b2446f94ec957f97d3fe8b389eb3e7076495ced',
      taille: 163977,
    ),
  ),
  'voyelles-adultes': FichierLivre(
    premier: 28,
    pages: 67,
    ressource: RessourceLivre(
      id: 'classe/voyelles-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-voyelles-adultes-c855ccae.json'),
      empreinte:
          'c855ccaedb5da58da001b28aa2d403b15e2f2271d583fef3fde41fd9de0d74db',
      taille: 158811,
    ),
  ),
  'lecture-enfants': FichierLivre(
    premier: 112,
    pages: 43,
    ressource: RessourceLivre(
      id: 'classe/lecture-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-enfants-ca4d2eb3.json'),
      empreinte:
          'ca4d2eb31593ddcf548b61f81755545f800eb65f1667d6f56c1fdf56c90031f2',
      taille: 77752,
    ),
  ),
  'lecture-adolescents': FichierLivre(
    premier: 102,
    pages: 38,
    ressource: RessourceLivre(
      id: 'classe/lecture-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-adolescents-3d948a07.json'),
      empreinte:
          '3d948a074a679ef3069254f224805fa96e5d865d98541ded7e02935be6f9e1e6',
      taille: 77065,
    ),
  ),
  'lecture-adultes': FichierLivre(
    premier: 95,
    pages: 33,
    ressource: RessourceLivre(
      id: 'classe/lecture-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-lecture-adultes-380c7135.json'),
      empreinte:
          '380c7135aed69d27e5d662f65a6c5a2b39eda224821fb5eab7e4ee4c1bbe4a48',
      taille: 75549,
    ),
  ),
  'sourates-enfants': FichierLivre(
    premier: 155,
    pages: 40,
    ressource: RessourceLivre(
      id: 'classe/sourates-enfants',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-enfants-95ad1968.json'),
      empreinte:
          '95ad19681d261f260b78ab86baf99d487fe58e0c775b25194b773e44a5bb2e94',
      taille: 82393,
    ),
  ),
  'sourates-adolescents': FichierLivre(
    premier: 140,
    pages: 36,
    ressource: RessourceLivre(
      id: 'classe/sourates-adolescents',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-adolescents-ab87b5f2.json'),
      empreinte:
          'ab87b5f2297f1959aea65204d3741d372405701d4f4605559aa7c733a21ae060',
      taille: 79671,
    ),
  ),
  'sourates-adultes': FichierLivre(
    premier: 128,
    pages: 29,
    ressource: RessourceLivre(
      id: 'classe/sourates-adultes',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/classe-sourates-adultes-9bfbe5d1.json'),
      empreinte:
          '9bfbe5d1f27302a3e21d9fff237e75e4c49777fd4d65208b0950c2791a44e4eb',
      taille: 77193,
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
