// H13 « Paie juste, sans litige », PR 2 (directeur, 18/12/2026 : « il faut
// eviter aussi qu'il soit paye alors qu'il n'a pas bien enseigne ») : sur le
// releve d'un enseignant, une seance signalee par une famille, un eleve ou la
// direction voit sa paie retenue, elle seule ; le reste du mois est verse.
//
// La chaine du geste (H13-PAIE-JUSTE.md, section 12) : « Retenir la paie de
// cette seance » n'est montre que si le serveur le permet (la direction, une
// seule fois par seance et par enseignant, tant que le mois de paie n'est pas
// verse) ; la feuille demande qui signale (famille, eleve, direction) et une
// note pour la direction (10 a 1000 caracteres, jamais lue par l'enseignant) ;
// un seul bouton plein, double verification, attente du serveur ; puis la
// seance du releve dit « Paie retenue ... », la paie de cette seance sort du
// total du mois et du fichier Wise, la seance entre dans « Seances a
// decider » ou la direction tranche ; l'enseignant est prevenu (cloche et
// push, jamais de courriel) et lit qui a signale la seance.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/capacites/port_examens_paie.dart';
import '../../../core/capacites/port_reglages_paie.dart'
    show seancesPaieADeciderProvider;
import '../../../core/comptable/modeles_comptable.dart';
import '../../../core/i18n/dates_appareil.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/theme/app_mouvement.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/choice_card_group.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../mfa_controleur/double_verification.dart';
import 'paiements_donnees.dart'
    show obligationPayableProvider, obligationsPayablesProvider;

/// Ce que la direction lit d'une seance du releve : son signalement, la
/// contestation de l'enseignant, et « Retenir la paie de cette seance » tant
/// que le serveur le permet. Rien quand il n'y a rien a dire.
class ExamenLigneReleveVue extends StatelessWidget {
  /// Cree le bloc.
  const ExamenLigneReleveVue({
    required this.ligne,
    required this.enseignantId,
    super.key,
  });

  /// La ligne du releve (une seance).
  final LigneCalcul ligne;

  /// L'enseignant du releve.
  final String enseignantId;

  /// La cle du lien « Retenir la paie de cette seance ».
  static Key cleRetenir(String id) => ValueKey<String>('releve-retenir-$id');

  /// La cle de ce qui est ecrit de l'examen d'une seance.
  static Key cleEtat(String id) => ValueKey<String>('releve-examen-$id');

  @override
  Widget build(BuildContext context) {
    final ExamenLigneReleve? examen = ligne.examen;
    if (examen == null) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final r = t.paieExamen.releve;
    final List<String> phrases = <String>[
      if (examen.signalement case final SuiviExamenPaie s) ...<String>[
        switch (s.origine) {
          OrigineExamenPaie.famille => r.retenueFamille(
            par: s.ouvertPar ?? t.admin.finance.seancesPaie.laDirection,
            date: dateHeureDuGeste(s.ouvertLe),
          ),
          OrigineExamenPaie.eleve => r.retenueEleve(
            par: s.ouvertPar ?? t.admin.finance.seancesPaie.laDirection,
            date: dateHeureDuGeste(s.ouvertLe),
          ),
          _ => r.retenueDirection(
            par: s.ouvertPar ?? t.admin.finance.seancesPaie.laDirection,
            date: dateHeureDuGeste(s.ouvertLe),
          ),
        },
        if (s.decision case final DecisionExamenPaie d)
          r.retenueDecidee(date: dateHeureDuGeste(d.le)),
      ],
      if (examen.contestation case final SuiviExamenPaie c) ...<String>[
        r.contestee(date: dateHeureDuGeste(c.ouvertLe)),
        if (c.decision case final DecisionExamenPaie d)
          r.contesteeDecidee(date: dateHeureDuGeste(d.le)),
      ],
    ];
    if (phrases.isEmpty && !examen.peutRetenir) return const SizedBox.shrink();
    return Column(
      key: cleEtat(ligne.id),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final String p in phrases) ...<Widget>[
          Ecart.vXs,
          Text(p, style: attenue),
        ],
        if (examen.peutRetenir) ...<Widget>[
          Ecart.vXs,
          LienFleche(
            key: cleRetenir(ligne.id),
            libelle: r.retenir,
            legende: true,
            onPress: () =>
                ouvrirRetenueSeancePaie(context, ligne, enseignantId),
          ),
        ],
      ],
    );
  }
}

