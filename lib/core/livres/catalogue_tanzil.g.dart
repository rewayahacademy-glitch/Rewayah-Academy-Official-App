// GENERE par tool/generer_livre_tanzil.dart : ne pas modifier a la main.
// Fichiers : web/livres/tanzil-*.json. Regles et mesures :
// docs/current/LIVRES-MOTEUR.md. Empreintes et tailles relues
// sur les fichiers par test/core/livres/catalogue_coran_test.dart.

import 'livre_tranches.dart';
import 'ressource_livre.dart';

/// Le texte du Coran (Tanzil Uthmani 1.1), sa pagination de Medine, ses
/// juz et ses sourates : le corpus de la migration
/// `0013_corpus_coranique.sql`, servi par le moteur des livres et garde
/// sur l appareil. Lire une page ne lit plus rien en base (lot LIVRES-2).
const LivreTranches livreTanzil = LivreTranches(
  id: 'tanzil',
  nombrePages: 604,
  pagesParTranche: 20,
  sommaire: RessourceLivre(
    id: 'tanzil/sommaire',
    nature: NatureRessource.donnees,
    source: SourceWeb('livres/tanzil-sommaire-49b58d5b.json'),
    empreinte:
        '49b58d5bd5fb022cc5b89f9e951ec5856caef5c0907d144cd99947a796ec05f6',
    taille: 12828,
    garder: true,
  ),
  tranches: <RessourceLivre>[
    RessourceLivre(
      id: 'tanzil/p001',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p001-699bbde1.json'),
      empreinte:
          '699bbde1ce0e0222a3c08b2db4e527ccd0b6324c4fce707af12c56bdec7cbbd0',
      taille: 44263,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p021',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p021-0f323bcf.json'),
      empreinte:
          '0f323bcf87806d359f18116edd2e478c0cead22da6a8e81d7c6a0de6e0aa3924',
      taille: 47807,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p041',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p041-01401e64.json'),
      empreinte:
          '01401e64c0a9a59e564bac0a4bfb7b4a530d17e5d85f87faaf4e23336a694d72',
      taille: 46619,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p061',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p061-eae1f93a.json'),
      empreinte:
          'eae1f93a13780929dfc8bce00d5ee72f5020787e155e999e4b45233de16162b7',
      taille: 47098,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p081',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p081-384a1b25.json'),
      empreinte:
          '384a1b258b3e967afb315efac2b3021609d5fb6905212fd8f018c6aaf16c1ec6',
      taille: 46679,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p101',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p101-0fd003bf.json'),
      empreinte:
          '0fd003bf95da541cbe28ae09df534da3e95bec736a4b7e60c19e9c3f3de556d8',
      taille: 47333,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p121',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p121-aeb2919c.json'),
      empreinte:
          'aeb2919caee1e32dde331ab532da880cffee73a921bf859efbcfd336a49c1346',
      taille: 49367,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p141',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p141-b97a90c9.json'),
      empreinte:
          'b97a90c9e1a53ea27e6eb6d8ec2f8cdb2a5667653dea6c8b16eec35293c56d0d',
      taille: 47776,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p161',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p161-3f21e323.json'),
      empreinte:
          '3f21e323d7330d9ef0d2395d66fa0b549618928d7212cf81d51d607467413b22',
      taille: 47147,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p181',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p181-f94e1f20.json'),
      empreinte:
          'f94e1f207fbaa6f6d0541eba36564596a17ffec6b4d41350b6a977b04a244c38',
      taille: 45444,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p201',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p201-ad8a128d.json'),
      empreinte:
          'ad8a128d835d240247af6959fd27b119afafadc64809d4e978591e4737d3bd33',
      taille: 47893,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p221',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p221-d3bec64f.json'),
      empreinte:
          'd3bec64fc30b2e2a7a1b66243a30d19f8e768946f3a515bee710cbfefba04cd0',
      taille: 48259,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p241',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p241-f841d9c3.json'),
      empreinte:
          'f841d9c3055bc4a2d207f22f77dde44601e2134f021d39c13ed849647e5b3e8f',
      taille: 47676,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p261',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p261-24746699.json'),
      empreinte:
          '2474669905f7f45135be99eaa68e81aa60c81c397fff6d2bc2a795af13760810',
      taille: 47535,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p281',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p281-3fbfdf9b.json'),
      empreinte:
          '3fbfdf9b7c12124e7e1b71c689a65ee3ffb55a96e48ea2e5b92e377d12c4f752',
      taille: 49501,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p301',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p301-3736ee11.json'),
      empreinte:
          '3736ee119f9e2512ce2f359610a45bac5cbe8cc75bc955c5ba5d11ffbb8741dd',
      taille: 50551,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p321',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p321-03e2e5a9.json'),
      empreinte:
          '03e2e5a9ccd05a1dcf6a06cd8ae6c5ee8c50f0af60009dafb34490c1a2f6184e',
      taille: 46221,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p341',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p341-8fe8a962.json'),
      empreinte:
          '8fe8a9629684b27e4e691e45b94d6e2555b268e65163ec60bf1030e72f738271',
      taille: 49864,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p361',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p361-86b6970b.json'),
      empreinte:
          '86b6970b3c93dcd0eb9eb4b5fd1fd2a2831d08bea1bcf42ae786fb9fa8f7bbc1',
      taille: 51016,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p381',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p381-e3cf92d1.json'),
      empreinte:
          'e3cf92d10214cbea974cb522b5a9100c777c6a11fe2060289f8eff5f94e9f87b',
      taille: 46971,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p401',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p401-535e3425.json'),
      empreinte:
          '535e3425c54f5345627c59a0ed45178ba1b946e455c8670809ff2f945e14fac0',
      taille: 47748,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p421',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p421-d3d155b4.json'),
      empreinte:
          'd3d155b4a86b7b36ccf10c4a9522dc295e6654d2905d57b59e86ab36680e655b',
      taille: 48527,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p441',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p441-b41c5782.json'),
      empreinte:
          'b41c5782a43fb4dbeddc62c85e8c812592949ca544fb267eb9b80ed2509460a5',
      taille: 51639,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p461',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p461-8fff032f.json'),
      empreinte:
          '8fff032f604fe25343e0933a652ee457a68269d1dab0ed46c31b67b0e02130f1',
      taille: 46560,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p481',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p481-8b039965.json'),
      empreinte:
          '8b039965f95a7ebb1a6a35ea268dfcc5534f5bc4e4850f80412429b30b099f27',
      taille: 48759,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p501',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p501-4cbf6911.json'),
      empreinte:
          '4cbf6911134d23741b897b6ab4ea8861cd9cb809f5c93e4bdac587458c4fd496',
      taille: 50926,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p521',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p521-17cb343f.json'),
      empreinte:
          '17cb343f139b6420bab89768ce3eac85106a9983bd629cca5014d55088467d4e',
      taille: 52098,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p541',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p541-7c138508.json'),
      empreinte:
          '7c138508b56ceec4dd98557c3759ab34b18a1ad7370d97a7df1775e681407266',
      taille: 49876,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p561',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p561-74b28a5f.json'),
      empreinte:
          '74b28a5fe2ffbbc272e3ec97810e27a8c8a9d52b6b440696c1fb8204aad7a7fc',
      taille: 52925,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p581',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p581-7c53727b.json'),
      empreinte:
          '7c53727bd4cadd5f5f61059fdfb49931920ef5e83b4c4490c10cfec2c9983d66',
      taille: 48321,
      garder: true,
    ),
    RessourceLivre(
      id: 'tanzil/p601',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/tanzil-p601-7028ebe2.json'),
      empreinte:
          '7028ebe2576ef1b0c8ae02781165d3b7dfa5767d38a23461c18313adacdcb5d7',
      taille: 7071,
      garder: true,
    ),
  ],
);
