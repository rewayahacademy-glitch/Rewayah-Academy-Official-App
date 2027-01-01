// La pause d'exception accordee par la direction (maladie soudaine,
// interruption accordee) : l'eleve, le motif, le dernier jour. Sans preavis,
// jamais dans le passe ; elle ne compte pas dans le plafond de la famille.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calendrier/libelles_calendrier.dart';
import '../../core/calendrier/port_calendrier.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/offres/tranche_age.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_date.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/lien_fleche.dart';

// ---------------------------------------------------------------------------

/// Ouvre la pause d'exception.
void ouvrirExceptionPause(BuildContext context, WidgetRef ref) {
  // FLUIDITE-2 (revue du pilote, 04/12/2026) : la feuille garde toute sa
  // hauteur pendant la recherche de l'eleve (des resultats qui changent a la
  // frappe) ; l'eleve choisi, le court formulaire reprend la hauteur de son
  // contenu, et la feuille descend en douceur.
  // Arbitrage du pilote du 04/12/2026 (points 2 et 3d) : seul le champ de
  // recherche est l'en-tete fixe, au-dessus des resultats qui defilent ; il
  // part avec eux, l'eleve choisi, comme sur `main`. Les phrases
  // d'explication sont en tete du corps qui defile, a la meme place avant et
  // apres le choix de l'eleve.
  final ValueNotifier<bool> recherche = ValueNotifier<bool>(true);
  final TextEditingController saisie = TextEditingController();
  final p = t.calendrier.pauses;
  AppBottomSheet.ouvrir<void>(
    context,
    titre: p.exceptionTitre,
    hauteurPleineSi: recherche,
    rechercheFixe: saisie,
    enteteFixe: (BuildContext _) => ChampEtiquete(
      key: cleRechercheExceptionPause,
      libelle: p.exceptionRecherche,
      controller: saisie,
      // L'aide reste sous le champ, comme sur `main` : elle monte avec lui
      // dans l'en-tete fixe (revue de 82a04da9, point 3).
      aide: p.exceptionRechercheAide,
    ),
    constructeur: (BuildContext contexte) => LibererAvecLaFeuille(
      objets: <ChangeNotifier>[recherche, saisie],
      child: _FeuilleException(recherche: recherche, saisie: saisie),
    ),
  );
}

/// La cle du champ de recherche de l'eleve (tests).
const Key cleRechercheExceptionPause = ValueKey<String>(
  'pause-exception-recherche',
);

/// La cle de la phrase qui dit ce qui reste a payer (tests).
const Key cleArgentExceptionPause = ValueKey<String>('pause-exception-argent');

class _FeuilleException extends ConsumerStatefulWidget {
  const _FeuilleException({required this.recherche, required this.saisie});

  /// Vrai tant que l'eleve n'est pas choisi : la feuille garde sa hauteur,
  /// et la recherche reste en haut.
  final ValueNotifier<bool> recherche;

  /// La saisie de la recherche, posee dans l'en-tete fixe.
  final TextEditingController saisie;

  @override
  ConsumerState<_FeuilleException> createState() => _FeuilleExceptionEtat();
}

