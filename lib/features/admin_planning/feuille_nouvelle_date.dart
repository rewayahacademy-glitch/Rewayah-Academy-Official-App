/// SNT (03/11/2026) : la feuille « Fixer la nouvelle date » de la direction,
/// ouverte depuis une ligne de la section « Séances reportées » du planning.
///
/// Decision du directeur du 03/11 : une seance ou aucun enseignant n'a
/// rejoint la salle a T+30 est reportee, puis tenue avec l'enseignant de la
/// classe. La direction choisit le jour (calendrier, jamais une date a taper)
/// et l'heure (menu) ; le serveur cree la seance avec le meme enseignant et la
/// meme duree, refuse un chevauchement de l'enseignant (refus nomme de C1) et
/// previent la classe.
///
/// Champs (K-57) : la classe, l'enseignant et la duree sont deduits (la
/// seance reportee) ; le jour et l'heure sont choisis ; rien n'est saisi.
/// Etats : saisie, envoi (`BasDeFeuille`), hors ligne (`BasDeFeuille`), refus
/// en phrase (K-59), confirmation.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/port_planning_direction.dart';
import '../../core/admin/port_seances_reportees.dart';
import '../../core/gestion_eleves/page_curseur.dart' show pagesGardeesProvider;
import '../../core/i18n/strings.g.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_date.dart';
import '../../core/widgets/menu_filtre.dart';
import '../admin_groupes/bas_de_feuille.dart';
import '../admin_groupes/refus_creation_classe_libelles.dart' show quandConflit;
import '../admin_regroupements/regroupements_libelles.dart'
    show libelleHeureMinute;
import 'planning_libelles.dart';

/// Ouvre la feuille pour [seance]. H18 : [enseignant] vrai quand c'est
/// l'enseignant de la classe qui choisit (sa journee) : la feuille lui parle,
/// lui rappelle le preavis et relit ses propres seances apres le geste.
void ouvrirNouvelleDate(
  BuildContext context,
  SeanceReportee seance, {
  bool enseignant = false,
  ValueChanged<DateTime>? apresFixee,
}) {
  unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.snt.planning.feuilleTitre,
      constructeur: (BuildContext _) => FeuilleNouvelleDate(
        seance: seance,
        enseignant: enseignant,
        apresFixee: apresFixee,
      ),
    ),
  );
}

/// La phrase d'un refus du serveur (K-59 : ce qui bloque, quoi faire). H18 :
/// [enseignant] vrai pour la phrase de l'enseignant (il n'a pas a « se
/// connecter avec un compte de la direction »).
String phraseRefusNouvelleDate(
  NouvelleDateRefusee refus, {
  bool enseignant = false,
}) {
  final p = t.snt.planning;
  final h = t.h18.enseignant;
  return switch (refus.motif) {
    MotifNouvelleDateRefusee.chevauchement => switch (refus.conflit) {
      null => p.refusChevauchement,
      final c when c.classe != null => p.refusChevauchementNomme(
        classe: c.classe!,
        quand: quandConflit(c),
      ),
      final c => p.refusChevauchementDate(quand: quandConflit(c)),
    },
    MotifNouvelleDateRefusee.datePassee => p.refusDatePassee,
    MotifNouvelleDateRefusee.dejaFixee => p.refusDejaFixee,
    MotifNouvelleDateRefusee.classeClose => p.refusClasseClose,
    MotifNouvelleDateRefusee.jourFerme => t.calendrier.refusNouvelleDateFermee,
    MotifNouvelleDateRefusee.nonAutorisee =>
      enseignant ? h.refusNonAutorise : p.refusNonAutorisee,
    MotifNouvelleDateRefusee.tropProche => switch (refus.heures) {
      final int heures => h.refusTropProche(heures: heures),
      null => h.refusTropProcheSansHeures,
    },
    MotifNouvelleDateRefusee.inconnu => p.erreur,
  };
}

/// « lundi 12 octobre 2026 à 18 h » : un instant, a l'heure de l'appareil.
String quandSeanceReportee(DateTime instant) {
  // HEURES-PROFIL H2 : jour et heure a l'heure du profil ([libelleHeure]
  // convertit lui-meme : jamais deux fois).
  return t.snt.planning.quand(
    jour: libelleJour(chezMoi(instant)),
    heure: libelleHeure(instant),
  );
}

/// Le contenu de la feuille.
class FeuilleNouvelleDate extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleNouvelleDate({
    required this.seance,
    super.key,
    this.enseignant = false,
    this.apresFixee,
  });

  /// La seance reportee.
  final SeanceReportee seance;

  /// Vrai quand l'enseignant de la classe choisit lui-meme.
  final bool enseignant;

  /// Appele avec la date que le serveur vient de fixer : la journee de
  /// l'enseignant relit ses seances, la ligne de la direction dit sa date.
  final ValueChanged<DateTime>? apresFixee;

  @override
  ConsumerState<FeuilleNouvelleDate> createState() =>
      _FeuilleNouvelleDateEtat();
}

class _FeuilleNouvelleDateEtat extends ConsumerState<FeuilleNouvelleDate> {
  /// Les heures proposees, par demi-heure, en minutes depuis minuit.
  static const int _pas = 30;

  DateTime? _jour;
  int? _minutes;
  bool _envoi = false;
  String? _message;
  DateTime? _fixee;

