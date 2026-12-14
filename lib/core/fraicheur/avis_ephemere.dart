// Un avis court en tete de tous les ecrans, qui se retire de lui-meme.
//
// Premier usage (fiche du 27/10/2026, ligne 7) : « Cette classe n'existe
// plus. » quand la classe dont l'ecran est ouvert est supprimee, avant le
// retour a l'accueil du role. Second usage : « Vous avez recu un nouveau
// message. » (`veille_messages.dart`).
//
// PE-D8 (directeur, 19/11/2026) : il ne prend plus sa place dans une colonne
// au-dessus de l'ecran (il poussait toute la page et faisait rater un
// toucher) ; c'est un `AvisFlottant`, pose par-dessus dans `CoucheAvis`, qui
// se ferme seul, par sa croix ou en le glissant vers le haut.
//
// LOT 4 (CONTRAT-COMPORTEMENT-2026-12-13 §2, refonte de la PR #942) : c'est le
// SEUL canal de message apres un geste. Trois natures :
//   * [AvisEphemereControleur.dire] : un evenement venu d'ailleurs (nouveau
//     message, reseau coupe) ; court, sans croix (directeur, 20/11/2026) ;
//   * [AvisEphemereControleur.reussite] : un geste a reussi ; il redit ce que
//     l'objet montre deja, six secondes ([AppMouvement.avisMaintien]), compte
//     arrete tant que le pointeur ou le focus est dessus et tant que l'onglet
//     est cache, une croix pour le fermer avant, « Annuler » si le geste est
//     reversible ;
//   * [AvisEphemereControleur.echec] : un geste a echoue ; il reste jusqu'a ce
//     qu'on le ferme (ce qui manque, la cause, quoi faire).
// `LocalFeedback` passe par ici quand la couche des avis est montee
// (`PorteeAvis`) : plus aucun message pose dans le contenu, hors de la vue.

import 'dart:async';

import 'package:flutter/gestures.dart' show PointerEnterEvent, PointerExitEvent;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../communications/visibilite_onglet.dart';
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../reseau/service_reseau.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_spacing.dart';
import '../widgets/action_principale.dart';
import 'avis_flottant.dart';

/// La nature de l'avis en cours.
enum NatureAvis {
  /// Un evenement venu d'ailleurs : court, sans croix.
  information,

  /// Un geste a reussi : six secondes, compte suspendu, croix.
  reussite,

  /// Un geste a echoue : reste jusqu'a sa fermeture, croix.
  echec,
}

/// L'avis a montrer, `null` quand il n'y en a aucun.
final NotifierProvider<AvisEphemereControleur, String?> avisEphemereProvider =
    NotifierProvider<AvisEphemereControleur, String?>(
      AvisEphemereControleur.new,
    );

/// Porte l'avis et l'efface quand son temps est passe.
class AvisEphemereControleur extends Notifier<String?> {
  Timer? _minuteur;

  /// Le temps qui reste a un avis de reussite dont le compte est suspendu.
  Duration? _reste;
  DateTime? _depart;
  bool _suspendu = false;
  bool _cache = false;
  StreamSubscription<bool>? _visibilite;

  /// L'icone de l'avis en cours, `null` : le point d'accent.
  IconData? icone;

  /// La nature de l'avis en cours.
  NatureAvis nature = NatureAvis.information;

  /// Le libelle du geste qui defait (« Annuler »), ou `null`.
  String? libelleAnnuler;

  /// Ce qui defait le geste, ou `null`.
  VoidCallback? onAnnuler;

  @override
  String? build() {
    ref.onDispose(() {
      _minuteur?.cancel();
      unawaited(_visibilite?.cancel());
    });
    _visibilite = ref
        .read(portVisibiliteProvider)
        .changements()
        .listen(
          (bool vue) => vue ? _onglet(cache: false) : _onglet(cache: true),
        );
    return null;
  }

