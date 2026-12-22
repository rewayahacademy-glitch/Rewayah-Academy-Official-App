// SALLE-1D : harnais commun des preuves de F01 (la fin de la seance dans la
// salle). La VRAIE `SallePage`, un routeur qui connait le cahier de
// transmission, une seance dont la fin prevue est servie par le serveur
// (`finPrevueUtc`, `coupureUtc`) et une horloge que le test fait avancer.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show heureServeurConnueProvider;

import '../capture/outil_capture.dart';
import 'harnais.dart' show FauxMoteurSalle;
import 'salle_chrono.dart';

/// La fin prevue de la seance de demonstration (heure du serveur) : demain,
/// a l'heure pleine. La veille de fermeture compte sur l'horloge reelle de
/// l'appareil (`heureServeurSurAppareil`) : une date fixe faisait echouer les
/// tests des que l'heure reelle la depassait (11/12/2026, 18 h UTC).
final DateTime finDemo = () {
  final DateTime n = DateTime.now().toUtc().add(const Duration(days: 1));
  return DateTime.utc(n.year, n.month, n.day, n.hour);
}();

/// L'heure de la coupure : quinze minutes apres la fin prevue.
final DateTime coupureDemo = finDemo.add(const Duration(minutes: 15));

/// Une personne qui entre dans la salle.
typedef PersonneFin = ({String nom, String role, InterfaceMode mode});

const PersonneFin enseignantFin = (
  nom: 'enseignant',
  role: 'teacher',
  mode: InterfaceMode.standard,
);
const PersonneFin adulteFin = (
  nom: 'adulte',
  role: 'student',
  mode: InterfaceMode.standard,
);
const PersonneFin enfantFin = (
  nom: 'enfant',
  role: 'student',
  mode: InterfaceMode.enfant,
);
const List<PersonneFin> personnesFin = <PersonneFin>[
  enseignantFin,
  adulteFin,
  enfantFin,
];

class _ClocheMuette implements JoueurCloche {
  @override
  Future<bool> sonner() async => true;
}

class _GestesVides implements PortGestesSalle {
  @override
  Future<bool> appliquer(String s, String e, GesteSalle g) async => true;

  @override
  Future<IssueRecitation> faireReciter(String s, String e) async =>
      IssueRecitation.ouverte;

  @override
  Future<void> terminerRecitation(String s, {String? eleveId}) async {}

  @override
  Future<void> readmettre(String s, String e) async {}

  @override
  Future<List<EleveSorti>> sortis(String s) async => const <EleveSorti>[];
}

AccesSalle accesFin(String role) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: role == 'teacher',
    peutRecevoir: true,
    invisible: false,
    peutModerer: role == 'teacher',
  ),
  expireLe: coupureDemo,
  finPrevueUtc: finDemo,
  coupureUtc: coupureDemo,
);

/// La salle montee, son routeur et son horloge.
class SalleFin {
  SalleFin(this.moteur, this.routeur, this.horloge);

  final FauxMoteurSalle moteur;
  final GoRouter routeur;
  DateTime Function() horloge;

  /// Les adresses visitees par le routeur (la derniere en dernier).
  final List<String> visites = <String>[];

  String get adresse =>
      routeur.routerDelegate.currentConfiguration.uri.toString();
}

/// Monte la vraie salle de [personne] a [maintenant] (heure du serveur) :
/// avant la fin prevue, ou apres. Seule la personne devant l'ecran est dans la
/// salle quand [seul], sinon la classe entiere.
Future<SalleFin> monterFin(
  WidgetTester tester, {
  required PersonneFin personne,
  required DateTime maintenant,
  Size taille = const Size(390, 844),
  ThemeMode theme = ThemeMode.light,
  bool seul = true,
}) async {
  fixerVueCapture(tester, taille, 1);
  final FauxMoteurSalle moteur = FauxMoteurSalle();
  late final SalleFin salle;
  final GoRouter routeur = GoRouter(
    initialLocation: Routes.salle,
    routes: <RouteBase>[
      GoRoute(
        path: Routes.salle,
        builder: (BuildContext _, GoRouterState _) => SallePage(
          seanceId: 's1',
          interfaceGuidee: personne.mode == InterfaceMode.enfant,
          tutoiement: personne.mode == InterfaceMode.enfant,
        ),
      ),
      GoRoute(
        path: Routes.pointSeancePour(':id'),
        builder: (BuildContext _, GoRouterState _) =>
            const Scaffold(body: Text('cahier-ouvert')),
      ),
      GoRoute(
        path: Routes.eleve,
        builder: (BuildContext _, GoRouterState _) => const SizedBox.expand(),
      ),
    ],
  );
  addTearDown(routeur.dispose);
  salle = SalleFin(moteur, routeur, () => maintenant);
  final List<Override> surcharges = surchargesSalleChrono(
    personne.role,
    moteur,
    moderer: personne.role == 'teacher',
    acces: accesFin(personne.role),
    horloge: () => salle.horloge(),
    autres: <Override>[
      signalRappelProvider.overrideWithValue(() {}),
      signalChronoProvider.overrideWithValue(() {}),
      portGestesSalleProvider.overrideWithValue(_GestesVides()),
      heureServeurConnueProvider.overrideWithValue(true),
      joueurClocheProvider.overrideWithValue(_ClocheMuette()),
      memoireClochesProvider.overrideWithValue(
        MemoireClochesAppareil(
          lire: (String _) => null,
          ecrire: (String _, String _) {},
        ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: surcharges,
      child: TranslationProvider(
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.pour(personne.mode, Brightness.light),
          darkTheme: AppTheme.pour(personne.mode, Brightness.dark),
          themeMode: theme,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: AppLocaleUtils.supportedLocales,
          routerConfig: routeur,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  final String moi = personne.role == 'teacher' ? 't1' : 'e1';
  moteur
    ..publier(<ParticipantSalle>[
      ParticipantSalle(
        identite: moi,
        nom: '',
        role: personne.role,
        estLocal: true,
        micro: false,
        camera: false,
        parle: false,
        qualite: QualiteLien.bonne,
      ),
      if (!seul)
        ParticipantSalle(
          identite: personne.role == 'teacher' ? 'e1' : 't1',
          nom: '',
          role: personne.role == 'teacher' ? 'student' : 'teacher',
          estLocal: false,
          micro: false,
          camera: false,
          parle: false,
          qualite: QualiteLien.bonne,
        ),
    ])
    ..publierQualite(QualiteLien.bonne);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return salle;
}

/// Laisse le temps de la salle avancer d'une seconde (minuteur du pilote de
/// la fin) puis dessine.
Future<void> avancer(WidgetTester tester, SalleFin salle, Duration d) async {
  final DateTime avant = salle.horloge();
  salle.horloge = () => avant.add(d);
  await tester.pump(d);
  await tester.pump(const Duration(milliseconds: 300));
}
