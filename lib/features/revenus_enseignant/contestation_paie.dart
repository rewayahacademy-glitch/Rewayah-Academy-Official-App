// H13 « Paie juste, sans litige », PR 2 (directeur, 18/12/2026 : « Il faut
// eviter que le prof se plaigne qu'il a enseigne, mais qu'il n'a pas ete
// paye. Ou bien, il faut eviter aussi qu'il soit paye alors qu'il n'a pas bien
// enseigne ») : sous chaque seance de « Mes revenus », ce que l'enseignant lit
// de l'examen de sa paie, et son geste « Je conteste la paie de cette
// seance ».
//
// La chaine du geste (H13-PAIE-JUSTE.md, section 12) : le lien porte son
// verbe et dit jusqu'a quand (le serveur le calcule : fin du mois de paie de
// la seance plus `paie.contestation_jours` jours, decision du 03/12/2026
// point 7) ; il ouvre une feuille, une phrase obligatoire (10 a 1000
// caracteres), un seul bouton plein qui attend le serveur ; la contestation
// s'ecrit sur la seance (« Vous avez conteste ... le ... »), la direction est
// prevenue (cloche et push, jamais de courriel) et la seance entre dans sa
// file « Seances a decider » avec les heures d'entree et de sortie mesurees.
// Sa decision s'ecrit ensuite ici, avec sa phrase. Une seance signalee par
// une famille, un eleve ou la direction dit qui l'a signalee (jamais la note
// de la direction) ; sa paie seule attend, le reste du mois est verse.
//
// Rien n'est calcule ici : le droit de contester, la date limite, le montant
// fixe et les phrases viennent du serveur (`mes_revenus_enseignant`).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_examens_paie.dart';
import '../../core/capacites/port_revenus_enseignant.dart';
import '../../core/finance/format_montant.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/texte_tout_lire.dart';
import 'revenus_enseignant_page.dart'
    show revenusEnseignantProvider, revenusMoisEnCoursProvider;

/// Le jour d'un instant, place dans une phrase (« le lundi 14 decembre
/// 2026 »), a l'heure du profil.
String jourExamenPaie(DateTime instant) {
  final DateTime d = chezMoi(instant);
  return dateDansLaPhrase('${dateDeLAppareil(d)} ${d.year}');
}

/// Un jour civil rendu par le serveur (« 2027-01-30 »), place dans une
/// phrase ; il n'a pas d'heure, il ne change pas de fuseau.
String jourCivilExamenPaie(DateTime jour) => dateDansLaPhrase(
  '${dateDeLAppareil(DateTime(jour.year, jour.month, jour.day))} ${jour.year}',
);

/// Ce que l'enseignant lit de l'examen de la paie d'une seance, et le lien
/// « Je conteste la paie de cette seance » tant que le serveur le permet.
/// Rien quand il n'y a rien a dire.
class ExamenSeanceRevenus extends StatelessWidget {
  /// Cree le bloc.
  const ExamenSeanceRevenus({required this.seance, super.key});

  /// La seance.
  final RevenusSeance seance;

  /// La cle du lien qui ouvre la contestation d'une seance.
  static Key cleContester(String id) =>
      ValueKey<String>('revenus-contester-$id');

  /// La cle de ce qui est ecrit de la contestation d'une seance.
  static Key cleContestation(String id) =>
      ValueKey<String>('revenus-contestation-$id');

  /// La cle de ce qui est ecrit du signalement d'une seance.
  static Key cleSignalement(String id) =>
      ValueKey<String>('revenus-signalement-$id');

