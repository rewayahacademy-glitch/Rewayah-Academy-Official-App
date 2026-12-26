// Un PDF s'ouvre hors de l'application : on retient qu'il a ete ouvert, et quand.
// Pour l'enfant qu'un parent a choisi, comme un livre : rien ne s'ecrit chez le
// parent tant que le compte n'a pas nomme cet enfant (pilote, 25/12/2026).

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show Consumer, ProviderScope, Ref, WidgetRef;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart'
    show ArtefactsLocaux;
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart'
    show portTelechargementProvider;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ouvreur_onglet.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ouvrir_ressource.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_telechargement.dart';

import '../../support/faux_ma_lecture.dart';

const String _pdf = 'pdf';
const String _aicha = '5f0c4a1e-0000-4000-8000-0000000000a1';

class _Liens extends ArtefactsLocaux {
  _Liens({this.refuse = false});

  final bool refuse;

  @override
  bool get lienLectureServi => true;

  @override
  Future<Uri> lienLecture(String resourceVersionId) async => refuse
      ? throw const EchecArtefact('refus')
      : Uri.parse('https://stockage.exemple/lecture');
}

void main() {
  late FauxMaLecture compte;
  late StockagePreferencesMemoire appareil;
  late WidgetRef application;

  setUp(() {
    appareil = StockagePreferencesMemoire();
    compte = FauxMaLecture(
      enfants: <LectureDe>[const LectureDe(id: _aicha, prenom: 'Aïcha')],
    );
  });

  /// L'application est ouverte ; [avec] : l'enfant choisi sur l'accueil.
  Future<void> lancer(
    WidgetTester tester, {
    String? avec,
    bool refuse = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...lecteurConnecte(compte: compte, appareil: appareil),
          portTelechargementProvider.overrideWithValue(_Liens(refuse: refuse)),
          ouvreurOngletProvider.overrideWithValue((Uri _) => true),
          ongletEnAttenteProvider.overrideWithValue(() => null),
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        ],
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            application = ref;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    if (avec != null) {
      application.read(selectionEleveProvider.notifier).choisir(avec);
    }
  }

  Future<void> ouvrir(WidgetTester tester) async {
    await ouvrirVersion(application, 'v-pdf', ressource: _pdf);
    await tester.pump(const Duration(seconds: 12));
    await tester.pump();
  }

  (bool, bool) garde() => (
    compte.moi.places.containsKey(_pdf),
    compte.enfants[_aicha]!.places.containsKey(_pdf),
  );

  testWidgets('pour soi : on retient qu on l a ouvert', (
    WidgetTester tester,
  ) async {
    await lancer(tester);
    await ouvrir(tester);
    expect(garde(), (true, false));
  });

  testWidgets('avec son enfant : c est lui qui l a ouvert', (
    WidgetTester tester,
  ) async {
    await lancer(tester, avec: _aicha);
    await ouvrir(tester);
    expect(garde(), (false, true));
  });

  testWidgets('le compte ne l a pas encore nomme : rien chez le parent, ni ici '
      'ni au compte ; puis c est a l enfant', (WidgetTester tester) async {
    final Completer<void> attente = compte.attente = Completer<void>();
    await lancer(tester, avec: _aicha);
    await ouvrir(tester);
    expect(garde(), (false, false));
    expect(await appareil.lire('lecture.carnet.moi'), isNull);
    compte.attente = null;
    attente.complete();
    await tester.pump(const Duration(seconds: 12));
    await tester.pump();
    expect(garde(), (false, true));
  });

  testWidgets('le compte ne connait pas cet enfant : ce n est a personne', (
    WidgetTester tester,
  ) async {
    await lancer(tester, avec: 'un-autre-enfant');
    await ouvrir(tester);
    expect(garde(), (false, false));
  });

  testWidgets('il ne s est pas ouvert : rien ne se retient', (
    WidgetTester tester,
  ) async {
    await lancer(tester, refuse: true);
    await ouvrir(tester);
    expect(garde(), (false, false));
  });
}
