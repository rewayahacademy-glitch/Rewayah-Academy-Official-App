// FERMETURE-15, arbitrage du pilote du 04/12, 05:20 (a et c) : l'heure de
// fin de l'ecran de fin de l'enseignant se lit sur la meme horloge ancree au
// serveur que le chrono et la coupure, jamais sur l'heure de l'appareil ; et
// la sortie locale a la coupure est unique.
//
// La vraie page `/salle` (`SallePage`), un faux moteur qui sait dire la salle
// fermee, l'horloge de l'appareil en avance de cinq minutes sur le serveur.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/video/gestes_salle.dart';
import 'package:rewayah_academy/core/video/signal_rappel.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/barre_seance_en_direct.dart';
import 'package:rewayah_academy/features/salle_seance/depuis_salle.dart';
import 'package:rewayah_academy/features/salle_seance/resultat_seance.dart';

import '../../support/harnais.dart' show FauxMoteurFermeture;
import '../../support/salle_chrono.dart';

class _Cloche implements JoueurCloche {
  int sonneries = 0;

  @override
  Future<bool> sonner() async {
    sonneries++;
    return true;
  }
}

/// Un stockage de l'appareil en memoire, qui survit au demontage de la page
/// (un rechargement).
class _Stockage {
  final Map<String, String> valeurs = <String, String>{};

  MemoireClochesAppareil memoire() => MemoireClochesAppareil(
    lire: (String c) => valeurs[c],
    ecrire: (String c, String v) => valeurs[c] = v,
  );
}

class _Gestes implements PortGestesSalle {
  @override
  Future<bool> appliquer(
    String seanceId,
    String eleveId,
    GesteSalle geste,
  ) async => true;

  @override
  Future<IssueRecitation> faireReciter(String seanceId, String eleveId) async =>
      IssueRecitation.ouverte;

  @override
  Future<void> terminerRecitation(String seanceId, {String? eleveId}) async {}

  @override
  Future<void> readmettre(String seanceId, String eleveId) async {}

  @override
  Future<List<EleveSorti>> sortis(String seanceId) async =>
      const <EleveSorti>[];
}

final DateTime _fin = DateTime.utc(2026, 12, 3, 18);
final DateTime _coupure = _fin.add(const Duration(minutes: 15));
const Duration _avance = Duration(minutes: 5);

AccesSalle _acces([String role = 'teacher']) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: true,
    peutRecevoir: true,
    invisible: false,
    peutModerer: role == 'teacher',
  ),
  expireLe: _coupure,
  finPrevueUtc: _fin,
  coupureUtc: _coupure,
);

/// Un chronometre monotone pilote par le test.
class _Chrono implements Stopwatch {
  Duration ecoule = Duration.zero;