  @override
  Widget build(BuildContext context) {
    final ExamenSeanceEnseignant? examen = seance.examen;
    if (examen == null) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final r = t.paieExamen.enseignant;
    final List<Widget> lignes = <Widget>[];

    if (examen.signalement case final SuiviExamenPaie s) {
      final String date = jourExamenPaie(s.ouvertLe);
      final DecisionExamenPaie? d = s.decision;
      lignes.add(
        Column(
          key: cleSignalement(seance.seanceId),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(switch (s.origine) {
              OrigineExamenPaie.famille => r.signaleFamille(date: date),
              OrigineExamenPaie.eleve => r.signaleEleve(date: date),
              _ => r.signaleDirection(date: date),
            }, style: corps),
            if (d != null) ...<Widget>[
              Ecart.vXs,
              TexteToutLire(
                d.montant != null && d.statut == StatutExamenPaie.montantFixe
                    ? r.signaleFixe(
                        date: jourExamenPaie(d.le),
                        montant: formaterMontant(d.montant!),
                        phrase: d.phrase,
                      )
                    : r.signaleMaintenu(
                        date: jourExamenPaie(d.le),
                        phrase: d.phrase,
                      ),
                style: corps,
              ),
            ],
          ],
        ),
      );
    }

    if (examen.contestation case final SuiviExamenPaie c) {
      final DecisionExamenPaie? d = c.decision;
      final String? phrase = c.phrase;
      lignes.add(
        Column(
          key: cleContestation(seance.seanceId),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // Decidee, la phrase ne dit plus que la direction relit.
            Text(
              d == null
                  ? r.contestee(date: jourExamenPaie(c.ouvertLe))
                  : r.contesteeLe(date: jourExamenPaie(c.ouvertLe)),
              style: corps,
            ),
            if (phrase != null && phrase.isNotEmpty) ...<Widget>[
              Ecart.vXs,
              TexteToutLire(r.votrePhrase(phrase: phrase), style: attenue),
            ],
            if (d != null) ...<Widget>[
              Ecart.vXs,
              TexteToutLire(
                d.montant != null && d.statut == StatutExamenPaie.montantFixe
                    ? r.fixe(
                        date: jourExamenPaie(d.le),
                        montant: formaterMontant(d.montant!),
                        phrase: d.phrase,
                      )
                    : r.maintenu(date: jourExamenPaie(d.le), phrase: d.phrase),
                style: corps,
              ),
            ],
          ],
        ),
      );
    }

    if (examen.peutContester) {
      final DateTime? limite = examen.contesterJusquAu;
      lignes.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: cleContester(seance.seanceId),
                libelle: r.contester,
                alignerEnDebut: true,
                legende: true,
                onPress: () => ouvrirContestationPaie(context, seance),
              ),
            ),
            if (limite != null)
              Text(
                r.jusquAu(date: jourCivilExamenPaie(limite)),
                style: attenue,
              ),
          ],
        ),
      );
    }

    if (lignes.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.sm,
        children: lignes,
      ),
    );
  }
}

/// Ouvre la feuille « Contester la paie de cette seance ».
Future<void> ouvrirContestationPaie(
  BuildContext context,
  RevenusSeance seance,
) async {
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  await AppBottomSheet.ouvrir<void>(
    context,
    titre: t.paieExamen.enseignant.feuilleTitre,
    constructeur: (BuildContext _) => UncontrolledProviderScope(
      container: portee,
      child: FeuilleContestationPaie(seanceId: seance.seanceId),
    ),
  );
}

/// La feuille : une phrase, puis « Envoyer ma contestation ».
class FeuilleContestationPaie extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleContestationPaie({required this.seanceId, super.key});

  /// La seance contestee.
  final String seanceId;

  /// La cle du champ de la phrase.
  static const Key clePhrase = ValueKey<String>('contestation-paie-phrase');

  /// La cle de la phrase d'erreur sous le champ.
  static const Key cleErreurPhrase = ValueKey<String>(
    'contestation-paie-phrase-erreur',
  );

  /// La cle de la phrase d'echec de l'envoi.
  static const Key cleErreur = ValueKey<String>('contestation-paie-erreur');

  /// La cle du bouton qui envoie.
  static const Key cleEnvoyer = ValueKey<String>('contestation-paie-envoyer');

  @override
  ConsumerState<FeuilleContestationPaie> createState() =>
      _FeuilleContestationPaieEtat();
}

