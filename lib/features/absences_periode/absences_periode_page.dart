/// ABSENCE-PERIODE (11/12/2026) : « Mes absences », l'enseignant annonce une
/// absence avec une date de depart et une date de retour (guide de
/// l'enseignant, partie 6, ligne A3 ; le guide prime, directeur, 11/12/2026).
///
/// Ouverte depuis le Compte (une ligne de « Mon espace »). La page dit la
/// regle du guide, puis le formulaire (deux dates choisies dans le calendrier,
/// jamais tapees), puis les absences en cours et a venir. Toucher une absence
/// ouvre « Avancer mon retour » et, avant le depart, « Annuler cette
/// absence ».
///
/// **Rien n'est calcule ici** : le jour d'aujourd'hui, le preavis, la duree et
/// l'anticipation permises viennent du serveur (`mes_absences_periode`) ; les
/// calendriers ne font que les montrer, le serveur refuse le reste et la page
/// le dit en mots simples.
///
/// Cinq etats : chargement (squelette), contenu, vide (aucune absence
/// annoncee : le formulaire reste), erreur (`EtatSysteme`, « Reessayer »),
/// hors ligne (le bandeau de `PageShell`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/calendrier/libelles_calendrier.dart';
import '../../core/enseignant/port_absences_periode.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_date.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import 'feuille_absence_periode.dart';
import 'libelles_absence_periode.dart';

/// La page « Mes absences ».
class AbsencesPeriodePage extends ConsumerWidget {
  /// Cree la page.
  const AbsencesPeriodePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = t.absencePeriode.enseignant;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<MesAbsencesPeriode?> lecture = ref.watch(
      mesAbsencesPeriodeProvider,
    );

    final Widget corps;
    if (lecture.hasError && !lecture.hasValue) {
      corps = EtatSysteme(
        key: const ValueKey<String>('absences-erreur'),
        nature: NatureEtat.echecServeur,
        phrase: a.erreurLecture,
        onAction: () => ref.invalidate(mesAbsencesPeriodeProvider),
      );
    } else if (!lecture.hasValue) {
      corps = const Skeleton.liste(lignes: 3);
    } else if (lecture.requireValue case final MesAbsencesPeriode mes) {
      corps = _Contenu(mes: mes);
    } else {
      corps = EtatSysteme(
        key: const ValueKey<String>('absences-indisponible'),
        nature: NatureEtat.echecServeur,
        phrase: a.erreurLecture,
        onAction: () => ref.invalidate(mesAbsencesPeriodeProvider),
      );
    }

    return PageShell(
      titre: a.titre,
      // Ouverte depuis le Compte : le retour ramene au Compte.
      onRetour: () {
        final GoRouter? routeur = GoRouter.maybeOf(context);
        if (routeur == null) return;
        if (routeur.canPop()) {
          routeur.pop();
        } else {
          routeur.go(Routes.enseignantProfil);
        }
      },
      // Un texte suivi ne s'etire pas sur tout un ecran d'ordinateur (B4).
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(a.intro, style: textes.bodyMedium),
              Ecart.vSm,
              Text(
                a.perte,
                key: const ValueKey<String>('absences-perte'),
                style: palette.inkMuted.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
              Ecart.vXl,
              corps,
            ],
          ),
        ),
      ),
    );
  }
}

class _Contenu extends ConsumerWidget {
  const _Contenu({required this.mes});

  final MesAbsencesPeriode mes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = t.absencePeriode.enseignant;
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: a.sectionAnnoncer),
        Ecart.vMd,
        _Formulaire(mes: mes),
        Ecart.vXl,
        SectionHeader(titre: a.sectionListe, compteur: mes.absences.length),
        Ecart.vMd,
        if (mes.absences.isEmpty)
          Text(
            a.vide,
            key: const ValueKey<String>('absences-vide'),
            style: textes.bodyMedium,
          )
        else
          CarteLignes(
            lignes: <Widget>[
              for (final AbsencePeriode p in mes.absences)
                if (absenceModifiable(p, mes.aujourdhui))
                  SettingRow(
                    key: ValueKey<String>('absence-${p.id}'),
                    title: periodeAbsenceEnMots(p),
                    value: libelleEtatAbsencePeriode(p.etat),
                    description: descriptionAbsencePeriode(p),
                    lien: true,
                    onPress: () => ouvrirFeuilleAbsencePeriode(
                      context,
                      ref,
                      absence: p,
                      aujourdhui: mes.aujourdhui,
                    ),
                  )
                else
                  // Aucun geste possible : une ligne lue, sans lien.
                  SettingRow(
                    key: ValueKey<String>('absence-${p.id}'),
                    title: periodeAbsenceEnMots(p),
                    value: libelleEtatAbsencePeriode(p.etat),
                    description: descriptionAbsencePeriode(p),
                  ),
            ],
          ),
      ],
    );
  }
}

