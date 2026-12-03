// FERMETURE-15 (directeur, 03/12/2026) : la fin de la seance, dite a toute la
// salle, sur la meme heure que le chrono et que la coupure du serveur.
//
// Ses mots : « Il faut que le chrono et la coupure coincident. Mais avant la
// coupure, il faut peut-etre un compte a rebours ou bien un signal fort pour
// signaler a l'enseignant que c'est bon. Il faut aussi la cloche qui sonne.
// On l'a promis sur le guide des enseignants. Il faut une cloche qui sonne
// apres la fin de seance pour toutes les parties. »
//
// **Une seule horloge.** Tout se lit sur les bornes que le serveur sert au
// chrono (`BornesChrono`, `bornesSalleProvider`) et sur l'horloge du chrono
// (`horlogeChronoProvider`, l'heure du serveur lue a l'ouverture) :
//
//   * a la fin prevue, la cloche sonne une fois chez tous, et chacun lit « La
//     seance est finie. La salle ferme a HH:MM. » ;
//   * cinq minutes avant l'heure de la coupure (fin prevue + depassement
//     autorise, `grace_after_end_minutes`), l'enseignant lit « La salle ferme
//     dans 5 minutes » ;
//   * pendant la derniere minute, chacun voit le compte a rebours, l'enseignant
//     en grand ;
//   * a l'heure de la coupure, le serveur ferme la salle (`deleteRoom`) :
//     l'ecran « Seance terminee » de D-018 prend la main, et l'enseignant
//     passe a son ecran de fin.
//
// Aucune duree de 15 ou de 10 minutes n'est ecrite ici : seuls comptent
// l'heure de la coupure servie par le serveur, les cinq minutes de
// l'avertissement et la derniere minute du compte a rebours.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/observabilite/journal_dev.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart' show LibellesGroupe;
import '../../core/tc_horloge/chrono_seance.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/status_pill.dart';
import '../salle_seance/annonce_geste.dart' show entreeParLeHaut;
import '../salle_seance/chrono_salle.dart' show horlogeChronoProvider;
import '../salle_seance/depuis_salle.dart';

/// Ou en est la fin de la seance, vue de la salle.
enum PhaseFinSalle {
  /// Avant la fin prevue : rien a dire.
  avant,

  /// La fin prevue est passee ; la salle reste ouverte (depassement autorise).
  finie,

  /// Cinq minutes avant l'heure de la coupure.
  avertissement,

  /// La derniere minute avant l'heure de la coupure.
  compteARebours,

  /// L'heure de la coupure est passee : le serveur ferme la salle.
  coupure,
}

/// L'avertissement de l'enseignant, avant l'heure de la coupure (pilote,
/// consigne 34 du 03/12/2026).
const Duration avanceAvertissementFin = Duration(minutes: 5);

/// Le compte a rebours visible de tous, avant l'heure de la coupure.
const Duration dureeCompteARebours = Duration(seconds: 60);

/// Le retard au-dela duquel la cloche ne sonne plus : une salle ouverte
/// apres la fin prevue (entree tardive, reconnexion, rechargement) ne la
/// rejoue pas.
const Duration retardClocheTolere = Duration(seconds: 10);

/// Le temps pendant lequel l'enseignant lit l'avertissement des cinq minutes.
const Duration maintienAvertissementFin = Duration(seconds: 30);

/// L'heure de la coupure : la fin prevue plus le depassement autorise servi
/// par le serveur. C'est l'heure ou le chrono s'arrete et ou le serveur ferme
/// la salle (`_shared/fermeture_salle.ts`, `heureDeCoupureMs`).
DateTime heureDeCoupure(BornesChrono bornes) => bornes.finDepassementUtc;

/// La phase de la fin de seance a l'instant [maintenantUtc]. Les phases se
/// lisent depuis l'heure de la coupure, puis depuis la fin prevue : avec un
/// depassement de moins de cinq minutes, l'avertissement commence avant la
/// fin prevue.
PhaseFinSalle phaseFinSalle(BornesChrono bornes, DateTime maintenantUtc) {
  final DateTime coupure = heureDeCoupure(bornes);
  final DateTime m = maintenantUtc.toUtc();
  if (!m.isBefore(coupure)) return PhaseFinSalle.coupure;
  if (!m.isBefore(coupure.subtract(dureeCompteARebours))) {
    return PhaseFinSalle.compteARebours;
  }
  if (!m.isBefore(coupure.subtract(avanceAvertissementFin))) {
    return PhaseFinSalle.avertissement;
  }
  if (!m.isBefore(bornes.finPrevueUtc)) return PhaseFinSalle.finie;
  return PhaseFinSalle.avant;
}