class _FeuilleExceptionEtat extends ConsumerState<_FeuilleException> {
  TextEditingController get _recherche => widget.saisie;
  late String _texteLu = _recherche.text;
  final TextEditingController _motif = TextEditingController();
  List<EleveTrouve> _trouves = const <EleveTrouve>[];
  EleveTrouve? _eleve;
  DateTime? _fin;
  bool _envoi = false;
  bool _cherche = false;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _recherche.addListener(_surSaisie);
  }

  @override
  void dispose() {
    // La saisie est liberee avec la feuille ([LibererAvecLaFeuille]).
    _recherche.removeListener(_surSaisie);
    _motif.dispose();
    super.dispose();
  }

  /// Une nouvelle saisie (pas un deplacement du curseur) relance la
  /// recherche.
  void _surSaisie() {
    if (_recherche.text == _texteLu) return;
    _texteLu = _recherche.text;
    _chercher(_texteLu);
  }

  Future<void> _chercher(String q) async {
    final PortPauses? port = ref.read(portPausesProvider);
    final String texte = q.trim();
    if (port == null || texte.length < 2) {
      setState(() {
        _trouves = const <EleveTrouve>[];
        _cherche = false;
      });
      return;
    }
    setState(() => _cherche = true);
    try {
      final List<EleveTrouve> l = await port.rechercherEleves(texte);
      // Une reponse perimee (la saisie a change) est ecartee.
      if (mounted && _recherche.text.trim() == texte) {
        setState(() {
          _trouves = l;
          _cherche = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _trouves = const <EleveTrouve>[];
          _cherche = false;
          _erreur = messageRefusDecisionPause(MotifRefusPause.inconnu);
        });
      }
    }
  }

  Future<void> _accorder() async {
    final PortPauses? port = ref.read(portPausesProvider);
    if (port == null) return;
    final EleveTrouve? eleve = _eleve;
    final DateTime? fin = _fin;
    String? manque;
    if (eleve == null) {
      manque = messageRefusDecisionPause(MotifRefusPause.eleveIntrouvable);
    } else if (_motif.text.trim().length < 3) {
      manque = messageRefusDecisionPause(MotifRefusPause.motifRequis);
    } else if (fin == null) {
      manque = messageRefusDecisionPause(MotifRefusPause.datesInvalides);
    }
    if (manque != null) {
      setState(() => _erreur = manque);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await port.accorderException(
        eleveId: eleve!.id,
        fin: fin!,
        motif: _motif.text.trim(),
      );
      ref.invalidate(filePausesProvider);
      if (mounted) Navigator.of(context).pop();
    } on PauseRefusee catch (r) {
      if (mounted) {
        setState(
          () => _erreur = messageRefusDecisionPause(
            r.motif,
            moisMax: ref.read(filePausesProvider).value?.exceptionMoisMax,
          ),
        );
      }
    } on Object {
      if (mounted) {
        setState(
          () => _erreur = messageRefusDecisionPause(MotifRefusPause.inconnu),
        );
      }
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = t.calendrier.pauses;
    final TextTheme textes = Theme.of(context).textTheme;
    final DateTime aujourdhui = ref.watch(horlogeFormulairesProvider)();
    final EleveTrouve? eleve = _eleve;
    final FilePauses? file = ref.watch(filePausesProvider).value;
    final int? moisMax = file?.exceptionMoisMax;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Les phrases en tete du corps, a la meme place avant et apres le choix
        // de l'eleve.
        Text(p.exceptionPhrase, style: textes.bodyMedium),
        if (moisMax != null) ...<Widget>[
          Ecart.vSm,
          Text(p.exceptionDuree(mois: moisMax), style: textes.bodyMedium),
        ],
        Ecart.vSm,
        // Elle commence aujourd'hui : ce mois est donc toujours commence.
        Text(
          file?.moisEntierNonPaye ?? false
              ? '${p.moisDu} ${p.moisSuivantsNonPayes}'
              : p.moisDu,
          key: cleArgentExceptionPause,
          style: textes.bodyMedium,
        ),
        Ecart.vLg,
        if (eleve == null) ...<Widget>[
          if (_trouves.isNotEmpty)
            ChoiceCardGroup(
              key: ValueKey<String>('trouves-${_recherche.text.trim()}'),
              autoriserSaisieLibre: false,
              options: <OptionChoix>[
                for (final EleveTrouve e in _trouves)
                  OptionChoix(
                    valeur: e.id,
                    libelle: e.nom,
                    description: e.cohorte == null
                        ? null
                        : libelleTranche(e.cohorte!),
                  ),
              ],
              onChange: (ReponseChoix r) {
                if (r.valeurs.isEmpty) return;
                final String id = r.valeurs.first;
                setState(() {
                  _eleve = _trouves.firstWhere((EleveTrouve e) => e.id == id);
                  _erreur = null;
                });
                widget.recherche.value = false;
              },
            )
          else if (!_cherche && _recherche.text.trim().length >= 2)
            Text(p.exceptionAucun, style: textes.bodyMedium),
          if (_erreur != null) ...<Widget>[
            Ecart.vMd,
            Text(
              _erreur!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ] else ...<Widget>[
          Text(p.exceptionEleve(nom: eleve.nom), style: textes.titleSmall),
          Ecart.vSm,
          LienFleche(
            libelle: p.exceptionChanger,
            onPress: () {
              setState(() => _eleve = null);
              widget.recherche.value = true;
            },
            alignerEnDebut: true,
          ),
          Ecart.vLg,
          ChampEtiquete(
            libelle: p.exceptionMotif,
            aide: p.exceptionMotifAide,
            controller: _motif,
            maxLines: 3,
            obligatoire: true,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (String _) {
              if (_erreur != null) setState(() => _erreur = null);
            },
          ),
          Ecart.vLg,
          ChampDate(
            libelle: p.exceptionFin,
            valeur: _fin,
            aujourdhui: aujourdhui,
            dernier: moisMax == null
                ? aujourdhui.add(const Duration(days: 365))
                : DateTime(
                    aujourdhui.year,
                    aujourdhui.month + moisMax,
                    aujourdhui.day,
                  ),
            onChoix: (DateTime jour) => setState(() {
              _fin = jour;
              _erreur = null;
            }),
          ),
          if (_erreur != null) ...<Widget>[
            Ecart.vMd,
            Text(
              _erreur!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          Ecart.vLg,
          ActionPrincipale(
            key: const ValueKey<String>('pause-exception-accorder'),
            libelle: p.exceptionEnregistrer,
            enCours: _envoi,
            onPress: _accorder,
          ),
        ],
      ],
    );
  }
}
