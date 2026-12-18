// H13 « Paie juste, sans litige », PR 2 (directeur, 18/12/2026 : « Il faut
// eviter que le prof se plaigne qu'il a enseigne, mais qu'il n'a pas ete
// paye. Ou bien, il faut eviter aussi qu'il soit paye alors qu'il n'a pas bien
// enseigne ») : dans la file « Seances a decider », la contestation d'un
// enseignant et le signalement d'une seance, et la decision de la direction.
//
// Ce qu'on lit sur la seance (H13-PAIE-JUSTE.md, section 12) : qui a ouvert
// l'examen et quand ; la phrase de l'enseignant, ou la note de la direction
// (que l'enseignant ne lit pas) ; sa paie aujourd'hui ; sa presence mesuree
// par la salle et chacune de ses entrees et sorties, a l'heure du profil.
// La decision : garder le montant, ou en fixer un autre (de 0 au plafond
// d'une seance, reglage de la direction rendu par le serveur) ; une phrase
// toujours, que l'enseignant lit ; un seul bouton plein qui porte le verbe et
// le montant, qui attend le serveur avec son animation (c'est de l'argent),
// passe par la double verification ; puis la decision s'ecrit sur la seance
// (qui, quoi, quand), l'enseignant est prevenu (cloche et push), la paie du
// mois et le releve suivent. Une decision ne se reprend pas.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_examens_paie.dart';
import '../../core/capacites/port_reglages_paie.dart'
    show SeancePaie, seancesPaieADeciderProvider;
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/texte_tout_lire.dart';
import '../comptable/paiements/paiements_donnees.dart'
    show obligationPayableProvider, obligationsPayablesProvider;
import '../mfa_controleur/double_verification.dart';
import 'paiements/paiements_page.dart' show mineurDepuisSaisie;
import 'seances_paie_a_decider.dart' show quandSeancePaie, titreSeancePaie;

/// Le montant tape pour une decision : `null` pour un champ vide (garder le
/// montant), 0 pour « 0 », sinon le montant lu ; [lisible] dit si la saisie
/// est un montant.
({int? mineur, bool lisible}) montantDecisionExamen(
  String saisie,
  String devise,
) {
  final String s = saisie.trim();
  if (s.isEmpty) return (mineur: null, lisible: true);
  if (RegExp(r'^0+([.,]0+)?$').hasMatch(s.replaceAll(' ', ''))) {
    return (mineur: 0, lisible: true);
  }
  final int? mineur = mineurDepuisSaisie(s, devise);
  return (mineur: mineur, lisible: mineur != null);
}

/// Le nom de l'enseignant d'un examen, avec un mot quand le serveur n'en a
/// pas.
String _nom(ExamenPaie e) =>
    e.enseignant ?? t.admin.finance.seancesPaie.enseignantInconnu;

/// Ce qui a ouvert l'examen, en une phrase.
String ouvertureExamenPaie(ExamenPaie e) {
  final r = t.paieExamen.direction;
  final String date = quandSeancePaie(e.ouvertLe);
  final String par = e.ouvertPar ?? t.admin.finance.seancesPaie.laDirection;
  return switch ((e.nature, e.origine)) {
    (NatureExamenPaie.contestation, _) => r.contestation(
      enseignant: _nom(e),
      date: date,
    ),
    (NatureExamenPaie.signalement, OrigineExamenPaie.famille) =>
      r.signaleFamille(par: par, date: date, enseignant: _nom(e)),
    (NatureExamenPaie.signalement, OrigineExamenPaie.eleve) => r.signaleEleve(
      par: par,
      date: date,
      enseignant: _nom(e),
    ),
    (NatureExamenPaie.signalement, _) => r.signaleDirection(
      par: par,
      date: date,
      enseignant: _nom(e),
    ),
  };
}

