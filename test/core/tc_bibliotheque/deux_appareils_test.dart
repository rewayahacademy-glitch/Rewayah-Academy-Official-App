// Une personne lit sur deux appareils, ou un parent avec ses enfants, sur un
// reseau rapide, lent ou coupe : des milliers de suites tirees au hasard. Chaque
// fois que le compte recoit une page, on regarde ce que l'ecran avait montre
// avant : une page lue ailleurs ne s'efface pas sans avoir ete vue, que le reseau
// ait manque ou non (pilote, 25/12/2026). Une page gardee ici ne se perd pas non
// plus, et rien ne passe d'une personne a une autre.

import 'dart:async';
import 'dart:math' as math;

// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart' show DebugPrintCallback, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/preferences/stockage_lecture.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/carnet_lecture.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';

import '../../support/faux_ma_lecture.dart';

const String _livre = 'c1a55e00-0000-4000-8000-000000000004';
const String _aicha = '5f0c4a1e-0000-4000-8000-0000000000a1';

/// Un enfant que le compte ne nomme jamais.
const String _inconnu = '5f0c4a1e-0000-4000-8000-0000000000ff';

final DateTime _debut = DateTime.utc(2026, 12, 25, 6);

/// Qui lit : un compte, et l'enfant choisi ; `null`, la personne elle-meme.
typedef _Qui = (String compte, String? enfant);

int? _numero(PlaceLecture? p) => p == null ? null : int.parse(p.endroit!);

/// Une page tournee. Chacune a son numero, qui ne sert qu'une fois : on sait donc
/// toujours d'ou vient une place.
class _Page {
  _Page(this.numero, this.ecran, this.vues) : apresReponse = ecran.saitQuiLit;

  final int numero;
  final _Ecran ecran;

  /// Les pages que l'ecran avait montrees, ou proposees, avant qu'on la tourne.
  final Set<int> vues;

  /// Vrai quand le compte avait repondu : on savait pour qui on lisait.
  final bool apresReponse;

  bool ecrite = false;
}

class _Monde {
  _Monde(this.hasard, this.async);

  final math.Random hasard;
  final FakeAsync async;
  final List<String> suite = <String>[];
  final Map<int, _Page> pages = <int, _Page>{};
  final List<String> fautes = <String>[];
  int montrees = 0, proposees = 0, ecrites = 0, croisees = 0, _tic = 0;

  /// Ce que le serveur garde, et le rang de l'envoi qui l'a apporte.
  final Map<_Qui, PlaceLecture> places = <_Qui, PlaceLecture>{};
  final Map<_Qui, int> apportee = <_Qui, int>{};

  /// Combien de demandes le serveur a traitees.
  int traitees = 0;

  /// Deux gestes ne tombent jamais au meme instant.
  DateTime get maintenant =>
      _debut.add(async.elapsed + Duration(milliseconds: ++_tic));

  void dire(String quoi) => suite.add('${async.elapsed.inMilliseconds} $quoi');

  String raison(String quoi) => '$quoi\n${suite.join('\n')}';

  void faute(String quoi) {
    dire('   !! $quoi');
    fautes.add(quoi);
  }

  /// `ma_lecture` : la plus recente gagne, une date du futur est ramenee a
  /// maintenant, les enfants ne vont qu'avec soi-meme.
  ReponseLecture traiter(
    _Appareil appareil,
    List<PlaceLecture> recues,
    String? lecteur,
  ) {
    traitees++;
    if (lecteur != null && lecteur != _aicha) throw StateError('42501');
    final String compte = appareil.compte;
    final _Qui qui = (compte, lecteur);
    final DateTime la = maintenant;
    for (final PlaceLecture p in recues) {
      final PlaceLecture? avant = places[qui];
      final DateTime le = p.le.isAfter(la) ? la : p.le;
      if (avant != null && !le.isAfter(avant.le)) continue;
      final int n = _numero(p)!;
      final int? m = _numero(avant);
      dire('   le compte recoit $n, avait $m, $qui');
      if (m != null && m != n && !savait(n, m)) {
        // Arrivee pendant que celle-ci partait : l'appareil venait de demander.
        apportee[qui]! > (appareil.dit[qui] ?? 0)
            ? croisees++
            : faute('$m s efface sans avoir ete vue ($n)');
      }
      places[qui] = p.avec(
        le: le,
        avecUnParent: lecteur != null,
        aEnvoyer: false,
      );
      apportee[qui] = traitees;
    }
    LectureDe de(String? enfant) => LectureDe(
      id: enfant,
      prenom: enfant == null ? '' : 'Aïcha',
      places: placesDe(<PlaceLecture>[?places[(compte, enfant)]]),
    );
    return (
      lecture: de(lecteur),
      enfants: lecteur == null ? <LectureDe>[de(_aicha)] : null,
      bibliotheque: null,
    );
  }

