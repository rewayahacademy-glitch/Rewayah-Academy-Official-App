// L'historique sur le vrai routeur, avec un an de cours et trois enfants :
// partage par l'epreuve de hauteur et par les images.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/core/suivi/port_suivi_pedagogique.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';

import '../features/point_seance/faux_point_seance.dart';
import '../router/support_routeur.dart';
import 'annee_de_cours.dart';
import 'harnais.dart';
import 'mois_de_cours.dart';

class _Points extends FauxPointSeance {
  _Points(this.annee);

  final AnneeDeCours annee;

  @override
  Future<HistoriqueSeances?> historique(String eleveId) async =>
      annee.historique(eleveId);
}

class _Progression implements PortMaProgression {
  const _Progression();

  @override
  Future<MaProgression?> pourEleve(String eleveId) async => MaProgression(
    suivi: SuiviPedagogique(
      etapeNom: 'Lire avec les voyelles',
      etapeOrdre: 2,
      dureePrevueSemaines: 14,
      dateLimite: DateTime(2027, 3),
      semainesEcoulees: 5,
      rythme: Rythme.dansLesTemps,
      pageReprise: 581,
    ),
  );
}

/// Qui regarde, et par quelle adresse.
enum LecteurDUnAn {
  /// Le parent, devant le premier de ses trois enfants.
  famille(Routes.tuteurSuivi),

  /// L'eleve.
  eleve(Routes.eleveSuivi),

  /// L'eleve adulte.
  adulte(Routes.eleveAdulteSeances);

  const LecteurDUnAn(this.chemin);

  /// L'adresse de sa page.
  final String chemin;

  /// Son role.
  AppRole get role => this == eleve ? AppRole.student : AppRole.guardian;

  /// L'eleve dont il lit les cours.
  String get eleveId =>
      this == famille ? 'essai-eleve-1' : 'p-${role.valeurSql}';
}

/// Monte la page de [lecteur], au mois de decembre 2026. [cours] : seulement
/// les plus recents ; nul : l'annee entiere. [dansSaVille] : l'heure montree est
/// celle de sa ville ; faux, celle de l'appareil, et la page le dit.
Future<void> monterHistoriqueDUnAn(
  WidgetTester tester, {
  required LecteurDUnAn lecteur,
  AppLocale langue = AppLocale.fr,
  ThemeMode theme = ThemeMode.light,
  double echelle = 1,
  int? cours,
  bool dansSaVille = false,
  Key? cadre,
}) async {
  final AnneeDeCours annee = AnneeDeCours(
    arabe: langue == AppLocale.ar,
    premier: lecteur.eleveId,
  );
  final List<Seance> seances = <Seance>[
    for (final EnfantEssai e in annee.enfants)
      ...annee.seances
          .where((Seance s) => s.eleveId == e.eleve.id)
          .take(cours ?? annee.seances.length),
  ];
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(lecteur.role)),
          appairage: FauxServiceAppairage()
            ..elevesRendus = <EleveDuFoyer>[
              for (final EnfantEssai e in annee.enfants) e.eleve,
            ],
          suivi: FauxServiceSuivi(
            seancesRendues: seances,
            presencesRendues: annee.presences,
            pointsRendus: annee.points,
            maintenant: AnneeDeCours.maintenant,
          ),
        ),
        if (lecteur == LecteurDUnAn.adulte)
          portCapaciteEleveProvider.overrideWithValue(
            PortCapaciteEleveFactice(autonomes: <String>{lecteur.eleveId}),
          ),
        portPointSeanceProvider.overrideWithValue(_Points(annee)),
        portMaProgressionProvider.overrideWithValue(const _Progression()),
        if (dansSaVille)
          monHorlogeProvider.overrideWith((Ref _) async {
            final MonHorloge chezElle = MonHorloge(
              maintenantServeur: AnneeDeCours.maintenant().toUtc(),
              moi: const FuseauVu(
                fuseau: 'Africa/Dakar',
                decalage: Duration.zero,
              ),
            );
            poserMonHorlogePourTest(chezElle);
            return chezElle;
          }),
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadre,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) =>
                MaterialApp.router(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.pour(
                    InterfaceMode.standard,
                    Brightness.light,
                  ),
                  darkTheme: AppTheme.pour(
                    InterfaceMode.standard,
                    Brightness.dark,
                  ),
                  themeMode: theme,
                  locale: TranslationProvider.of(context).flutterLocale,
                  supportedLocales: AppLocaleUtils.supportedLocales,
                  localizationsDelegates: GlobalMaterialLocalizations.delegates,
                  builder: (BuildContext c, Widget? app) => MediaQuery(
                    data: MediaQuery.of(c)
                        .copyWith(textScaler: TextScaler.linear(echelle)),
                    child: app!,
                  ),
                  routerConfig: ref.watch(routeurProvider),
                ),
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  final ProviderContainer conteneur = ProviderScope.containerOf(
    tester.element(find.byType(Navigator).first),
  );
  if (lecteur == LecteurDUnAn.famille) {
    conteneur.read(selectionEleveProvider.notifier).choisir(lecteur.eleveId);
  }
  conteneur.read(routeurProvider).go(lecteur.chemin);
  await stabiliser(tester);
  await tester.pump(const Duration(milliseconds: 600));
  await tournerJusqua(tester, AnneeDeCours.maintenant());
}