  @override
  void initState() {
    super.initState();
    // H18 (K-57, deduit > choisi) : la date que le serveur propose est deja
    // choisie ; la personne la change si elle veut. L'heure n'est reprise que
    // si elle tombe sur une demi-heure du menu (fuseau a 45 minutes : non).
    if (widget.seance.proposee case final DateTime proposee) {
      final DateTime locale = chezMoi(proposee);
      final int minutes = locale.hour * 60 + locale.minute;
      _jour = DateTime(locale.year, locale.month, locale.day);
      if (minutes % _pas == 0) _minutes = minutes;
    }
  }

  Future<void> _fixer() async {
    final p = t.snt.planning;
    final DateTime? jour = _jour;
    final int? minutes = _minutes;
    final PortSeancesReportees? port = ref.read(portSeancesReporteesProvider);
    if (jour == null || minutes == null) {
      setState(() => _message = p.choixManquant);
      return;
    }
    if (port == null) {
      setState(() => _message = p.erreur);
      return;
    }
    // HEURES-PROFIL H3 (12/11/2026) : le jour et l'heure choisis sont ceux
    // du fuseau du PROFIL ; l'instant envoye au serveur en est l'inverse
    // exact ([instantChezMoi]), jamais l'heure de l'appareil.
    final DateTime debut = instantChezMoi(
      jour.year,
      jour.month,
      jour.day,
      minutes ~/ 60,
      minutes % 60,
    );
    final ProviderContainer conteneur = ProviderScope.containerOf(
      context,
      listen: false,
    );
    setState(() {
      _envoi = true;
      _message = null;
    });
    String? message;
    try {
      await port.fixer(reportId: widget.seance.id, debut: debut);
    } on NouvelleDateRefusee catch (refus) {
      message = phraseRefusNouvelleDate(refus, enseignant: widget.enseignant);
    } on Object {
      message = p.erreur;
    }
    // La section et le planning relisent ce que le serveur a retenu, meme quand
    // la feuille s'est fermee pendant l'attente ou que la reponse s'est perdue.
    // H18 : la journee de l'enseignant relit ses seances reportees.
    conteneur
      ..invalidate(pagesGardeesProvider(seancesReporteesProvider))
      ..invalidate(seancesReporteesProvider)
      ..invalidate(mesSeancesReporteesProvider)
      ..invalidate(planningSemaineProvider);
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final String? phrase = message;
    if (phrase == null) widget.apresFixee?.call(debut);
    if (!mounted) return;
    setState(() {
      _envoi = false;
      _message = phrase;
      if (phrase == null) _fixee = debut;
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final p = t.snt.planning;
    final SeanceReportee s = widget.seance;
    if (_fixee case final DateTime fixee) {
      return Semantics(
        liveRegion: true,
        child: TexteSansCoupure(
          widget.enseignant
              ? t.h18.enseignant.fixee(quand: quandSeanceReportee(fixee))
              : p.fixee(quand: quandSeanceReportee(fixee)),
          key: const ValueKey<String>('nouvelle-date-fixee'),
          style: textes.titleMedium,
        ),
      );
    }
    ref.watch(monHorlogeProvider);
    // Le jour d'aujourd'hui au fuseau du profil.
    final DateTime aujourdhui = chezMoi(
      ref.watch(horlogeFormulairesProvider)(),
    );
    return Column(
      key: const ValueKey<String>('feuille-nouvelle-date'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TexteSansCoupure(
          p.feuilleSeance(
            classe: s.classe,
            quand: quandSeanceReportee(s.debut),
          ),
          style: textes.titleSmall,
        ),
        Ecart.vXs,
        TexteSansCoupure(
          widget.enseignant
              ? t.h18.enseignant.feuilleContexte(
                  minutes: '${s.duree.inMinutes}',
                )
              : s.enseignant.isEmpty
              ? p.feuilleContexteSansNom(minutes: '${s.duree.inMinutes}')
              : p.feuilleContexte(
                  enseignant: s.enseignant,
                  minutes: '${s.duree.inMinutes}',
                ),
          style: textes.bodyMedium,
        ),
        // L'enseignant lit le preavis avant de choisir (K-58 : la limite se dit
        // avant le choix, pas apres un refus).
        if (widget.enseignant && s.preavisHeures != null) ...<Widget>[
          Ecart.vXs,
          TexteSansCoupure(
            t.h18.enseignant.preavis(heures: s.preavisHeures!),
            key: const ValueKey<String>('nouvelle-date-preavis'),
            style: textes.bodyMedium,
          ),
        ],
        Ecart.vLg,
        ChampDate(
          key: const ValueKey<String>('nouvelle-date-jour'),
          libelle: p.jour,
          valeur: _jour,
          aujourdhui: aujourdhui,
          onChoix: (DateTime j) => setState(() {
            _jour = j;
            _message = null;
          }),
        ),
        Ecart.vLg,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: MenuFiltre<int>(
            key: const ValueKey<String>('nouvelle-date-heure'),
            libelle: p.heure,
            valeur: _minutes,
            entrees: <EntreeFiltre<int>>[
              for (int m = 0; m < 24 * 60; m += _pas)
                EntreeFiltre<int>(
                  valeur: m,
                  libelle: libelleHeureMinute(m ~/ 60, m % 60),
                ),
            ],
            onChoix: (int? m) => setState(() {
              _minutes = m;
              _message = null;
            }),
          ),
        ),
        if (_message case final String message) ...<Widget>[
          Ecart.vMd,
          MessageAlerte(
            message,
            key: const ValueKey<String>('nouvelle-date-message'),
          ),
        ],
        Ecart.vXxl,
        BasDeFeuille(
          key: const ValueKey<String>('nouvelle-date-confirmer'),
          libelle: p.confirmer,
          enCours: _envoi,
          horsLigne: p.horsLigne,
          onPress: () => unawaited(_fixer()),
        ),
      ],
    );
  }
}