  /// Vrai quand la page [n] a ete tournee en ayant vu [autre], ou apres une page
  /// qui l'avait vue.
  bool savait(int n, int autre, [Set<int>? deja]) {
    final _Page? page = pages[n];
    if (page == null || !(deja ??= <int>{}).add(n)) return false;
    return page.vues.contains(autre) ||
        page.vues.any((int v) => savait(v, autre, deja));
  }
}

/// L'ecran d'un livre, comme les deux vrais : il va ou on lui dit tant que rien
/// n'est tourne, propose sinon, et garde la page ou l'on s'arrete.
class _Ecran {
  _Ecran(this.appareil, this.qui) {
    lecture = appareil.carnet.ouvrir(
      _livre,
      asseoir: asseoir,
      proposer: proposer,
    );
    unawaited(
      lecture.prete.then((_) {
        pret = true;
        asseoir();
      }),
    );
  }

  final _Appareil appareil;
  final _Qui qui;
  late final LectureOuverte lecture;

  int? page;
  int? connue;

  /// Vrai quand le livre est a l'ecran : d'ici la, rien ne se tourne.
  bool pret = false;
  bool aGarder = false;
  bool ferme = false;
  final Set<int> vues = <int>{};

  /// Le compte a repondu une fois : on sait pour qui on lit.
  bool saitQuiLit = false;

  _Monde get monde => appareil.monde;

  PlaceLecture _place() =>
      PlaceLecture(ressource: _livre, le: appareil.heure, endroit: '$page');

  void asseoir() {
    if (ferme) return;
    final int? sue = _numero(lecture.place);
    if (sue == null || sue == connue) return;
    monde
      ..dire('   ${appareil.nom} va a $sue')
      ..montrees += 1;
    page = connue = sue;
    vues.add(sue);
  }

  void proposer(PlaceLecture place) {
    if (ferme) return;
    final int la = _numero(place)!;
    connue = _numero(lecture.place);
    if (!vues.add(la) && la == page) monde.faute('$la se propose, on y est');
    monde
      ..dire('   ${appareil.nom} propose $la')
      ..proposees += 1;
  }

  void tourner() {
    final int n = monde.pages.length + 1;
    monde.pages[n] = _Page(n, this, Set<int>.of(vues));
    vues.add(n);
    page = n;
    aGarder = true;
    lecture.tourner();
  }

  /// La page est restee sous les yeux ; ou la meme, dans une autre taille.
  void arreter() {
    if (page == null || !lecture.garder(_place())) return;
    if (_numero(lecture.place) != page) monde.faute('$page ne se garde pas');
    aGarder = false;
    connue = page;
  }

  void fermer() {
    ferme = true;
    lecture.fermer(aGarder ? _place() : null);
  }
}

/// Un appareil : ce qu'il garde, l'application ouverte, et son reseau.
class _Appareil implements PortMaLecture {
  _Appareil(this.monde, this.nom, {this.avance = Duration.zero});

  final _Monde monde;
  final String nom;

  /// Son horloge, en avance ou en retard.
  final Duration avance;
  final StockagePreferencesMemoire disque = StockagePreferencesMemoire();
  String compte = 'parent';
  ProviderContainer? app;
  _Ecran? ecran;
  final List<_Ecran> ecrans = <_Ecran>[];

  /// La derniere demande dont il a recu la reponse, par personne : ce qui etait
  /// arrive au compte avant elle, il le sait.
  final Map<_Qui, int> dit = <_Qui, int>{};

  /// Ou en est chacun, d'apres lui.
  final Map<_Qui, PlaceLecture?> ici = <_Qui, PlaceLecture?>{};
  String reseau = 'rapide';
  final List<void Function({required bool perdue})> enRoute =
      <void Function({required bool perdue})>[];

