// WHATSAPP-MODELES (directeur, 15/12/2026) : ecrire a une famille avec un
// modele (partie 1) et noter le contact (partie 5), plan
// docs/current/WHATSAPP-LIENS/PLAN.md.
//
// Ce que le test prouve, un critere par test :
// - la ligne WhatsApp d'un eleve propose « Ecrire avec un modele » sous
//   « Ouvrir WhatsApp » et ecrit la phrase du dernier contact note ; sans
//   eleve (demande d'admission), rien de nouveau ;
// - la feuille montre le modele propose par le serveur, son texte, les
//   modeles impossibles avec leur raison ; « Ouvrir dans WhatsApp » ouvre le
//   numero avec le texte et n'ecrit rien ;
// - « Le message est-il parti ? » : « Non » n'ecrit rien ; « Oui, noter le
//   contact » ecrit une note avec le modele, le texte et un moment ;
// - changer de langue relit les modeles dans cette langue ;
// - les reglages montrent chaque modele et « Modifier » ecrit le texte.
// Donnees fictives seulement : le depot est public.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/carte_lignes.dart';
import 'package:rewayah_academy/features/admin_admissions/ligne_whatsapp_direction.dart';
import 'package:rewayah_academy/features/admin_configuration_regles/regles_page.dart';

import '../capture/outil_capture.dart';
import '../support/harnais.dart' show FauxServiceReseau;
import '../support/hote_theme.dart';

class _PortNumero implements PortWhatsappDirection {
  @override
  Future<FicheWhatsapp> lire(CibleWhatsapp cible) async =>
      const FicheWhatsapp(candidatureId: 'c1', numero: '+33600000000');

  @override
  Future<ReponseGeste> demander(
    String candidatureId, {
    required String cle,
  }) async => const ReponseGeste(ok: true, code: 'fait');

  @override
  Future<ReponseGeste> ajouter(
    String candidatureId,
    String numero, {
    required String motif,
    required String cle,
  }) async => const ReponseGeste(ok: true, code: 'fait');
}

const String _texteFr =
    'Assalamou alaykum Karim,\n'
    "Il manque encore au dossier de Yusuf : la photo. Cela se fait en quelques minutes dans l'application, depuis votre accueil.\n"
    'Merci.\n#RA_STAFF\nRewayah Academy';

const String _texteAr =
    'السلام عليكم ورحمة الله وبركاته Karim،\n'
    'ما زال ملف Yusuf ينقصه: الصورة. يتمّ ذلك في دقائق من التطبيق، من الصفحة الرئيسية.\n'
    'بارك الله فيكم.\n#RA_STAFF\nRewayah Academy';

class _PortModeles implements PortModelesWhatsapp {
  _PortModeles({this.contact});

  final ContactWhatsapp? contact;
  final List<String?> langues = <String?>[];
  final List<({String modele, String texte, DateTime le, String cle})> notes =
      <({String modele, String texte, DateTime le, String cle})>[];
  final List<({String code, String langue, String texte})> modifs =
      <({String code, String langue, String texte})>[];

  @override
  Future<ModelesWhatsappEleve> pourEleve(
    String eleveId, {
    String? langue,
  }) async {
    langues.add(langue);
    final String l = langue ?? 'fr';
    return ModelesWhatsappEleve(
      langue: l,
      propose: 'manque_dossier',
      peutNoter: true,
      dernierContact: contact,
      modeles: <ModeleWhatsapp>[
        (
          code: 'bienvenue',
          possible: true,
          raison: null,
          texte: 'Assalamou alaykum Karim,\nBienvenue.',
        ),
        (
          code: 'manque_dossier',
          possible: true,
          raison: null,
          texte: l == 'ar' ? _texteAr : _texteFr,
        ),
        (
          code: 'classe_attribuee',
          possible: false,
          raison: 'sans_classe',
          texte: null,
        ),
        (
          code: 'lien_groupe',
          possible: false,
          raison: 'registre_groupes_absent',
          texte: null,
        ),
      ],
    );
  }

