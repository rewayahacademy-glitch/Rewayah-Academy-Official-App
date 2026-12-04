// FERMETURE-15 (directeur, 03/12/2026) : la fin de la seance, dite a toute la
// salle, sur la meme heure que le chrono et que la coupure du serveur.
//
// Ses mots : « Il faut que le chrono et la coupure coincident. Mais avant la
// coupure, il faut peut-etre un compte a rebours ou bien un signal fort pour
// signaler a l'enseignant que c'est bon. Il faut aussi la cloche qui sonne.
// On l'a promis sur le guide des enseignants. Il faut une cloche qui sonne
// apres la fin de seance pour toutes les parties. »
//
// **Une seule horloge.** L'heure de la coupure et la fin prevue viennent de
// la reponse du serveur qui ouvre la salle (`coupure_a`, `fin_prevue_a` de
// `create-room-token`, lus dans `AccesSalle`), pour LA seance, avec ou sans
// Classe ; l'heure se lit sur l'horloge du chrono (`horlogeChronoProvider`,
// l'heure du serveur lue a l'ouverture). Revue du pilote du 04/12/2026
// (point 2) : tant que l'heure de la coupure n'est pas servie, ni
// avertissement ni compte a rebours, jamais une valeur de repli :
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
import 'dart:convert';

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
import '../../core/video/video_session_provider.dart' show AccesSalle;
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/status_pill.dart';
import '../inscription/questionnaire/memoire_appareil.dart';
import '../salle_seance/annonce_geste.dart' show entreeParLeHaut;
import '../salle_seance/chrono_salle.dart'
    show heureServeurConnueProvider, horlogeChronoProvider;
import '../salle_seance/depuis_salle.dart';
import '../salle_seance/zone_protegee.dart';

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
/// plus tard apres la fin prevue (entree tardive) ne la joue pas. Dans ces
/// dix secondes, une reconnexion ou un rechargement ne la rejouent pas non
/// plus : la marque de la seance est gardee sur l'appareil
/// ([memoireClochesProvider], revue adverse du 04/12, J).
const Duration retardClocheTolere = Duration(seconds: 10);

/// Le temps pendant lequel l'enseignant lit l'avertissement des cinq minutes.
const Duration maintienAvertissementFin = Duration(seconds: 30);

/// Le temps laisse au serveur apres l'heure de la coupure avant que la salle
/// se quitte d'elle-meme (revue du pilote du 04/12/2026, point 4 : hors ligne
/// a la coupure, « La salle se ferme. » restait a l'ecran pour toujours).
const Duration margeCoupureLocale = Duration(seconds: 5);

/// La fin d'une seance, vue de la salle : la fin prevue, et l'heure de la
/// coupure quand le serveur l'a servie.
@immutable
class FinDeSalle {
  /// Cree la fin.
  const FinDeSalle({required this.finPrevueUtc, this.coupureUtc});

  /// La fin et la coupure de bornes deja completes (tests, captures).
  factory FinDeSalle.depuisBornes(BornesChrono bornes) => FinDeSalle(
    finPrevueUtc: bornes.finPrevueUtc,
    coupureUtc: bornes.finDepassementUtc,
  );

  /// La fin prevue (heure du serveur, UTC) : la cloche y sonne.
  final DateTime finPrevueUtc;

  /// L'heure de la coupure (fin prevue + depassement autorise de la seance,
  /// heure du serveur, UTC), ou `null` tant que le serveur ne l'a pas servie :
  /// ni avertissement, ni compte a rebours, ni coupure locale.
  final DateTime? coupureUtc;

  @override
  bool operator ==(Object other) =>
      other is FinDeSalle &&
      other.finPrevueUtc == finPrevueUtc &&
      other.coupureUtc == coupureUtc;

  @override
  int get hashCode => Object.hash(finPrevueUtc, coupureUtc);
}

