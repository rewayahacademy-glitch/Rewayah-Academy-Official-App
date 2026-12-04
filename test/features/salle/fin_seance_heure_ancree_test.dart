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
  @override
  Future<bool> sonner() async => true;
}

class _Gestes implements PortGestesSalle {
  @override
  Future<void> appliquer(
    String seanceId,
    String eleveId,
    GesteSalle geste,
  ) async {}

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

AccesSalle _acces() => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: 'teacher',
  capacites: const CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: true,
    peutRecevoir: true,
    invisible: false,
    peutModerer: true,
  ),
  expireLe: _coupure,
  finPrevueUtc: _fin,
  coupureUtc: _coupure,
);

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('arbitrage de 05:20 (a et c) : appareil en avance de 5 min, '
      'reseau coupe a coupure - 30 s : une seule sortie locale, et l\'ecran '
      'de fin dit l\'heure du serveur', (WidgetTester tester) async {
    final DateTime serveur0 = _coupure.subtract(const Duration(seconds: 30));
    final DateTime appareil0 = serveur0.add(_avance);
    DateTime appareil = appareil0;
    final FauxMoteurFermeture moteur = FauxMoteurFermeture();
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
      'teacher',
      moteur,
      moderer: true,
      acces: _acces(),
      autres: <Override>[
        signalRappelProvider.overrideWithValue(() {}),
        signalChronoProvider.overrideWithValue(() {}),
        portGestesSalleProvider.overrideWithValue(_Gestes()),
        joueurClocheProvider.overrideWithValue(_Cloche()),
        memoireClochesProvider.overrideWithValue(
          MemoireClochesAppareil(
            lire: (String _) => null,
            ecrire: (String _, String _) {},
          ),
        ),
        // L'horloge de l'appareil, en avance de cinq minutes ; l'ancre lue
        // sur le serveur la corrige (sans chronometre : l'horloge murale).
        horlogeAppareilProvider.overrideWithValue(() => appareil),
        ancreServeurMesureeProvider.overrideWith(
          (Ref _) async =>
              AncreServeur(serveurUtc: serveur0, appareil: appareil0),
        ),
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

    // (a) L'heure de fin du serveur, jamais celle de l'appareil.
    expect(find.byType(FinSeanceEnseignant), findsOneWidget);
    final DateTime finServeur = _coupure.add(margeCoupureLocale);
    expect(find.text(DepuisSalle.heureDite(finServeur)), findsOneWidget);
    expect(
      find.text(DepuisSalle.heureDite(finServeur.add(_avance))),
      findsNothing,
    );

    // Plus rien ensuite.
    appareil = appareil.add(const Duration(minutes: 5));
    await tester.pump(const Duration(minutes: 5));
    expect(moteur.fermeturesLocales, 1);
    await tester.pumpWidget(const SizedBox());
  });
}