  DateTime get heure => monde.maintenant.add(avance);
  ControleurCarnet get carnet => app!.read(carnetLectureProvider.notifier);

  void lancer() {
    app?.dispose();
    ecran = null;
    ecrans.clear();
    ici.clear();
    app = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(() => SessionFixe(compte)),
        portMaLectureProvider.overrideWithValue(this),
        stockageMushafProvider.overrideWithValue(disque),
      ],
    )..listen(carnetLectureProvider, (_, CarnetLecture c) => _surCarnet(c));
    monde.async.flushMicrotasks();
  }

  void ouvrir(String? enfant) {
    final SelectionEleveControleur choix = app!.read(
      selectionEleveProvider.notifier,
    );
    enfant == null ? choix.effacer() : choix.choisir(enfant);
    monde.dire('$nom ouvre ${enfant ?? 'pour soi'}');
    ecrans.add(ecran = _Ecran(this, (compte, enfant)));
  }

  void fermer() {
    monde.dire('$nom ferme a ${ecran?.page}');
    ecran?.fermer();
    ecran = null;
  }

  void repondre({bool perdue = false}) {
    monde.dire('$nom : ${perdue ? 'pas de reponse' : 'reponse'}');
    enRoute.removeAt(0)(perdue: perdue);
  }

  /// Le carnet change ici.
  void _surCarnet(CarnetLecture c) {
    for (final String? enfant in <String?>[null, _aicha]) {
      final _Qui qui = (compte, enfant);
      final PlaceLecture? place = c.de(enfant).places[_livre];
      final int? n = _numero(place);
      final PlaceLecture? avant = ici[qui];
      ici[qui] = place;
      final _Page? page = monde.pages[n];
      final bool tourneeIci = page != null && ecrans.contains(page.ecran);
      // Une page gardee ici y reste, jusqu'a la suivante, ou une plus recente.
      if (avant != null &&
          avant.aEnvoyer &&
          n != _numero(avant) &&
          !(tourneeIci && n! > _numero(avant)!) &&
          !(place != null && !place.aEnvoyer && place.le.isAfter(avant.le))) {
        monde.faute('${_numero(avant)} se perd ici, pour $n');
      }
      if (page == null || page.ecrite || !tourneeIci) continue;
      page.ecrite = true;
      monde
        ..dire('   $nom ecrit $n')
        ..ecrites += 1;
      if (page.ecran.qui.$2 == _inconnu
          ? qui.$2 != null || !page.apresReponse
          : page.ecran.qui != qui) {
        monde.faute('$n chez $qui, lue par ${page.ecran.qui}');
      }
    }
  }

  @override
  Future<ReponseLecture?> echanger({
    List<PlaceLecture> places = const <PlaceLecture>[],
    String? mode,
    String? bibliotheque,
    String? lecteur,
  }) {
    final Completer<ReponseLecture?> c = Completer<ReponseLecture?>();
    // Le serveur traite la demande quand elle part, ou quand elle arrive.
    ReponseLecture? rendu;
    Object? refus;
    int rang = 0;
    void traiter() {
      try {
        rendu = monde.traiter(this, places, lecteur);
      } on StateError catch (e) {
        refus = e;
      }
      rang = monde.traitees;
    }

    final String de = compte;
    void conclure({required bool perdue}) {
      if (perdue || refus != null) {
        return c.completeError(refus ?? StateError('hors ligne'));
      }
      if (lecteur == null) {
        for (final _Ecran e in ecrans) {
          e.saitQuiLit = true;
        }
      }
      // La reponse sur un enfant ne dit rien de son parent.
      for (final String? e in <String?>[if (lecteur == null) null, _aicha]) {
        dit[(de, e)] = rang;
      }
      c.complete(rendu);
    }

    switch (reseau) {
      case 'coupe':
        conclure(perdue: true);
      case 'rapide':
        traiter();
        conclure(perdue: false);
      default:
        final bool aLEnvoi = monde.hasard.nextBool();
        if (aLEnvoi) traiter();
        enRoute.add(({required bool perdue}) {
          if (!aLEnvoi && !perdue) traiter();
          conclure(perdue: perdue);
        });
    }
    return c.future;
  }
}

int _montrees = 0, _proposees = 0, _ecrites = 0, _croisees = 0, _tenues = 0;

