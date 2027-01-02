// « Envoyer par WhatsApp » dans la feuille « Exporter » (WHATSAPP-FICHE) : les
// memes regles que sur l'ancienne page, et la langue du destinataire. Donnees
// fictives.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/fiche_eleve_direction.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fiche_partage/impression_fiche.dart';
import 'package:rewayah_academy/core/fichiers/ouvrir_onglet.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/partage_offre/port_partage_offre.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/exporter/envoi_whatsapp.dart';

import '../../fixtures/partage_offre/faux_partage_offre.dart';
import '../../support/harnais.dart' show FauxServiceReseau;
import '../fiche_partage/fiche_partage_test.dart' show direction, jsonFiche;

/// Le numero, le presse-papiers et les ouvertures, sans navigateur.
class _Whatsapp {
  _Whatsapp({
    String? numero = '+33600000000',
    this.droit = true,
    this.copieReussie = true,
    this.ongletOuvert = true,
    this.systeme = SystemeAppareil.autre,
    NiveauPartage niveau = NiveauPartage.image,
  }) : port = _PortWhatsapp(numero),
       partage = FauxPartageOffre(niveau: niveau);

  final _PortWhatsapp port;
  final FauxPartageOffre partage;
  final bool droit;
  final bool copieReussie;
  final bool ongletOuvert;
  final SystemeAppareil systeme;
  final List<Uint8List> copies = <Uint8List>[];
  final List<Uri> onglets = <Uri>[];
  final List<Uri> fenetres = <Uri>[];

  List<Override> surcharges(FicheEleveDirection f) => <Override>[
    portFicheEleveDirectionProvider.overrideWithValue(_PortFiche(f)),
    serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
    portPartageOffreProvider.overrideWithValue(partage),
    portWhatsappDirectionProvider.overrideWithValue(port),
    capacitesDirectionProvider.overrideWith(
      (Ref _) async => CapacitesDirection(
        codes: <String>{
          if (droit) CapaciteDirection.elevesVoirContact.code,
          CapaciteDirection.elevesVoir.code,
        },
      ),
    ),
    systemeAppareilProvider.overrideWithValue(systeme),
    copierImageFicheProvider.overrideWithValue((Uint8List png) async {
      copies.add(png);
      return copieReussie;
    }),
    ouvreurOngletProvider.overrideWithValue((Uri lien) async {
      onglets.add(lien);
      return ongletOuvert;
    }),
    ouvreurFenetreProvider.overrideWithValue((Uri lien) async {
      fenetres.add(lien);
      return true;
    }),
  ];
}

class _PortWhatsapp implements PortWhatsappDirection {
  _PortWhatsapp(this.numero);

  final String? numero;
  final List<String?> lectures = <String?>[];

  @override
  Future<FicheWhatsapp> lire(CibleWhatsapp cible) async {
    lectures.add(cible.profilId);
    return FicheWhatsapp(numero: numero);
  }

  @override
  Future<ReponseGeste> demander(String candidatureId, {required String cle}) =>
      throw UnimplementedError();

  @override
  Future<ReponseGeste> ajouter(
    String candidatureId,
    String numero, {
    required String motif,
    required String cle,
  }) => throw UnimplementedError();
}

class _PortFiche extends Fake implements PortFicheEleveDirection {
  _PortFiche(this.fiche);

  final FicheEleveDirection fiche;

  @override
  Future<FicheEleveDirection?> lire(String eleveId) async => fiche;
}

final Uint8List _png = Uint8List.fromList(<int>[137, 80, 78, 71]);

