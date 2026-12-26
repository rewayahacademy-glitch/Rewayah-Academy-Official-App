import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/seance_famille/port_seances_famille.dart';
import '../../core/theme/app_delais.dart';

/// L'horloge de l'appareil, **pour mesurer un ecoulement seulement** (les
/// tests la remplacent).
final Provider<DateTime Function()> horlogeAppareilProvider =
    Provider<DateTime Function()>((Ref _) => DateTime.now);

/// Le chronometre de l'appareil, demarre a la reception d'une ancre : il
/// mesure un ecoulement qui ne recule ni ne saute jamais (les tests le
/// remplacent).
final Provider<Stopwatch Function()> chronometreAncreProvider =
    Provider<Stopwatch Function()>(
      (Ref _) =>
          () => Stopwatch()..start(),
    );

/// L'heure du serveur, et l'instant de l'appareil ou la reponse est arrivee.
///
/// FERMETURE-15, revue adverse du 04/12/2026 (A) : l'instant de l'appareil
/// est mesure a la RECEPTION de la reponse, jamais a la premiere lecture par
/// un ecran. Une ancre lue a l'Accueil a 15 h 52 et relue par la salle a
/// 16 h 00 donnait sinon une horloge en retard de huit minutes pour toute la
/// seance (cloche, compte a rebours, sortie, verification).
///
/// Revue finale du 04/12/2026 (point 3) : le temps ecoule depuis la
/// reception se lit sur un chronometre monotone ([chrono], demarre a la
/// reception), jamais sur l'horloge murale. Une remise a l'heure du systeme
/// (+2 min au reveil) faisait sinon sortir l'enseignant deux minutes avant
/// la vraie coupure.
@immutable
class AncreServeur {
  /// Cree l'ancre. Sans [chrono] (ancre construite a la main), l'ecoulement
  /// se lit sur l'horloge de l'appareil.
  const AncreServeur({
    required this.serveurUtc,
    required this.appareil,
    this.chrono,
  });

  /// L'heure du serveur, UTC.
  final DateTime serveurUtc;

  /// L'instant de l'appareil a la reception de la reponse.
  final DateTime appareil;

  /// Le chronometre demarre a la reception de la reponse.
  final Stopwatch? chrono;

  /// L'avance de l'horloge de l'appareil sur le chronometre au-dela de
  /// laquelle l'horloge de l'appareil est suivie.
  static const Duration toleranceVeille = Duration(seconds: 2);

  /// Le temps ecoule depuis la reception : le chronometre, sinon l'horloge
  /// de l'appareil a l'instant [appareilMaintenant].
  ///
  /// Revue finale du 04/12 (arbitrage de 04:35, point 1) : le chronometre
  /// ne compte pas la veille (iOS Safari, ecran verrouille de 16 h 05 a
  /// 16 h 09 : quatre minutes de retard). Quand l'horloge de l'appareil a
  /// avance de plus de [toleranceVeille] de plus que lui, elle est suivie,
  /// en attendant la nouvelle mesure (relue au retour au premier plan) ;
  /// une horloge qui recule ne fait jamais reculer l'heure lue.
  Duration depuisReception(DateTime appareilMaintenant) {
    final Duration murale = appareilMaintenant.difference(appareil);
    final Stopwatch? c = chrono;
    if (c == null) return murale;
    final Duration mesure = c.elapsed;
    return murale - mesure > toleranceVeille ? murale : mesure;
  }

  /// Vrai quand l'heure lue a [appareilMaintenant] suit l'horloge de
  /// l'appareil plutot que le chronometre (veille, ou horloge de l'appareil
  /// avancee a la main). Revue adverse finale du 04/12/2026 (point 2) : il
  /// faut alors relire l'heure du serveur, et d'ici la, aucune sortie locale
  /// anticipee ; la coupure du serveur fait foi.
  bool suitLHorlogeMurale(DateTime appareilMaintenant) {
    final Stopwatch? c = chrono;
    if (c == null) return false;
    return appareilMaintenant.difference(appareil) - c.elapsed >
        toleranceVeille;
  }

  /// L'heure du serveur a l'instant [appareilMaintenant] de l'appareil.
  DateTime a(DateTime appareilMaintenant) =>
      serveurUtc.add(depuisReception(appareilMaintenant));
}

/// La liaison de l'application, ou `null` (test sans liaison).
WidgetsBinding? _liaison() {
  try {
    return WidgetsBinding.instance;
  } on Object {
    return null;
  }
}

