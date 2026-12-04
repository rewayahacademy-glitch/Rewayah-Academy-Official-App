/// CY-E1 : « Proposer un autre creneau » (une feuille par fichier : K-56,
/// un seul bouton plein par fichier).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/gestion_eleves/port_demandes_creneaux.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_heure.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/selecteur_motif.dart';
import '../parcours_offres/libelles_vitrine.dart'
    show libelleHeureVitrine, libelleJourVitrine;
import 'feuilles_demande.dart';

// ---------------------------------------------------------------------------
// Proposer un autre creneau : les jours un par un, l'heure en un champ
// ---------------------------------------------------------------------------

/// Ouvre la feuille ; rend la phrase du retour, nulle si la personne renonce.
Future<String?> ouvrirContreProposer(
  BuildContext context, {
  required LigneDemandeCreneau ligne,
}) => AppBottomSheet.ouvrir<String>(
  context,
  titre: t.cy.proposer.titre,
  constructeur: (BuildContext ctx) => FeuilleContreProposer(
    ligne: ligne,
    onFini: (String r) => Navigator.of(ctx).pop(r),
  ),
);

/// La feuille « Proposer un autre creneau » (VT-STOCK-E : jamais de longues
/// listes ; les jours en touchers, un par un ; l'heure dans un seul champ).
class FeuilleContreProposer extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleContreProposer({
    required this.ligne,
    required this.onFini,
    super.key,
  });

  /// La demande.
  final LigneDemandeCreneau ligne;

  /// Le geste est fait : la phrase du retour.
  final ValueChanged<String> onFini;

  @override
  ConsumerState<FeuilleContreProposer> createState() => _EtatContreProposer();
}

class _EtatContreProposer extends ConsumerState<FeuilleContreProposer> {
  final String _cle = const Uuid().v4();
  final TextEditingController _motif = TextEditingController();
  final List<int> _jours = <int>[];

  /// L'heure et ses minutes, en minutes depuis minuit (19:30 rend 1170), au
  /// quart d'heure (CY-S2 ; `ChampHeure.minutes`, HORAIRES-MINUTES #820 : un
  /// seul champ, plus de choix de la minute a part).
  int? _minutes;
  bool _enCours = false;
  bool _tente = false;
  String? _echecTexte;

  /// Autant de jours que la demande (trois le plus souvent) : le serveur le
  /// verifie (`creneaux_invalides`).
  int get _total {
    final int n = widget.ligne.creneauFamille
        .map((JourHeure c) => c.jour)
        .toSet()
        .length;
    return n == 0 ? 3 : n;
  }

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  bool get _motifValide {
    final int n = _motif.text.trim().length;
    return n >= 3 && n <= 500;
  }

  Future<void> _envoyer() async {
    if (_jours.length != _total || _minutes == null || !_motifValide) {
      setState(() => _tente = true);
      return;
    }
    setState(() {
      _enCours = true;
      _echecTexte = null;
    });
    try {
      await ref
          .read(portDemandesCreneauxProvider)
          .contreProposer(
            widget.ligne.id,
            jours: List<int>.of(_jours)..sort(),
            heure: _minutes! ~/ 60,
            minute: _minutes! % 60,
            fuseau: widget.ligne.fuseauFamille,
            motif: _motif.text.trim(),
            cle: _cle,
          );
      widget.onFini(t.cy.proposer.fait);
    } on Object catch (e) {
      if (mounted) setState(() => _echecTexte = messageEchec(e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.cy.proposer;
    final String id = widget.ligne.id;
    final TextTheme textes = Theme.of(context).textTheme;
    final int rang = _jours.length;
    return Column(
      key: ValueKey<String>('cy-feuille-proposer-$id'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        contexteFeuille(
          context,
          k.contexte(
            fuseau: villeDuFuseauLibelle(widget.ligne.fuseauFamille ?? ''),
          ),
        ),
        Ecart.vLg,
        if (_jours.isNotEmpty) ...<Widget>[
          LigneCleValeur(
            key: ValueKey<String>('cy-proposer-jours-$id'),
            cle: k.joursChoisis,
            valeur: _jours.map(libelleJourVitrine).join(t.vitrine.virgule),
          ),
          Ecart.vSm,
          LienFleche(
            key: ValueKey<String>('cy-proposer-retirer-$id'),
            libelle: k.retirerJour,
            onPress: _enCours ? null : () => setState(_jours.removeLast),
          ),
          Ecart.vLg,
        ],
        if (rang < _total) ...<Widget>[
          Semantics(
            header: true,
            child: TexteSansCoupure(
              k.jourRang(rang: '${rang + 1}', total: '$_total'),
              style: textes.titleSmall,
            ),
          ),
          Ecart.vSm,
          ChoiceCardGroup(
            key: ValueKey<String>('cy-proposer-jours-$rang'),
            compacte: true,
            autoriserSaisieLibre: false,
            options: <OptionChoix>[
              for (int j = 1; j <= 7; j++)
                OptionChoix(
                  valeur: '$j',
                  libelle: libelleJourVitrine(j),
                  disponible: !_jours.contains(j),
                  raisonIndisponible: t.vitrine.jourDejaChoisi,
                  cle: ValueKey<String>('cy-proposer-jour-$j'),
                ),
            ],
            onChange: (ReponseChoix r) {
              final int? j = int.tryParse(r.valeurs.firstOrNull ?? '');
              if (j != null && !_jours.contains(j) && _jours.length < _total) {
                setState(() => _jours.add(j));
              }
            },
          ),
          Ecart.vLg,
        ],
        ChampHeure.minutes(
          key: ValueKey<String>('cy-proposer-heure-$id'),
          libelle: k.heure,
          minutes: _minutes,
          indice: t.horairesMinutes.indice,
          erreurIllisible: t.horairesMinutes.invalide,
          libelleMinutes: (int m) => libelleHeureVitrine(m ~/ 60, m % 60),
          onChangeMinutes: (int? m) => setState(() => _minutes = m),
        ),
        // Une heure a la minute (19:30) ne se regroupe pas encore :
        // `groupe_creneaux` n'a pas de minutes. La phrase le dit, seulement
        // quand c'est le cas.
        if (_minutes case final int m when m % 60 != 0) ...<Widget>[
          Ecart.vSm,
          contexteFeuille(context, k.minuteContexte),
        ],
        Ecart.vLg,
        SelecteurMotif(
          motifs: k.motifs,
          controleur: _motif,
          libelleChamp: k.motif,
          lectureSeule: _enCours,
          erreur: _tente && !_motifValide ? t.cy.motifRequis : null,
          onChange: (String _) => setState(() {}),
        ),
        Ecart.vMd,
        contexteFeuille(context, k.delai),
        if (_tente && (_jours.length != _total || _minutes == null))
          echecFeuille(
            context,
            LibellesGroupe.insecable(k.incomplet(total: '$_total')),
            'cy-proposer-incomplet-$id',
          ),
        Ecart.vXxl,
        ActionPrincipale(
          key: ValueKey<String>('cy-envoyer-proposer-$id'),
          libelle: k.envoyer,
          enCours: _enCours,
          onPress: _enCours ? null : () => unawaited(_envoyer()),
        ),
        if (_echecTexte case final String e)
          echecFeuille(context, e, 'cy-echec-$id'),
      ],
    );
  }
}