/// Ouvre la feuille « Retenir la paie de cette seance ».
Future<void> ouvrirRetenueSeancePaie(
  BuildContext context,
  LigneCalcul ligne,
  String enseignantId,
) async {
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  await AppBottomSheet.ouvrir<void>(
    context,
    titre: t.paieExamen.releve.retenir,
    panneauLateral: true,
    constructeur: (BuildContext _) => UncontrolledProviderScope(
      container: portee,
      child: FeuilleRetenueSeancePaie(ligne: ligne, enseignantId: enseignantId),
    ),
  );
}

/// La feuille : qui signale, une note, puis le geste.
class FeuilleRetenueSeancePaie extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleRetenueSeancePaie({
    required this.ligne,
    required this.enseignantId,
    super.key,
  });

  /// La seance du releve.
  final LigneCalcul ligne;

  /// L'enseignant dont la paie est retenue.
  final String enseignantId;

  /// La cle du choix de l'origine.
  static const Key cleOrigine = ValueKey<String>('retenue-paie-origine');

  /// La cle de la phrase d'erreur sous le choix de l'origine.
  static const Key cleErreurOrigine = ValueKey<String>(
    'retenue-paie-origine-erreur',
  );

  /// La cle du champ de la note.
  static const Key cleNote = ValueKey<String>('retenue-paie-note');

  /// La cle de la phrase d'erreur sous la note.
  static const Key cleErreurNote = ValueKey<String>('retenue-paie-note-erreur');

  /// La cle de la phrase d'echec.
  static const Key cleErreur = ValueKey<String>('retenue-paie-erreur');

  /// La cle du bouton qui retient.
  static const Key cleConfirmer = ValueKey<String>('retenue-paie-confirmer');

  @override
  ConsumerState<FeuilleRetenueSeancePaie> createState() =>
      _FeuilleRetenueSeancePaieEtat();
}

