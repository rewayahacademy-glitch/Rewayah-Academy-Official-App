import 'dart:async';

import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';
import 'package:rewayah_academy/core/tc_coran/port_navigation_coran.dart';

import '../goldens/corpus_reference.dart';

/// Un corpus en memoire, pose sur le golden.
///
/// **Il ne recopie pas la logique de l'adaptateur** : il rend les donnees, et
/// c'est le moteur qui est teste. L'adaptateur reel, lui, se teste separement
/// au-dessus d'un faux `ServiceCoran`.
class FauxCorpusCoran implements PortCorpusCoran {
  /// Cree un corpus a partir du golden.
  FauxCorpusCoran(this.reference);

  /// Le corpus de reference.
  final CorpusReference reference;

  /// Mis a vrai pour verifier le chemin « lecture impossible ».
  bool echoue = false;

  @override
  Future<List<SourateVM>> sourates() async {
    if (echoue) {
      throw const EchecCorpusCoran('faux corpus en echec');
    }
    return reference.sourates;
  }

  @override
  Future<PageCorpus?> page(int numeroPage) async {
    if (echoue) {
      throw const EchecCorpusCoran('faux corpus en echec');
    }
    for (final PageCorpus p in reference.pages) {
      if (p.numero == numeroPage) {
        return p;
      }
    }
    return null;
  }

  @override
  Future<PageCorpus?> pageDeAyah({
    required int sourate,
    required int ayah,
  }) async {
    for (final PageCorpus p in reference.pages) {
      for (final VersetCorpus v in p.versets) {
        if (v.sourate == sourate && v.numero == ayah) {
          return p;
        }
      }
    }
    return null;
  }

  @override
  Future<int?> pageDeDebutDeSourate(int sourate) async =>
      (await pageDeAyah(sourate: sourate, ayah: 1))?.numero;

  @override
  Future<int?> pageDeDebutDeJuz(int juz) async {
    for (final PageCorpus p in reference.pages) {
      if (p.juzNumero == juz) {
        return p.numero;
      }
    }
    return null;
  }

  @override
  Future<List<ResultatRechercheCoran>> rechercher(String requete) async =>
      const <ResultatRechercheCoran>[];
}

/// Un `ServiceCoran` en memoire, pose sur le golden.
///
/// Sert a tester l'adaptateur reel `CorpusDepuisServiceCoran`, sans Supabase.
class FauxServiceCoranGolden implements ServiceCoran {
  /// Cree le faux service.
  FauxServiceCoranGolden(this.reference);

  /// Le corpus de reference.
  final CorpusReference reference;

  /// Mis a vrai pour que toutes les lectures rendent `null`.
  bool echoue = false;

  @override
  Future<List<Sourate>?> sourates() async {
    if (echoue) {
      return null;
    }
    return <Sourate>[
      for (final SourateVM s in reference.sourates)
        Sourate(
          numero: s.numero,
          nomArabe: s.nomArabe,
          nomTranslittere: s.nomTranslittere,
          lieuRevelation: s.mecquoise ? 'mecque' : 'medine',
          nombreVersets: s.nombreVersets,
        ),
    ];
  }

  @override
  Future<PageCoran?> page(int numero) async {
    if (echoue) {
      return null;
    }
    for (final PageCorpus p in reference.pages) {
      if (p.numero != numero) {
        continue;
      }
      return PageCoran(
        numero: p.numero,
        juzNumero: p.juzNumero,
        versets: <VersetCoran>[
          for (final VersetCorpus v in p.versets)
            VersetCoran(
              sourateNumero: v.sourate,
              numero: v.numero,
              texte: v.texte,
              pageNumero: v.pageNumero,
            ),
        ],
      );
    }
    return PageCoran(numero: numero, versets: const <VersetCoran>[]);
  }

  @override
  Future<int?> pageDe(int sourate, int verset) async {
    if (echoue) {
      return null;
    }
    for (final PageCorpus p in reference.pages) {
      for (final VersetCorpus v in p.versets) {
        if (v.sourate == sourate && v.numero == verset) {
          return p.numero;
        }
      }
    }
    return null;
  }