/// La derniere ancre valable et le nombre d'echecs de relecture qui l'ont
/// suivie, pour tout le conteneur.
class _MemoireAncre {
  AncreServeur? derniere;
  int echecs = 0;
}

final Provider<_MemoireAncre> _memoireAncreProvider = Provider<_MemoireAncre>(
  (Ref _) => _MemoireAncre(),
);

/// L'attente avant la relecture qui suit [echecs] echecs : le double a
/// chaque fois, de [AppDelais.relectureAncreMin] a
/// [AppDelais.relectureAncreMax].
Duration attenteRelectureAncre(int echecs) {
  Duration attente = AppDelais.relectureAncreMin;
  for (int i = 1; i < echecs && attente < AppDelais.relectureAncreMax; i++) {
    attente *= 2;
  }
  return attente > AppDelais.relectureAncreMax
      ? AppDelais.relectureAncreMax
      : attente;
}

/// L'heure du serveur lue une fois (`maintenant_serveur()`, contrat K2), avec
/// l'instant de sa reception ; `null` quand aucune horloge serveur n'a jamais
/// repondu.
///
/// Revue adverse finale du 04/12/2026 (point 1) : une relecture qui echoue
/// (retour au premier plan, saut de l'horloge) garde l'ancre precedente,
/// jamais `null` quand une ancre valable existe, puis relit l'heure du
/// serveur avec un recul borne ([attenteRelectureAncre]) ; une premiere
/// lecture en echec rend `null` et se relit de meme (second passage, 1).
final FutureProvider<AncreServeur?> ancreServeurMesureeProvider =
    FutureProvider<AncreServeur?>((Ref ref) async {
      final DateTime Function() appareil = ref.watch(horlogeAppareilProvider);
      final Stopwatch Function() chronometre = ref.watch(
        chronometreAncreProvider,
      );
      // Pour tous les ecrans qui la lisent : salle, salle reduite, Accueil.
      if (_liaison() != null) {
        final AppLifecycleListener veille = AppLifecycleListener(
          onResume: ref.invalidateSelf,
        );
        ref.onDispose(veille.dispose);
      }
      final _MemoireAncre memoire = ref.read(_memoireAncreProvider);
      try {
        final DateTime serveur =
            (await ref.watch(portSeancesFamilleProvider).maintenantServeurUtc())
                .toUtc();
        final AncreServeur ancre = AncreServeur(
          serveurUtc: serveur,
          appareil: appareil(),
          chrono: chronometre(),
        );
        memoire
          ..derniere = ancre
          ..echecs = 0;
        return ancre;
      } on Object {
        // Revue adverse finale du 04/12, second passage (point 1) : la
        // premiere lecture aussi se relit avec le recul borne (un enseignant,
        // la direction ou un remplacant qui ne passe pas par l'Accueil) ;
        // d'ici la, l'horloge de l'appareil, et aucune sortie locale.
        final AncreServeur? precedente = memoire.derniere;
        memoire.echecs++;
        final Timer relecture = Timer(
          attenteRelectureAncre(memoire.echecs),
          ref.invalidateSelf,
        );
        ref.onDispose(relecture.cancel);
        return precedente;
      }
    });

/// L'instant serveur lu a l'ouverture d'un ecran de seance (`maintenant_serveur()`,
/// contrat K2), ou `null` quand aucune horloge serveur ne repond.
///
/// `null` n'est pas une panne : chaque seance passe alors en
/// `horaireIncertain`, sans « Salle ouverte » ni compte a rebours affirme.
/// **Jamais `DateTime.now()` a sa place.** Lu par l'Accueil et par la Classe.
/// Pour relire l'heure du serveur, invalider [ancreServeurMesureeProvider].
final FutureProvider<DateTime?> ancreServeurProvider =
    FutureProvider<DateTime?>(
      (Ref ref) async =>
          (await ref.watch(ancreServeurMesureeProvider.future))?.serveurUtc,
    );

