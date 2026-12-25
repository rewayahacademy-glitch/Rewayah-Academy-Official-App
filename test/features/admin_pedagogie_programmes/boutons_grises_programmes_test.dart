// Dans les programmes, aucun bouton grise.
// - « Publier la version » sans niveau reste actif : l'appui dit ce qui manque,
// l'annonce et rend le focus a « Ajouter un niveau ».
// - « Publier » de la feuille de motif reste actif : sans motif, l'appui le dit
// sous le champ, l'annonce au lecteur d'ecran et rend le focus au champ.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_programme.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/admin_pedagogie_programmes/programmes_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../support/annonces.dart';
import '../../support/harnais.dart';

VersionProgramme _version(int niveaux) => VersionProgramme(
  id: 'v1',
  statut: StatutVersionProgramme.brouillon,
  numeroVersion: 1,
  creeParIdentifiant: 'adm',
  creeParPrenom: null,
  creeParNom: null,
  publieeAt: null,
  nombreNiveaux: niveaux,
  createdAt: DateTime(2026, 10, 10),
);

class _FauxProgramme implements ServiceProgramme {
  _FauxProgramme(this.niveauxRendus);

  final int niveauxRendus;
  int publications = 0;

  /// Le refus du serveur a la publication, ou `null`.
  String? refus;

  @override
  Future<List<VersionProgramme>> versions() async => <VersionProgramme>[
    _version(niveauxRendus),
  ];

  @override
  Future<List<NiveauProgramme>> niveaux(String versionId) async =>
      const <NiveauProgramme>[];

  @override
  Future<String> creerVersion({String? versionSourceId}) async => 'v2';

  @override
  Future<String> ajouterNiveau({
    required String versionId,
    required String codeTechnique,
    required String nomHumain,
    required String cycle,
    required int ordre,
    String? description,
  }) async => 'n1';

  @override
  Future<void> modifierNiveau({
    required String niveauId,
    required String nomHumain,
    required String cycle,
    required int ordre,
    String? description,
  }) async {}

  @override
  Future<void> supprimerNiveau({
    required String niveauId,
    required String motif,
  }) async {}

  @override
  Future<void> publierVersion({
    required String versionId,
    required String motif,
  }) async {
    if (refus case final String r) throw PostgrestException(message: r);
    publications++;
  }
}

Future<_FauxProgramme> _monter(WidgetTester tester, int niveaux) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final _FauxProgramme service = _FauxProgramme(niveaux);
  await tester.pumpWidget(
    hote(
      const ProgrammesPage(),
      surcharges: <Override>[
        serviceProgrammeProvider.overrideWithValue(service),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return service;
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('sans niveau : actif, dit, annonce, focus sur Ajouter un '
      'niveau, rien ne part', (WidgetTester tester) async {
    final List<String> annonces = ecouterAnnonces(tester);
    final _FauxProgramme service = await _monter(tester, 0);
    final Finder publierVersion = find.widgetWithText(
      ActionPrincipale,
      t.admin.programmes.publierVersion,
    );
    expect(tester.widget<ActionPrincipale>(publierVersion).onPress, isNotNull);
    // Rien n'est dit avant l'appui.
    expect(find.text(t.admin.programmes.publierSansNiveau), findsNothing);
    await tester.ensureVisible(publierVersion);
    await tester.tap(publierVersion);
    await tester.pumpAndSettle();

    expect(find.text(t.admin.programmes.publierSansNiveau), findsOneWidget);
    expect(annonces, <String>[t.admin.programmes.publierSansNiveau]);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'ajouter-niveau');
    // Aucune feuille de motif ouverte, aucune publication.
    expect(
      find.widgetWithText(
        ActionPrincipale,
        t.admin.programmes.publierVersionEnvoyer,
      ),
      findsNothing,
    );
    expect(service.publications, 0);
  });

  testWidgets('publier sans motif : actif, dit, annonce, focus au champ', (
    WidgetTester tester,
  ) async {
    final List<String> annonces = ecouterAnnonces(tester);
    final _FauxProgramme service = await _monter(tester, 2);
    final Finder publierVersion = find.widgetWithText(
      ActionPrincipale,
      t.admin.programmes.publierVersion,
    );
    expect(tester.widget<ActionPrincipale>(publierVersion).onPress, isNotNull);
    await tester.ensureVisible(publierVersion);
    await tester.tap(publierVersion);
    await tester.pumpAndSettle();

    final Finder publier = find.widgetWithText(
      ActionPrincipale,
      t.admin.programmes.publierVersionEnvoyer,
    );
    expect(tester.widget<ActionPrincipale>(publier).onPress, isNotNull);
    await tester.ensureVisible(publier);
    await tester.tap(publier);
    await tester.pumpAndSettle();

    expect(service.publications, 0);
    expect(find.text(t.formulaire.motif.manqueSaisi), findsOneWidget);
    expect(annonces, <String>[t.formulaire.motif.manqueSaisi]);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'motif-programme');

    await tester.enterText(find.byType(TextField).last, 'Validee en conseil');
    await tester.pumpAndSettle();
    expect(find.text(t.formulaire.motif.manqueSaisi), findsNothing);
    await tester.tap(publier);
    await tester.pumpAndSettle();
    expect(service.publications, 1);
  });

  testWidgets('en anglais, le refus nomme l etape dans la langue lue', (
    WidgetTester tester,
  ) async {
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
    final _FauxProgramme service = await _monter(tester, 2)
      ..refus = 'programme_incomplet: Lire dans le Coran';
    final Finder ouvrir = find.widgetWithText(
      ActionPrincipale,
      t.admin.programmes.publierVersion,
    );
    await tester.ensureVisible(ouvrir);
    await tester.tap(ouvrir);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Reviewed');
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(
        ActionPrincipale,
        t.admin.programmes.publierVersionEnvoyer,
      ),
    );
    await tester.pumpAndSettle();
    expect(service.publications, 0);
    expect(find.textContaining(t.programmeBases.bases3.nom), findsOneWidget);
    expect(find.textContaining('Lire dans le Coran'), findsNothing);
  });
}