void main() {
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  final String message = t.fichePartage.whatsapp.message(
    prenomTuteur: 'Tuteurprenom',
    dePrenom: 'de Maryam',
  );

  Future<ProviderContainer> monter(
    WidgetTester tester,
    _Whatsapp w, {
    Size taille = const Size(1440, 1000),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = taille;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: w.surcharges(direction()),
        child: TranslationProvider(
          child: MaterialApp(
            theme: AppTheme.pour(InterfaceMode.values.first, Brightness.light),
            home: Scaffold(
              body: EnvoiWhatsappPapier(eleveId: 'e1', image: () async => _png),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(EnvoiWhatsappPapier)),
    );
  }

  testWidgets('rien n est lu avant le toucher, le numero n est jamais montre', (
    WidgetTester tester,
  ) async {
    final _Whatsapp w = _Whatsapp();
    await monter(tester, w);
    expect(find.byKey(EnvoiWhatsappPapier.cle), findsOneWidget);
    expect(find.byKey(EnvoiWhatsappPapier.cleTexte), findsNothing);
    expect(w.port.lectures, isEmpty);
    expect(w.copies, isEmpty);
    expect(w.onglets, isEmpty);
    expect(find.textContaining('600000000'), findsNothing);
  });

  testWidgets('sans eleves.voir_contact : aucun bouton', (
    WidgetTester tester,
  ) async {
    await monter(tester, _Whatsapp(droit: false));
    expect(find.byKey(EnvoiWhatsappPapier.cle), findsNothing);
  });

  for (final (String nom, _Whatsapp Function() w, String Function() avis, int o)
      in <(String, _Whatsapp Function(), String Function(), int)>[
        (
          'image copiee, WhatsApp Web avec le message',
          _Whatsapp.new,
          () => t.fichePartage.whatsapp.copiee,
          1,
        ),
        (
          'copie refusee : la conversation s ouvre et l avis le dit',
          () => _Whatsapp(copieReussie: false),
          () => t.fichePartage.whatsapp.copieEchouee,
          1,
        ),
        (
          'onglet bloque : l avis dit la verite',
          () => _Whatsapp(ongletOuvert: false),
          () => t.fichePartage.whatsapp.ongletBloque,
          1,
        ),
        (
          'sans numero : rien ne s ouvre',
          () => _Whatsapp(numero: null),
          () =>
              t.fichePartage.whatsapp.sansNumero(prenomTuteur: 'Tuteurprenom'),
          0,
        ),
      ]) {
    testWidgets('ordinateur, $nom', (WidgetTester tester) async {
      final _Whatsapp x = w();
      final ProviderContainer c = await monter(tester, x);
      await tester.tap(find.byKey(EnvoiWhatsappPapier.cle));
      await tester.pumpAndSettle();
      expect(x.copies, hasLength(1));
      expect(x.port.lectures, <String?>['t1']);
      expect(x.onglets, hasLength(o));
      if (o == 1) {
        expect(
          x.onglets.single,
          lienOuvertureWhatsapp(
            '+33600000000',
            SystemeAppareil.autre,
            texte: message,
          ),
        );
      }
      expect(c.read(avisEphemereProvider), avis());
      expect(message, endsWith('\n#RA_STAFF\nRewayah Academy'));
      await tester.pump(const Duration(seconds: 10));
    });
  }

  testWidgets('telephone : partage avec l image et le message, le contact '
      'nomme d abord', (WidgetTester tester) async {
    final _Whatsapp w = _Whatsapp(systeme: SystemeAppareil.android);
    final ProviderContainer c = await monter(
      tester,
      w,
      taille: const Size(390, 1400),
    );
    await tester.tap(find.byKey(EnvoiWhatsappPapier.cle));
    await tester.pump();
    expect(
      c.read(avisEphemereProvider),
      t.fichePartage.whatsapp.choisir(prenomTuteur: 'Tuteurprenom'),
    );
    await tester.pumpAndSettle();
    final AppelPartage appel = w.partage.appels.single;
    expect(appel.texte, message);
    expect(appel.lien, isNull);
    expect(w.port.lectures, isEmpty);
    expect(w.copies, isEmpty);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('telephone : la conversation avec le texte seul', (
    WidgetTester tester,
  ) async {
    final _Whatsapp w = _Whatsapp(systeme: SystemeAppareil.android);
    await monter(tester, w, taille: const Size(390, 1400));
    await tester.tap(find.byKey(EnvoiWhatsappPapier.cleTexte));
    await tester.pumpAndSettle();
    expect(w.partage.appels, isEmpty);
    expect(
      w.fenetres.single,
      lienOuvertureWhatsapp(
        '+33600000000',
        SystemeAppareil.android,
        texte: message,
      ),
    );
  });

  testWidgets(
    'telephone sans partage d image : texte seul, dit en une phrase',
    (WidgetTester tester) async {
      await monter(
        tester,
        _Whatsapp(systeme: SystemeAppareil.ios, niveau: NiveauPartage.lien),
        taille: const Size(390, 1400),
      );
      expect(find.byKey(EnvoiWhatsappPapier.cle), findsNothing);
      expect(find.byKey(EnvoiWhatsappPapier.cleTexte), findsOneWidget);
      expect(find.byKey(EnvoiWhatsappPapier.cleSansFichier), findsOneWidget);
    },
  );

  test('la langue du destinataire est celle de la fiche', () {
    final FicheEleveDirection f = FicheEleveDirection.depuisJson(
      jsonFiche()
        ..['identite'] = <String, dynamic>{
          ...(jsonFiche()['identite'] as Map<String, dynamic>),
          'langue_communication': 'ar',
        },
    )!;
    expect(destinataireFiche(f)?.langue, 'ar');
    expect(langueDuDestinataire('ar'), AppLocale.ar);
    expect(langueDuDestinataire(null), isNull);
  });
}