  @override
  Future<({int sourate, int verset})?> debutDeJuz(int juz) async {
    if (echoue) {
      return null;
    }
    for (final PageCorpus p in reference.pages) {
      if (p.juzNumero != juz || p.versets.isEmpty) {
        continue;
      }
      final VersetCorpus premier = p.versets.first;
      return (sourate: premier.sourate, verset: premier.numero);
    }
    return null;
  }
}

/// Une navigation en memoire, pour monter un ecran sans session ni Supabase.
class FauxNavigationCoran implements PortNavigationCoran {
  /// Cree la navigation.
  FauxNavigationCoran({this.personnelle, this.groupe});

  /// La position personnelle rendue par le port.
  PositionLecture? personnelle;

  /// La position de groupe rendue par le port.
  PositionLecture? groupe;

  /// Les pages que l'ecran a gardees, avec leur origine.
  final List<PageArretee> ecritures = <PageArretee>[];

  /// Sa place, telle que le Coran ouvert la rend.
  Future<PositionLecture?> dernierePositionPersonnelle() async => personnelle;

  @override
  Future<int?> pageDe(CibleCoran cible) async => switch (cible) {
    CiblePage(page: final int page) => page,
    CibleSourate(sourate: final int sourate) => sourate,
    CibleJuz(juz: final int juz) => juz,
    CibleAyah(sourate: final int sourate) => sourate,
  };

  @override
  LectureCoran ouvrir({
    void Function(PositionLecture place)? asseoir,
    void Function(PositionLecture place)? proposer,
  }) {
    if (asseoir != null) {
      scheduleMicrotask(() {
        if (personnelle case final PositionLecture place) asseoir(place);
      });
    }
    return _FausseLecture(this);
  }

  @override
  Future<PositionLecture?> positionDeGroupe(String sessionId) async => groupe;

  @override
  Future<List<ResultatRechercheCoran>> rechercheRapide(String requete) async =>
      const <ResultatRechercheCoran>[];
}

/// Le Coran ouvert, sans carnet : il garde ce qu'on lui donne, une fois une page
/// tournee.
class _FausseLecture implements LectureCoran {
  _FausseLecture(this._navigation);

  final FauxNavigationCoran _navigation;
  bool _tournee = false;

  @override
  String? get enfant => null;

  @override
  Future<PositionLecture?> get place =>
      _navigation.dernierePositionPersonnelle();

  @override
  void tourner() => _tournee = true;

  @override
  bool garder(PageArretee page) {
    if (!_tournee || page.origine != OrigineNavigation.personnelle) {
      return false;
    }
    _navigation.ecritures.add(page);
    return true;
  }

  @override
  void envoyer() {}

  @override
  void rouvrir() {}

  @override
  void fermer([PageArretee? derniere]) {
    if (derniere != null) garder(derniere);
  }
}

/// Une source de layout qui se dit fidele et rend de vraies lignes.
///
/// **Elle n'existe que dans les tests.** Aucune donnee de ligne n'existe dans
/// le depot ; ce faux sert a verifier que le chemin « lignes reelles » du
/// moteur et du renderer fonctionne le jour ou une source apparaitra, et que
/// `DisponibiliteLayout.fidele` remonte bien jusqu'a l'ecran.
class FauxLayoutFidele implements PortLayoutMushaf {
  /// Cree la source.
  const FauxLayoutFidele(this.lignesParPage);

  /// Les lignes servies, par numero de page.
  final Map<int, List<SectionLigne>> lignesParPage;

  @override
  Future<DisponibiliteLayout> disponibilite() async =>
      DisponibiliteLayout.fidele;

  @override
  Future<LayoutPage?> layoutDe(int numeroPage) async {
    final List<SectionLigne>? lignes = lignesParPage[numeroPage];
    if (lignes == null) {
      return null;
    }
    return LayoutPage(
      numeroPage: numeroPage,
      lignes: lignes,
      nombreLignes: lignes.length,
      ratioLargeurSurHauteur: 2 / 3,
    );
  }
}