/// L'instant serveur courant d'un ecran qui affiche un compte a rebours :
/// l'ancre lue une fois ([ancreServeurProvider]), avancee du temps ecoule sur
/// l'horloge de l'appareil depuis cette lecture, et une reconstruction toutes
/// les trente secondes.
///
/// Partage par l'Accueil et la Classe : deux ecrans qui calculeraient l'instant
/// chacun a sa facon finiraient par ne plus dire la meme chose de la meme
/// seance.
///
/// ponytail: une seule lecture de l'horloge serveur par ouverture d'ecran ;
/// plafond : une derive de l'horloge de l'appareil pendant une tres longue
/// ouverture. Relire l'ancre periodiquement si cela se mesure.
mixin AncreHorlogeServeur<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  /// La cadence de rafraichissement : 5 s, pour que l'attente change de phase
  /// presque en meme temps que le chrono (30 s avant : un bouton restait actif
  /// jusqu'a 30 s apres la fin).
  static const Duration cadence = Duration(seconds: 5);

  Timer? _minuteur;
  DateTime? _ancre;
  DateTime? _appareilALAncre;
  Stopwatch? _chrono;

  /// L'horloge de l'appareil, **pour mesurer un ecoulement seulement**.
  DateTime Function() get horlogeAppareil;

  @override
  void initState() {
    super.initState();
    _minuteur = Timer.periodic(cadence, (Timer _) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  /// L'instant serveur courant, `null` sans horloge serveur.
  ///
  /// Sous une [HorlogeServeurPartagee] (la coquille du tuteur), c'est le sien :
  /// l'Accueil, la Classe et le halo vert du cercle Compte lisent alors le
  /// meme instant et changent ensemble (NAV-REFONTE 2b, garde-cap : jamais
  /// « salle ouverte » sur le cercle sans le bouton, ni l'inverse).
  DateTime? maintenantServeur() {
    final _PorteeHorlogeServeur? partagee = context
        .dependOnInheritedWidgetOfExactType<_PorteeHorlogeServeur>();
    if (partagee != null) return partagee.instant;
    final DateTime? ancre = ref.watch(ancreServeurProvider).value;
    if (ancre == null) {
      return null;
    }
    if (_ancre != ancre || _appareilALAncre == null) {
      _ancre = ancre;
      // Revue adverse du 04/12 (A) : le temps ecoule depuis la RECEPTION de
      // l'ancre est retranche, pour qu'un ecran ouvert plus tard ne lise pas
      // une heure en retard.
      final AncreServeur? mesure = ref.read(ancreServeurMesureeProvider).value;
      final Duration depuisReception =
          mesure != null && mesure.serveurUtc == ancre
          ? mesure.depuisReception(ref.read(horlogeAppareilProvider)())
          : Duration.zero;
      _chrono = mesure?.serveurUtc == ancre ? mesure?.chrono : null;
      _appareilALAncre = horlogeAppareil().subtract(
        depuisReception.isNegative ? Duration.zero : depuisReception,
      );
    }
    // Le chronometre, jamais l'horloge murale quand elle recule ou saute de peu
    // ([AncreServeur.depuisReception]).
    return AncreServeur(
      serveurUtc: ancre,
      appareil: _appareilALAncre!,
      chrono: _chrono,
    ).a(horlogeAppareil());
  }
}

/// L'instant serveur de toute une coquille, lu une fois et avance d'un seul
/// minuteur : les ecrans dessous ([AncreHorlogeServeur]) et le halo du cercle
/// Compte lisent le meme instant, au meme battement.
class HorlogeServeurPartagee extends ConsumerStatefulWidget {
  /// Cree l'horloge partagee.
  const HorlogeServeurPartagee({
    required this.child,
    this.horlogeAppareil = DateTime.now,
    super.key,
  });

  /// La coquille.
  final Widget child;

  /// L'horloge de l'appareil, pour mesurer un ecoulement seulement.
  final DateTime Function() horlogeAppareil;

  @override
  ConsumerState<HorlogeServeurPartagee> createState() =>
      _EtatHorlogeServeurPartagee();
}

class _EtatHorlogeServeurPartagee extends ConsumerState<HorlogeServeurPartagee>
    with AncreHorlogeServeur<HorlogeServeurPartagee> {
  @override
  DateTime Function() get horlogeAppareil => widget.horlogeAppareil;

  @override
  Widget build(BuildContext context) =>
      _PorteeHorlogeServeur(instant: maintenantServeur(), child: widget.child);
}

class _PorteeHorlogeServeur extends InheritedWidget {
  const _PorteeHorlogeServeur({required this.instant, required super.child});

  final DateTime? instant;

  @override
  bool updateShouldNotify(_PorteeHorlogeServeur ancien) =>
      ancien.instant != instant;
}
