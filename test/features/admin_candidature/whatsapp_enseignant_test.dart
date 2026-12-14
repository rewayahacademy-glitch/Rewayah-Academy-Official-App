// WHATSAPP-ENSEIGNANT (directeur, 14/12/2026 : « ajoute seulement le bouton en
// haut et c'est tout ») : le bouton « WhatsApp » de la tete du dossier d'un
// enseignant.
//
// Ce que le test prouve :
// - le bouton est dans la tete de la page (a cote du titre), au-dessus du
//   dossier, et seulement quand le serveur donne `peutVoirContact` ;
// - rien n'est lu a l'ouverture : le numero est lu au toucher, une fois ;
// - le toucher ouvre la conversation par l'ouvreur unique, avec le lien
//   lien calcule par `lienOuvertureWhatsapp` (le meme que l'ouvreur unique,
//   selon l'appareil : ordinateur ou Android) ;
// - sans numero, sans indicatif, refus du serveur, hors portee, hors ligne,
//   echec : une phrase vraie en haut de l'ecran, et rien ne s'ouvre ; un
//   refus n'est jamais dit « connexion ».
//
// Captures R3 (fr et ar, 390 et 1280), sur demande seulement :
//   CAPTURE_R3=1 flutter test test/features/admin_candidature/whatsapp_enseignant_test.dart
// dans `CAPTURE_DIR` s'il est donne, sinon
// docs/current/captures/E2E/WHATSAPP-ENSEIGNANT/.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/candidature/gestes_candidature.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature_detail.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidatures_direction.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/fichiers/ouvrir_onglet.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/admin_candidature/blocs_candidature.dart';
import 'package:rewayah_academy/features/admin_candidature/candidature_page.dart';
import 'package:rewayah_academy/features/admin_candidature/dossier_trois_etages.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../fixtures/candidature/faux_candidatures_direction.dart';
import '../../support/monter_recrutement.dart';
import 'hote_candidature.dart';

/// La direction qui lit et voit le contact.
const CapacitesCandidatures _voitContact = CapacitesCandidatures(
  peutLire: true,
  peutVoirContact: true,
  genreLecteurConnu: true,
);

/// Le numero fictif de l'enseignant.
const String _numero = '+33612345678';

FauxCandidaturesDirection _port({
  CapacitesCandidatures capacites = _voitContact,
  ContactCandidat contact = const ContactCandidat(telephone: _numero),
  Object? erreur,
}) => FauxCandidaturesDirection(
  capacitesRendues: capacites,
  details: <DetailCandidature>[detailTest()],
  contacts: <String, ContactCandidat>{'c1': contact},
  erreurContact: erreur,
);

String? _avis(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(CandidatureDirectionPage)),
).read(avisEphemereProvider);

Future<List<Uri>> _monter(
  WidgetTester tester,
  FauxCandidaturesDirection port, {
  bool horsLigne = false,
  SystemeAppareil systeme = SystemeAppareil.autre,
  double largeur = 390,
}) async {
  final List<Uri> ouverts = <Uri>[];
  Future<bool> ouvrir(Uri u) async {
    ouverts.add(u);
    return true;
  }

  await monterCandidature(
    tester,
    port: port,
    horsLigne: horsLigne,
    largeur: largeur,
    ouvrirRubriques: false,
    surcharges: [
      systemeAppareilProvider.overrideWithValue(systeme),
      ouvreurOngletProvider.overrideWithValue(ouvrir),
      ouvreurFenetreProvider.overrideWithValue(ouvrir),
    ],
  );
  return ouverts;
}

Future<void> _toucher(WidgetTester tester) async {
  await tester.tap(find.byKey(BoutonWhatsappDossier.cle));
  await laisser(tester, fois: 3);
}

/// Le dossier des captures R3.
String get _dossierCaptures =>
    Platform.environment['CAPTURE_DIR'] ??
    'docs/current/captures/E2E/WHATSAPP-ENSEIGNANT';

