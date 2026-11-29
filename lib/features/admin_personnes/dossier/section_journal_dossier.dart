// V1-E-ELEVES-FAMILLES-B : le journal unique des gestes du dossier de l'eleve
// (CONTRAT-V1 §1.7, §3.2 `journal_gestes`). Les 20 dernieres lignes viennent
// avec `dossier_eleve` ; « Voir plus » lit la suite par curseur. Le journal ne
// contient jamais de note medicale : il garde le nom du geste, la personne, la
// date et l'issue, jamais le motif ni le texte d'un message.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../../core/gestion_eleves/page_curseur.dart';
import '../../../core/gestion_eleves/port_eleves.dart';
import '../../../core/gestion_eleves/reponse_geste.dart' show phraseDuCode;
import '../../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../../core/i18n/strings.g.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/carte_lignes.dart';
import '../../../core/widgets/section_header.dart';
import 'fournisseurs_dossier.dart';
import 'libelles_dossier.dart';

/// La section « Journal des gestes ».
class SectionJournalDossier extends ConsumerStatefulWidget {
  /// Cree la section.
  const SectionJournalDossier({
    required this.eleveId,
    required this.formatDate,
    super.key,
  });

  /// L'eleve.
  final String eleveId;

  /// La date et l'heure, ecrites comme le reste de la fiche.
  final String Function(DateTime) formatDate;

  /// La cle de la section.
  static const Key cle = ValueKey<String>('dossier-journal');

  @override
  ConsumerState<SectionJournalDossier> createState() => _EtatJournal();
}

class _EtatJournal extends ConsumerState<SectionJournalDossier> {
  /// Le journal lu par `journal_gestes` (le dossier n'en porte que les 20
  /// dernieres lignes) ; nul tant qu'on n'a pas demande la suite.
  List<LigneJournal>? _tout;
  String? _curseur;
  bool _charge = false;
  bool _echec = false;

  Future<void> _plus() async {
    setState(() {
      _charge = true;
      _echec = false;
    });
    try {
      final PageCurseur<LigneJournal> p = await ref
          .read(portElevesProvider)
          .journal(
            'eleve',
            widget.eleveId,
            curseur: _tout == null ? null : _curseur,
          );
      if (!mounted) return;
      setState(() {
        _tout = <LigneJournal>[...?_tout, ...p.lignes];
        _curseur = p.suivant;
      });
    } on Object {
      if (mounted) setState(() => _echec = true);
    } finally {
      if (mounted) setState(() => _charge = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.eleves.dossier.journal;
    final DossierEleve? d = ref
        .watch(dossierEleveProvider(widget.eleveId))
        .value;
    if (d == null) return const SizedBox.shrink();
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle muet = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final List<LigneJournal> lignes = _tout ?? d.journal;
    // Le dossier rend les 20 dernieres lignes : s'il y en a 20, une suite
    // existe peut-etre ; ensuite, le curseur du serveur le dit.
    final bool suiteProbable = _tout == null
        ? d.journal.length >= 20
        : _curseur != null;
    return KeyedSubtree(
      key: SectionJournalDossier.cle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Ecart.vXxl,
          SectionHeader(titre: k.titre),
          Ecart.vSm,
          if (lignes.isEmpty)
            Text(k.aucun, style: muet)
          else
            CarteLignes(
              lignes: <Widget>[
                for (final LigneJournal l in lignes)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          libelleGeste(l.geste),
                          style: palette.inkStrong.applyTo(
                            textes.titleSmall ?? const TextStyle(),
                          ),
                        ),
                        Ecart.vXs,
                        Text(
                          <String>[
                            if (l.le case final DateTime le)
                              widget.formatDate(le.toLocal()),
                            if (l.parAgent)
                              k.parAgent
                            else if (l.par.isNotEmpty)
                              k.par(nom: isolerSens(l.par)),
                          ].join(' · '),
                          style: muet,
                        ),
                        if (l.code != 'fait' &&
                            l.code != 'deja_fait' &&
                            l.code.isNotEmpty) ...<Widget>[
                          Ecart.vXs,
                          Text(
                            k.refus(
                              phrase: phraseDuCode(
                                t,
                                l.code,
                                const <String, Object?>{},
                              ),
                            ),
                            style: palette.inkAlert.applyTo(
                              textes.bodyMedium ?? const TextStyle(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          if (_echec) ...<Widget>[Ecart.vSm, Text(k.erreurPlus, style: muet)],
          if (suiteProbable) ...<Widget>[
            Ecart.vMd,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionPrincipale(
                libelle: k.voirPlus,
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                enCours: _charge,
                onPress: _plus,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