/// La fin de la salle : la coupure vient **seulement** du serveur qui a ouvert
/// la salle ([acces], `coupure_a`) ; la fin prevue, de lui, ou a defaut des
/// bornes du chrono. `null` quand aucune fin prevue n'est connue.
FinDeSalle? finDeSalle({AccesSalle? acces, BornesChrono? bornes}) {
  final DateTime? fin = acces?.finPrevueUtc ?? bornes?.finPrevueUtc;
  if (fin == null) return null;
  return FinDeSalle(finPrevueUtc: fin.toUtc(), coupureUtc: acces?.coupureUtc);
}

/// Les bornes du chrono, alignees sur la seance que le serveur vient de
/// servir : quand [acces] porte la fin prevue et l'heure de la coupure, le
/// chrono s'arrete a cette heure-la, et non sur le reglage de la Classe (ni
/// sur une valeur de repli quand ce reglage n'est pas lu).
BornesChrono? bornesDuChrono(BornesChrono? lues, AccesSalle? acces) {
  final DateTime? fin = acces?.finPrevueUtc;
  final DateTime? coupure = acces?.coupureUtc;
  if (lues == null || fin == null || coupure == null) return lues;
  if (coupure.isBefore(fin) || fin.isBefore(lues.debutUtc)) return lues;
  return BornesChrono(
    debutUtc: lues.debutUtc,
    finPrevueUtc: fin.toUtc(),
    depassementMax: coupure.difference(fin),
  );
}

/// La phase de la fin de seance a l'instant [maintenantUtc]. Les phases se
/// lisent depuis l'heure de la coupure, puis depuis la fin prevue : avec un
/// depassement de moins de cinq minutes, l'avertissement commence avant la
/// fin prevue. Sans heure de coupure : seulement avant ou finie.
PhaseFinSalle phaseFinSalle(FinDeSalle fin, DateTime maintenantUtc) {
  final DateTime? coupure = fin.coupureUtc;
  final DateTime m = maintenantUtc.toUtc();
  if (coupure != null) {
    if (!m.isBefore(coupure)) return PhaseFinSalle.coupure;
    if (!m.isBefore(coupure.subtract(dureeCompteARebours))) {
      return PhaseFinSalle.compteARebours;
    }
    if (!m.isBefore(coupure.subtract(avanceAvertissementFin))) {
      return PhaseFinSalle.avertissement;
    }
  }
  if (!m.isBefore(fin.finPrevueUtc)) return PhaseFinSalle.finie;
  return PhaseFinSalle.avant;
}

/// Les secondes qui restent avant [coupure], arrondies au-dessus (jamais
/// moins de zero).
int secondesAvantCoupure(DateTime coupure, DateTime maintenantUtc) {
  final int ms = coupure.difference(maintenantUtc.toUtc()).inMilliseconds;
  if (ms <= 0) return 0;
  return (ms + 999) ~/ 1000;
}

/// Le titre de l'avertissement de l'enseignant : le temps qui reste vraiment
/// avant [coupure], en minutes arrondies au-dessus, ou « moins d'une minute ».
/// Revue adverse du 04/12 (E) : jamais « 5 minutes » fige (apres un
/// rechargement a coupure - 2 min, la phrase etait fausse).
String titreFermeDans(DateTime coupure, DateTime maintenantUtc) {
  final int secondes = secondesAvantCoupure(coupure, maintenantUtc);
  if (secondes < 60) return t.salle.finSeance.fermeDansMoinsUneMinute;
  return t.salle.finSeance.fermeDansTitre(n: (secondes + 59) ~/ 60);
}

