// H20 (directeur, 18/12/2026 : « [un candidat] que je pense Gambien mais le
// systeme lit son pays "Costa-Rica" ») : dans le dossier, sous la ligne du
// pays, la meme phrase tant que l'ecart est ouvert ; la reponse de la personne
// avec sa date une fois donnee ; rien quand la ville et le pays s'accordent.
// Aucun bouton de correction chez la direction : c'est la personne qui corrige.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/texte_sans_coupure.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature_detail.dart';
import 'package:rewayah_academy/core/candidature/modeles_entretien_direction.dart';
import 'package:rewayah_academy/core/candidature/port_entretiens_direction.dart';
import 'package:rewayah_academy/core/i18n/pays_iso.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/lieu/ville_pays.dart';
import 'package:rewayah_academy/features/admin_candidature/dossier_trois_etages.dart';

import '../../fixtures/candidature/faux_candidatures_direction.dart';
import 'hote_candidature.dart';

class _EntretiensVide implements PortEntretiensDirection {
  @override
  Future<List<EntretienCandidature>> entretiens(String candidatureId) async =>
      const <EntretienCandidature>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _VillePays extends VillePaysAbsent {
  _VillePays(this.ecart);

  final EcartVillePays? ecart;
  final List<String> lus = <String>[];

  @override
  Future<EcartVillePays?> ecartDuDossier(String candidatureId) async {
    lus.add(candidatureId);
    return ecart;
  }
}

const EcartVillePays _ouvert = EcartVillePays(
  paysDeclare: 'LR',
  paysVille: 'CR',
  parLaVille: true,
  ecart: true,
  aCorriger: true,
  villeId: 3623076,
  ville: 'Liberia',
);

Future<_VillePays> _monter(
  WidgetTester tester,
  EcartVillePays? ecart, {
  double largeur = 390,
}) async {
  final _VillePays port = _VillePays(ecart);
  await monterCandidature(
    tester,
    port: FauxCandidaturesDirection(
      capacitesRendues: capacitesGestes,
      details: <DetailCandidature>[detailTest()],
    ),
    largeur: largeur,
    hauteur: 3000,
    surcharges: <Override>[
      portEntretiensDirectionProvider.overrideWithValue(_EntretiensVide()),
      portVillePaysProvider.overrideWithValue(port),
    ],
    ouvrirRubriques: false,
  );
  return port;
}

String _phrase(WidgetTester tester) =>
    (tester.widget(find.byKey(EtageUnDossier.cleEcartVille))
            as TexteSansCoupure)
        .texte;

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.en);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  testWidgets('ecart ouvert : la phrase dans la tete du dossier, sans bouton', (
    WidgetTester tester,
  ) async {
    final _VillePays port = await _monter(tester, _ouvert);
    expect(port.lus, isNotEmpty);
    expect(
      find.descendant(
        of: find.byKey(EtageUnDossier.cle),
        matching: find.byKey(EtageUnDossier.cleEcartVille),
      ),
      findsOneWidget,
    );
    expect(
      _phrase(tester),
      t.lieu.ecartDirection(
        ville: 'Liberia',
        paysVille: nomDuPays('CR'),
        paysDeclare: nomDuPays('LR'),
      ),
    );
    // Regarder n'ecrit jamais, et la direction ne corrige pas a la place de
    // la personne.
    expect(find.text(t.lieu.ecartCorriger), findsNothing);
    expect(find.text(t.lieu.ecartOui), findsNothing);
  });

  testWidgets('reponse donnee : la phrase porte la date, en encre discrete', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      EcartVillePays(
        paysDeclare: 'LR',
        paysVille: 'CR',
        parLaVille: true,
        ecart: true,
        aCorriger: false,
        villeId: 3623076,
        ville: 'Liberia',
        confirmeLe: DateTime.utc(2026, 12, 18, 15),
      ),
    );
    final String phrase = _phrase(tester);
    expect(phrase, contains('Liberia'));
    expect(phrase, contains('2026'));
    expect(phrase, contains(nomDuPays('LR')));
  });

  testWidgets('sans ville, par le fuseau : la phrase du fuseau', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      const EcartVillePays(
        paysDeclare: 'GM',
        paysVille: 'SN',
        parLaVille: false,
        ecart: true,
        aCorriger: true,
      ),
    );
    expect(
      _phrase(tester),
      t.lieu.ecartDirectionFuseau(
        paysVille: nomDuPays('SN'),
        paysDeclare: nomDuPays('GM'),
      ),
    );
  });

  testWidgets('pas d ecart, ou rien de lu : aucune phrase', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      const EcartVillePays(
        paysDeclare: 'GN',
        paysVille: 'GN',
        parLaVille: true,
        ecart: false,
        aCorriger: false,
        villeId: 2422465,
        ville: 'Conakry',
      ),
    );
    expect(find.byKey(EtageUnDossier.cleEcartVille), findsNothing);
    await _monter(tester, null, largeur: 1440);
    expect(find.byKey(EtageUnDossier.cleEcartVille), findsNothing);
  });

  testWidgets('arabe, 1440 : la phrase se lit avec le nom arabe de la ville', (
    WidgetTester tester,
  ) async {
    await LocaleSettings.setLocale(AppLocale.ar);
    await _monter(
      tester,
      const EcartVillePays(
        paysDeclare: 'LR',
        paysVille: 'CR',
        parLaVille: true,
        ecart: true,
        aCorriger: true,
        villeId: 3623076,
        ville: 'Liberia',
        villeAr: 'ليبيريا',
      ),
      largeur: 1440,
    );
    expect(_phrase(tester), contains('ليبيريا'));
    expect(tester.takeException(), isNull);
  });
}
