// Les interrupteurs d'une classe (directeur, 31/12/2026), dans sa fiche et a
// sa creation. Direction seulement : la famille, l'eleve et l'enseignant ne les
// lisent pas.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/port_reglages_classe.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/service_reseau.dart' show horsLigneProvider;
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/confirm_destructive.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/skeleton.dart';
import '../suivi_foyer/filtres_historique.dart' show dateCourte;

/// La ligne « Alertes d'absence et de retard », la meme dans la fiche et a la
/// creation : sa phrase dit toujours ce qui se passe pour la classe.
LigneRubrique ligneAlertesClasse({
  required bool actives,
  required ValueChanged<bool>? onChange,
}) {
  final l = t.admin.groupes.interrupteurs;
  return LigneRubrique(
    cle: const ValueKey<String>('classe-alertes'),
    libelle: l.alertes,
    legende: actives ? l.alertesAllumees : l.alertesEteintes,
    controle: Switch.adaptive(
      key: const ValueKey<String>('classe-alertes-interrupteur'),
      value: actives,
      onChanged: onChange,
    ),
  );
}

/// Les interrupteurs de la classe [classeId], dans sa fiche.
class InterrupteursClasse extends ConsumerStatefulWidget {
  /// Cree le groupe.
  const InterrupteursClasse({required this.classeId, super.key});

  /// La classe.
  final String classeId;

  @override
  ConsumerState<InterrupteursClasse> createState() =>
      _InterrupteursClasseEtat();
}

class _InterrupteursClasseEtat extends ConsumerState<InterrupteursClasse> {
  bool _envoi = false;
  RetourAvis? _retour;
  int _essai = 0;

  Future<void> _basculer(bool actives) async {
    final l = t.admin.groupes.interrupteurs;
    // Eteindre demande une confirmation : plus personne n'est prevenu. Rallumer
    // rend la regle habituelle, sans question.
    if (!actives) {
      final bool confirme = await ConfirmDestructive.demander(
        context,
        question: l.eteindreQuestion,
        consequence: l.eteindreConsequence,
        libelleConfirmer: l.eteindreAction,
      );
      if (!confirme || !mounted) return;
    }
    if (_envoi) return;
    setState(() => _envoi = true);
    RetourAvis retour;
    try {
      await ref
          .read(portReglagesClasseProvider)
          .reglerAlertes(widget.classeId, actives: actives);
      retour = (
        message: actives ? l.faitAllumees : l.faitEteintes,
        nature: NatureAvis.reussite,
      );
    } on Object {
      retour = (message: l.echec, nature: NatureAvis.echec);
    }
    if (!mounted) return;
    ref.invalidate(reglagesClasseProvider(widget.classeId));
    setState(() {
      _envoi = false;
      _retour = retour;
      _essai++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = t.admin.groupes.interrupteurs;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<ReglagesClasse> lecture = ref.watch(
      reglagesClasseProvider(widget.classeId),
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // Un serveur d'avant ce reglage : rien a regler, rien a dire.
    if (lecture.error is CapaciteIndisponible) return const SizedBox.shrink();
    Widget phrase(String texte) => Text(
      texte,
      style: AppPalette.of(context).inkMuted
          .applyTo(textes.bodyMedium ?? const TextStyle()),
    );
    final ReglagesClasse? lu = lecture.hasError ? null : lecture.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(l.titre, style: textes.titleMedium),
        ),
        Ecart.vMd,
        if (lu != null) ...<Widget>[
          GroupeReglages(
            lignes: <LigneRubrique>[
              ligneAlertesClasse(
                actives: lu.alertes,
                onChange: _envoi || horsLigne ? null : _basculer,
              ),
            ],
          ),
          if (_modification(lu) case final String qui) ...<Widget>[
            Ecart.vSm,
            phrase(qui),
          ],
          LocalFeedback.de(_retour, key: ValueKey<int>(_essai)),
        ] else if (lecture.hasError) ...<Widget>[
          phrase(l.illisible),
          Ecart.vSm,
          LienFleche(
            libelle: t.commun.reessayer,
            alignerEnDebut: true,
            onPress: () =>
                ref.invalidate(reglagesClasseProvider(widget.classeId)),
          ),
        ] else
          const Skeleton.liste(lignes: 1),
        Ecart.vXl,
      ],
    );
  }

  /// Qui a change les alertes, et quand : ecrit sur la classe.
  String? _modification(ReglagesClasse r) {
    final DateTime? quand = r.alertesLe;
    if (quand == null) return null;
    final p = t.admin.groupes.partage;
    final String date = '${dateCourte(chezMoi(quand))} ${heureChezMoi(quand)}';
    final String? qui = r.alertesPar;
    return qui == null
        ? p.modifieLe(date: date)
        : p.modifiePar(date: date, auteur: qui);
  }
}
