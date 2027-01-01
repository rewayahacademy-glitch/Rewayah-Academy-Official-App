// La version des magasins (Play Store, App Store) ne montre ni prix, ni
// paiement, ni lien ou phrase qui y mene : une seule fuite fait refuser
// l'application (ETUDE-MAGASINS-2026-12-22).
//
// Le parcours : le VRAI routeur, chaque role, chacune de ses adresses (lues
// dans la table des routes, jamais une liste tenue a la main), une page tres
// haute pour que tout se construise. Chaque texte montre, et chaque texte lu
// par un lecteur d'ecran, passe par [motsDePaiement].
//
// Les ports d'argent sont ceux de cette version : ceux que `main.dart` ne
// branche pas. `version_magasin_test.dart` tient cette liste.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/magasin/version_magasin.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart';
import 'package:rewayah_academy/features/com_messages/entree_messages_contexte.dart';

import '../fixtures/tuteur/foyers.dart';
import '../router/support_routeur.dart';
import '../support/harnais.dart';
import 'mots_de_paiement.dart';
import 'situations_magasin.dart';

/// Les adresses de la table [routes], parametres remplis.
Set<String> adressesDe(List<RouteBase> routes, [String base = '']) {
  final Set<String> r = <String>{};
  for (final RouteBase route in routes) {
    String ici = base;
    if (route is GoRoute) {
      ici = route.path.startsWith('/')
          ? route.path
          : '${base == '/' ? '' : base}/${route.path}';
      r.add(
        ici.replaceAllMapped(
          RegExp(r':([A-Za-z]+)'),
          (Match m) => switch (m.group(1)) {
            'eleveId' => FoyersFictifs.foyerA.first.id,
            'texte' => 'conditions',
            _ => 'x1',
          },
        ),
      );
    }
    r.addAll(adressesDe(route.routes, ici));
  }
  return r;
}

/// Un role, sa session et les adresses de son espace.
typedef Parcours = ({
  String nom,
  SessionState session,
  bool Function(String chemin) ouvre,
});

bool _sous(String c, String racine) => c == racine || c.startsWith('$racine/');

/// Ce que chaque role lit de commun a tous. « Recevoir mes paiements » est la
/// page ou un enseignant dit ou recevoir sa paie : seul son Compte y mene, et
/// elle ne vend rien.
bool _commun(String c) =>
    (_sous(c, Routes.compte) && c != Routes.comptePaiementsRecus) ||
    _sous(c, Routes.juridique) ||
    _sous(c, Routes.recherche) ||
    _sous(c, '/tc') ||
    _sous(c, Routes.invitationFoyer) ||
    _sous(c, Routes.accesRefuse);

final List<Parcours> _parcours = <Parcours>[
  (
    nom: 'le tuteur',
    session: sessionActive(AppRole.guardian),
    ouvre: (String c) => _sous(c, Routes.tuteurAccueil) || _commun(c),
  ),
  (
    nom: "l'eleve adulte",
    session: sessionActive(AppRole.guardian).copyWith(eleveAutonome: true),
    ouvre: (String c) => _sous(c, Routes.eleve) || _commun(c),
  ),
  (
    nom: "l'enfant",
    session: sessionActive(AppRole.student, mode: InterfaceMode.enfant),
    ouvre: (String c) => _sous(c, Routes.eleve) || _commun(c),
  ),
  (
    nom: 'le controleur',
    session: sessionActive(AppRole.controller),
    ouvre: (String c) => _sous(c, Routes.controleur) || _commun(c),
  ),
  (
    nom: 'le comptable',
    session: sessionActive(AppRole.accountant),
    ouvre: (String c) => _sous(c, Routes.comptable) || _commun(c),
  ),
  (
    nom: 'le visiteur',
    session: const SessionState(resolue: true),
    ouvre: (String c) => Routes.publiques.any((String p) => _sous(c, p)),
  ),
];

/// Ouvre chaque adresse et rend, par adresse, les textes qui parlent de payer.
Future<({Map<String, Set<String>> fuites, int lus, int adresses})> parcourir(
  WidgetTester tester,
  Parcours p, {
  List<Override> surcharges = const <Override>[],
}) async {
  final GoRouter routeur = await monterRouteur(
    tester,
    null,
    source: FausseSourceSession(p.session),
    taille: const Size(1000, 6000),
    surcharges: <Override>[...surchargesFamilleEnRetard(), ...surcharges],
  );
  final List<String> adresses = adressesDe(
    routeur.configuration.routes,
  ).where(p.ouvre).toList()..sort();
  final Map<String, Set<String>> fuites = <String, Set<String>>{};
  final Set<String> tolerees = phrasesTolerees();
  int lus = 0;
  for (final String adresse in adresses) {
    routeur.go(adresse);
    await stabiliser(tester);
    tester.takeException();
    final Set<String> textes = textesMontres(tester);
    lus += textes.length;
    // Les textes legaux se lisent en entier (pilote, 23/12/2026) : ils ne
    // portent jamais un montant.
    final bool legal = _sous(adresse, Routes.juridique);
    final Set<String> trouves = textes
        .where((legal ? montants : motsDePaiement).hasMatch)
        .where((String x) => !tolerees.contains(x))
        .toSet();
    if (trouves.isNotEmpty) fuites['$adresse -> ${lieu(routeur)}'] = trouves;
  }
  return (fuites: fuites, lus: lus, adresses: adresses.length);
}

