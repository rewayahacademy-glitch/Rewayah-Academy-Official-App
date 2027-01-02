import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_planning_direction.dart';
import 'package:rewayah_academy/core/admin/port_remplacements_direction.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/absences_eleve.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart'
    show horlogeFormulairesProvider;

import '../features/admin_planning/session_direction.dart';
import 'faux_absences_eleve.dart';

/// Le jour des tests : un vendredi.
final DateTime jourAbsences = DateTime(2027, 1, 8, 10);

/// Une absence d'essai.
AbsenceEleve absenceEssai({
  String id = 'a1',
  int du = 8,
  int au = 10,
  EtatAbsenceEleve etat = EtatAbsenceEleve.enCours,
  String? motif,
  int seances = 1,
}) => AbsenceEleve(
  id: id,
  du: DateTime(2027, 1, du),
  au: DateTime(2027, 1, au),
  etat: etat,
  motif: motif,
  noteePar: 'Direction',
  seances: seances,
);

/// Un eleve d'essai.
EleveEtAbsences eleveEssai(
  String prenom, {
  List<AbsenceEleve> absences = const <AbsenceEleve>[],
}) => EleveEtAbsences(
  id: 'id-$prenom',
  nom: prenom,
  jour: DateTime(2027, 1, 8),
  absent: absences.isNotEmpty,
  absences: absences,
);

/// Un planning d'une seule semaine.
class PlanningEssai implements PortPlanningDirection {
  /// Cree le planning.
  PlanningEssai(this.seances);

  /// Ses seances.
  final List<SeancePlanning> seances;

  @override
  Future<List<SeancePlanning>> semaine(DateTime lundi) async => seances;
}

/// Un bilan sans geste.
class RemplacementsEssai implements PortRemplacementsDirection {
  /// Cree le bilan.
  RemplacementsEssai(this.seances);

  /// L'etat des seances.
  final List<RemplacementSeanceDirection> seances;

  @override
  Future<BilanRemplacements> periode(DateTime debut, DateTime fin) async =>
      BilanRemplacements(
        parTitulaire: const <RemplacementsTitulaire>[],
        seances: <String, RemplacementSeanceDirection>{
          for (final RemplacementSeanceDirection s in seances) s.seanceId: s,
        },
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Monte [page] pour la direction.
Future<void> monterAbsences(
  WidgetTester tester,
  Widget page, {
  required FauxAbsencesEleve port,
  bool gere = true,
  Size taille = const Size(390, 1600),
  ThemeMode theme = ThemeMode.light,
  List<Override> plus = const <Override>[],
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        portAbsencesEleveProvider.overrideWithValue(port),
        portCapacitesDirectionProvider.overrideWithValue(
          DirectionDesSeances(gere: gere),
        ),
        horlogeFormulairesProvider.overrideWithValue(() => jourAbsences),
        sessionProvider.overrideWith(SessionPlanning.new),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        ...plus,
      ],
      child: TranslationProvider(
        child: Builder(
          builder: (BuildContext context) => MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: TranslationProvider.of(context).flutterLocale,
            supportedLocales: AppLocaleUtils.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
            themeMode: theme,
            home: page,
          ),
        ),
      ),
    ),
  );
  await laisserAbsences(tester);
}

/// Laisse les lectures et les animations finir.
Future<void> laisserAbsences(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
