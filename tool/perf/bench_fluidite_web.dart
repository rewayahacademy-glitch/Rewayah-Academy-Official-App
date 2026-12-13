// FLUIDITE (lot 2, ligne 63 de la carte des consequences, 13/12/2026) : le
// banc de mesure du tableau de la direction, a construire en mode profile
// pour le web et a ouvrir dans Chromium (`tool/perf/mesurer_fluidite.mjs`).
//
// Il n'est pas branche a l'application (cible `-t` a part) et ne lit aucune
// donnee reelle : 200 lignes inventees, six colonnes, la vraie
// `DataCollection` et le vrai theme. Il mesure, image par image
// (`FrameTiming` du moteur) :
//   1. la premiere image du tableau (page jamais vue) ;
//   2. le retour sur le tableau deja vu (dix fois) ;
//   3. le defilement continu (24 points par image, 240 images).
// Le resultat s'ecrit dans la console du navigateur, une ligne
// `MESURE {json}`.
//
// Construire : flutter build web --profile --no-web-resources-cdn
//   -t tool/perf/bench_fluidite_web.dart -o <dossier>
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/data_collection.dart';

const List<String> _prenoms = <String>[
  'Ilyas',
  'Maryam',
  'Soulayman',
  'Hafsa',
  'Anas',
  'Zaynab',
  'Bilal',
  'Khadija',
  'Yahya',
  'Ruqayya',
];
const List<String> _noms = <String>[
  'Exemple-Nord',
  'Testelli',
  'Fictif Al-Badr',
  'Modele',
  'Essai-Sud',
  'Demonstration',
];
const List<String> _etats = <String>[
  'A placer',
  'En classe · Classe An-Nour 3',
  'En pause jusqu au 31/01/2027',
  'Premier paiement attendu',
  'Suspendu (paiement en retard de 12 jours)',
];

class _Ligne {
  const _Ligne(this.i);
  final int i;
  String get nom =>
      '${_prenoms[i % _prenoms.length]} ${_noms[(i * 7) % _noms.length]}';
  String get matricule => 'RA-26-${(4817 + i * 37) % 10000}';
  String get etat => _etats[(i * 3) % _etats.length];
  String get famille => 'Famille ${_noms[(i * 5) % _noms.length]}';
  String get creneau =>
      'Dimanche ${(i % 12) + 8} h 30 · ${i % 2 == 0 ? 'Enfants' : 'Adultes'}';
  String get depuis => '${(i % 28) + 1}/1${i % 3}/2026';
}

final List<_Ligne> _lignes = List<_Ligne>.unmodifiable(<_Ligne>[
  for (int i = 0; i < 200; i++) _Ligne(i),
]);

List<ColonneDonnees<_Ligne>> _colonnes() => <ColonneDonnees<_Ligne>>[
  ColonneDonnees<_Ligne>(
    titre: 'Eleve',
    texte: (_Ligne l) => l.nom,
    role: RoleColonne.identifiante,
  ),
  ColonneDonnees<_Ligne>(titre: 'Matricule', texte: (_Ligne l) => l.matricule),
  ColonneDonnees<_Ligne>(titre: 'Etat', texte: (_Ligne l) => l.etat),
  ColonneDonnees<_Ligne>(titre: 'Famille', texte: (_Ligne l) => l.famille),
  ColonneDonnees<_Ligne>(titre: 'Creneau', texte: (_Ligne l) => l.creneau),
  ColonneDonnees<_Ligne>(titre: 'Depuis', texte: (_Ligne l) => l.depuis),
];

void main() {
  runApp(const _Banc());
}

class _Banc extends StatefulWidget {
  const _Banc();

  @override
  State<_Banc> createState() => _BancEtat();
}