/// Une suite de soixante gestes, puis tout s'arrange : les livres se ferment, le
/// reseau revient, et chaque appareil se rouvre ou l'on en est.
void _jouer(int graine, {required bool enfants}) => fakeAsync((
  FakeAsync async,
) {
  final math.Random hasard = math.Random(graine);
  final _Monde monde = _Monde(hasard, async)..dire('graine $graine');
  final List<_Appareil> tous = <_Appareil>[
    for (final String nom in <String>['A', 'B'])
      _Appareil(
        monde,
        nom,
        avance: hasard.nextInt(3) == 0
            ? Duration(minutes: hasard.nextInt(240) - 120)
            : Duration.zero,
      )..lancer(),
  ];
  for (int pas = 0; pas < 60; pas++) {
    final _Appareil a = tous[hasard.nextInt(2)];
    final _Ecran? ecran = a.ecran;
    switch (hasard.nextInt(16)) {
      case 0 || 1 || 2 when ecran == null:
        a.ouvrir(
          enfants
              ? <String?>[null, _aicha, _aicha, _inconnu][hasard.nextInt(4)]
              : null,
        );
      case 3 || 4 || 5 || 6 when ecran != null && ecran.pret:
        ecran.tourner();
        monde.dire('${a.nom} tourne ${ecran.page}');
      case 7 || 8 when ecran != null:
        async.elapse(AppDelais.pageLue);
        monde.dire('${a.nom} s arrete a ${ecran.page}');
        ecran.arreter();
      case 9 when ecran != null:
        a.fermer();
      case 10 when ecran != null:
        monde.dire('${a.nom} passe derriere, et revient');
        if (ecran.aGarder) ecran.arreter();
        ecran.lecture.envoyer();
        async.elapse(Duration(seconds: hasard.nextInt(20)));
        ecran.lecture.rouvrir();
      case 11:
        a.reseau = const <String>[
          'rapide',
          'lent',
          'lent',
          'lent',
          'coupe',
        ][hasard.nextInt(5)];
        monde.dire('${a.nom} : reseau ${a.reseau}');
      case 12 || 13 when a.enRoute.isNotEmpty:
        a.repondre(perdue: hasard.nextInt(4) == 0);
      case 14 when hasard.nextInt(3) == 0:
        a.enRoute.clear();
        if (hasard.nextInt(3) == 0) {
          a.compte = a.compte == 'parent' ? 'autre' : 'parent';
        }
        monde.dire('${a.nom} : l application se relance, ${a.compte}');
        a.lancer();
      default:
        async.elapse(Duration(milliseconds: hasard.nextInt(9000)));
    }
    async.flushMicrotasks();
  }
  for (final _Appareil a in tous) {
    a
      ..reseau = 'rapide'
      ..fermer();
    async.flushMicrotasks();
    while (a.enRoute.isNotEmpty) {
      a.repondre();
      async.flushMicrotasks();
    }
  }
  for (int tour = 0; tour < 2; tour++) {
    for (final _Appareil a in tous) {
      unawaited(a.carnet.relire());
      async.elapse(const Duration(minutes: 1));
    }
  }
  expect(monde.fautes, isEmpty, reason: monde.raison('ecrit a tort'));
  final Map<_Qui, PlaceLecture> avant = Map<_Qui, PlaceLecture>.of(
    monde.places,
  );
  final List<String?> lecteurs = <String?>[null, if (enfants) _aicha];
  for (final _Appareil a in tous) {
    for (final String? enfant in lecteurs) {
      a.ouvrir(enfant);
      async.elapse(const Duration(minutes: 1));
      final PlaceLecture? ici = a.ici[(a.compte, enfant)];
      final int? la = _numero(monde.places[(a.compte, enfant)]);
      expect(
        a.ecran!.page,
        _numero(ici),
        reason: monde.raison('${a.nom} ne s ouvre pas ou l on en est'),
      );
      if (ici?.aEnvoyer ?? false) {
        // Une page d'ici, que l'autre ne connaissait pas : elle le dit.
        expect(
          a.ecran!.vues,
          contains(la),
          reason: monde.raison('${a.nom} ne propose pas $la'),
        );
        _tenues++;
      } else {
        expect(_numero(ici), la, reason: monde.raison('${a.nom} se trompe'));
      }
      a.ecran!.arreter();
      async.elapse(const Duration(minutes: 1));
      a.fermer();
      async.elapse(const Duration(minutes: 1));
    }
  }
  expect(monde.places, avant, reason: monde.raison('ouvrir a ecrit'));
  // Rien ne reste retenu : la page suivante part.
  for (final _Appareil a in tous) {
    for (final String? enfant in lecteurs) {
      a.ouvrir(enfant);
      async.elapse(const Duration(minutes: 1));
      a.ecran!
        ..tourner()
        ..arreter();
      final int? page = a.ecran!.page;
      async.elapse(const Duration(minutes: 1));
      a.fermer();
      async.elapse(const Duration(minutes: 1));
      expect(
        _numero(monde.places[(a.compte, enfant)]),
        page,
        reason: monde.raison('${a.nom} retient sa page'),
      );
    }
  }
  expect(monde.fautes, isEmpty, reason: monde.raison('ecrit a tort'));
  for (final _Appareil a in tous) {
    a.app!.dispose();
  }
  _montrees += monde.montrees;
  _proposees += monde.proposees;
  _ecrites += monde.ecrites;
  _croisees += monde.croisees;
});