  void _poser(
    String message, {
    required NatureAvis nature,
    IconData? icone,
    String? libelleAnnuler,
    VoidCallback? onAnnuler,
    Duration? duree,
  }) {
    _minuteur?.cancel();
    _minuteur = null;
    _reste = null;
    _suspendu = false;
    this.icone = icone;
    this.nature = nature;
    this.libelleAnnuler = libelleAnnuler;
    this.onAnnuler = onAnnuler;
    // Un meme message redit rejoue l'avis : on le retire d'abord.
    if (state == message) state = null;
    state = message;
    if (duree != null) _armer(duree);
  }

  void _armer(Duration duree) {
    _minuteur?.cancel();
    _reste = duree;
    if (_suspendu || _cache) {
      _minuteur = null;
      return;
    }
    _depart = DateTime.now();
    _minuteur = Timer(duree, effacer);
  }

  /// Montre [message], un evenement venu d'ailleurs ; un nouvel avis remplace
  /// le precedent et repart pour la duree entiere.
  /// [persistant] : l'avis reste tant que l'ecran qui l'a pose le garde (une
  /// mention de la page, retiree quand la page s'en va).
  void dire(String message, {IconData? icone, bool persistant = false}) =>
      _poser(
        message,
        nature: NatureAvis.information,
        icone: icone,
        duree: persistant ? null : AppMouvement.retourLocalMaintien,
      );

  /// Un geste a reussi : [message] redit le nouvel etat de l'objet.
  /// [onAnnuler] (avec [libelleAnnuler]) defait un geste reversible.
  /// [persistant] : l'avis reste jusqu'a sa fermeture (le rapport mis en file
  /// hors ligne).
  void reussite(
    String message, {
    String? libelleAnnuler,
    VoidCallback? onAnnuler,
    bool persistant = false,
  }) => _poser(
    message,
    nature: NatureAvis.reussite,
    icone: AppIcons.succes.repos,
    libelleAnnuler: libelleAnnuler,
    onAnnuler: onAnnuler,
    duree: persistant ? null : AppMouvement.avisMaintien,
  );

  /// Un geste a echoue : [message] dit ce qui manque, la cause et quoi faire.
  /// L'avis reste jusqu'a ce qu'on le ferme.
  void echec(String message) => _poser(
    message,
    nature: NatureAvis.echec,
    icone: AppIcons.avertissement.repos,
  );

  /// Le pointeur ou le focus est sur l'avis : le compte s'arrete.
  void suspendre() {
    if (_suspendu) return;
    _suspendu = true;
    _geler();
  }

  /// Le pointeur ou le focus quitte l'avis : le compte reprend ou il en etait.
  void reprendre() {
    if (!_suspendu) return;
    _suspendu = false;
    _relancer();
  }

  void _onglet({required bool cache}) {
    if (_cache == cache) return;
    _cache = cache;
    cache ? _geler() : _relancer();
  }

  void _geler() {
    final Timer? m = _minuteur;
    final DateTime? depart = _depart;
    final Duration? reste = _reste;
    if (m == null || depart == null || reste == null) return;
    m.cancel();
    _minuteur = null;
    final Duration ecoule = DateTime.now().difference(depart);
    _reste = ecoule >= reste ? Duration.zero : reste - ecoule;
  }

  void _relancer() {
    final Duration? reste = _reste;
    if (reste == null || _minuteur != null || state == null) return;
    if (_suspendu || _cache) return;
    _depart = DateTime.now();
    _minuteur = Timer(reste, effacer);
  }

  /// Retire l'avis.
  void effacer() {
    _minuteur?.cancel();
    _minuteur = null;
    _reste = null;
    _suspendu = false;
    icone = null;
    nature = NatureAvis.information;
    libelleAnnuler = null;
    onAnnuler = null;
    state = null;
  }
}

/// L'avis flottant : rien tant qu'il n'y a rien a dire.
class BandeauAvisEphemere extends ConsumerWidget {
  /// Cree l'avis.
  const BandeauAvisEphemere({super.key});

