// Le detail d'une seance de la famille, quand l'ancien cahier n'existe pas : il
// dit ce que le point de fin de seance dit deja au Suivi. « Pas encore
// disponible » seulement tant que le point n'est pas envoye.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_partage_pedagogique.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/point_seance/passage_cahier.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/suivi_foyer/bloc_compte_rendu.dart';

import '../../fixtures/ped_apres/faux_partage_pedagogique.dart';
import '../../support/harnais.dart';

SeancePassee _seance(
  String id, {
  ReponsePoint? reponse,
  Set<RemarquePoint> remarques = const <RemarquePoint>{},
  bool envoye = true,
  String? note,
}) => SeancePassee(
  seanceId: id,
  debut: DateTime(2026, 11, 8, 18),
  presence: PresencePoint.presente,
  reponse: reponse,
  remarques: remarques,
  pointEnvoye: envoye,
  note: note,
);

Future<void> _monter(
  WidgetTester tester,
  Future<HistoriqueSeances?> Function() lire, {
  bool attendre = true,
  bool partage = true,
}) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      const Scaffold(
        body: SingleChildScrollView(
          child: BlocCompteRendu(seanceId: 's1', eleveId: 'e1'),
        ),
      ),
      surcharges: <Override>[
        portPartagePedagogiqueProvider.overrideWithValue(
          FauxPartagePedagogique()..classeActive = partage,
        ),
        sansPersonneConnectee(),
        historiqueSeancesProvider.overrideWith((Ref _, String _) => lire()),
      ],
    ),
  );
  if (attendre) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final Finder attente = find.text(t.historique.compteRendu.enAttentePhrase);

  testWidgets('le point est envoye : ses mots, plus « pas encore '
      'disponible »', (WidgetTester tester) async {
    await _monter(
      tester,
      () async => HistoriqueSeances(
        seances: <SeancePassee>[
          _seance('s2', reponse: ReponsePoint.acquis),
          _seance(
            's1',
            reponse: ReponsePoint.aRenforcer,
            remarques: const <RemarquePoint>{RemarquePoint.prononciation},
            note: 'Note interne',
          ),
        ],
      ),
    );
    expect(attente, findsNothing);
    expect(find.textContaining('prononciation'), findsOneWidget);
    // Ni une autre seance, ni la note, que la famille ne lit pas au Suivi.
    expect(find.text(t.pointSeance.acquis), findsNothing);
    expect(find.textContaining('Note interne'), findsNothing);
  });

  testWidgets('le point n est pas envoye : « pas encore disponible »', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      () async => HistoriqueSeances(
        seances: <SeancePassee>[_seance('s1', envoye: false)],
      ),
    );
    expect(attente, findsOneWidget);
  });

  testWidgets('le point est envoye sans rien pour cet eleve : on n attend '
      'plus', (WidgetTester tester) async {
    await _monter(
      tester,
      () async => HistoriqueSeances(seances: <SeancePassee>[_seance('s1')]),
    );
    expect(attente, findsNothing);
    expect(
      find.text(t.historique.compteRendu.aucunChampPhrase),
      findsOneWidget,
    );
  });

  testWidgets('la direction a coupe le partage : aucun mot du point, et la '
      'phrase le dit', (WidgetTester tester) async {
    await _monter(
      tester,
      () async => HistoriqueSeances(
        seances: <SeancePassee>[
          _seance(
            's1',
            reponse: ReponsePoint.aRenforcer,
            remarques: const <RemarquePoint>{RemarquePoint.prononciation},
          ),
        ],
      ),
      partage: false,
    );
    expect(find.textContaining('prononciation'), findsNothing);
    expect(attente, findsNothing);
    expect(
      find.text(t.historique.compteRendu.nonPartagePhrase),
      findsOneWidget,
    );
  });

  testWidgets('une panne se dit comme une panne', (WidgetTester tester) async {
    await _monter(tester, () async => throw StateError('panne'));
    expect(attente, findsNothing);
    expect(find.text(t.historique.compteRendu.illisiblePhrase), findsOneWidget);
  });

  testWidgets('pendant la lecture, l attente se voit', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      () => Future<HistoriqueSeances?>.delayed(const Duration(seconds: 2)),
      attendre: false,
    );
    expect(find.byType(Skeleton), findsWidgets);
    expect(attente, findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });
}