/// La decision ecrite sur l'examen (qui, quoi, quand), ou `null` tant qu'il
/// est ouvert.
String? veriteExamenPaie(ExamenPaie e) {
  final DecisionExamenPaie? d = e.decision;
  if (d == null) return null;
  final r = t.paieExamen.direction;
  final String par = d.par ?? t.admin.finance.seancesPaie.laDirection;
  final String date = quandSeancePaie(d.le);
  final Montant? montant = d.montant;
  if (d.statut == StatutExamenPaie.montantFixe && montant != null) {
    return r.fixe(
      montant: formaterMontant(montant),
      par: par,
      date: date,
      phrase: d.phrase,
    );
  }
  return e.nature == NatureExamenPaie.signalement
      ? r.leve(par: par, date: date, phrase: d.phrase)
      : r.maintenu(par: par, date: date, phrase: d.phrase);
}

/// Les examens d'une seance de la file : ce qui les a ouverts, les mesures,
/// la decision ; « Examiner » pour un examen ouvert quand la personne peut
/// decider.
class ExamensSeancePaie extends StatelessWidget {
  /// Cree le bloc.
  const ExamensSeancePaie({
    required this.examens,
    required this.peutDecider,
    required this.onExaminer,
    this.avecLien = true,
    super.key,
  });

  /// Les examens de la seance, rendus par le serveur.
  final List<ExamenPaie> examens;

  /// Vrai si la personne peut decider (rendu par le serveur).
  final bool peutDecider;

  /// Ouvre la decision d'un examen.
  final void Function(ExamenPaie examen) onExaminer;

  /// Faux dans la vue de decision elle-meme.
  final bool avecLien;

  /// La cle d'un examen.
  static Key cleExamen(String id) => ValueKey<String>('seance-paie-examen-$id');

  /// La cle de la decision ecrite sur un examen.
  static Key cleVerite(String id) =>
      ValueKey<String>('seance-paie-examen-verite-$id');

  /// La cle du lien qui ouvre la decision d'un examen.
  static Key cleExaminer(String id) =>
      ValueKey<String>('seance-paie-examiner-$id');

