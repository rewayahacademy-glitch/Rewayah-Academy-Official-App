// A gauche ce que la famille a repondu, a droite la decision ; sous 1000
// points, l'un sous l'autre. Jamais une feuille du bas, jamais une colonne de
// telephone etiree sur un grand ecran.
//
// Precedent et Suivant parcourent la file d'ou l'on vient (les 100 premieres
// demandes de la file, dit). Le retour revient a la liste telle qu'elle etait.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/capacites_effectives.dart';
import '../../core/gestion_eleves/port_arrivees.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/barre_precedent_suivant.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_admissions/reponses_admission.dart';
import '../admin_demandes_creneaux/ligne_creneau_choisi.dart';
import 'etat_inscriptions.dart';
import 'libelles_inscriptions.dart';
import 'panneau_decision.dart';

/// Le dossier d'une demande, en page.
class DossierInscriptionPage extends ConsumerStatefulWidget {
  /// Cree la page pour la demande [reference], ouverte depuis la file [vue].
  const DossierInscriptionPage({
    required this.reference,
    this.vue = VueArrivees.aDecider,
    this.recherche = '',
    super.key,
  });

  final String reference;

  /// La file d'ou l'on vient.
  final VueArrivees vue;

  /// La recherche d'ou l'on vient.
  final String recherche;

  @override
  ConsumerState<DossierInscriptionPage> createState() =>
      _EtatDossierInscription();
}

class _EtatDossierInscription extends ConsumerState<DossierInscriptionPage> {
  /// La largeur de la colonne de decision, a deux colonnes.
  static const double _largeurDecision = 400;

  /// Le retour du dernier geste et sa nature, venue du panneau selon ce que
  /// le serveur a rendu.
  RetourAvis? _retour;

  /// Le numero du dernier retour : un meme message redit est remontre.
  int _numeroRetour = 0;

  CleDossier get _cle => (
    reference: widget.reference,
    vue: widget.vue,
    recherche: widget.recherche,
  );

  // H19-G (direction S2-1) : le retour commun.
  void _revenir() => retourBureau(
    context,
    repli: RoutesGestionEleves.inscriptionsVue(widget.vue.code),
  );

  void _voisine(String? reference) {
    if (reference == null) return;
    GoRouter.of(context).pushReplacement(
      RoutesGestionEleves.inscriptionPour(
        reference,
        vue: widget.vue.code,
        recherche: widget.recherche,
      ),
    );
  }

  void _apresGeste(RetourAvis retour) {
    setState(() {
      _numeroRetour++;
      _retour = retour;
    });
    relireInscriptions(ref);
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<DossierInscription?> lecture = ref.watch(
      dossierInscriptionProvider(_cle),
    );
    final CapacitesDirection cap =
        ref.watch(capacitesEffectivesProvider).value ??
        CapacitesDirection.aucune;
    return PageShell(
      titre: lecture.value?.ligne.nom ?? widget.reference,
      onRetour: _revenir,
      child: BlocAsynchrone<DossierInscription?>(
        valeur: lecture,
        squelette: const Skeleton.carteEleve(lignes: 4),
        titreEchec: t.ge.inscriptions.erreurLecture,
        onReessayer: () => ref.invalidate(dossierInscriptionProvider),
        estVide: (DossierInscription? d) => d == null,
        vide: EmptyState(
          message: t.ge.inscriptions.dossier.introuvable,
          invitation: t.ge.inscriptions.dossier.introuvableDetail,
          registre: RegistreVide.subi,
          libelleAction: t.ge.inscriptions.dossier.retour,
          onAction: _revenir,
        ),
        construire: (DossierInscription? d) => _contenu(d!, cap),
      ),
    );
  }

  Widget _contenu(DossierInscription d, CapacitesDirection cap) {
    final LigneArrivee l = d.ligne;
    final Widget gauche = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _EnTeteDemande(ligne: l),
        for (final ApprenantArrivee a in l.apprenants)
          if (a.eleveId case final String id)
            LigneCreneauChoisi(
              eleveId: id,
              prenom: a.detail.prenom,
              haut: AppSpacing.sm,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
        Ecart.vLg,
        ReponsesAdmission(demande: l.aDemande(), date: dateEnMots(l.recueLe)),
      ],
    );
    // La decision est remontee quand la demande change : un autre dossier, un
    // autre panneau (ses champs repartent de zero).
    final Widget droite = PanneauDecision(
      key: ValueKey<String>('decision-${l.id}-${l.version}-${l.vue}'),
      ligne: l,
      capacites: cap,
      onFait: _apresGeste,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        final bool deuxColonnes = contraintes.maxWidth >= 1000;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            LocalFeedback.de(
              _retour,
              key: ValueKey<String>('dossier-retour-$_numeroRetour'),
            ),
            if (d.rang != null) ...<Widget>[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: BarrePrecedentSuivant(
                  key: const ValueKey<String>('dossier-voisines'),
                  position: t.ge.inscriptions.dossier.position(
                    n: '${d.rang}',
                    total: '${d.total}',
                  ),
                  libellePrecedent: t.ge.inscriptions.dossier.precedent,
                  libelleSuivant: t.ge.inscriptions.dossier.suivant,
                  etendue: false,
                  onPrecedent: d.precedente == null
                      ? null
                      : () => _voisine(d.precedente),
                  onSuivant: d.suivante == null
                      ? null
                      : () => _voisine(d.suivante),
                ),
              ),
              Ecart.vLg,
            ],
            if (deuxColonnes)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: gauche),
                  Ecart.hXl,
                  SizedBox(width: _largeurDecision, child: droite),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[droite, Ecart.vXl, gauche],
              ),
          ],
        );
      },
    );
  }
}

/// L'en-tete d'une demande : type, reference, reception, etat, responsable.
class _EnTeteDemande extends StatelessWidget {
  const _EnTeteDemande({required this.ligne});

  final LigneArrivee ligne;

  @override
  Widget build(BuildContext context) {
    final d = t.ge.inscriptions;
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        StatusPill(libelle: libelleEtatLigne(ligne), ton: tonEtatLigne(ligne)),
        Text(libelleTypeDemande(ligne.type)),
        Text(ligne.reference),
        Text('${d.colonnes.recueLe} : ${dateEnMots(ligne.recueLe)}'),
        Text(
          '${d.dossier.responsable} : '
          '${ligne.responsable ?? d.dossier.aucunResponsable}',
        ),
      ],
    );
  }
}

/// Une ligne cle-valeur, pour les pages qui reutilisent l'en-tete.
Widget ligneDossier(String cle, String valeur) =>
    LigneCleValeur(cle: cle, valeur: valeur);