class _FeuilleContestationPaieEtat
    extends ConsumerState<FeuilleContestationPaie> {
  final TextEditingController _phrase = TextEditingController();
  String? _erreurPhrase;
  String? _erreurEnvoi;
  bool _envoi = false;
  Object? _reussite;

  @override
  void dispose() {
    _phrase.dispose();
    super.dispose();
  }

  void _relire() {
    ref
      ..invalidate(revenusEnseignantProvider)
      ..invalidate(revenusMoisEnCoursProvider);
  }

  Future<void> _envoyer() async {
    if (_envoi || _reussite != null) return;
    final r = t.paieExamen.enseignant;
    final String phrase = _phrase.text.trim();
    // Les bornes du serveur : rien ne part en dessous.
    if (phrase.length < 10 || phrase.length > 1000) {
      setState(() => _erreurPhrase = r.erreurPhrase);
      return;
    }
    setState(() {
      _envoi = true;
      _erreurPhrase = null;
      _erreurEnvoi = null;
    });
    try {
      await ref
          .read(portExamensPaieProvider)
          .contester(seanceId: widget.seanceId, phrase: phrase);
      if (!mounted) return;
      // La reussite se voit apres la confirmation du serveur ; la seance
      // porte ensuite la contestation, ecrite par le serveur.
      setState(() {
        _envoi = false;
        _reussite = Object();
      });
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
            _erreurPhrase = r.erreurPhrase;
          case RefusExamenPaie.dejaContestee:
            _erreurEnvoi = r.erreurDejaContestee;
          case RefusExamenPaie.coursEnFile:
            _erreurEnvoi = r.erreurEnFile;
          case RefusExamenPaie.contestationClose:
            _erreurEnvoi = r.erreurClose;
          case RefusExamenPaie.coursIntrouvable:
            _erreurEnvoi = r.erreurIntrouvable;
          case _:
            _erreurEnvoi = r.erreurEnvoi;
        }
      });
      // L'etat de la seance a change cote serveur : la page le relit.
      if (e.raison != RefusExamenPaie.phrase) _relire();
    } on Object {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _erreurEnvoi = r.erreurEnvoi;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.paieExamen.enseignant;
    final TextStyle alerte = palette.inkAlert.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(r.feuilleIntro, style: textes.bodyMedium),
        Ecart.vLg,
        ChampEtiquete(
          key: FeuilleContestationPaie.clePhrase,
          libelle: r.champ,
          controller: _phrase,
          maxLines: 4,
          obligatoire: true,
          aide: r.champAide,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: <TextInputFormatter>[
            LengthLimitingTextInputFormatter(1000),
          ],
          onChanged: (_) {
            if (_erreurPhrase != null || _erreurEnvoi != null) {
              setState(() {
                _erreurPhrase = null;
                _erreurEnvoi = null;
              });
            }
          },
        ),
        // La zone de plusieurs lignes ne porte pas d'erreur : la phrase se
        // pose dessous, a l'encre d'alerte.
        if (_erreurPhrase case final String e) ...<Widget>[
          Ecart.vXs,
          Semantics(
            liveRegion: true,
            child: Text(
              e,
              key: FeuilleContestationPaie.cleErreurPhrase,
              style: alerte,
            ),
          ),
        ],
        if (_erreurEnvoi case final String e) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              e,
              key: FeuilleContestationPaie.cleErreur,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        Ecart.vXl,
        ActionPrincipale(
          key: FeuilleContestationPaie.cleEnvoyer,
          libelle: r.envoyer,
          libelleAttente: r.attente,
          enCours: _envoi,
          reussite: _reussite,
          onPress: _envoyer,
        ),
      ],
    );
  }
}