  @override
  Duration get elapsed => ecoule;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Monte la vraie page `/salle` pour [role], l'horloge de l'appareil lue par
/// [appareil], l'ancre servie par [ancre].
Future<void> _monter(
  WidgetTester tester, {
  required String role,
  required FauxMoteurFermeture moteur,
  required DateTime Function() appareil,
  required Future<AncreServeur?> Function() ancre,
  _Cloche? cloche,
  MemoireCloches? memoire,
}) async {
  final GoRouter routeur = GoRouter(
    initialLocation: Routes.salle,
    routes: <RouteBase>[
      GoRoute(
        path: Routes.salle,
        builder: (BuildContext _, GoRouterState _) =>
            const SallePage(seanceId: 's1'),
      ),
    ],
  );
  addTearDown(routeur.dispose);
  final List<Override> surcharges = surchargesSalleChrono(
    role,
    moteur,
    moderer: role == 'teacher',
    acces: _acces(role),
    autres: <Override>[
      signalRappelProvider.overrideWithValue(() {}),
      signalChronoProvider.overrideWithValue(() {}),
      portGestesSalleProvider.overrideWithValue(_Gestes()),
      joueurClocheProvider.overrideWithValue(cloche ?? _Cloche()),
      memoireClochesProvider.overrideWithValue(
        memoire ??
            MemoireClochesAppareil(
              lire: (String _) => null,
              ecrire: (String _, String _) {},
            ),
      ),
      horlogeAppareilProvider.overrideWithValue(appareil),
      ancreServeurMesureeProvider.overrideWith((Ref _) => ancre()),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: surcharges,
      child: TranslationProvider(
        child: MaterialApp.router(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          routerConfig: routeur,
          builder: (BuildContext _, Widget? app) =>
              BarreSeanceEnDirect(routeur: routeur, child: app!),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  moteur.poser(EtatSalle.connecte);
  await tester.pump();
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('arbitrage de 05:20 (a et c) : appareil en avance de 5 min, '
      'reseau coupe a coupure - 30 s : une seule sortie locale, et l\'ecran '
      'de fin dit l\'heure du serveur', (WidgetTester tester) async {
    final DateTime serveur0 = _coupure.subtract(const Duration(seconds: 30));
    final DateTime appareil0 = serveur0.add(_avance);
    DateTime appareil = appareil0;
    final FauxMoteurFermeture moteur = FauxMoteurFermeture();
    // L'horloge de l'appareil, en avance de cinq minutes ; l'ancre lue sur le
    // serveur la corrige (sans chronometre : l'horloge murale).
    await _monter(
      tester,
      role: 'teacher',
      moteur: moteur,
      appareil: () => appareil,
      ancre: () async =>
          AncreServeur(serveurUtc: serveur0, appareil: appareil0),
    );
    // Le reseau tombe : le moteur se reconnecte, sans fin.
    moteur.poser(EtatSalle.reconnexion);
    await tester.pump();
    final int departsAvant = moteur.departs;
    appareil = appareil.add(const Duration(seconds: 30) + margeCoupureLocale);
    await tester.pump(const Duration(seconds: 30) + margeCoupureLocale);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // (c) Une seule sortie : la sortie locale. Le seul « quitter » qui suit
    // est la liberation du micro par le controleur de l'appel apres `echec`
    // (`_fermerApresFin`), la meme qu'apres une fermeture par le serveur ;
    // avant, le pilote quittait aussi le moteur (deux sorties).
    expect(moteur.fermeturesLocales, 1);
    expect(moteur.departs, departsAvant + 1);

    // (a) L'heure de fin du serveur, jamais celle de l'appareil ; revue
    // adverse finale (6) : celle de la fin de la seance (18:00, la cloche),
    // jamais celle de la coupure.
    expect(find.byType(FinSeanceEnseignant), findsOneWidget);
    expect(find.text(DepuisSalle.heureDite(_fin)), findsOneWidget);
    final DateTime coupureLocale = _coupure.add(margeCoupureLocale);
    for (final DateTime faux in <DateTime>[
      _fin.add(_avance),
      coupureLocale,
      coupureLocale.add(_avance),
    ]) {
      expect(find.text(DepuisSalle.heureDite(faux)), findsNothing);
    }

    // Plus rien ensuite.
    appareil = appareil.add(const Duration(minutes: 5));
    await tester.pump(const Duration(minutes: 5));
    expect(moteur.fermeturesLocales, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('revue adverse finale (2) : l\'horloge de l\'appareil saute de '
      '+2 min au premier plan, la relecture echoue : aucune sortie locale '
      'avant la vraie coupure ; une relecture reussie la rend a la vraie '
      'coupure', (WidgetTester tester) async {
    final DateTime serveur0 = _coupure.subtract(const Duration(minutes: 3));
    DateTime appareil = serveur0;
    DateTime reel = serveur0;
    final _Chrono chrono = _Chrono();
    final _Chrono chrono2 = _Chrono();
    AncreServeur ancre = AncreServeur(
      serveurUtc: serveur0,
      appareil: serveur0,
      chrono: chrono,
    );
    int lectures = 0;
    final FauxMoteurFermeture moteur = FauxMoteurFermeture();
    await _monter(
      tester,
      role: 'teacher',
      moteur: moteur,
      appareil: () => appareil,
      // Une relecture en echec garde l'ancre precedente (point 1).
      ancre: () async {
        lectures++;
        return ancre;
      },
    );
    moteur.poser(EtatSalle.reconnexion);
    await tester.pump();
    final int lecturesAvant = lectures;

    Future<void> avancer(Duration d) async {
      reel = reel.add(d);
      appareil = appareil.add(d);
      chrono.ecoule += d;
      chrono2.ecoule += d;
      await tester.pump(d);
      await tester.pump();
    }

    // L'horloge de l'appareil saute de deux minutes en avant.
    appareil = appareil.add(const Duration(minutes: 2));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    // L'heure lue suit le saut : le serveur est relu, une fois.
    expect(lectures, lecturesAvant + 1);
    // L'heure lue depasse la coupure et sa marge ; la vraie heure est a
    // 1 min 50 s de la coupure : aucune sortie locale.
    await avancer(const Duration(seconds: 10));
    await avancer(const Duration(minutes: 1));
    expect(reel.isBefore(_coupure), isTrue);
    expect(moteur.fermeturesLocales, 0);
    expect(lectures, lecturesAvant + 1);

    // Le reseau revient : l'heure du serveur se relit, juste.
    chrono2.ecoule = Duration.zero;
    ancre = AncreServeur(serveurUtc: reel, appareil: appareil, chrono: chrono2);
    ProviderScope.containerOf(tester.element(find.byType(SallePage)))
        .invalidate(ancreServeurMesureeProvider);
    await tester.pump();
    await tester.pump();
    final Duration avantCoupure = _coupure.difference(reel);
    await avancer(avantCoupure);
    expect(moteur.fermeturesLocales, 0);
    await avancer(margeCoupureLocale + const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(moteur.fermeturesLocales, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('second passage (4) : l\'horloge saute de +4 min a fin - 2 min, '
      'la relecture echoue : ni cloche ni marque ; la relecture reussie : la '
      'cloche sonne a la vraie fin', (WidgetTester tester) async {
    final DateTime serveur0 = _fin.subtract(const Duration(minutes: 2));
    DateTime appareil = serveur0;
    DateTime reel = serveur0;
    final _Chrono chrono = _Chrono();
    final _Chrono chrono2 = _Chrono();
    AncreServeur ancre = AncreServeur(
      serveurUtc: serveur0,
      appareil: serveur0,
      chrono: chrono,
    );
    final _Cloche cloche = _Cloche();
    final _Stockage stockage = _Stockage();
    final FauxMoteurFermeture moteur = FauxMoteurFermeture();
    await _monter(
      tester,
      role: 'student',
      moteur: moteur,
      appareil: () => appareil,
      // Une relecture en echec garde l'ancre precedente.
      ancre: () async => ancre,
      cloche: cloche,
      memoire: stockage.memoire(),
    );

    Future<void> avancer(Duration d) async {
      reel = reel.add(d);
      appareil = appareil.add(d);
      chrono.ecoule += d;
      chrono2.ecoule += d;
      await tester.pump(d);
      await tester.pump();
    }

    // L'horloge de l'appareil saute de quatre minutes : l'heure lue passe
    // la fin prevue (fin + 2 min), la vraie heure est a fin - 2 min.
    appareil = appareil.add(const Duration(minutes: 4));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await avancer(const Duration(seconds: 10));
    await avancer(const Duration(seconds: 30));
    expect(reel.isBefore(_fin), isTrue);
    expect(cloche.sonneries, 0);
    expect(find.text(t.salle.finSeance.finieTitre), findsNothing);
    expect(
      stockage.valeurs[MemoireClochesAppareil.cle] ?? '{}',
      isNot(contains('s1')),
    );

    // La relecture reussit : l'heure juste, a fin - 1 min 19 s.
    chrono2.ecoule = Duration.zero;
    ancre = AncreServeur(serveurUtc: reel, appareil: appareil, chrono: chrono2);
    ProviderScope.containerOf(tester.element(find.byType(SallePage)))
        .invalidate(ancreServeurMesureeProvider);
    await tester.pump();
    await tester.pump();
    await avancer(const Duration(seconds: 5));
    expect(cloche.sonneries, 0);
    // La vraie fin : la cloche sonne, une fois.
    await avancer(_fin.difference(reel));
    await tester.pump(const Duration(seconds: 1));
    expect(cloche.sonneries, 1);
    expect(stockage.valeurs[MemoireClochesAppareil.cle], contains('s1'));
    await tester.pumpWidget(const SizedBox());
  });

  for (final bool presentAvant in <bool>[true, false]) {
    testWidgets(
      'second passage (8) : page rechargee 30 s apres la fin, '
      '${presentAvant ? 'la personne etait la avant : la cloche sonne' : 'jamais venue avant : pas de cloche'}',
      (WidgetTester tester) async {
        final _Stockage stockage = _Stockage();
        DateTime appareil = _fin.subtract(const Duration(seconds: 20));
        if (presentAvant) {
          // Dans la salle vingt secondes avant la fin, puis rechargement.
          await _monter(
            tester,
            role: 'student',
            moteur: FauxMoteurFermeture(),
            appareil: () => appareil,
            ancre: () async =>
                AncreServeur(serveurUtc: appareil, appareil: appareil),
            memoire: stockage.memoire(),
          );
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
        }
        appareil = _fin.add(const Duration(seconds: 30));
        final _Cloche cloche = _Cloche();
        await _monter(
          tester,
          role: 'student',
          moteur: FauxMoteurFermeture(),
          appareil: () => appareil,
          ancre: () async =>
              AncreServeur(serveurUtc: appareil, appareil: appareil),
          cloche: cloche,
          memoire: stockage.memoire(),
        );
        await tester.pump(const Duration(seconds: 1));
        expect(cloche.sonneries, presentAvant ? 1 : 0);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('revue adverse finale (10) : eleve, reseau coupe a coupure - '
      '30 s : la salle se quitte d\'elle-meme et dit « Seance terminee »', (
    WidgetTester tester,
  ) async {
    final DateTime serveur0 = _coupure.subtract(const Duration(seconds: 30));
    DateTime appareil = serveur0;
    final FauxMoteurFermeture moteur = FauxMoteurFermeture();
    await _monter(
      tester,
      role: 'student',
      moteur: moteur,
      appareil: () => appareil,
      ancre: () async => AncreServeur(serveurUtc: serveur0, appareil: serveur0),
    );
    moteur.poser(EtatSalle.reconnexion);
    await tester.pump();
    appareil = appareil.add(const Duration(seconds: 30) + margeCoupureLocale);
    await tester.pump(const Duration(seconds: 30) + margeCoupureLocale);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(moteur.fermeturesLocales, 1);
    expect(find.byType(ResultatSeance), findsOneWidget);
    expect(find.text(t.salle.fin.titre), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