  @override
  Widget build(BuildContext context) {
    if (examens.isEmpty) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final r = t.paieExamen.direction;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.md,
      children: <Widget>[
        for (final ExamenPaie e in examens)
          Column(
            key: cleExamen(e.id),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.xs,
            children: <Widget>[
              Text(ouvertureExamenPaie(e), style: corps),
              TexteToutLire(
                e.nature == NatureExamenPaie.contestation
                    ? r.phraseEnseignant(phrase: e.phrase)
                    : r.noteDirection(phrase: e.phrase),
                style: attenue,
              ),
              if (e.statut == StatutExamenPaie.ouvert) ...<Widget>[
                Text(switch (e.montantActuel) {
                  final Montant m => r.montantActuel(
                    enseignant: _nom(e),
                    montant: formaterMontant(m),
                  ),
                  null => r.sansMontant,
                }, style: attenue),
                Text(
                  (e.minutesMesurees ?? 0) > 0
                      ? r.minutes(
                          enseignant: _nom(e),
                          minutes: e.minutesMesurees!,
                        )
                      : r.sansMinutes(enseignant: _nom(e)),
                  style: attenue,
                ),
                if (e.presences.isNotEmpty)
                  Text(
                    r.passages(
                      liste: <String>[
                        for (final PassageSalle p in e.presences)
                          p.entree
                              ? r.entree(heure: heureChezMoi(p.le))
                              : r.sortie(heure: heureChezMoi(p.le)),
                      ].join(' · '),
                    ),
                    key: ValueKey<String>('seance-paie-passages-${e.id}'),
                    style: attenue,
                  ),
              ],
              if (veriteExamenPaie(e) case final String v)
                TexteToutLire(v, key: cleVerite(e.id), style: corps),
              if (avecLien &&
                  peutDecider &&
                  e.statut == StatutExamenPaie.ouvert)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: LienFleche(
                    key: cleExaminer(e.id),
                    libelle: e.nature == NatureExamenPaie.contestation
                        ? r.examinerContestation
                        : r.examinerSignalement,
                    alignerEnDebut: true,
                    onPress: () => onExaminer(e),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// La decision d'un examen : garder le montant, ou en fixer un autre, et une
/// phrase.
class VueDecisionExamenPaie extends ConsumerStatefulWidget {
  /// Cree la vue.
  const VueDecisionExamenPaie({
    required this.seance,
    required this.examen,
    required this.onRevenir,
    required this.onEcrite,
    super.key,
  });

  /// La seance.
  final SeancePaie seance;

  /// L'examen ouvert.
  final ExamenPaie examen;

  /// Revient a la liste.
  final VoidCallback onRevenir;

  /// La seance telle que le serveur l'a rendue apres la decision ; la vue
  /// revient ensuite a la liste ([onRevenir]) apres la coche de reussite.
  final void Function(SeancePaie ecrite) onEcrite;

  /// La cle du champ du montant.
  static const Key cleMontant = ValueKey<String>('examen-paie-montant');

  /// La cle du champ de la phrase.
  static const Key clePhrase = ValueKey<String>('examen-paie-phrase');

  /// La cle de la phrase d'erreur sous le champ de la phrase.
  static const Key cleErreurPhrase = ValueKey<String>(
    'examen-paie-phrase-erreur',
  );

  /// La cle de la phrase d'echec de l'envoi.
  static const Key cleErreur = ValueKey<String>('examen-paie-erreur');

  /// La cle du bouton qui confirme.
  static const Key cleConfirmer = ValueKey<String>('examen-paie-confirmer');

  /// La cle du lien qui revient a la liste.
  static const Key cleRetour = ValueKey<String>('examen-paie-retour');

  @override
  ConsumerState<VueDecisionExamenPaie> createState() =>
      _VueDecisionExamenPaieEtat();
}

class _VueDecisionExamenPaieEtat extends ConsumerState<VueDecisionExamenPaie> {
  final TextEditingController _montant = TextEditingController();
  final TextEditingController _phrase = TextEditingController();
  String? _erreurMontant;
  String? _erreurPhrase;
  String? _erreurEnvoi;
  bool _envoi = false;
  Object? _reussite;

  @override
  void dispose() {
    _montant.dispose();
    _phrase.dispose();
    super.dispose();
  }

  String get _devise => widget.examen.devise ?? widget.seance.devise;

  Future<void> _confirmer() async {
    if (_envoi || _reussite != null) return;
    final r = t.paieExamen.direction;
    final s = t.admin.finance.seancesPaie;
    final ({int? mineur, bool lisible}) saisie = montantDecisionExamen(
      _montant.text,
      _devise,
    );
    final Montant? max = widget.seance.montantMax;
    final bool auDessus =
        saisie.mineur != null && max != null && saisie.mineur! > max.mineur;
    final String phrase = _phrase.text.trim();
    final bool phraseLisible = phrase.length >= 5 && phrase.length <= 1000;
    setState(() {
      _erreurMontant = !saisie.lisible
          ? r.erreurMontant
          : auDessus
          ? s.erreurPlafond(max: formaterMontant(max))
          : null;
      _erreurPhrase = phraseLisible ? null : r.erreurPhrase;
      _erreurEnvoi = null;
    });
    if (!saisie.lisible || auDessus || !phraseLisible) return;
    final PortExamensPaie port = ref.read(portExamensPaieProvider);
    setState(() => _envoi = true);
    try {
      final SeancePaie ecrite = await avecDoubleVerification<SeancePaie>(
        context,
        ref,
        () => port.decider(
          examenId: widget.examen.id,
          montantMineur: saisie.mineur,
          phrase: phrase,
        ),
      );
      if (!mounted) return;
      // La reussite se voit apres la confirmation du serveur (FLUIDITE §2).
      setState(() {
        _envoi = false;
        _reussite = Object();
      });
      widget.onEcrite(ecrite);
      // La file, la paie de chaque enseignant et son releve suivent.
      ref
        ..invalidate(seancesPaieADeciderProvider)
        ..invalidate(obligationsPayablesProvider)
        ..invalidate(obligationPayableProvider);
      await Future<void>.delayed(AppMouvement.reussiteMaintien);
      if (mounted) widget.onRevenir();
    } on ExamenPaieRefuse catch (e) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        switch (e.raison) {
          case RefusExamenPaie.phrase:
            _erreurPhrase = r.erreurPhrase;
          case RefusExamenPaie.montant:
            _erreurMontant = r.erreurMontant;
          case RefusExamenPaie.plafond:
            _erreurMontant = max == null
                ? s.erreurPlafondSansMontant
                : s.erreurPlafond(max: formaterMontant(max));
          case RefusExamenPaie.plafondAbsent:
            _erreurEnvoi = s.erreurPlafondAbsent;
          case RefusExamenPaie.dejaDecide:
            _erreurEnvoi = r.erreurDejaDecide;
          case RefusExamenPaie.calculImpossible:
            _erreurEnvoi = r.erreurCalcul;
          // H16-CAISSE : l'argent manque ; rien n'est ecrit, l'examen reste
          // ouvert, ce qui manque est dit quand le serveur le rend.
          case RefusExamenPaie.fondsInsuffisants:
            final Montant? manque = e.manque;
            _erreurEnvoi = manque == null
                ? r.erreurFondsSansMontant
                : r.erreurFonds(manque: formaterMontant(manque));
          case _:
            _erreurEnvoi = s.erreurEnvoi;
        }
      });
      if (e.raison == RefusExamenPaie.dejaDecide) {
        ref.invalidate(seancesPaieADeciderProvider);
      }
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _erreurEnvoi = estRefusDeDroit(e) ? s.erreurDroit : s.erreurEnvoi;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.paieExamen.direction;
    final s = t.admin.finance.seancesPaie;
    final ExamenPaie e = widget.examen;
    final Montant? max = widget.seance.montantMax;
    final ({int? mineur, bool lisible}) saisie = montantDecisionExamen(
      _montant.text,
      _devise,
    );
    final int? mineur = saisie.lisible ? saisie.mineur : null;
    final String libelle = mineur != null
        ? r.fixer(montant: formaterMontant(Montant(mineur, _devise)))
        : e.nature == NatureExamenPaie.contestation
        ? r.maintenir
        : r.lever;
    final TextStyle alerte = palette.inkAlert.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: LienFleche(
            key: VueDecisionExamenPaie.cleRetour,
            libelle: s.retour,
            icone: AppIcons.retour,
            fleche: false,
            alignerEnDebut: true,
            onPress: widget.onRevenir,
          ),
        ),
        Ecart.vMd,
        Text(
          titreSeancePaie(widget.seance),
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        Text(
          quandSeancePaie(widget.seance.debut),
          style: palette.inkMuted.applyTo(
            textes.bodySmall ?? const TextStyle(),
          ),
        ),
        Ecart.vMd,
        ExamensSeancePaie(
          examens: <ExamenPaie>[e],
          peutDecider: false,
          avecLien: false,
          onExaminer: (_) {},
        ),
        Ecart.vLg,
        Text(r.decisionIntro, style: textes.bodyMedium),
        Ecart.vLg,
        ChampEtiquete(
          key: VueDecisionExamenPaie.cleMontant,
          libelle: r.montant(devise: _devise),
          controller: _montant,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          aide: max == null
              ? r.montantAide
              : r.montantAidePlafond(max: formaterMontant(max)),
          erreur: _erreurMontant,
          onChanged: (_) => setState(() => _erreurMontant = null),
        ),
        Ecart.vLg,
        ChampEtiquete(
          key: VueDecisionExamenPaie.clePhrase,
          libelle: r.phrase,
          controller: _phrase,
          maxLines: 3,
          obligatoire: true,
          aide: r.phraseAide,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: <TextInputFormatter>[
            LengthLimitingTextInputFormatter(1000),
          ],
          onChanged: (_) {
            if (_erreurPhrase != null) setState(() => _erreurPhrase = null);
          },
        ),
        // La zone de plusieurs lignes ne porte pas d'erreur : la phrase se
        // pose dessous, a l'encre d'alerte.
        if (_erreurPhrase case final String m) ...<Widget>[
          Ecart.vXs,
          Semantics(
            liveRegion: true,
            child: Text(
              m,
              key: VueDecisionExamenPaie.cleErreurPhrase,
              style: alerte,
            ),
          ),
        ],
        if (_erreurEnvoi case final String m) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              m,
              key: VueDecisionExamenPaie.cleErreur,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        Ecart.vXl,
        ActionPrincipale(
          key: VueDecisionExamenPaie.cleConfirmer,
          libelle: libelle,
          libelleAttente: s.attente,
          enCours: _envoi,
          reussite: _reussite,
          onPress: _confirmer,
        ),
      ],
    );
  }
}
