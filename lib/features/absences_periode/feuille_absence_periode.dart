/// La feuille d'une absence annoncee.
///
/// « Avancer mon retour » (une nouvelle date de retour, choisie dans le
/// calendrier) et, avant le depart, « Annuler cette absence ». La feuille dit
/// d'abord ce qui ne change pas : les seances deja confiees a un remplacant
/// restent a lui (le circuit de remplacement n'a pas de geste « je reviens »).
/// Elle ne se ferme que sur la reponse du serveur ; un refus est dit, la
/// feuille reste ouverte.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calendrier/libelles_calendrier.dart';
import '../../core/enseignant/port_absences_periode.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_date.dart';
import 'libelles_absence_periode.dart';

/// Ouvre la feuille de [absence] ; la liste se relit apres un geste reussi.
Future<void> ouvrirFeuilleAbsencePeriode(
  BuildContext context,
  WidgetRef ref, {
  required AbsencePeriode absence,
  required DateTime aujourdhui,
}) async {
  final bool fait =
      await AppBottomSheet.ouvrir<bool>(
        context,
        titre: periodeAbsenceEnMots(absence),
        constructeur: (BuildContext _) =>
            _Feuille(absence: absence, aujourdhui: aujourdhui),
      ) ??
      false;
  if (fait) ref.invalidate(mesAbsencesPeriodeProvider);
}

class _Feuille extends ConsumerStatefulWidget {
  const _Feuille({required this.absence, required this.aujourdhui});

  final AbsencePeriode absence;
  final DateTime aujourdhui;

  @override
  ConsumerState<_Feuille> createState() => _FeuilleEtat();
}

class _FeuilleEtat extends ConsumerState<_Feuille> {
  DateTime? _retour;
  bool _envoi = false;
  String? _erreur;

  Future<void> _faire(
    Future<void> Function(PortAbsencesPeriode port) geste,
  ) async {
    final PortAbsencesPeriode? port = ref.read(portAbsencesPeriodeProvider);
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
      await geste(port);
    } on AbsenceRefusee catch (e) {
      erreur = libelleRefusAbsence(e.motif);
    } on Object {
      erreur = libelleRefusAbsence(MotifAbsenceRefusee.inconnu);
    }
    if (!mounted) return;
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final String? refus = erreur;
    if (refus == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _envoi = false;
      _erreur = refus;
    });
  }

  Future<void> _avancer() async {
    final DateTime? retour = _retour;
    if (retour == null) {
      setState(() => _erreur = t.absencePeriode.feuille.choisirRetour);
      return;
    }
    await _faire(
      (PortAbsencesPeriode port) =>
          port.ecourter(id: widget.absence.id, retour: retour),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = t.absencePeriode.feuille;
    final AbsencePeriode p = widget.absence;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final bool avancable = retourAvancable(p, widget.aujourdhui);
    final String? erreur = _erreur;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(f.dejaConfiees, style: textes.bodyMedium),
        if (avancable) ...<Widget>[
          Ecart.vLg,
          ChampDate(
            libelle: f.champRetour,
            valeur: _retour,
            aujourdhui: premierRetourPossible(p, widget.aujourdhui),
            dernier: dernierRetourPossible(p),
            aide: f.aideRetour(jour: jourEnMots(p.retour)),
            onChoix: (DateTime jour) => setState(() {
              _retour = jour;
              _erreur = null;
            }),
          ),
        ],
        if (erreur != null) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              erreur,
              key: const ValueKey<String>('absence-feuille-erreur'),
              style: palette.inkStrong.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        Ecart.vLg,
        Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            if (p.annulable)
              ActionPrincipale(
                key: const ValueKey<String>('absence-annuler'),
                libelle: f.annuler,
                niveau: NiveauAction.secondaire,
                enCours: _envoi && !avancable,
                onPress: _envoi
                    ? null
                    : () => _faire(
                        (PortAbsencesPeriode port) => port.annuler(p.id),
                      ),
              ),
            if (avancable)
              ActionPrincipale(
                key: const ValueKey<String>('absence-avancer'),
                libelle: f.avancer,
                enCours: _envoi,
                onPress: _avancer,
              ),
          ],
        ),
      ],
    );
  }
}