/// Les fuites, une adresse par bloc.
String _raison(Map<String, Set<String>> fuites) => fuites.entries
    .map(
      (MapEntry<String, Set<String>> e) =>
          '${e.key}\n  ${e.value.join('\n  ')}',
    )
    .join('\n');

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.en);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  setUp(() => VersionMagasin.poserPourEssai(active: true));
  tearDown(() {
    VersionMagasin.poserPourEssai();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  for (final Parcours p in _parcours) {
    for (final AppLocale langue in const <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      testWidgets('${p.nom} ne lit aucun mot de paiement (${langue.name})', (
        WidgetTester tester,
      ) async {
        LocaleSettings.setLocaleSync(langue);
        final r = await parcourir(tester, p);
        // Un parcours qui ne lit rien ne prouverait rien.
        expect(r.adresses, greaterThan(5));
        expect(r.lus, greaterThan(r.adresses * 3));
        expect(r.fuites.keys, isEmpty, reason: _raison(r.fuites));
      });
    }
  }

  // Le temoin : le meme parcours voit l'argent la ou il est montre. S'il
  // cessait de le voir, les essais au-dessus ne prouveraient plus rien.
  testWidgets('hors des magasins, le meme parcours voit les paiements', (
    WidgetTester tester,
  ) async {
    VersionMagasin.poserPourEssai(active: false);
    final r = await parcourir(tester, _parcours.first);
    final String tout = _raison(r.fuites);
    expect(r.fuites.keys, contains(startsWith(Routes.tuteurFoyerPrix)));
    // Le bouton, tel qu'il est ecrit sur l'accueil et les finances.
    expect(tout, contains('Payer'));
  });

  // Un lien d'un courriel arrive au telephone tel qu'il est ecrit : le chemin
  // dans le fragment. Le message est celui que Flutter envoie au routeur.
  group('un lien ouvert par le telephone', () {
    Future<GoRouter> ouvrir(
      WidgetTester tester,
      SessionState session,
      String lien,
    ) async {
      final GoRouter routeur = await monterRouteur(
        tester,
        Routes.racine,
        source: FausseSourceSession(session),
        taille: const Size(1000, 3000),
      );
      await stabiliser(tester);
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/navigation',
        const JSONMethodCodec().encodeMethodCall(
          MethodCall('pushRouteInformation', <String, Object?>{
            'location': lien,
            'state': null,
          }),
        ),
        (_) {},
      );
      await stabiliser(tester);
      return routeur;
    }

    testWidgets('mene a la page ecrite dans le lien', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await ouvrir(
        tester,
        _parcours[0].session,
        '${VersionMagasin.origine}/#${Routes.tuteurCompte}',
      );
      expect(lieu(routeur), Routes.tuteurCompte);
    });

    testWidgets('ne mene jamais a une page de paiement', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await ouvrir(
        tester,
        _parcours[0].session,
        '${VersionMagasin.origine}/#${Routes.tuteurFoyerRecharge}',
      );
      expect(lieu(routeur), Routes.tuteurFoyer);
    });
  });

  group('une famille dont le mois manque', () {
    Future<Set<String>> lire(
      WidgetTester tester,
      Parcours p,
      String adresse,
    ) async {
      final GoRouter routeur = await monterRouteur(
        tester,
        adresse,
        source: FausseSourceSession(p.session),
        taille: const Size(1000, 6000),
        surcharges: surchargesFamilleEnRetard(),
      );
      await stabiliser(tester);
      expect(lieu(routeur), adresse);
      return textesMontres(tester);
    }

    final EleveDuFoyer enfant = FoyersFictifs.foyerA.first;

    testWidgets("lit la pause sur l'accueil et peut ecrire", (
      WidgetTester tester,
    ) async {
      final Set<String> lus = await lire(
        tester,
        _parcours[0],
        Routes.tuteurAccueil,
      );
      expect(lus, contains(t.magasin.acces.titre));
      expect(
        lus.intersection(<String>{
          for (final EleveDuFoyer e in FoyersFictifs.foyerA)
            phraseAccesSuspendu(e.prenom),
        }),
        isNotEmpty,
      );
      // Le geste se voit et porte son verbe, pas seulement sa place vide.
      expect(find.byKey(EntreeMessagesContexte.cleObjet), findsOneWidget);
      expect(
        lus.where((String s) => s.startsWith('Écrire à')),
        isNotEmpty,
        reason: '$lus',
      );
      expect(find.byKey(BandeauPlace.payerKey), findsNothing);
    });

    for (final (String nom, String adresse, String attendu)
        in <(String, String, String)>[
          ('le Foyer', Routes.tuteurFoyer, t.magasin.acces.titre),
          ('la fiche', Routes.ficheElevePour(enfant.id), t.magasin.acces.titre),
          ('le Compte', Routes.tuteurCompte, t.magasin.acces.pastille),
        ]) {
      testWidgets('lit la meme pause dans $nom', (WidgetTester tester) async {
        final Set<String> lus = await lire(tester, _parcours[0], adresse);
        expect(lus, contains(contains(attendu)));
        expect(lus, isNot(contains(contains('sans échéance'))));
        expect(lus, isNot(contains('Accès actif')));
      });
    }

    testWidgets("lit la pause sur l'acces de l'eleve", (
      WidgetTester tester,
    ) async {
      final Set<String> lus = await lire(
        tester,
        _parcours[0],
        Routes.ficheEleveSousPage(enfant.id, 'acces'),
      );
      expect(lus, contains(t.magasin.acces.pastille));
      expect(lus, contains(phraseAccesSuspendu(enfant.prenom)));
    });
  });
}
