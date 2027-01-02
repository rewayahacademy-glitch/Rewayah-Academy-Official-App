// Les doubles des reglages : un serveur en memoire, des valeurs fictives dans
// les bornes, un historique, des classes.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/reglages/catalogue_reglages.dart';
import 'package:rewayah_academy/core/admin/reglages/exceptions_reglages.dart';
import 'package:rewayah_academy/core/admin/reglages/port_reglages.dart';
import 'package:rewayah_academy/core/admin/reglages/reglage.dart';
import 'package:rewayah_academy/core/admin/service_configuration.dart';
import 'package:rewayah_academy/core/capacites/port_politique_revue_kyc.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_reglages/reglages_page.dart';
import 'package:rewayah_academy/features/admin_reglages/rubrique_reglages_page.dart';

import '../../capture/outil_capture.dart' show cadreCapture;

/// Une valeur fictive pour chaque reglage, dans ses bornes et dans l'ordre que
/// le serveur exige.
Map<String, Object?> valeursFictives() {
  const Map<String, Object?> dites = <String, Object?>{
    'groupe.minimum_lancement': 3,
    'groupe.capacite_enfant': 5,
    'groupe.capacite_adulte': 6,
    'groupe.capacite_debutant': 4,
    'remplacement.avertissement_minutes': 3,
    'remplacement.perte_acces_minutes': 8,
    'remplacement.debut_remplacant_minutes': 11,
    'remplacement.seance_non_tenue_minutes': 30,
    'groupe.seances_par_semaine': 3,
    'vitrine.cartes_max': 20,
    'demandes_creneaux.alerte_heures': 48,
    'formation_delai_jours': 14,
    'formation_point_jours': 7,
    'seance.duree_minutes_enfant': 60,
    'seance.duree_minutes_adulte': 90,
    'salle_ouverture_enseignant_minutes': 20,
    'salle.sorties.delai_secondes': 60,
    'salle.phrase_classe.max_par_seance': 30,
    'salle.phrase_classe.max_caracteres': 200,
    'camera_auto_allow_min_age': 11,
    'child_ui_mode_max_age': 8,
    'observation.max_visits_per_session': 2,
    'observation.max_seconds_per_visit': 120,
    'observation.max_total_seconds': 240,
    'presence.seuil_present_pourcentage': 50,
    'assiduite.avertissements_avant_perte': 2,
    'assiduite.fenetre_jours': 90,
    'absence_periode.duree_max_jours': 30,
    'absence_periode.anticipation_max_jours': 180,
    'absence_periode.ouverture_heures': 48,
    'seances_reportees.delai_heures': 48,
    'seances_reportees.preavis_heures': 24,
    'session_paid_minimum_minutes': 45,
    'paie.duree_due_adulte_minutes': 70,
    'paie.cours_entier_minimum_minutes': 30,
    'paie.presence_eleve_minutes': 10,
    'paie.classe_vide_minutes': 15,
    'paie.contestation_jours': 14,
    'contrat.signature_jours': 14,
    'contrat.preavis_fin_jours': 14,
    'contrat.preavis_taux_jours': 30,
    'contrat.preavis_prix_jours': 30,
    'contrat.reponse_jours': 30,
    'paiement.delai_jours': 3,
    'paiement.mois_max': 1,
    'individuel.seances_par_semaine': 3,
    'individuel.duree_minutes': 45,
    'session_duration_minutes': 60,
    'pause.max_mois_fenetre': 2,
    'pause.fenetre_mois': 12,
    'pause.exception_mois_max': 3,
    'courriels.non_essentiels_par_jour': 900,
    'courriels.non_essentiels_par_heure': 80,
    'notifications.seuil_diffusion': 50,
    'courriels.resume_direction.heure': 7,
    'paie.fenetre_versement': <String, dynamic>{'jourDebut': 1, 'jourFin': 10},
    'individuel.prix_mensuel_mineur': 6000,
    'individuel.prix_mensuel_adulte_mineur': 7000,
    'paie.seance_montant_max_mineur': 10000,
    'presence.seuil_retard_secondes': 300,
    'priere.methode_defaut': 'umm_al_qura',
    'priere.ecole_asr_defaut': 'shafi',
    'moteur.classes.seuil_conseille': 0.6,
    'moteur.enseignants.seuil_conseille': 0.5,
    'devise_reference': 'USD',
  };
  return <String, Object?>{
    for (final Reglage r in catalogueReglages)
      r.cle: switch (r.genre) {
        GenreReglage.ouiNon => true,
        _ => (r.min + 5 > r.max ? r.max : r.min + 5) ~/ r.pas * r.pas,
      },
    ...dites,
  };
}

/// Un `app_config` en memoire.
class FausseConfiguration implements ServiceConfiguration {
  /// Cree le double.
  FausseConfiguration([Map<String, Object?>? valeurs])
    : valeurs = valeurs ?? valeursFictives();

  /// Les valeurs.
  final Map<String, Object?> valeurs;

  /// Les ecritures, dans l'ordre.
  final List<(String, Object)> ecritures = <(String, Object)>[];

