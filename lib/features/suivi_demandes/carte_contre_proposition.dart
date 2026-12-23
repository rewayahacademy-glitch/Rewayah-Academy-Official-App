/// CY-S1 : « La direction vous propose … », un autre creneau reel, avec
/// Accepter et Refuser et le delai de reponse. Rien n'est decide ici : le
/// serveur verifie l'echeance et la place.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/attente_classe/modele_attente.dart'
    show suivisAttenteProvider;
import '../../core/fraicheur/avis_ephemere.dart' show avisEphemereProvider;
import '../../core/gestion_eleves/port_demandes_creneaux.dart' show JourHeure;
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/offres/contre_proposition_famille.dart';
import '../../core/offres/port_frise_demande.dart' show frisesDemandesProvider;
import '../../core/offres/port_suivi_demandes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../admin_demandes_creneaux/libelles_demandes_creneaux.dart'
    show creneauEnMots, dateDansPhrase;

/// Le bloc de la contre-proposition, dans la carte d'une demande.
class BlocContreProposition extends ConsumerStatefulWidget {
  /// Cree le bloc.
  const BlocContreProposition({required this.demande, super.key});

  /// La demande, qui porte la contre-proposition.
  final SuiviDemande demande;

  @override
  ConsumerState<BlocContreProposition> createState() => _EtatBloc();
}

class _EtatBloc extends ConsumerState<BlocContreProposition> {
  final String _cle = const Uuid().v4();
  bool? _enCours;
  String? _retour;
  bool _echec = false;

  Future<void> _repondre(bool accepte) async {
    final ProviderContainer portee = ProviderScope.containerOf(
      context,
      listen: false,
    );
    setState(() {
      _enCours = accepte;
      _retour = null;
      _echec = false;
    });
    try {
      await ref
          .read(portContrePropositionProvider)
          .repondre(widget.demande.demandeId, accepte: accepte, cle: _cle);
      final String dit = accepte ? t.cy.famille.acceptee : t.cy.famille.refusee;
      // Le bloc s'en va a la relecture : l'avis redit la reponse, et le creneau
      // accepte se lit sur la demande.
      portee.read(avisEphemereProvider.notifier).reussite(dit);
      portee
        ..invalidate(suiviDemandesProvider)
        ..invalidate(suivisAttenteProvider)
        ..invalidate(frisesDemandesProvider);
      if (!mounted) return;
      setState(() => _retour = dit);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _echec = true;
        _retour = switch (e) {
          GesteRefuse(:final String code, :final Map<String, Object?> params) =>
            phraseDuCode(t, code, params),
          _ => t.cy.famille.nonConfirme,
        };
      });
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final SuiviDemande d = widget.demande;
    final ContrePropositionFamille c = d.contreProposition!;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final k = t.cy.famille;
    final String creneau = creneauPropose(c);
    final bool repondu = _retour != null && !_echec;
    return Column(
      key: ValueKey<String>('demande-contre-proposition-${d.demandeId}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          k.propose(creneau: creneau),
          style: palette.inkStrong.applyTo(
            textes.bodyLarge ?? const TextStyle(),
          ),
        ),
        if (c.echeanceDepassee)
          Text(
            k.echeanceDepassee,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          )
        else if (c.echeance case final DateTime fin)
          Text(
            k.echeance(date: dateDansPhrase(fin)),
            key: ValueKey<String>('demande-echeance-${d.demandeId}'),
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        if (!c.echeanceDepassee && !repondu) ...<Widget>[
          Ecart.vLg,
          // Le bouton n'est plus « compact » (34 points visibles) mais a sa
          // vraie hauteur (52), et les deux boutons ne se disputent plus une
          // ligne etroite : empiles a pleine largeur sous 480 points, cote a
          // cote au-dela. Aucun ne sort de la carte, a 200 % de texte non plus.
          LayoutBuilder(
            builder: (BuildContext contexte, BoxConstraints place) {
              final bool etroit = place.maxWidth < 480;
              final Widget accepter = ActionPrincipale(
                key: ValueKey<String>('demande-accepter-${d.demandeId}'),
                libelle: k.accepter,
                libelleSemantique: k.accepterPour(prenom: d.prenom),
                pleineLargeur: etroit,
                niveau: NiveauAction.secondaire,
                enCours: _enCours ?? false,
                onPress: _enCours != null
                    ? null
                    : () => unawaited(_repondre(true)),
              );
              final Widget refuser = ActionPrincipale(
                key: ValueKey<String>('demande-refuser-${d.demandeId}'),
                libelle: k.refuser,
                libelleSemantique: k.refuserPour(prenom: d.prenom),
                pleineLargeur: etroit,
                niveau: NiveauAction.tertiaire,
                enCours: _enCours == false,
                onPress: _enCours != null
                    ? null
                    : () => unawaited(_repondre(false)),
              );
              return etroit
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[accepter, Ecart.vSm, refuser],
                    )
                  : Wrap(
                      spacing: AppSpacing.lg,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[accepter, refuser],
                    );
            },
          ),
        ],
        if (_retour case final String r) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              r,
              key: ValueKey<String>('demande-reponse-${d.demandeId}'),
              style: (_echec ? palette.inkAlert : palette.inkStrong).applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Les jours et les heures proposes, au milieu d'une phrase.
String creneauPropose(ContrePropositionFamille c) {
  final String s = creneauEnMots(<JourHeure>[
    for (int i = 0; i < c.jours.length; i++)
      JourHeure(jour: c.jours[i], heure: c.heures[i], minute: c.minuteAu(i)),
  ]);
  // Un nom de jour prend une minuscule en francais, pas en anglais.
  if (LocaleSettings.currentLocale != AppLocale.fr || s.isEmpty) return s;
  return s[0].toLowerCase() + s.substring(1);
}