class _BancEtat extends State<_Banc> {
  bool _tableau = false;
  final GlobalKey _cle = GlobalKey();
  final List<FrameTiming> _images = <FrameTiming>[];
  final double _echelle = Uri.base.queryParameters['echelle'] == '2' ? 2 : 1;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_images.addAll);
    unawaited(_derouler());
  }

  Future<void> _attendre(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// Montre ou cache le tableau ; rend la duree jusqu'a la fin de l'image
  /// (horloge du programme) et les durees de construction et de dessin de
  /// cette image (moteur).
  Future<Map<String, double>> _basculer(bool tableau) async {
    final int avant = _images.length;
    final Stopwatch sw = Stopwatch()..start();
    final Completer<void> fin = Completer<void>();
    final Stopwatch travail = Stopwatch();
    setState(() => _tableau = tableau);
    SchedulerBinding.instance
      ..scheduleFrameCallback((_) => travail.start())
      ..addPostFrameCallback((_) {
        travail.stop();
        fin.complete();
      });
    await fin.future;
    final double programme = sw.elapsedMicroseconds / 1000;
    await _attendre(250);
    final List<FrameTiming> nouvelles = _images.sublist(avant);
    final FrameTiming? image = nouvelles.isEmpty ? null : nouvelles.first;
    return <String, double>{
      'jusqu_a_fin_image_ms': programme,
      'travail_image_ms': travail.elapsedMicroseconds / 1000,
      'construction_ms': (image?.buildDuration.inMicroseconds ?? -1000) / 1000,
      'dessin_ms': (image?.rasterDuration.inMicroseconds ?? -1000) / 1000,
      'total_ms': (image?.totalSpan.inMicroseconds ?? -1000) / 1000,
    };
  }

  ScrollableState? _defilable() {
    ScrollableState? trouve;
    void visiter(Element e) {
      if (trouve != null) return;
      if (e is StatefulElement && e.state is ScrollableState) {
        final ScrollableState s = e.state as ScrollableState;
        if (s.position.maxScrollExtent > 0) {
          trouve = s;
          return;
        }
      }
      e.visitChildren(visiter);
    }

    _cle.currentContext?.visitChildElements(visiter);
    return trouve;
  }

  Future<void> _derouler() async {
    await _attendre(3000); // polices et moteur charges
    final Map<String, Object> r = <String, Object>{'echelle': _echelle};
    r['premiere_image'] = await _basculer(true);
    final List<Map<String, double>> retours = <Map<String, double>>[];
    for (int i = 0; i < 10; i++) {
      await _basculer(false);
      retours.add(await _basculer(true));
    }
    r['retours'] = retours;
    // Defilement : 24 points par image, 240 images.
    final ScrollableState? s = _defilable();
    final List<Map<String, double>> defilement = <Map<String, double>>[];
    final List<double> travaux = <double>[];
    if (s != null) {
      final int avant = _images.length;
      for (int i = 0; i < 240; i++) {
        final Completer<void> fin = Completer<void>();
        final Stopwatch travail = Stopwatch();
        s.position.jumpTo(
          (s.position.pixels + 24).clamp(0, s.position.maxScrollExtent),
        );
        SchedulerBinding.instance
          ..scheduleFrameCallback((_) => travail.start())
          ..addPostFrameCallback((_) {
            travail.stop();
            fin.complete();
          });
        await fin.future;
        travaux.add(travail.elapsedMicroseconds / 1000);
      }
      await _attendre(500);
      for (final FrameTiming f in _images.sublist(avant)) {
        defilement.add(<String, double>{
          'construction_ms': f.buildDuration.inMicroseconds / 1000,
          'dessin_ms': f.rasterDuration.inMicroseconds / 1000,
          'total_ms': f.totalSpan.inMicroseconds / 1000,
        });
      }
    }
    r['defilement'] = defilement;
    r['defilement_travail_ms'] = travaux;
    // ignore: avoid_print, la console est le canal du banc.
    print('MESURE ${jsonEncode(r)}');
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
    builder: (BuildContext c, Widget? enfant) => MediaQuery(
      data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(_echelle)),
      child: enfant!,
    ),
    home: Scaffold(
      body: _tableau
          ? KeyedSubtree(
              key: _cle,
              child: DataCollection<_Ligne>(
                colonnes: _colonnes(),
                lignes: _lignes,
              ),
            )
          : const SizedBox.expand(),
    ),
  );
}