/// L'instant ou [titreFermeDans] change de valeur apres [maintenantUtc], ou
/// `null` (moins d'une minute : il ne change plus).
DateTime? prochaineMinuteAvantCoupure(
  DateTime coupure,
  DateTime maintenantUtc,
) {
  final int secondes = secondesAvantCoupure(coupure, maintenantUtc);
  if (secondes < 60) return null;
  final int minutes = (secondes + 59) ~/ 60;
  return coupure.subtract(Duration(minutes: minutes - 1));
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

/// La marque, gardee sur l'appareil, des seances dont la cloche a sonne :
/// revue adverse du 04/12 (J, arbitrage : une fois par seance, meme apres un
/// rechargement de la page dans les dix secondes qui suivent la fin).
abstract interface class MemoireCloches {
  /// Vrai si la cloche de [seanceId] a deja sonne sur cet appareil.
  bool dejaSonnee(String seanceId);

  /// Note que la cloche de [seanceId] a sonne a [maintenant] ; les marques
  /// de plus de [MemoireClochesAppareil.garde] sont effacees.
  void noter(String seanceId, DateTime maintenant);
}

/// Les marques dans la memoire de l'appareil (`localStorage` sur le web,
/// celle de l'application ailleurs : `memoire_appareil.dart`), sous une
/// seule cle : `{ seance: instant UTC }`.
class MemoireClochesAppareil implements MemoireCloches {
  /// Cree la memoire ; [lire] et [ecrire] : le stockage (tests).
  MemoireClochesAppareil({
    String? Function(String clef)? lire,
    void Function(String clef, String valeur)? ecrire,
  }) : _lire = lire ?? lireMemoireAppareil,
       _ecrire = ecrire ?? ecrireMemoireAppareil;

  /// La cle de stockage.
  static const String cle = 'rewayah.salle.cloches_sonnees';

  /// Au-dela, une marque est effacee.
  static const Duration garde = Duration(days: 2);

  final String? Function(String clef) _lire;
  final void Function(String clef, String valeur) _ecrire;

  Map<String, String> _marques() {
    try {
      final Object? brut = jsonDecode(_lire(cle) ?? '{}');
      if (brut is! Map) return <String, String>{};
      return <String, String>{
        for (final MapEntry<Object?, Object?> e in brut.entries)
          if (e.key is String && e.value is String)
            e.key! as String: e.value! as String,
      };
    } on Object {
      return <String, String>{};
    }
  }

  @override
  bool dejaSonnee(String seanceId) => _marques().containsKey(seanceId);

  @override
  void noter(String seanceId, DateTime maintenant) {
    final DateTime limite = maintenant.toUtc().subtract(garde);
    final Map<String, String> marques = _marques()
      ..removeWhere((String _, String quand) {
        final DateTime? d = DateTime.tryParse(quand);
        return d == null || d.isBefore(limite);
      });
    marques[seanceId] = maintenant.toUtc().toIso8601String();
    try {
      _ecrire(cle, jsonEncode(marques));
    } on Object catch (e) {
      journalDev('marque de la cloche non gardee : $e');
    }
  }
}

/// La memoire des cloches employee par la salle ; les tests la remplacent.
final Provider<MemoireCloches> memoireClochesProvider =
    Provider<MemoireCloches>((Ref _) => MemoireClochesAppareil());

/// La salle ([child]) et, par-dessus, en tete, ce que la fin de la seance dit
/// a chacun. Ne recoit aucun toucher : rien n'y est a toucher.
class CoucheFinSeance extends ConsumerStatefulWidget {
  /// Cree la couche.
  const CoucheFinSeance({
    required this.seanceId,
    required this.fin,
    required this.enseignant,
    required this.child,
    this.actif = true,
    this.surCoupure,
    super.key,
  });

  /// La seance de la salle (la cloche ne sonne qu'une fois par seance).
  final String seanceId;

  /// La fin prevue et l'heure de la coupure servies par le serveur
  /// ([finDeSalle]), ou `null` (rien n'est dit).
  final FinDeSalle? fin;

  /// Vrai chez celui qui conduit la seance (capacite `can_moderate`, jamais
  /// le role) : l'avertissement des cinq minutes, et le compte a rebours en
  /// grand.
  final bool enseignant;

  /// Appele une fois, [margeCoupureLocale] apres l'heure de la coupure, si la
  /// salle est encore la (reseau coupe, serveur muet) : la salle se quitte
  /// d'elle-meme et l'ecran de fin prend la main. Revue adverse du 04/12
  /// (B, arbitrage) : seulement avec une heure du serveur
  /// ([heureServeurConnueProvider]) ; sans elle, l'horloge de l'appareil
  /// pourrait faire sortir avant la coupure, et seuls la verification et la
  /// coupure du serveur font foi.
  final VoidCallback? surCoupure;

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

  /// La fin prevue deja annoncee (« La seance est finie. »), une fois.
  bool _finieAnnoncee = false;

  /// La coupure locale deja demandee, une fois.
  bool _coupureDemandee = false;

  /// FERMETURE-15 (D) : l'en-tete et le chrono de la salle se declarent ici ;
  /// le bandeau se pose sous leur bas ([_basZones]), jamais dessus.
  final RegistreZonesProtegees _zones = RegistreZonesProtegees();
  double? _basZones;
  bool _mesureDemandee = false;

  /// Relit le bas de l'en-tete et du chrono apres la mise en page.
  void _demanderMesure() {
    if (_mesureDemandee) return;
    _mesureDemandee = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      _mesureDemandee = false;
      if (!mounted) return;
      final RenderObject? repere = context.findRenderObject();
      if (repere is! RenderBox) return;
      final double? bas = _zones.basDesZones(repere);
      if (bas != _basZones) setState(() => _basZones = bas);
    });
  }

  bool _heureServeurConnue() {
    try {
      return ref.read(heureServeurConnueProvider);
    } on Object {
      return false;
    }
  }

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
    // Revue adverse du 04/12 (B) : l'heure du serveur qui arrive ou change
    // relance l'evaluation ; la cloche et le compte a rebours suivent alors
    // la meme horloge que le chrono.
    ref
      ..listenManual<DateTime Function()>(
        horlogeChronoProvider,
        (DateTime Function()? _, DateTime Function() _) => _evaluer(),
      )
      ..listenManual<bool>(
        heureServeurConnueProvider,
        (bool? _, bool _) => _evaluer(),
      );
    _evaluer();
  }

  @override
  void didUpdateWidget(CoucheFinSeance ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.seanceId != widget.seanceId) {
      _finieAnnoncee = false;
      _coupureDemandee = false;
      _phaseVue = null;
    }
    if (ancien.fin != widget.fin ||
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
    final FinDeSalle? fin = widget.fin;
    final DateTime maintenant = _maintenant();
    if (fin == null || !widget.actif) {
      _maj(maintenant, PhaseFinSalle.avant);
      return;
    }
    final PhaseFinSalle phase = phaseFinSalle(fin, maintenant);
    final DateTime? coupure = fin.coupureUtc;
    final bool finPassee = !maintenant.isBefore(fin.finPrevueUtc);

    // Revue du pilote du 04/12/2026 (point 1) : la cloche sonne une fois a
    // la fin prevue QUELLE QUE SOIT la phase (un depassement de moins de
    // cinq minutes met deja la salle en avertissement ; sans depassement, la
    // fin prevue est la coupure). L'annonce ecrite de la fin aussi : au
    // passage de la fin prevue, ou a l'entree dans une salle deja finie
    // (sans la cloche).
    if (finPassee && !_finieAnnoncee) {
      _finieAnnoncee = true;
      _finieJusqua = _jusquAuCompte(
        maintenant.add(AppMouvement.annonceGesteMaintien * 2),
        coupure,
      );
      if (maintenant.difference(fin.finPrevueUtc) <= retardClocheTolere) {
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

    // Point 4 : l'heure de la coupure est passee depuis la marge et la salle
    // est encore la (reseau coupe, serveur muet) : elle se quitte
    // d'elle-meme, une fois.
    final bool heureServeur = _heureServeurConnue();
    final DateTime? coupureLocale = heureServeur
        ? coupure?.add(margeCoupureLocale)
        : null;
    if (coupureLocale != null &&
        !maintenant.isBefore(coupureLocale) &&
        !_coupureDemandee) {
      _coupureDemandee = true;
      final VoidCallback? surCoupure = widget.surCoupure;
      if (surCoupure != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.actif) surCoupure();
        });
      }
    }

    // Le prochain moment ou quelque chose change.
    final List<DateTime> prochains = <DateTime>[
      fin.finPrevueUtc,
      if (coupure != null) ...<DateTime>[
        coupure.subtract(avanceAvertissementFin),
        coupure.subtract(dureeCompteARebours),
        coupure,
      ],
      ?coupureLocale,
      ?_finieJusqua,
      ?_avertissementJusqua,
      // E : le temps restant de l'avertissement change a la minute.
      if (coupure != null &&
          widget.enseignant &&
          phase == PhaseFinSalle.avertissement &&
          _avertissementJusqua != null)
        ?prochaineMinuteAvantCoupure(coupure, maintenant),
    ].where((DateTime d) => d.isAfter(maintenant)).toList()..sort();
    Duration? attente = prochains.isEmpty
        ? null
        : prochains.first.difference(maintenant);
    if (phase == PhaseFinSalle.compteARebours && coupure != null) {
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

  /// La phrase de la fin reste jusqu'a [jusqua], ou, cloche muette, jusqu'au
  /// compte a rebours (sans heure de coupure : toujours).
  DateTime? _jusquAuCompte(DateTime jusqua, DateTime? coupure) {
    if (!_clocheMuette) return jusqua;
    return coupure?.subtract(dureeCompteARebours);
  }

  void _sonner(DateTime? coupure) {
    final Set<String> sonnees = ref.read(clochesSonneesProvider);
    final MemoireCloches memoire = ref.read(memoireClochesProvider);
    // J : la marque de l'appareil survit a un rechargement de la page.
    if (memoire.dejaSonnee(widget.seanceId) || !sonnees.add(widget.seanceId)) {
      return;
    }
    memoire.noter(widget.seanceId, _maintenant());
    unawaited(
      ref.read(joueurClocheProvider).sonner().then((bool jouee) {
        if (jouee || !mounted) return;
        // Son refuse : la phrase reste a l'ecran jusqu'au compte a rebours.
        _clocheMuette = true;
        _finieJusqua = coupure?.subtract(dureeCompteARebours);
        _evaluer();
      }),
    );
  }

  /// Visible jusqu'a [jusqua] ; sans limite (cloche muette et coupure
  /// inconnue), toujours, une fois l'annonce faite.
  bool _visible(DateTime? jusqua) =>
      jusqua == null ? _clocheMuette : _instant.isBefore(jusqua);

  Widget? _bandeau(FinDeSalle fin) {
    final t0 = t.salle.finSeance;
    final DateTime? coupure = fin.coupureUtc;
    final String? heure = coupure == null ? null : DepuisSalle.heure(coupure);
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
        final int secondes = coupure == null
            ? 0
            : secondesAvantCoupure(coupure, _instant);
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
              titre: LibellesGroupe.insecable(t0.compteTitre(n: secondes)),
              message: t0.compteClasse,
              ton: TonEtat.avertissement,
            ),
          ),
        );
      case PhaseFinSalle.avertissement:
        if (widget.enseignant &&
            heure != null &&
            _avertissementJusqua != null &&
            _instant.isBefore(_avertissementJusqua!)) {
          return BandeauAttention(
            key: CoucheFinSeance.cleAvertissement,
            titre: titreFermeDans(coupure!, _instant),
            message: t0.fermeDansCinq(heure: heure),
            ton: TonEtat.alerte,
          );
        }
        return _finie(heure);
      case PhaseFinSalle.finie:
        return _finie(heure);
    }
  }

  Widget? _finie(String? heure) {
    if (!_finieAnnoncee || !_visible(_finieJusqua)) return null;
    return BandeauAttention(
      key: CoucheFinSeance.cleFinie,
      titre: t.salle.finSeance.finieTitre,
      // Sans heure de coupure servie, aucune heure n'est promise.
      message: heure == null ? '' : t.salle.finSeance.fermeA(heure: heure),
      ton: TonEtat.accent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final FinDeSalle? fin = widget.fin;
    final Widget? bandeau = fin == null || !widget.actif ? null : _bandeau(fin);
    _demanderMesure();
    final double? basZones = _basZones;
    return PorteeZonesProtegees(
      registre: _zones,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          widget.child,
          PositionedDirectional(
            // Sous l'en-tete et le chrono de la salle quand ils sont poses ;
            // sinon (salle agrandie, sans en-tete) en haut, comme avant.
            top: basZones == null
                ? 0
                : basZones + AppSpacing.sm - AppSpacing.lg,
            start: 0,
            end: 0,
            child: IgnorePointer(
              child: SafeArea(
                top: basZones == null,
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
      ),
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