void main() {
  setUp(() {
    _montrees = _proposees = _ecrites = _croisees = _tenues = 0;
    // Des milliers de coupures de reseau : le journal les dirait toutes.
    final DebugPrintCallback journal = debugPrint;
    debugPrint = (String? _, {int? wrapWidth}) {};
    addTearDown(() => debugPrint = journal);
  });

  for (final (String quoi, bool enfants, int premiere) in <(String, bool, int)>[
    ('une personne, sur deux appareils', false, 0),
    ('un parent et ses enfants, sur deux appareils', true, 10000),
  ]) {
    test(quoi, () {
      for (int graine = 0; graine < 1500; graine++) {
        _jouer(premiere + graine, enfants: enfants);
      }
      expect(_ecrites, greaterThan(2000));
      expect(_montrees, greaterThan(1000));
      expect(_proposees, greaterThan(500));
      expect(_tenues, greaterThan(100));
      // Deux appareils a la meme seconde : rare, et rien d'autre ne passe.
      expect(_croisees, lessThan(_ecrites ~/ 50));
    });
  }

  test('un seul appareil : la derniere page tournee ne se perd jamais', () {
    int gardees = 0;
    for (int graine = 0; graine < 1500; graine++) {
      fakeAsync((FakeAsync async) {
        final math.Random hasard = math.Random(20000 + graine);
        final _Monde monde = _Monde(hasard, async)..dire('graine $graine');
        final _Appareil a = _Appareil(monde, 'A')..lancer();
        int? derniere;
        for (int pas = 0; pas < 30; pas++) {
          final _Ecran? ecran = a.ecran;
          switch (hasard.nextInt(10)) {
            case 0 || 1 when ecran == null:
              a.ouvrir(null);
              async.elapse(AppDelais.placeDuCompte);
              expect(
                a.ecran!.page,
                derniere,
                reason: monde.raison('ouverture'),
              );
            case 2 || 3 || 4 when ecran != null && ecran.pret:
              ecran.tourner();
              derniere = ecran.page;
              monde.dire('tourne $derniere');
              if (hasard.nextBool()) {
                async.elapse(AppDelais.pageLue);
                ecran.arreter();
              }
            case 5 when ecran != null:
              a.fermer();
            case 6:
              a.reseau = const <String>[
                'rapide',
                'lent',
                'coupe',
              ][hasard.nextInt(3)];
              monde.dire('reseau ${a.reseau}');
            case 7 || 8 when a.enRoute.isNotEmpty:
              a.repondre(perdue: hasard.nextBool());
            default:
              async.elapse(Duration(milliseconds: hasard.nextInt(7000)));
          }
          async.flushMicrotasks();
        }
        a
          ..reseau = 'rapide'
          ..fermer();
        async.flushMicrotasks();
        while (a.enRoute.isNotEmpty) {
          a.repondre();
          async.flushMicrotasks();
        }
        unawaited(a.carnet.relire());
        async.elapse(const Duration(minutes: 1));
        expect(monde.fautes, isEmpty, reason: monde.raison('ecrit a tort'));
        expect(
          _numero(monde.places[('parent', null)]),
          derniere,
          reason: monde.raison('la derniere page tournee'),
        );
        if (derniere != null) gardees++;
        a.app!.dispose();
      });
    }
    expect(gardees, greaterThan(1000));
  });
}
