// GENERE par tool/generer_layout_madina_15.dart : ne pas modifier a la main.
// Fichiers : web/livres/madina15-*.json. Regles et mesures :
// docs/current/LIVRES-MOTEUR.md. Empreintes et tailles relues
// sur les fichiers par test/core/livres/catalogue_coran_test.dart.

import 'livre_tranches.dart';
import 'ressource_livre.dart';

/// La mise en page du Mushaf de Medine en 15 lignes (MUSHAF-15L) : les
/// 604 pages au format de `tool/generer_layout_madina_15.dart`, les noms
/// KFGQPC des 114 sourates et la basmala. Servie par le moteur des livres
/// et gardee sur l appareil, hors du code compile (lot LIVRES-2).
const LivreTranches livreMadina15 = LivreTranches(
  id: 'madina15',
  nombrePages: 604,
  pagesParTranche: 20,
  sommaire: RessourceLivre(
    id: 'madina15/sommaire',
    nature: NatureRessource.donnees,
    source: SourceWeb('livres/madina15-sommaire-8dc2ecf4.json'),
    empreinte:
        '8dc2ecf4d66195e6955f4dc0ea7e34ef5d0ed679790817029d77d468e5d2b8fa',
    taille: 3110,
    garder: true,
  ),
  tranches: <RessourceLivre>[
    RessourceLivre(
      id: 'madina15/p001',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p001-0101e181.json'),
      empreinte:
          '0101e1814b2e5e6575c5caa39ff5a1b688e69cd596da1531720d5ee0e457cc8c',
      taille: 47065,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p021',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p021-0b045a21.json'),
      empreinte:
          '0b045a2184cb7a47ab32dd8cff862c69ac14c6744816b6ef0c3927678b31beea',
      taille: 51298,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p041',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p041-e6a042df.json'),
      empreinte:
          'e6a042dfedfa2b7e42623ffcac142b7f2835903146ee703f6276306141e6ff9c',
      taille: 49853,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p061',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p061-4092cbb4.json'),
      empreinte:
          '4092cbb440d0f440e8c61efc4d08b03eac859f0a115f9eb914b8bd798785edcb',
      taille: 50275,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p081',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p081-3ac5b32d.json'),
      empreinte:
          '3ac5b32ddd322394ec8041dd3913007352e205d5cafa1f5f3048c92dbfc79b56',
      taille: 50010,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p101',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p101-05e01a64.json'),
      empreinte:
          '05e01a6415015051b01ec9dad8b682a03503425114d5902715d784920ee6ebd0',
      taille: 50835,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p121',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p121-2ea2f17e.json'),
      empreinte:
          '2ea2f17edc8a48ec45e794b29652a35cf446d56f6a3ae1c8637fec4fec817d00',
      taille: 51873,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p141',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p141-c2a5f0c2.json'),
      empreinte:
          'c2a5f0c23c7f4c6ee44e7da096dfd244c4636d5c4a3f6bee39e30695e4c6ad54',
      taille: 50627,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p161',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p161-89317956.json'),
      empreinte:
          '8931795665c454d0a5ef2ea38daa32855990412ff0781ae4882207abcc09dfc0',
      taille: 49922,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p181',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p181-e3fea102.json'),
      empreinte:
          'e3fea102ca4d8f5eee05246ae914293963f5a58fd2ebccdb59a89efdc4ae0fb0',
      taille: 48407,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p201',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p201-3e0e198b.json'),
      empreinte:
          '3e0e198bc004bd37e4f5112d4c6da1431d0a6fdba2ccf41b52136a24760bae1b',
      taille: 50791,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p221',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p221-8fe0bd2e.json'),
      empreinte:
          '8fe0bd2e7042e9de04b484e805d684731ba2423c4607cd889f29bb00b61cecc4',
      taille: 51101,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p241',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p241-05530069.json'),
      empreinte:
          '055300691b1bfac0a3b65b5798646b70ac554a3407a8938f8a7b124d12802c17',
      taille: 50652,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p261',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p261-dc18f9d7.json'),
      empreinte:
          'dc18f9d7f31814b62b4becbe7bfff476ddeb3f91784e586f1b6bf33d224ab5bd',
      taille: 49799,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p281',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p281-d83ae367.json'),
      empreinte:
          'd83ae3674b70cfd2ffc69044e8b1bba3c5132d3622d8c94dcb15c10f121a9d85',
      taille: 52255,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p301',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p301-91f93611.json'),
      empreinte:
          '91f93611c636ab2c133db61e4a91fef8c0ff73b3912a70190a791a36eb16f0c4',
      taille: 52873,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p321',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p321-d14121aa.json'),
      empreinte:
          'd14121aa860947f052a26c5c6091ee0221f019471085bf2e1f8b0842c41ad552',
      taille: 48761,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p341',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p341-7cf0fa66.json'),
      empreinte:
          '7cf0fa669374c384d5cd491fc380d01a0641aef9aba09ba9ca949ae4a226f2c0',
      taille: 52282,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p361',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p361-617c2207.json'),
      empreinte:
          '617c2207e8fdf30001577d0d415b972a1c4104667431fba53383d5766dca1294',
      taille: 52649,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p381',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p381-940be7a7.json'),
      empreinte:
          '940be7a7d742a299990296b0e4fa8781f6bcb70640f12fa3f265d216335af4f2',
      taille: 49557,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p401',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p401-9555e378.json'),
      empreinte:
          '9555e378374c5299c47f3ea3f1fd5ba835ba882c0860f9ec18ca5d15762521a3',
      taille: 50215,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p421',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p421-22a23e0e.json'),
      empreinte:
          '22a23e0ecc649faa88a37cfb8de54d8a557e987fd8f41590ae791a70e9a6d602',
      taille: 51345,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p441',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p441-38065ae0.json'),
      empreinte:
          '38065ae027db3a9e7239c797921179343d8a88143c0adc0f32237ec4310d2f36',
      taille: 53021,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p461',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p461-a5046e4f.json'),
      empreinte:
          'a5046e4fe44ec09c2db153343be7c77db0786c80e7b6531b5dc2f4a9ef89b72b',
      taille: 49235,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p481',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p481-ea25ef6d.json'),
      empreinte:
          'ea25ef6d358f4130ad5b20dbfae23af0c433a3d1d42b72cbf89691f2fc35167c',
      taille: 51023,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p501',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p501-76f2066c.json'),
      empreinte:
          '76f2066c74a2cf7db4c1ac11d672aaad84504b2cdc4d07024c72e8ea2b7ac40c',
      taille: 53286,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p521',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p521-720c0950.json'),
      empreinte:
          '720c09502db6bef728390b00e76a5faa5fb79e31059e7abf49157352bf33a79f',
      taille: 52894,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p541',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p541-dd58f9a1.json'),
      empreinte:
          'dd58f9a1334408864d005ba110676485bcb51fd24fc0e38d526cd6a95c2c2491',
      taille: 52218,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p561',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p561-e1a90e6e.json'),
      empreinte:
          'e1a90e6e2800a9dc68256f1da6972d26d8249c9994fb7ec12f5796e0d7fdbbb5',
      taille: 53427,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p581',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p581-ea4f2c2c.json'),
      empreinte:
          'ea4f2c2c373deecb693918cfbb5d50c6ea784272413ca42e975ce786fedad519',
      taille: 46456,
      garder: true,
    ),
    RessourceLivre(
      id: 'madina15/p601',
      nature: NatureRessource.donnees,
      source: SourceWeb('livres/madina15-p601-509275db.json'),
      empreinte:
          '509275db625a0c9de43a7511ce9e59e01746913aa3fb401942596684d983def9',
      taille: 6020,
      garder: true,
    ),
  ],
);