/// Le formulaire : deux dates, puis « Annoncer mon absence ».
class _Formulaire extends ConsumerStatefulWidget {
  const _Formulaire({required this.mes});

  final MesAbsencesPeriode mes;

  @override
  ConsumerState<_Formulaire> createState() => _FormulaireEtat();
}

class _FormulaireEtat extends ConsumerState<_Formulaire> {
  DateTime? _depart;
  DateTime? _retour;
  bool _envoi = false;
  String? _erreur;
  bool _annoncee = false;

  /// La cle d'idempotence d'un envoi : la meme tant que les dates ne changent
  /// pas (un second toucher ne pose rien de plus), neuve apres une annonce.
  String _cle = const Uuid().v4();

  void _choisirDepart(DateTime jour) => setState(() {
    _depart = jour;
    final DateTime? retour = _retour;
    if (retour != null && !retour.isAfter(jour)) _retour = null;
    _erreur = null;
    _annoncee = false;
    _cle = const Uuid().v4();
  });

  void _choisirRetour(DateTime jour) => setState(() {
    _retour = jour;
    _erreur = null;
    _annoncee = false;
    _cle = const Uuid().v4();
  });

  Future<void> _annoncer() async {
    final a = t.absencePeriode.enseignant;
    final PortAbsencesPeriode? port = ref.read(portAbsencesPeriodeProvider);
    final DateTime? depart = _depart;
    final DateTime? retour = _retour;
    if (depart == null || retour == null) {
      setState(() => _erreur = a.choisirDates);
      return;
    }
    if (port == null) {
      setState(
        () => _erreur = libelleRefusAbsence(MotifAbsenceRefusee.inconnu),
      );
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    String? erreur;
    try {
      await port.declarer(depart: depart, retour: retour, cle: _cle);
    } on AbsenceRefusee catch (e) {
      erreur = libelleRefusAbsence(e.motif, mes: widget.mes);
    } on Object {
      erreur = libelleRefusAbsence(MotifAbsenceRefusee.inconnu);
    }
    if (!mounted) return;
    setState(() {
      _envoi = false;
      _erreur = erreur;
      if (erreur == null) {
        _annoncee = true;
        _depart = null;
        _retour = null;
        _cle = const Uuid().v4();
      }
    });
    if (erreur == null) ref.invalidate(mesAbsencesPeriodeProvider);
  }

  @override
  Widget build(BuildContext context) {
    final a = t.absencePeriode.enseignant;
    final MesAbsencesPeriode mes = widget.mes;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final DateTime premierRetour = (_depart ?? mes.premierDepart).add(
      const Duration(days: 1),
    );
    final DateTime dernierRetour = (_depart ?? mes.premierDepart).add(
      Duration(days: mes.dureeMaxJours),
    );
    final String? erreur = _erreur;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KeyedSubtree(
          key: const ValueKey<String>('absence-depart'),
          child: ChampDate(
            libelle: a.champDepart,
            valeur: _depart,
            // Le premier jour permis (le calendrier s'y ouvre) : le preavis
            // du serveur.
            aujourdhui: mes.premierDepart,
            dernier: mes.dernierDepart,
            aide: a.aideDepart(jour: jourEnMots(mes.premierDepart)),
            onChoix: _choisirDepart,
          ),
        ),
        Ecart.vLg,
        KeyedSubtree(
          key: const ValueKey<String>('absence-retour'),
          child: ChampDate(
            libelle: a.champRetour,
            valeur: _retour,
            aujourdhui: premierRetour,
            dernier: dernierRetour,
            aide: LibellesGroupe.insecable(
              a.aideRetour(jours: '${mes.dureeMaxJours}'),
            ),
            onChoix: _choisirRetour,
          ),
        ),
        Ecart.vLg,
        Text(
          LibellesGroupe.insecable(a.circuit(heures: '${mes.ouvertureHeures}')),
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        if (erreur != null) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              erreur,
              key: const ValueKey<String>('absence-erreur'),
              style: palette.inkStrong.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        if (_annoncee) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              a.annoncee,
              key: const ValueKey<String>('absence-annoncee'),
              style: textes.bodyMedium,
            ),
          ),
        ],
        Ecart.vLg,
        // Un bouton plein ne s'etire pas sur tout un ecran d'ordinateur (B5).
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ActionPrincipale(
            key: const ValueKey<String>('absence-annoncer'),
            libelle: a.annoncer,
            pleineLargeur: false,
            enCours: _envoi,
            onPress: _annoncer,
          ),
        ),
      ],
    );
  }
}
