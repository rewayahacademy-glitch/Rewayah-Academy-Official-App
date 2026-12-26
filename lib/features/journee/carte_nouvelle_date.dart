/// H18 (18/12/2026, « un cours manque n'est jamais perdu ») : la tache
/// « nouvelle date » de l'enseignant, dans sa journee.
///
/// Decision du directeur du 03/11/2026 : une seance ou aucun enseignant n'a
/// rejoint la salle a T+30 est reportee, puis tenue avec l'enseignant de la
/// classe. Le serveur propose une date libre pour lui et ses eleves ; il ne la
/// fixe jamais lui-meme (directeur, 25/12/2026) : a l'echeance (reglage de la
/// direction), l'enseignant et la direction sont relances. La carte dit cette verite en une phrase, et offre deux gestes :
/// « Confirmer cette date » (le serveur fixe la date proposee) et « Choisir
/// une autre date » (la feuille de la direction, au preavis pres). Sans date
/// proposee, un seul geste : « Choisir la nouvelle date ».
///
/// Le bouton qui ecrit a ses formes : au repos, en cours (le serveur n'a pas
/// encore repondu), puis la verite sur la carte (« Nouvelle date fixée par
/// vous ») ; un refus se dit en phrase (K-59) et le bouton reste ; hors ligne,
/// le bouton n'est pas rendu et une phrase dit pourquoi.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/port_seances_reportees.dart';
import '../../core/enseignant/service_enseignant.dart'
    show seancesEnseignantProvider;
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/pile_cartes.dart';
import '../admin_groupes/bas_de_feuille.dart' show MessageAlerte;
import '../admin_planning/feuille_nouvelle_date.dart';

/// Les cartes des seances reportees de l'enseignant, ou `null` quand il n'y
/// a rien a dire (aucun port, premiere lecture, aucune seance reportee). Une
/// lecture en echec le dit, avec « Réessayer » (K-59).
///
/// [groupeId] : sur la page de cette classe, ses reports seulement, et une
/// lecture en echec s'y tait (l'accueil la dit deja).
Widget? blocNouvellesDates(WidgetRef ref, {String? groupeId}) {
  final AsyncValue<List<SeanceReportee>?> lecture = ref.watch(
    mesSeancesReporteesProvider,
  );
  if (lecture.hasError && !lecture.hasValue) {
    if (groupeId != null) return null;
    return EtatSysteme(
      key: const ValueKey<String>('journee-nouvelle-date-erreur'),
      nature: NatureEtat.echecServeur,
      phrase: t.h18.enseignant.erreurLecture,
      onAction: () => ref.invalidate(mesSeancesReporteesProvider),
    );
  }
  final List<SeanceReportee> seances = <SeanceReportee>[
    for (final SeanceReportee s in lecture.value ?? const <SeanceReportee>[])
      if (groupeId == null || s.groupeId == groupeId) s,
  ];
  if (seances.isEmpty) return null;
  if (seances.length == 1) return CarteNouvelleDate(seance: seances.single);
  return _PlusieursReportees(seances: seances);
}

/// Plusieurs seances reportees : la premiere, puis « Voir les N autres ».
class _PlusieursReportees extends StatefulWidget {
  const _PlusieursReportees({required this.seances});

  final List<SeanceReportee> seances;

  @override
  State<_PlusieursReportees> createState() => _PlusieursReporteesEtat();
}

class _PlusieursReporteesEtat extends State<_PlusieursReportees> {
  bool _toutes = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      PileCartes(
        children: <Widget>[
          for (final SeanceReportee s
              in _toutes ? widget.seances : widget.seances.take(1))
            CarteNouvelleDate(seance: s),
        ],
      ),
      Ecart.vSm,
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: ActionPrincipale(
          key: const ValueKey<String>('journee-nouvelle-date-suite'),
          libelle: _toutes
              ? t.commun.texteLong.reduire
              : t.h18.enseignant.suite(n: widget.seances.length - 1),
          niveau: NiveauAction.tertiaire,
          pleineLargeur: false,
          onPress: () => setState(() => _toutes = !_toutes),
        ),
      ),
    ],
  );
}

/// La carte d'une seance reportee de l'enseignant.
class CarteNouvelleDate extends ConsumerStatefulWidget {
  /// Cree la carte.
  CarteNouvelleDate({required this.seance})
    : super(key: ValueKey<String>('journee-nouvelle-date-${seance.id}'));

  /// La seance reportee, lue par `mes_seances_reportees`.
  final SeanceReportee seance;

  @override
  ConsumerState<CarteNouvelleDate> createState() => _CarteNouvelleDateEtat();
}

class _CarteNouvelleDateEtat extends ConsumerState<CarteNouvelleDate> {
  bool _envoi = false;
  String? _message;
  DateTime? _fixee;