  /// La cle de l'action « Annuler » d'un avis de reussite.
  static const Key cleAnnuler = ValueKey<String>('avis-ephemere-annuler');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? avis = ref.watch(avisEphemereProvider);
    // FINITIONS-COQUILLE FIN-01 (directeur, 12/12/2026) : a la coupure du
    // reseau, un avis bref (celui des mises a jour et des messages), au lieu
    // d'un bandeau qui poussait le contenu ; au retour, l'avis part.
    ref.listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      final AvisEphemereControleur avisCtl = ref.read(
        avisEphemereProvider.notifier,
      );
      if (apres.value ?? false) {
        if (avant?.value != true) {
          avisCtl.dire(t.reseau.coupe, icone: AppIcons.horsLigne.repos);
        }
      } else if (ref.read(avisEphemereProvider) == t.reseau.coupe) {
        avisCtl.effacer();
      }
    });
    final AvisEphemereControleur ctl = ref.read(avisEphemereProvider.notifier);
    final bool geste = ctl.nature != NatureAvis.information;
    final VoidCallback? annuler = ctl.onAnnuler;
    final String? libelleAnnuler = ctl.libelleAnnuler;
    return PassageAvis(
      child: avis == null
          ? null
          : MouseRegion(
              key: ValueKey<String>('avis-ephemere-${ctl.nature.name}-$avis'),
              onEnter: (PointerEnterEvent _) => ctl.suspendre(),
              onExit: (PointerExitEvent _) => ctl.reprendre(),
              child: Focus(
                canRequestFocus: false,
                skipTraversal: true,
                onFocusChange: (bool dedans) =>
                    dedans ? ctl.suspendre() : ctl.reprendre(),
                // FINITIONS2 : sa hauteur, pour la place que la page lui
                // garde (`PlaceAvis`).
                child: MesureAvis(
                  message: avis,
                  child: AvisFlottant(
                    // La cle porte le message : un nouvel avis rejoue l'entree.
                    key: ValueKey<String>('avis-ephemere-$avis'),
                    message: avis,
                    icone: ctl.icone,
                    croix: geste,
                    actions: <Widget>[
                      if (annuler != null && libelleAnnuler != null)
                        ActionPrincipale(
                          key: cleAnnuler,
                          libelle: libelleAnnuler,
                          niveau: NiveauAction.tertiaire,
                          compacte: true,
                          pleineLargeur: false,
                          onPress: () {
                            ctl.effacer();
                            annuler();
                          },
                        ),
                    ],
                    onFermer: ctl.effacer,
                  ),
                ),
              ),
            ),
    );
  }
}

/// FINITIONS2 (reste de la PR #960 ; CONTRAT-COMPORTEMENT §2 : un seul canal,
/// l'avis en haut, jamais sur le contenu). Posee juste sous les controles du
/// haut d'une page (`RepereNavigationHaut`), la place de l'avis que la page
/// vient d'envoyer ([message]) : tant que cet avis est a l'ecran, elle prend
/// sa hauteur, et l'avis, pose sous les controles, ne couvre aucune ligne de
/// la liste. Elle se referme avec lui, en douceur. Un avis venu d'ailleurs (nouveau
/// message, reseau coupe) n'y prend aucune place : il ne pousse rien.
class PlaceAvis extends ConsumerWidget {
  /// Cree la place.
  const PlaceAvis({required this.message, super.key});

  /// Le message du dernier geste de la page, ou `null`.
  final String? message;

  /// La cle de la place, pour les tests.
  static const Key cle = ValueKey<String>('place-avis');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? avis = ref.watch(avisEphemereProvider);
    final HauteursAvis? hauteurs = PorteeAvis.hauteursDe(context);
    final String? propre = message;
    if (hauteurs == null || propre == null) {
      return const SizedBox.shrink(key: cle);
    }
    final bool reduit = AppMouvement.mouvementReduit(context);
    return ListenableBuilder(
      listenable: hauteurs,
      builder: (BuildContext _, Widget? _) {
        final double? haut = avis == propre ? hauteurs.de(propre) : null;
        // La couche pose l'avis a `AppSpacing.sm` sous les controles.
        final double cible = haut == null ? 0 : haut + AppSpacing.sm;
        return TweenAnimationBuilder<double>(
          key: cle,
          tween: Tween<double>(end: cible),
          duration: reduit ? Duration.zero : AppMouvement.apparition,
          curve: AppMouvement.entree,
          builder: (BuildContext _, double h, Widget? _) => SizedBox(height: h),
        );
      },
    );
  }
}