class _FeuilleRetenueSeancePaieEtat
    extends ConsumerState<FeuilleRetenueSeancePaie> {
  final TextEditingController _note = TextEditingController();

  /// Qui signale : jamais choisi a la place de la direction (l'enseignant
  /// lit qui a signale sa seance ; une origine fausse serait un litige).
  OrigineExamenPaie? _origine;
  String? _erreurOrigine;
  String? _erreurNote;
  String? _erreurEnvoi;
  bool _envoi = false;
  Object? _reussite;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _relire() {
    ref
      ..invalidate(obligationPayableProvider)
      ..invalidate(obligationsPayablesProvider)
      ..invalidate(seancesPaieADeciderProvider);
  }

  Future<void> _retenir() async {
    if (_envoi || _reussite != null) return;
    final r = t.paieExamen.releve;
    final String note = _note.text.trim();
    final OrigineExamenPaie? origine = _origine;
    final bool noteLisible = note.length >= 10 && note.length <= 1000;
    if (origine == null || !noteLisible) {
      setState(() {
        _erreurOrigine = origine == null ? r.erreurOrigine : null;
        _erreurNote = noteLisible ? null : r.erreurNote;
      });
      return;
    }
    final PortExamensPaie port = ref.read(portExamensPaieProvider);
    setState(() {
      _envoi = true;
      _erreurNote = null;
      _erreurEnvoi = null;
    });
    try {
      await avecDoubleVerification<void>(
        context,
        ref,
        () => port.retenirCours(
          seanceId: widget.ligne.id,
          enseignantId: widget.enseignantId,
          origine: origine,
          note: note,
        ),
      );
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _reussite = Object();
      });
      // Le releve, le total du mois et la file suivent.
      _relire();
      await Future<void>.delayed(AppMouvement.reussiteMaintien);
      // Envoye : rien a perdre, la feuille se ferme sans demander.
      if (mounted) Navigator.of(context).pop();
    } on ExamenPaieRefuse catch (e) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        switch (e.raison) {
          case RefusExamenPaie.phrase:
            _erreurNote = r.erreurNote;
          case RefusExamenPaie.moisDejaVerse:
            _erreurEnvoi = r.erreurMoisVerse;
          case RefusExamenPaie.dejaSignale:
            _erreurEnvoi = r.erreurDejaSignale;
          case RefusExamenPaie.coursIntrouvable:
            _erreurEnvoi = r.erreurIntrouvable;
          case _:
            _erreurEnvoi = r.erreurEnvoi;
        }
      });
      if (e.raison != RefusExamenPaie.phrase) _relire();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _erreurEnvoi = estRefusDeDroit(e)
            ? t.admin.finance.seancesPaie.erreurDroit
            : r.erreurEnvoi;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.paieExamen.releve;
    final DateTime? date = widget.ligne.date;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          widget.ligne.libelle,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        if (date != null) ...<Widget>[
          Ecart.vXs,
          Text(
            dateHeureDuGeste(date),
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
        ],
        Ecart.vMd,
        Text(r.feuilleIntro, style: textes.bodyMedium),
        Ecart.vLg,
        Text(
          r.origine,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vSm,
        ChoiceCardGroup(
          key: FeuilleRetenueSeancePaie.cleOrigine,
          autoriserSaisieLibre: false,
          compacte: true,
          options: <OptionChoix>[
            OptionChoix(
              valeur: OrigineExamenPaie.famille.name,
              libelle: r.origineFamille,
              description: r.origineFamilleDetail,
            ),
            OptionChoix(
              valeur: OrigineExamenPaie.eleve.name,
              libelle: r.origineEleve,
              description: r.origineEleveDetail,
            ),
            OptionChoix(
              valeur: OrigineExamenPaie.direction.name,
              libelle: r.origineDirection,
              description: r.origineDirectionDetail,
            ),
          ],
          onChange: (ReponseChoix reponse) {
            final String? v = reponse.valeurs.firstOrNull;
            if (v == null) return;
            setState(() {
              _origine = OrigineExamenPaie.values.byName(v);
              _erreurOrigine = null;
            });
          },
        ),
        if (_erreurOrigine case final String e) ...<Widget>[
          Ecart.vXs,
          Semantics(
            liveRegion: true,
            child: Text(
              e,
              key: FeuilleRetenueSeancePaie.cleErreurOrigine,
              style: palette.inkAlert.applyTo(
                textes.bodySmall ?? const TextStyle(),
              ),
            ),
          ),
        ],
        Ecart.vLg,
        ChampEtiquete(
          key: FeuilleRetenueSeancePaie.cleNote,
          libelle: r.note,
          controller: _note,
          maxLines: 3,
          obligatoire: true,
          aide: r.noteAide,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: <TextInputFormatter>[
            LengthLimitingTextInputFormatter(1000),
          ],
          onChanged: (_) {
            if (_erreurNote != null || _erreurEnvoi != null) {
              setState(() {
                _erreurNote = null;
                _erreurEnvoi = null;
              });
            }
          },
        ),
        // La zone de plusieurs lignes ne porte pas d'erreur : la phrase se
        // pose dessous, a l'encre d'alerte.
        if (_erreurNote case final String e) ...<Widget>[
          Ecart.vXs,
          Semantics(
            liveRegion: true,
            child: Text(
              e,
              key: FeuilleRetenueSeancePaie.cleErreurNote,
              style: palette.inkAlert.applyTo(
                textes.bodySmall ?? const TextStyle(),
              ),
            ),
          ),
        ],
        if (_erreurEnvoi case final String e) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              e,
              key: FeuilleRetenueSeancePaie.cleErreur,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        Ecart.vXl,
        ActionPrincipale(
          key: FeuilleRetenueSeancePaie.cleConfirmer,
          libelle: r.retenir,
          libelleAttente: r.attente,
          enCours: _envoi,
          reussite: _reussite,
          onPress: _retenir,
        ),
      ],
    );
  }
}