/// Les secondes qui restent avant [coupure], arrondies au-dessus (jamais
/// moins de zero).
int secondesAvantCoupure(DateTime coupure, DateTime maintenantUtc) {
  final int ms = coupure.difference(maintenantUtc.toUtc()).inMilliseconds;
  if (ms <= 0) return 0;
  return (ms + 999) ~/ 1000;
}

/// L'heure du serveur [instantServeur], dite sur l'horloge de cet appareil :
/// la veille qui demande la verification au serveur
/// (`VeilleFermeture.finPorteUtc`) compte sur l'horloge de l'appareil, le
/// chrono sur celle du serveur. Ainsi la demande part a l'heure ou le chrono
/// s'arrete, meme si l'appareil avance ou retarde.
DateTime? heureServeurSurAppareil(
  DateTime? instantServeur,
  DateTime Function() horlogeServeur,
) {
  if (instantServeur == null) return null;
  final Duration ecart = horlogeServeur().toUtc().difference(
    DateTime.now().toUtc(),
  );
  return instantServeur.toUtc().subtract(ecart);
}

/// Le fichier de la cloche : un son synthetise (`tool/salle/cloche_fin.py`),
/// sans aucune source enregistree. MP3 : lu par `just_audio` sur le web
/// (tous les navigateurs), Android et iOS.
const String fichierClocheFin = 'assets/audio/fr/cloche_fin.mp3';

/// La cloche de fin de seance.
abstract interface class JoueurCloche {
  /// Fait sonner la cloche. Rend faux si l'appareil ne l'a pas jouee (le
  /// navigateur refuse un son sans geste, aucune sortie audio) : la salle le
  /// dit alors par l'ecrit, plus longtemps.
  Future<bool> sonner();
}

/// La cloche, jouee par `just_audio`.
class JoueurClocheAudio implements JoueurCloche {
  @override
  Future<bool> sonner() async {
    final AudioPlayer lecteur = AudioPlayer();
    try {
      await lecteur.setAsset(fichierClocheFin);
      // `play` se termine quand la lecture s'arrete ; un refus du navigateur
      // la fait echouer.
      await lecteur.play();
      return true;
    } on Object catch (e) {
      journalDev('cloche de fin de seance non jouee : $e');
      return false;
    } finally {
      unawaited(lecteur.dispose());
    }
  }
}

/// La cloche employee par la salle ; les tests la remplacent.
final Provider<JoueurCloche> joueurClocheProvider = Provider<JoueurCloche>(
  (Ref _) => JoueurClocheAudio(),
);

/// Les seances dont la cloche a deja sonne sur cet appareil, depuis
/// l'ouverture de l'application : une reconnexion, une salle reduite puis
/// rouverte ne la rejouent jamais.
final Provider<Set<String>> clochesSonneesProvider = Provider<Set<String>>(
  (Ref _) => <String>{},
);

/// La salle ([child]) et, par-dessus, en tete, ce que la fin de la seance dit
/// a chacun. Ne recoit aucun toucher : rien n'y est a toucher.
class CoucheFinSeance extends ConsumerStatefulWidget {
  /// Cree la couche.
  const CoucheFinSeance({
    required this.seanceId,
    required this.bornes,
    required this.enseignant,
    required this.child,
    this.actif = true,
    super.key,
  });

  /// La seance de la salle (la cloche ne sonne qu'une fois par seance).
  final String seanceId;

  /// Les bornes que le serveur sert au chrono, ou `null` (rien n'est dit).
  final BornesChrono? bornes;

  /// Vrai chez celui qui conduit la seance : l'avertissement des cinq
  /// minutes, et le compte a rebours en grand.
  final bool enseignant;

  /// Faux hors de la salle (attente, refus, ecran de fin) : rien n'est dit,
  /// la cloche ne sonne pas.
  final bool actif;

  /// La salle.
  final Widget child;

  /// La cle de l'annonce de la fin prevue.
  static const Key cleFinie = ValueKey<String>('fin-seance-finie');

  /// La cle de l'avertissement des cinq minutes (enseignant).
  static const Key cleAvertissement = ValueKey<String>(
    'fin-seance-avertissement',
  );

  /// La cle du compte a rebours.
  static const Key cleCompte = ValueKey<String>('fin-seance-compte');

  /// La cle du compte a rebours en grand (enseignant).
  static const Key cleCompteFort = ValueKey<String>('fin-seance-compte-fort');

  /// La cle de la phrase « La salle se ferme. ».
  static const Key cleCoupure = ValueKey<String>('fin-seance-coupure');