  Future<void> _confirmer(DateTime proposee) async {
    final PortSeancesReportees? port = ref.read(portSeancesReporteesProvider);
    if (port == null) {
      setState(() => _message = t.snt.planning.erreur);
      return;
    }
    setState(() {
      _envoi = true;
      _message = null;
    });
    String? message;
    try {
      await port.fixer(reportId: widget.seance.id, debut: proposee);
    } on NouvelleDateRefusee catch (refus) {
      message = phraseRefusNouvelleDate(refus, enseignant: true);
    } on Object {
      message = t.snt.planning.erreur;
    }
    if (!mounted) return;
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final String? phrase = message;
    setState(() {
      _envoi = false;
      _message = phrase;
      if (phrase == null) _fixee = proposee;
    });
    // La journee relit ses seances : la nouvelle y entre. La carte garde la
    // verite du geste jusqu'a la prochaine lecture de la page.
    if (phrase == null) ref.invalidate(seancesEnseignantProvider);
  }

  void _choisir() {
    // Le conteneur, pas la `ref` de la carte : la feuille fixe la date, la
    // liste est relue, la carte disparait ; la journee doit quand meme relire
    // ses seances.
    final ProviderContainer conteneur = ProviderScope.containerOf(
      context,
      listen: false,
    );
    ouvrirNouvelleDate(
      context,
      widget.seance,
      enseignant: true,
      apresFixee: (DateTime _) =>
          conteneur.invalidate(seancesEnseignantProvider),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final h = t.h18.enseignant;
    final SeanceReportee s = widget.seance;
    final DateTime? proposee = s.proposee;
    final DateTime? echeance = s.echeance;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final TextStyle corps = textes.bodyMedium ?? const TextStyle();

    final List<Widget> lignes = <Widget>[
      TexteSansCoupure(
        t.snt.planning.feuilleSeance(
          classe: s.classe,
          quand: quandSeanceReportee(s.debut),
        ),
        style: textes.titleSmall,
      ),
    ];
    void phrase(String texte, {Key? key}) => lignes.addAll(<Widget>[
      Ecart.vSm,
      TexteSansCoupure(texte, key: key, style: corps),
    ]);

    Widget? actions;
    if (_fixee case final DateTime fixee) {
      lignes.addAll(<Widget>[
        Ecart.vSm,
        Semantics(
          liveRegion: true,
          child: TexteSansCoupure(
            h.fixee(quand: quandSeanceReportee(fixee)),
            key: const ValueKey<String>('journee-nouvelle-date-fixee'),
            style: textes.titleSmall,
          ),
        ),
      ]);
    } else {
      if (s.relanceLe != null) phrase(h.relance);
      if (proposee != null) {
        phrase(
          h.proposee(quand: quandSeanceReportee(proposee)),
          key: const ValueKey<String>('journee-nouvelle-date-proposee'),
        );
        if (echeance != null && s.relanceLe == null) {
          phrase(h.echeance(quand: quandSeanceReportee(echeance)));
        }
      } else {
        phrase(h.sansProposition);
      }
      if (_message case final String message) {
        lignes.addAll(<Widget>[
          Ecart.vMd,
          MessageAlerte(
            message,
            key: const ValueKey<String>('journee-nouvelle-date-message'),
          ),
        ]);
      }
      if (horsLigne) {
        lignes.addAll(<Widget>[
          Ecart.vMd,
          TexteSansCoupure(
            h.horsLigne,
            key: const ValueKey<String>('journee-nouvelle-date-hors-ligne'),
            style: AppPalette.of(context).inkWarning.applyTo(corps),
          ),
        ]);
      } else if (proposee != null) {
        // Un seul bouton (en bas de la carte) : confirmer ; choisir une autre
        // date est un lien (K-56).
        lignes.addAll(<Widget>[
          Ecart.vMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: const ValueKey<String>('journee-nouvelle-date-autre'),
              libelle: h.autre,
              alignerEnDebut: true,
              onPress: _choisir,
            ),
          ),
        ]);
        actions = ActionPrincipale(
          key: const ValueKey<String>('journee-nouvelle-date-confirmer'),
          libelle: h.confirmer,
          niveau: NiveauAction.secondaire,
          enCours: _envoi,
          onPress: () => unawaited(_confirmer(proposee)),
        );
      } else {
        actions = ActionPrincipale(
          key: const ValueKey<String>('journee-nouvelle-date-choisir'),
          libelle: h.choisir,
          niveau: NiveauAction.secondaire,
          onPress: _choisir,
        );
      }
    }

    return AppCard(
      entete: Semantics(
        header: true,
        child: TexteSansCoupure(
          h.titre,
          style: textes.titleLarge ?? const TextStyle(),
        ),
      ),
      actions: actions,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: lignes,
      ),
    );
  }
}
