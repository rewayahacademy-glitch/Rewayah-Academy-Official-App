/// « Creer le cours individuel » d'une demande : l'enseignant se choisit, tout
/// le reste vient de la demande (une feuille par fichier : K-56).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/gestion_eleves/port_demandes_creneaux.dart';
import '../../core/gestion_eleves/reponse_geste.dart' show GesteRefuse;
import '../../core/i18n/dates_appareil.dart' show dateDansLaPhrase;
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart' show villeDuFuseauLibelle;
import '../../core/tc_horloge/creneau_chez_moi.dart'
    show fuseauxDesCreneaux;
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/selecteur_personne.dart';
import '../suivi_demandes/libelles_suivi_demandes.dart' show hhmmDemande;
import 'feuilles_demande.dart';
import 'libelles_demandes_creneaux.dart';

/// Ouvre la feuille ; rend la phrase du retour, nulle si la personne renonce.
Future<String?> ouvrirCreerIndividuel(
  BuildContext context, {
  required LigneDemandeCreneau ligne,
}) => AppBottomSheet.ouvrir<String>(
  context,
  titre: t.cy.individuel.creer,
  constructeur: (BuildContext ctx) => FeuilleCreerIndividuel(
    ligne: ligne,
    onFini: (String r) => Navigator.of(ctx).pop(r),
  ),
);

/// La feuille « Creer le cours individuel ». Un refus du serveur (enseignant
/// pris, prix, demande deja traitee) se dit dessous ; rien n'est ecrit.
class FeuilleCreerIndividuel extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleCreerIndividuel({
    required this.ligne,
    required this.onFini,
    super.key,
  });

  /// La demande.
  final LigneDemandeCreneau ligne;

  /// Le geste est fait : la phrase du retour.
  final ValueChanged<String> onFini;

  @override
  ConsumerState<FeuilleCreerIndividuel> createState() => _Etat();
}

class _Etat extends ConsumerState<FeuilleCreerIndividuel> {
  String _cle = const Uuid().v4();
  String? _enseignant;
  bool _enCours = false;
  String? _echec;

  Future<void> _envoyer(String enseignant) async {
    setState(() {
      _enCours = true;
      _echec = null;
    });
    try {
      await ref
          .read(portDemandesCreneauxProvider)
          .creerCoursIndividuel(
            widget.ligne.id,
            enseignant: enseignant,
            motif: t.cy.individuel.motif,
            cle: _cle,
          );
      widget.onFini(t.cy.individuel.succes);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _echec = _phraseEchec(e);
          // L'enseignant vient d'etre pris : la liste relue le dit, un autre
          // se choisit.
          if (e is GesteRefuse && e.code == 'enseignant_occupe') {
            _enseignant = null;
          }
        });
        ref.invalidate(enseignantsCoursIndividuelProvider(widget.ligne.id));
      }
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  /// L'enseignant est pris : son autre cours, le jour et l'heure, quand le
  /// serveur les nomme.
  String _phraseEchec(Object e) {
    if (e
        case GesteRefuse(
          code: 'enseignant_occupe',
          params: {
            'classe': final String classe,
            'jour': final num jour,
            'heure': final num heure,
            'fuseau': final String fuseau,
          },
        )
        when jour >= 1 && jour <= 7) {
      final Object? minute = e.params['minute'];
      return t.cy.individuel.occupe(
        classe: isolerSens(classe),
        jour: dateDansLaPhrase(t.commun.dates.jours[jour.toInt() - 1]),
        heure: hhmmDemande(heure.toInt(), minute is num ? minute.toInt() : 0),
        ville: villeDuFuseauLibelle(fuseau),
      );
    }
    return messageEchec(e);
  }

  PersonneProposee _personne(EnseignantDuCours e) {
    final k = t.cy.individuel.etats;
    return PersonneProposee(
      id: e.id,
      nom: e.nom,
      identifiant: e.identifiant,
      mention: switch (e.etat) {
        EtatEnseignantCours.libre => k.libre,
        EtatEnseignantCours.horsDisponibilites => k.horsDisponibilites,
        EtatEnseignantCours.pris || EtatEnseignantCours.heuresPleines => null,
      },
      raisonIndisponible: switch (e.etat) {
        EtatEnseignantCours.pris => k.pris,
        EtatEnseignantCours.heuresPleines => k.heuresPleines,
        EtatEnseignantCours.libre ||
        EtatEnseignantCours.horsDisponibilites => null,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = t.cy.individuel;
    final LigneDemandeCreneau l = widget.ligne;
    fuseauxDesCreneaux(ref, <String>[?l.fuseauFamille]);
    final String? choisi = _enseignant;
    return Column(
      key: const ValueKey<String>('cy-feuille-individuel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        contexteFeuille(context, k.contexte),
        Ecart.vLg,
        LigneCleValeur(
          cle: t.cy.creneau.creneau,
          valeur: creneauDeuxHeures(l.creneauFamille, l.fuseauFamille, paris: l.creneauParis),
        ),
        Ecart.vLg,
        SelecteurPersonne(
          key: const ValueKey<String>('cy-individuel-enseignant'),
          sorte: SortePersonne.enseignant,
          obligatoire: true,
          aide: k.aideEnseignant,
          vide: (titre: k.videTitre, detail: k.videDetail),
          personnes: ref
              .watch(enseignantsCoursIndividuelProvider(l.id))
              .whenData(
                (List<EnseignantDuCours> lus) => <PersonneProposee>[
                  for (final EnseignantDuCours e in lus) _personne(e),
                ],
              ),
          choisie: choisi,
          // Un autre enseignant est un autre geste : une autre cle.
          onChoix: (PersonneProposee p) => setState(() {
            _enseignant = p.id;
            _cle = const Uuid().v4();
            _echec = null;
          }),
          onReessayer: () =>
              ref.invalidate(enseignantsCoursIndividuelProvider(l.id)),
        ),
        Ecart.vXxl,
        ActionPrincipale(
          key: const ValueKey<String>('cy-envoyer-individuel'),
          libelle: k.creer,
          enCours: _enCours,
          onPress: _enCours || choisi == null
              ? null
              : () => unawaited(_envoyer(choisi)),
        ),
        if (_echec case final String e)
          echecFeuille(context, e, 'cy-echec-individuel'),
      ],
    );
  }
}