  @override
  ConsumerState<CoucheFinSeance> createState() => _CoucheFinSeanceEtat();
}

class _CoucheFinSeanceEtat extends ConsumerState<CoucheFinSeance>
    with WidgetsBindingObserver {
  Timer? _minuteur;
  DateTime _instant = DateTime.now().toUtc();
  PhaseFinSalle _phase = PhaseFinSalle.avant;
  PhaseFinSalle? _phaseVue;
  DateTime? _finieJusqua;
  DateTime? _avertissementJusqua;
  bool _clocheMuette = false;

  DateTime _maintenant() {
    try {
      return ref.read(horlogeChronoProvider)().toUtc();
    } on Object {
      return DateTime.now().toUtc();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _evaluer();
  }

  @override
  void didUpdateWidget(CoucheFinSeance ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.bornes != widget.bornes ||
        ancien.actif != widget.actif ||
        ancien.seanceId != widget.seanceId) {
      _evaluer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    // Retour d'arriere-plan : un minuteur a pu dormir, tout se relit.
    if (etat == AppLifecycleState.resumed) _evaluer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _minuteur?.cancel();
    super.dispose();
  }

  void _evaluer() {
    _minuteur?.cancel();
    _minuteur = null;
    final BornesChrono? bornes = widget.bornes;
    final DateTime maintenant = _maintenant();
    if (bornes == null || !widget.actif) {
      _maj(maintenant, PhaseFinSalle.avant);
      return;
    }
    final PhaseFinSalle phase = phaseFinSalle(bornes, maintenant);
    final DateTime coupure = heureDeCoupure(bornes);
    final bool finPassee = !maintenant.isBefore(bornes.finPrevueUtc);

    // L'annonce de la fin : au passage de la fin prevue, ou a l'entree dans
    // une salle deja finie (sans la cloche).
    if (finPassee &&
        phase != PhaseFinSalle.coupure &&
        (_phaseVue == null || _phaseVue == PhaseFinSalle.avant)) {
      _finieJusqua = _clocheMuette
          ? coupure.subtract(dureeCompteARebours)
          : maintenant.add(AppMouvement.annonceGesteMaintien * 2);
      if (maintenant.difference(bornes.finPrevueUtc) <= retardClocheTolere) {
        _sonner(coupure);
      }
    }
    // L'avertissement des cinq minutes, chez l'enseignant seulement.
    if (widget.enseignant &&
        phase == PhaseFinSalle.avertissement &&
        _phaseVue != PhaseFinSalle.avertissement) {
      _avertissementJusqua = maintenant.add(maintienAvertissementFin);
    }
    _phaseVue = phase;
    _maj(maintenant, phase);

    // Le prochain moment ou quelque chose change.
    final List<DateTime> prochains = <DateTime>[
      bornes.finPrevueUtc,
      coupure.subtract(avanceAvertissementFin),
      coupure.subtract(dureeCompteARebours),
      coupure,
      ?_finieJusqua,
      ?_avertissementJusqua,
    ].where((DateTime d) => d.isAfter(maintenant)).toList()..sort();
    Duration? attente = prochains.isEmpty
        ? null
        : prochains.first.difference(maintenant);
    if (phase == PhaseFinSalle.compteARebours) {
      // Chaque seconde : jusqu'a la seconde ronde suivante.
      final Duration reste = coupure.difference(maintenant);
      final Duration fraction = reste - Duration(seconds: reste.inSeconds);
      final Duration seconde = fraction > Duration.zero
          ? fraction
          : const Duration(seconds: 1);
      if (attente == null || seconde < attente) attente = seconde;
    }
    if (attente != null) _minuteur = Timer(attente, _evaluer);
  }

  void _maj(DateTime maintenant, PhaseFinSalle phase) {
    if (!mounted) return;
    setState(() {
      _instant = maintenant;
      _phase = phase;
    });
  }

  void _sonner(DateTime coupure) {
    final Set<String> sonnees = ref.read(clochesSonneesProvider);
    if (!sonnees.add(widget.seanceId)) return;
    unawaited(
      ref.read(joueurClocheProvider).sonner().then((bool jouee) {
        if (jouee || !mounted) return;
        // Son refuse : la phrase reste a l'ecran jusqu'au compte a rebours.
        _clocheMuette = true;
        _finieJusqua = coupure.subtract(dureeCompteARebours);
        _evaluer();
      }),
    );
  }

  bool _visible(DateTime? jusqua) =>
      jusqua != null && _instant.isBefore(jusqua);

  Widget? _bandeau(BornesChrono bornes) {
    final t0 = t.salle.finSeance;
    final DateTime coupure = heureDeCoupure(bornes);
    final String heure = DepuisSalle.heure(coupure);
    switch (_phase) {
      case PhaseFinSalle.avant:
        return null;
      case PhaseFinSalle.coupure:
        return BandeauAttention(
          key: CoucheFinSeance.cleCoupure,
          titre: t0.coupureTitre,
          message: '',
          ton: TonEtat.alerte,
        );
      case PhaseFinSalle.compteARebours:
        final int secondes = secondesAvantCoupure(coupure, _instant);
        if (widget.enseignant) {
          return _CompteFort(
            key: CoucheFinSeance.cleCompteFort,
            secondes: secondes,
          );
        }
        return Semantics(
          key: CoucheFinSeance.cleCompte,
          container: true,
          liveRegion: true,
          label: t0.compteSemantique,
          // Les secondes ne sont pas lues une a une : une seule annonce.
          child: ExcludeSemantics(
            child: BandeauAttention(
              titre: LibellesGroupe.insecable(
                t0.compteTitre(secondes: secondes),
              ),
              message: t0.compteClasse,
              ton: TonEtat.avertissement,
            ),
          ),
        );
      case PhaseFinSalle.avertissement:
        if (widget.enseignant && _visible(_avertissementJusqua)) {
          return BandeauAttention(
            key: CoucheFinSeance.cleAvertissement,
            titre: t0.fermeDansCinqTitre,
            message: t0.fermeDansCinq(heure: heure),
            ton: TonEtat.alerte,
          );
        }
        return _finie(heure);
      case PhaseFinSalle.finie:
        return _finie(heure);
    }
  }

  Widget? _finie(String heure) {
    if (!_visible(_finieJusqua)) return null;
    return BandeauAttention(
      key: CoucheFinSeance.cleFinie,
      titre: t.salle.finSeance.finieTitre,
      message: t.salle.finSeance.fermeA(heure: heure),
      ton: TonEtat.accent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final BornesChrono? bornes = widget.bornes;
    final Widget? bandeau = bornes == null || !widget.actif
        ? null
        : _bandeau(bornes);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        PositionedDirectional(
          top: 0,
          start: 0,
          end: 0,
          child: IgnorePointer(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppPage.largeurDialogue,
                    ),
                    // « Reduire les animations » : le bandeau reste, le
                    // mouvement disparait (AppMouvement.duree). Le compte a
                    // rebours garde sa cle : les secondes changent sans
                    // rejouer l'entree.
                    child: AnimatedSwitcher(
                      duration: AppMouvement.duree(
                        context,
                        AppMouvement.deplacementEntree,
                      ),
                      reverseDuration: AppMouvement.duree(
                        context,
                        AppMouvement.deplacementSortie,
                      ),
                      transitionBuilder: entreeParLeHaut,
                      child: bandeau ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Le compte a rebours de l'enseignant : en grand, en tete de la salle, la
/// valeur d'abord (« 0:42 »), puis ce qui va se passer.
class _CompteFort extends StatelessWidget {
  const _CompteFort({required this.secondes, super.key});

  final int secondes;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppColorPair paire = palette.paireDe(TonEtat.alerte);
    final String valeur =
        '${secondes ~/ 60}:${(secondes % 60).toString().padLeft(2, '0')}';
    return Semantics(
      container: true,
      liveRegion: true,
      label: LibellesFinSeance.compteFort(),
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: paire.decoration(borderRadius: AppRadius.arrondiLg),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // La valeur chiffree : toujours de gauche a droite.
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    valeur,
                    textAlign: TextAlign.center,
                    style: paire.applyTo(
                      textes.displayMedium ?? const TextStyle(),
                    ),
                  ),
                ),
                Ecart.vSm,
                TexteSansCoupure(
                  t.salle.finSeance.compteSemantique,
                  textAlign: TextAlign.center,
                  style: paire.applyTo(textes.titleMedium ?? const TextStyle()),
                ),
                Ecart.vXs,
                TexteSansCoupure(
                  t.salle.finSeance.compteEnseignant,
                  textAlign: TextAlign.center,
                  style: paire.applyTo(textes.bodyMedium ?? const TextStyle()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Les phrases lues par le lecteur d'ecran.
abstract final class LibellesFinSeance {
  /// Le compte a rebours de l'enseignant, en une seule annonce.
  static String compteFort() => <String>[
    t.salle.finSeance.compteSemantique,
    t.salle.finSeance.compteEnseignant,
  ].join(' ');
}