  @override
  Future<ReponseGeste> noterContact(
    String eleveId, {
    required String modele,
    required String texte,
    required DateTime le,
    required String cle,
  }) async {
    notes.add((modele: modele, texte: texte, le: le, cle: cle));
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<List<ModeleReglage>> pourReglages() async => <ModeleReglage>[
    (
      code: 'manque_dossier',
      variables: <String>['manque', 'prenom', 'prenomTuteur'],
      textes: <String, String>{
        'fr': _texteFr,
        'en': 'Assalamu alaykum {prenomTuteur},\n…',
        'ar': _texteAr,
      },
      modifie: (par: 'Salma B.', le: DateTime.utc(2026, 12, 15, 9, 20)),
    ),
  ];

  @override
  Future<ReponseGeste> modifier(
    String code,
    String langue,
    String texte, {
    required String cle,
  }) async {
    modifs.add((code: code, langue: langue, texte: texte));
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

List<Override> _surcharges(
  _PortModeles modeles,
  List<({String numero, String? texte})> ouverts, {
  bool reseau = false,
}) => <Override>[
  portWhatsappDirectionProvider.overrideWithValue(_PortNumero()),
  portModelesWhatsappProvider.overrideWithValue(modeles),
  if (reseau) serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
  ouvreurWhatsappProvider.overrideWithValue((
    String numero, {
    String? texte,
    bool professionnel = true,
  }) async {
    ouverts.add((numero: numero, texte: texte));
  }),
];

Widget _carte({String? eleveId = 'e1'}) => Padding(
  padding: const EdgeInsets.all(AppSpacing.lg),
  child: Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: CarteLignes(
        lignes: <Widget>[
          LigneWhatsappDirection(
            cible: (candidatureId: null, profilId: 'p1'),
            eleveId: eleveId,
          ),
        ],
      ),
    ),
  ),
);

void main() {
  group('la ligne WhatsApp d un eleve', () {
    testWidgets('« Ecrire avec un modele » et la phrase du dernier contact', (
      tester,
    ) async {
      fixerVue(tester, vueBureau);
      await tester.pumpWidget(
        hoteTheme(
          _carte(),
          surcharges: _surcharges(
            _PortModeles(
              contact: (
                par: 'Salma B.',
                le: DateTime.utc(2026, 12, 15, 9, 20),
                modele: 'absence',
              ),
            ),
            <({String numero, String? texte})>[],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(LigneWhatsappDirection.cleOuvrir), findsOneWidget);
      expect(find.text(t.whatsapp.modeles.ecrire), findsOneWidget);
      final String phrase = tester
          .widget<Text>(find.byKey(LigneWhatsappDirection.cleContact))
          .data!;
      expect(
        phrase,
        startsWith('Contacté par WhatsApp par \u2068Salma B.\u2069, le '),
      );
      expect(phrase, endsWith('(Absence à une séance).'));
    });

    testWidgets('sans eleve : rien de nouveau', (tester) async {
      fixerVue(tester, vueBureau);
      await tester.pumpWidget(
        hoteTheme(
          _carte(eleveId: null),
          surcharges: _surcharges(
            _PortModeles(),
            <({String numero, String? texte})>[],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(LigneWhatsappDirection.cleOuvrir), findsOneWidget);
      expect(find.byKey(LigneWhatsappDirection.cleModele), findsNothing);
      expect(find.byKey(LigneWhatsappDirection.cleContact), findsNothing);
    });
  });

  group('la feuille des modeles', () {
    Future<
      ({_PortModeles port, List<({String numero, String? texte})> ouverts})
    >
    monter(WidgetTester tester) async {
      final _PortModeles port = _PortModeles();
      final List<({String numero, String? texte})> ouverts =
          <({String numero, String? texte})>[];
      fixerVue(tester, vueMobile);
      await tester.pumpWidget(
        hoteTheme(_carte(), surcharges: _surcharges(port, ouverts)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LigneWhatsappDirection.cleModele));
      await tester.pumpAndSettle();
      return (port: port, ouverts: ouverts);
    }

    testWidgets('le modele propose, les raisons, ouvrir n ecrit rien', (
      tester,
    ) async {
      final r = await monter(tester);
      expect(
        tester
            .widget<SelectableText>(find.byKey(FeuilleModelesWhatsapp.cleTexte))
            .data,
        _texteFr,
      );
      expect(find.text('Pas encore de classe.'), findsOneWidget);
      expect(
        find.text(
          "Aucun lien d'invitation WhatsApp de l'académie n'est encore enregistré dans l'application.",
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byKey(FeuilleModelesWhatsapp.cleOuvrir));
      await tester.tap(find.byKey(FeuilleModelesWhatsapp.cleOuvrir));
      await tester.pumpAndSettle();
      expect(r.ouverts, <({String numero, String? texte})>[
        (numero: '+33600000000', texte: _texteFr),
      ]);
      expect(r.port.notes, isEmpty);
      expect(find.text(t.whatsapp.modeles.question), findsOneWidget);
    });

    testWidgets('« Non » n ecrit rien', (tester) async {
      final r = await monter(tester);
      await tester.ensureVisible(find.byKey(FeuilleModelesWhatsapp.cleOuvrir));
      await tester.tap(find.byKey(FeuilleModelesWhatsapp.cleOuvrir));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(FeuilleModelesWhatsapp.cleNon));
      await tester.tap(find.byKey(FeuilleModelesWhatsapp.cleNon));
      await tester.pumpAndSettle();
      expect(r.port.notes, isEmpty);
      expect(find.byKey(FeuilleModelesWhatsapp.cleTexte), findsNothing);
    });

    testWidgets('« Oui, noter le contact » ecrit une note avec le modele', (
      tester,
    ) async {
      final r = await monter(tester);
      await tester.ensureVisible(find.byKey(FeuilleModelesWhatsapp.cleOuvrir));
      await tester.tap(find.byKey(FeuilleModelesWhatsapp.cleOuvrir));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(FeuilleModelesWhatsapp.cleOui));
      await tester.tap(find.byKey(FeuilleModelesWhatsapp.cleOui));
      await tester.pumpAndSettle();
      expect(r.port.notes, hasLength(1));
      expect(r.port.notes.single.modele, 'manque_dossier');
      expect(r.port.notes.single.texte, _texteFr);
      expect(r.port.notes.single.cle, isNotEmpty);
    });

    testWidgets('changer de langue relit les modeles', (tester) async {
      final r = await monter(tester);
      await tester.tap(find.text('Arabe'));
      await tester.pumpAndSettle();
      expect(r.port.langues.last, 'ar');
      expect(
        tester
            .widget<SelectableText>(find.byKey(FeuilleModelesWhatsapp.cleTexte))
            .data,
        _texteAr,
      );
    });
  });

  group('les reglages', () {
    testWidgets('chaque modele et « Modifier »', (tester) async {
      final _PortModeles port = _PortModeles();
      fixerVue(tester, vueBureau);
      await tester.pumpWidget(
        hoteTheme(
          const SectionModelesWhatsapp(),
          surcharges: _surcharges(port, <({String numero, String? texte})>[]),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(SectionModelesWhatsapp.cleSection), findsOneWidget);
      expect(find.text('Il manque au dossier'), findsOneWidget);
      expect(
        find.text('Champs\u00a0: {manque}, {prenom}, {prenomTuteur}'),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(SectionModelesWhatsapp.cleModifier('manque_dossier', 'fr')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Assalamou alaykum {prenomTuteur},\nTexte.\n#RA_STAFF\nRewayah Academy',
      );
      await tester.tap(find.text(t.whatsapp.modeles.enregistrer));
      await tester.pumpAndSettle();
      expect(port.modifs.single.code, 'manque_dossier');
      expect(port.modifs.single.langue, 'fr');
      expect(port.modifs.single.texte, startsWith('Assalamou alaykum'));
    });

    testWidgets('sans source : aucune section', (tester) async {
      fixerVue(tester, vueBureau);
      await tester.pumpWidget(hoteTheme(const SectionModelesWhatsapp()));
      await tester.pumpAndSettle();
      expect(find.byKey(SectionModelesWhatsapp.cleSection), findsNothing);
    });
  });

  group('Capture : WHATSAPP-MODELES', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final double largeur in <double>[390, 1280, 1440]) {
        final String suffixe = '${langue.languageCode}_${largeur.toInt()}';
        testWidgets('feuille_$suffixe', (WidgetTester tester) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          fixerVueCapture(tester, Size(largeur, 1000), 1);
          await tester.pumpWidget(
            hoteCapture(
              Scaffold(body: _carte()),
              surcharges: _surcharges(
                _PortModeles(
                  contact: (
                    par: 'Salma B.',
                    le: DateTime.utc(2026, 12, 15, 9, 20),
                    modele: 'absence',
                  ),
                ),
                <({String numero, String? texte})>[],
                reseau: true,
              ),
            ),
          );
          await stabiliser(tester);
          debugPrint('PNG ${await capturer(tester, 'ligne_$suffixe')}');
          await tester.tap(find.byKey(LigneWhatsappDirection.cleModele));
          await stabiliser(tester);
          await tester.ensureVisible(
            find.byKey(FeuilleModelesWhatsapp.cleOuvrir),
          );
          await tester.tap(find.byKey(FeuilleModelesWhatsapp.cleOuvrir));
          await stabiliser(tester);
          debugPrint('PNG ${await capturer(tester, 'feuille_$suffixe')}');
        });
      }
    }

    testWidgets('reglages_fr_1440', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(1440, 1000), 1);
      await tester.pumpWidget(
        hoteCapture(
          const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: SectionModelesWhatsapp(),
            ),
          ),
          surcharges: _surcharges(
            _PortModeles(),
            <({String numero, String? texte})>[],
            reseau: true,
          ),
        ),
      );
      await stabiliser(tester);
      debugPrint('PNG ${await capturer(tester, 'reglages_fr_1440')}');
    });
  });
}
