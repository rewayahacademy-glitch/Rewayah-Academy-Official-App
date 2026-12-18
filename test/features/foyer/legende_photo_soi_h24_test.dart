// H24 (relevé de H19-F, 18/12/2026) : le texte d'aide de la photo parlait de
// l'élève à la troisième personne (« Une photo du visage de … Son enseignant
// … ») même quand c'est l'élève lui-même qui pose sa photo. La légende suit
// maintenant la personne connectée :
//
// - le parent qui pose la photo de son enfant : inchangé, « Son enseignant » ;
// - l'élève qui pose SA photo : « votre visage », « Votre enseignant » ;
// - l'élève en Interface guidée qui pose sa photo : « ton visage », « Ton
//   enseignant » (le tutoiement de l'enfant).
//
// Données fictives.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/features/foyer/photo_eleve.dart';

import '../../support/harnais.dart';

const ProfilEleveFoyer _eleve = ProfilEleveFoyer(
  eleveId: 'eleve-1',
  prenom: 'Yacine',
  nature: NatureProfilEleve.titulaire,
  mode: InterfaceMode.standard,
  camera: CameraPolicy.allowed,
);

List<Override> _surcharges(String connecte) => <Override>[
  sourceSessionProvider.overrideWithValue(
    FausseSourceSession(
      SessionState(
        resolue: true,
        role: AppRole.guardian,
        profileId: connecte,
        accountStatus: AccountStatus.active,
        lectureProfil: LectureProfil.presente,
      ),
    ),
  ),
  serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
  photoPersonneProvider.overrideWith((Ref _, String _) async => null),
];

Future<void> _monter(
  WidgetTester tester, {
  required String connecte,
  InterfaceMode mode = InterfaceMode.standard,
}) async {
  await tester.pumpWidget(
    hote(
      const Scaffold(
        body: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: EditeurPhotoEleve(profil: _eleve),
          ),
        ),
      ),
      surcharges: _surcharges(connecte),
      mode: mode,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('le parent pose la photo de son enfant : inchangé', (
    WidgetTester tester,
  ) async {
    await _monter(tester, connecte: 'tuteur-1');
    expect(
      find.text(
        t.ficheEleve.informations.photoLegende(dePrenom: deDevant('Yacine')),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Son enseignant'), findsOneWidget);
    expect(find.textContaining('votre visage'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('l élève pose sa propre photo : « votre visage »', (
    WidgetTester tester,
  ) async {
    await _monter(tester, connecte: 'eleve-1');
    expect(
      find.text(
        'Une photo de votre visage. Ce n\'est pas une pièce d\'identité. '
        'Votre enseignant, les élèves de votre classe et la direction la '
        'voient.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Yacine'), findsNothing);
    expect(find.textContaining('Son enseignant'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en Interface guidée, l élève lit « ton visage »', (
    WidgetTester tester,
  ) async {
    await _monter(tester, connecte: 'eleve-1', mode: InterfaceMode.enfant);
    expect(
      find.text(
        'Une photo de ton visage. Ce n\'est pas une pièce d\'identité. '
        'Ton enseignant, les élèves de ta classe et la direction la voient.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('votre'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en arabe, l élève lit « لوجهك »', (WidgetTester tester) async {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
    await _monter(tester, connecte: 'eleve-1');
    expect(
      find.text(t.ficheEleve.informations.photoLegendeSoi),
      findsOneWidget,
    );
    expect(find.textContaining('لوجهك'), findsOneWidget);
    expect(find.textContaining('معلمه'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
