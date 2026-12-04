// C1-FENETRE, revue du pilote (04/12/2026, points 1, 3 et 4) : l'avant-salle
// compte a l'heure du SERVEUR, lue avec l'instant de sa reception
// (`AncreServeur`, #816), et relue a l'entree dans l'avant-salle.
//
// Ce que ces tests prouvent :
// - ancre lue a 15:00 sur l'Accueil, entree a 15:45 : le compte part de
//   15:45, pas de 15:00 ;
// - l'heure de l'appareil corrigee pendant l'attente : la relecture a
//   l'entree (ce que fait `SallePage` en invalidant
//   `ancreServeurMesureeProvider`) rend le bon compte ;
// - sans heure du serveur : jamais « Rejoindre la salle » sur l'horloge de
//   l'appareil, une phrase vraie et « Demander a entrer » ;
// - l'eleve en Interface guidee est tutoye.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle/avant_salle.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';

import '../fixtures/tuteur/faux_seances_famille.dart';

/// Un essai qui n'ouvre rien : ces tests ne regardent que l'heure.
class _EssaiMuet implements EssaiMateriel {
  @override
  Future<List<AppareilEssai>> appareils() async => const <AppareilEssai>[];

  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) =>
      throw const EssaiImpossible(EchecEssai.refus);
}

/// Le banc : un serveur et un appareil, chacun sa montre.
class _Banc {
  _Banc({required this.serveur, required this.appareil});

  final FauxSeancesFamille port = FauxSeancesFamille();
  DateTime serveur;
  DateTime appareil;

  late final ProviderContainer conteneur = ProviderContainer(
    overrides: <Override>[
      portSeancesFamilleProvider.overrideWithValue(port),
      horlogeAppareilProvider.overrideWithValue(() => appareil),
      essaiMaterielProvider.overrideWithValue(_EssaiMuet()),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
    ],
  );

  /// Ce que le serveur rendrait maintenant.
  void caler() => port.maintenant = serveur;

  void attendre(Duration d) {
    serveur = serveur.add(d);
    appareil = appareil.add(d);
    caler();
  }
}

Future<void> _monter(
  WidgetTester tester,
  _Banc banc, {
  required DateTime ouvertureUtc,
  bool tutoiement = false,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: banc.conteneur,
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: Scaffold(
            body: AvantSalleAncree(
              ouvertureUtc: ouvertureUtc,
              testerMateriel: true,
              onRejoindre: () {},
              onRetour: () {},
              tutoiement: tutoiement,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _demonter(WidgetTester tester, _Banc banc) async {
  await tester.pumpWidget(const SizedBox.shrink());
  banc.conteneur.dispose();
}

const ValueKey<String> _rejoindre = ValueKey<String>('avant-salle-rejoindre');
const ValueKey<String> _demander = ValueKey<String>('avant-salle-demander');

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('ancre lue a 15:00 sur l Accueil, entree a 15:45 : le compte '
      'part de 15:45', (WidgetTester tester) async {
    // L'appareil avance de 3 minutes sur le serveur.
    final _Banc banc = _Banc(
      serveur: DateTime.utc(2026, 12, 4, 15),
      appareil: DateTime.utc(2026, 12, 4, 15, 3),
    )..caler();
    // L'Accueil lit l'ancre a 15:00.
    await banc.conteneur.read(ancreServeurMesureeProvider.future);
    banc.attendre(const Duration(minutes: 45));
    // La salle ouvre a 15:55 au serveur : il reste 10 minutes, pas 55.
    await _monter(
      tester,
      banc,
      ouvertureUtc: DateTime.utc(2026, 12, 4, 15, 55),
    );
    expect(find.text(t.avantSalle.dansMinutes(n: 10)), findsOneWidget);
    expect(find.byKey(_rejoindre), findsNothing);
    expect(find.byKey(_demander), findsNothing);
    await _demonter(tester, banc);
  });

  testWidgets('heure de l appareil corrigee pendant l attente : la relecture '
      'a l entree rend le bon compte', (WidgetTester tester) async {
    final _Banc banc = _Banc(
      serveur: DateTime.utc(2026, 12, 4, 15),
      appareil: DateTime.utc(2026, 12, 4, 15, 3),
    )..caler();
    await banc.conteneur.read(ancreServeurMesureeProvider.future);
    banc.attendre(const Duration(minutes: 45));
    // La famille remet l'appareil a l'heure pendant l'attente.
    banc.appareil = DateTime.utc(2026, 12, 4, 15, 45);
    // Sans relecture, l'ancre de 15:00 dirait 13 minutes.
    // Ce que fait `SallePage` en entrant dans l'avant-salle :
    banc.conteneur.invalidate(ancreServeurMesureeProvider);
    await _monter(
      tester,
      banc,
      ouvertureUtc: DateTime.utc(2026, 12, 4, 15, 55),
    );
    expect(find.text(t.avantSalle.dansMinutes(n: 10)), findsOneWidget);
    // A 15:55 au serveur, la salle s'ouvre sans nouvelle lecture.
    banc.attendre(const Duration(minutes: 10, seconds: 1));
    await tester.pump(const Duration(minutes: 10, seconds: 1));
    await tester.pump();
    expect(find.text(t.avantSalle.ouverte), findsOneWidget);
    expect(find.byKey(_rejoindre), findsOneWidget);
    await _demonter(tester, banc);
  });

  testWidgets('sans heure du serveur : ni « Rejoindre », ni compte ; une '
      'phrase vraie et « Demander a entrer »', (WidgetTester tester) async {
    final _Banc banc = _Banc(
      serveur: DateTime.utc(2026, 12, 4, 15, 50),
      // L'appareil se croit apres l'ouverture.
      appareil: DateTime.utc(2026, 12, 4, 16, 10),
    );
    banc.port.maintenant = null;
    await _monter(
      tester,
      banc,
      ouvertureUtc: DateTime.utc(2026, 12, 4, 15, 55),
    );
    expect(find.byKey(_rejoindre), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('avant-salle-minutes')),
      findsNothing,
    );
    expect(find.text(t.avantSalle.ouverte), findsNothing);
    expect(find.text(t.avantSalle.heureInconnue), findsOneWidget);
    expect(find.byKey(_demander), findsOneWidget);
    expect(find.text(t.avantSalle.demanderEntree), findsOneWidget);
    await _demonter(tester, banc);
  });

  testWidgets('Interface guidee : l eleve est tutoye', (
    WidgetTester tester,
  ) async {
    final _Banc banc = _Banc(
      serveur: DateTime.utc(2026, 12, 4, 15, 40),
      appareil: DateTime.utc(2026, 12, 4, 15, 40),
    )..caler();
    await _monter(
      tester,
      banc,
      ouvertureUtc: DateTime.utc(2026, 12, 4, 15, 55),
      tutoiement: true,
    );
    expect(find.text(t.avantSalle.tu.intro), findsOneWidget);
    expect(find.text(t.avantSalle.intro), findsNothing);
    expect(find.text(t.avantSalle.tu.essaiTitre), findsOneWidget);
    expect(find.text(t.avantSalle.essaiTitre), findsNothing);
    expect(t.avantSalle.tu.intro, startsWith('Tu peux'));
    await _demonter(tester, banc);
  });
}