  /// Ce que la prochaine ecriture leve.
  Exception? refus;

  /// Vrai : la lecture echoue.
  bool enPanne = false;

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async {
    if (enPanne) throw StateError('reseau');
    return <ValeurConfig>[
      for (final String c in cles) ValeurConfig(cle: c, valeur: valeurs[c]),
    ];
  }

  @override
  Future<void> ecrire(String cle, Object valeur) async {
    if (refus case final Exception r) throw r;
    ecritures.add((cle, valeur));
    valeurs[cle] = valeur;
  }
}

/// L'historique en memoire.
class FauxHistorique implements PortHistoriqueReglages {
  /// Cree le double.
  const FauxHistorique([this.tous = const <ChangementReglage>[]]);

  /// Les changements, du plus recent au plus ancien.
  final List<ChangementReglage> tous;

  @override
  Future<List<ChangementReglage>> lire({String? cle, int limite = 30}) async =>
      <ChangementReglage>[
        for (final ChangementReglage c in tous)
          if (cle == null || c.cle == cle) c,
      ].take(limite).toList();
}

/// Les classes en memoire.
class FaussesClassesReglees implements PortClassesReglees {
  /// Cree le double.
  const FaussesClassesReglees([this.classes = const <ClasseReglee>[]]);

  /// Les classes.
  final List<ClasseReglee> classes;

  @override
  Future<List<ClasseReglee>> lire() async => classes;
}

/// Trois classes, dont une a quatre places.
const List<ClasseReglee> classesFictives = <ClasseReglee>[
  ClasseReglee(
    id: 'g-1',
    nom: 'Al-Fajr',
    enfants: true,
    places: 6,
    visitesPropres: false,
  ),
  ClasseReglee(
    id: 'g-2',
    nom: 'An-Nour',
    enfants: true,
    places: 5,
    visitesPropres: true,
  ),
  ClasseReglee(
    id: 'g-3',
    nom: 'Ad-Duha',
    enfants: false,
    places: 6,
    visitesPropres: false,
  ),
];

/// Le dernier changement : 4 places, puis 5.
final List<ChangementReglage> changementsFictifs = <ChangementReglage>[
  ChangementReglage(
    cle: 'groupe.capacite_enfant',
    avant: 4,
    apres: 5,
    quand: DateTime.utc(2026, 12, 28, 9, 30),
    par: 'Personne Fictive',
  ),
  ChangementReglage(
    cle: 'grace_after_end_minutes',
    avant: 15,
    apres: 5,
    quand: DateTime.utc(2026, 12, 20, 18),
  ),
];

/// Les surcharges d'une page des reglages.
List<Override> surchargesReglages({
  FausseConfiguration? configuration,
  List<ChangementReglage> historique = const <ChangementReglage>[],
  List<ClasseReglee> classes = const <ClasseReglee>[],
}) => <Override>[
  serviceConfigurationProvider.overrideWithValue(
    configuration ?? FausseConfiguration(),
  ),
  portHistoriqueReglagesProvider.overrideWithValue(FauxHistorique(historique)),
  portClassesRegleesProvider.overrideWithValue(FaussesClassesReglees(classes)),
  etatEffacementProvider.overrideWith(
    (_) async => (dus: 2, attenteTropLongue: 0),
  ),
  peutReglerPolitiqueKycProvider.overrideWithValue(true),
];

/// Un routeur avec les pages des reglages ; les autres adresses disent ou l'on
/// est.
GoRouter routeurReglages([String depart = Routes.adminConfiguration]) =>
    GoRouter(
      initialLocation: depart,
      errorBuilder: (BuildContext _, GoRouterState etat) =>
          Scaffold(body: Text('ailleurs ${etat.uri}')),
      routes: <RouteBase>[
        GoRoute(
          path: Routes.adminConfiguration,
          builder: (BuildContext _, GoRouterState _) => const ReglagesPage(),
        ),
        GoRoute(
          path: Routes.adminConfigurationRubriqueMotif,
          builder: (BuildContext c, GoRouterState etat) => RubriqueReglagesPage(
            rubrique: RubriqueReglages.values.byName(
              etat.pathParameters['rubrique']!,
            ),
            onRetour: () => c.pop(),
          ),
        ),
        GoRoute(
          path: Routes.adminConfigurationChangements,
          builder: (BuildContext c, GoRouterState _) =>
              ChangementsReglagesPage(onRetour: () => c.pop()),
        ),
      ],
    );

/// L'application reduite aux reglages, sur [routeur].
Widget hoteReglages(
  GoRouter routeur, {
  List<Override> surcharges = const <Override>[],
  ThemeMode theme = ThemeMode.light,
  double echelle = 1,
}) => ProviderScope(
  overrides: surcharges,
  child: TranslationProvider(
    child: RepaintBoundary(
      key: cadreCapture,
      child: Builder(
        builder: (BuildContext context) => MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
          themeMode: theme,
          locale: TranslationProvider.of(context).flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext c, Widget? app) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: TextScaler.linear(echelle)),
            child: app!,
          ),
          routerConfig: routeur,
        ),
      ),
    ),
  ),
);