Future<void> _capturer(WidgetTester tester, String nom) async {
  final RenderView vue = tester.binding.renderViews.first;
  final OffsetLayer couche = vue.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final ui.Image image = await couche.toImage(
      Offset.zero & vue.size,
      pixelRatio: 2,
    );
    final ByteData? octets = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    File('$_dossierCaptures/$nom.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(octets!.buffer.asUint8List());
  });
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('le bouton est en haut, dans la tete de la page, au-dessus du '
      'dossier ; rien n\'est lu avant le toucher', (WidgetTester tester) async {
    final FauxCandidaturesDirection port = _port();
    await _monter(tester, port);
    final Finder bouton = find.byKey(BoutonWhatsappDossier.cle);
    expect(bouton, findsOneWidget);
    expect(
      find.descendant(of: find.byKey(PageShell.teteKey), matching: bouton),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(bouton).dy,
      lessThan(tester.getTopLeft(find.byKey(EtageUnDossier.cle)).dy),
    );
    expect(find.text(t.whatsapp.direction), findsOneWidget);
    expect(port.appelsContact, isEmpty);
  });

  testWidgets('ecran etroit a texte agrandi : le bouton passe sous le titre, '
      'toujours dans la tete, et le nom ne se coupe pas', (
    WidgetTester tester,
  ) async {
    await monterCandidature(
      tester,
      port: _port(),
      largeur: 320,
      echelle: 2,
      ouvrirRubriques: false,
    );
    final Finder bouton = find.byKey(BoutonWhatsappDossier.cle);
    expect(bouton, findsOneWidget);
    expect(
      tester.getTopLeft(bouton).dy,
      lessThan(tester.getTopLeft(find.byKey(EtageUnDossier.cle)).dy),
    );
    expect(
      tester.getTopLeft(bouton).dy,
      greaterThan(tester.getBottomLeft(find.text('Amina Diallo').first).dy - 1),
    );
  });

  testWidgets('sans peutVoirContact, aucun bouton', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _port(capacites: capacitesQuiLit));
    expect(find.byKey(BoutonWhatsappDossier.cle), findsNothing);
  });

  testWidgets('le toucher lit le numero une fois et ouvre la conversation', (
    WidgetTester tester,
  ) async {
    final FauxCandidaturesDirection port = _port();
    final List<Uri> ouverts = await _monter(tester, port, largeur: 1280);
    await _toucher(tester);
    expect(port.appelsContact, <String>['c1']);
    expect(ouverts, <Uri>[
      lienOuvertureWhatsapp(_numero, SystemeAppareil.autre),
    ]);
    expect(_avis(tester), isNull);
  });

  testWidgets('sur Android, l\'adresse intent avec wa.me en repli', (
    WidgetTester tester,
  ) async {
    final List<Uri> ouverts = await _monter(
      tester,
      _port(),
      systeme: SystemeAppareil.android,
    );
    await _toucher(tester);
    expect(ouverts, <Uri>[
      lienOuvertureWhatsapp(_numero, SystemeAppareil.android),
    ]);
    expect(
      ouverts.single.toString(),
      startsWith('intent://send/?phone=33612345678'),
    );
  });

  testWidgets('sans numero : une phrase vraie, rien ne s\'ouvre', (
    WidgetTester tester,
  ) async {
    final List<Uri> ouverts = await _monter(
      tester,
      _port(contact: const ContactCandidat(courriel: 'x@exemple.invalid')),
    );
    await _toucher(tester);
    expect(ouverts, isEmpty);
    expect(_avis(tester), t.whatsapp.absent);
  });

  testWidgets('numero sans indicatif : il se lit dans « Voir le contact »', (
    WidgetTester tester,
  ) async {
    final List<Uri> ouverts = await _monter(
      tester,
      _port(contact: const ContactCandidat(telephoneBrut: '0612345678')),
    );
    await _toucher(tester);
    expect(ouverts, isEmpty);
    expect(
      _avis(tester),
      t.admin.candidatures.detail.contact.whatsappSansIndicatif,
    );
  });

  testWidgets('numero brut avec indicatif : il s\'ouvre', (
    WidgetTester tester,
  ) async {
    final List<Uri> ouverts = await _monter(
      tester,
      _port(contact: const ContactCandidat(telephoneBrut: '+33 6 12 34 56 78')),
    );
    await _toucher(tester);
    expect(ouverts, <Uri>[
      lienOuvertureWhatsapp(_numero, SystemeAppareil.autre),
    ]);
  });

  testWidgets('refus du serveur : la phrase du refus, jamais « connexion »', (
    WidgetTester tester,
  ) async {
    final List<Uri> ouverts = await _monter(
      tester,
      _port(erreur: const PermissionInsuffisante('lire_contact_candidature')),
    );
    await _toucher(tester);
    expect(ouverts, isEmpty);
    expect(_avis(tester), t.admin.candidatures.detail.contact.whatsappRefus);
    expect(_avis(tester)!.toLowerCase(), isNot(contains('connexion')));
  });

  testWidgets('hors portee : la phrase de la portee', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _port(erreur: const CandidatureHorsPortee()));
    await _toucher(tester);
    expect(_avis(tester), t.admin.candidatures.detail.titreHorsPortee);
  });

  testWidgets('echec de lecture : la phrase de l\'echec', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _port(erreur: StateError('reseau')));
    await _toucher(tester);
    expect(_avis(tester), t.admin.candidatures.detail.contact.lectureEchec);
  });

  testWidgets('hors ligne : rien n\'est lu, la phrase le dit', (
    WidgetTester tester,
  ) async {
    final FauxCandidaturesDirection port = _port();
    final List<Uri> ouverts = await _monter(tester, port, horsLigne: true);
    await _toucher(tester);
    expect(port.appelsContact, isEmpty);
    expect(ouverts, isEmpty);
    expect(_avis(tester), t.commun.etats.horsLigne.titre);
  });

  testWidgets('la rubrique Contact montre « Voir le contact » quand le '
      'serveur le permet, a sa place', (WidgetTester tester) async {
    await monterCandidature(tester, port: _port());
    expect(find.byKey(BlocContact.cleVoir), findsOneWidget);
  });

  group('captures R3', () {
    final bool actif = Platform.environment['CAPTURE_R3'] == '1';
    setUpAll(() async {
      if (!actif) return;
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    for (final (String, double, double) c in <(String, double, double)>[
      ('fr', 390, 900),
      ('ar', 390, 900),
      ('fr', 1280, 900),
      ('ar', 1280, 900),
    ]) {
      testWidgets('capture ${c.$1} ${c.$2.toInt()}', (
        WidgetTester tester,
      ) async {
        final bool ar = c.$1 == 'ar';
        await LocaleSettings.setLocale(ar ? AppLocale.ar : AppLocale.fr);
        await monterCandidature(
          tester,
          port: _port(),
          largeur: c.$2,
          hauteur: c.$3,
          direction: ar ? TextDirection.rtl : TextDirection.ltr,
          ouvrirRubriques: false,
        );
        await laisser(tester);
        expect(find.byKey(BoutonWhatsappDossier.cle), findsOneWidget);
        await _capturer(tester, 'fiche-${c.$1}-${c.$2.toInt()}');
        await LocaleSettings.setLocale(AppLocale.fr);
      }, skip: !actif);
    }
  });
}
