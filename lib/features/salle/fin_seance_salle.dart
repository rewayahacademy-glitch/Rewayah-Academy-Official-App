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
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/observabilite/journal_dev.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart' show LibellesGroupe;
import '../../core/tc_horloge/chrono_seance.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/video_session_provider.dart' show AccesSalle;
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/cadre_visage.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/status_pill.dart';
import '../inscription/questionnaire/memoire_appareil.dart';
import '../salle_seance/annonce_geste.dart' show entreeParLeHaut;
import '../salle_seance/chrono_salle.dart'
    show
        heureConfirmeeProvider,
        heureServeurConnueProvider,
        horlogeChronoProvider,
        sortieLocalePermiseProvider;
import '../salle_seance/depuis_salle.dart';
import '../salle_seance/zone_protegee.dart';
import 'pilote_fin_seance.dart';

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
///
/// S09 (10/12/2026) : quand le serveur n'a pas servi `coupure_a`, la coupure
/// n'etait JAMAIS connue (ni avertissement, ni compte a rebours, ni sortie
/// locale) et la salle restait ouverte apres la fin. [depassementLu] est le
/// depassement REGLE par la direction pour la Classe (`horloge_classe`, lu, jamais
/// une valeur de repli) : la coupure est alors fin prevue + ce depassement,
/// la regle qui existe deja. Sans lui, rien n'est suppose.
FinDeSalle? finDeSalle({
  AccesSalle? acces,
  BornesChrono? bornes,
  Duration? depassementLu,
}) {
  final DateTime? fin = acces?.finPrevueUtc ?? bornes?.finPrevueUtc;
  if (fin == null) return null;
  final DateTime? coupure =
      acces?.coupureUtc ??
      (depassementLu == null ? null : fin.toUtc().add(depassementLu));
  return FinDeSalle(finPrevueUtc: fin.toUtc(), coupureUtc: coupure);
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

  /// Revue adverse finale du 04/12, second passage (point 8) : vrai si la
  /// salle de [seanceId] a ete tenue sur cet appareil avant la fin prevue
  /// (une page rechargee ou une reconnexion juste avant la fin sonne encore
  /// la cloche, comme qui n'a jamais quitte la salle).
  bool presentAvantFin(String seanceId);

  /// Note que la salle de [seanceId] est tenue avant la fin prevue.
  void noterPresent(String seanceId, DateTime maintenant);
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

  /// La cle des seances tenues avant leur fin prevue (second passage, 8).
  static const String clePresents = 'rewayah.salle.presents_avant_fin';

  /// Au-dela, une marque est effacee.
  static const Duration garde = Duration(days: 2);

  final String? Function(String clef) _lire;
  final void Function(String clef, String valeur) _ecrire;

  Map<String, String> _marques([String sous = cle]) {
    try {
      final Object? brut = jsonDecode(_lire(sous) ?? '{}');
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
  void noter(String seanceId, DateTime maintenant) =>
      _marquer(cle, seanceId, maintenant);

  @override
  bool presentAvantFin(String seanceId) =>
      _marques(clePresents).containsKey(seanceId);

  @override
  void noterPresent(String seanceId, DateTime maintenant) =>
      _marquer(clePresents, seanceId, maintenant);

  void _marquer(String sous, String seanceId, DateTime maintenant) {
    final DateTime limite = maintenant.toUtc().subtract(garde);
    final Map<String, String> marques = _marques(sous)
      ..removeWhere((String _, String quand) {
        final DateTime? d = DateTime.tryParse(quand);
        return d == null || d.isBefore(limite);
      });
    marques[seanceId] = maintenant.toUtc().toIso8601String();
    try {
      _ecrire(sous, jsonEncode(marques));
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
    this.pilote,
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

  /// Revue finale du 04/12 (point 1) : le pilote de la fin tenu par l'appel
  /// (`SeanceVivante.finSeance`) ; la couche ne fait que l'afficher, et la
  /// fin continue salle reduite. `null` (demonstration, tests de la couche
  /// seule) : la couche tient le sien.
  final PiloteFinSeance? pilote;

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

  /// La cle du lien « Entendre la cloche » (son refuse).
  static const Key cleEntendreCloche = ValueKey<String>(
    'fin-seance-entendre-cloche',
  );

  /// La cle de la phrase « La salle se ferme. ».
  static const Key cleCoupure = ValueKey<String>('fin-seance-coupure');

  @override
  ConsumerState<CoucheFinSeance> createState() => _CoucheFinSeanceEtat();
}

class _CoucheFinSeanceEtat extends ConsumerState<CoucheFinSeance> {
  /// Le pilote de la fin : celui de l'appel ([CoucheFinSeance.pilote]), sinon
  /// un pilote propre a cette couche (demonstration, tests), libere avec
  /// elle.
  PiloteFinSeance? _propre;
  late PiloteFinSeance _pilote;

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
      double? bas = _zones.basDesZones(repere);
      // Arbitrage du 04/12, 04:35 (point 2) : au telephone, la phrase de la
      // fin ne recouvre aucun visage. Arbitrage de 05:20 (b) : elle se loge
      // dans la place reservee sous l'en-tete ([ReserveFinSeance]), au-dessus
      // des visages et du contenu ; sans cette place (salle sans en-tete),
      // elle se pose sous les visages du haut de la salle, comme avant.
      if (_telephone && !_zones.aUneReserve) {
        final double? tuiles = _basDesVisages(repere);
        if (tuiles != null && (bas == null || tuiles > bas)) bas = tuiles;
      }
      // Revue adverse finale du 04/12 (point 5) : sur tablette et
      // ordinateur, le bandeau se loge dans sa place reservee au-dessus du
      // contenu (sous l'en-tete, ou en tete de la colonne du contenu de la
      // vraie salle), jamais sur la lecon. Second passage (point 3) : au
      // telephone aussi. Les visages de la vraie salle sont des zones
      // protegees : sous leur bas, le bandeau tombait sur la barre des
      // commandes de l'eleve (capture reelle_cloche_412).
      if (_zones.aUneReserve) {
        bas = _zones.hautDeLaReserve(repere) ?? bas;
      }
      if (bas != _basZones) setState(() => _basZones = bas);
      _majReserve();
    });
  }

  /// Le bandeau de fin, mesure pour la place qu'il reserve au telephone.
  final GlobalKey _cleBandeau = GlobalKey();

  /// Vrai quand un bandeau est a montrer.
  bool _bandeauVisible = false;

  /// Arbitrage du pilote du 04/12, 05:20 (b) : au telephone, la place sous
  /// l'en-tete vaut la hauteur du bandeau et ses deux marges tant qu'il est
  /// visible, 0 sinon. Revue adverse finale du 04/12 (point 5) : sur
  /// tablette et ordinateur de meme, la carte du compte a rebours ne couvre
  /// plus le contenu de la lecon.
  void _majReserve() {
    double voulu = 0;
    if (_bandeauVisible && _zones.aUneReserve) {
      final RenderObject? boite = _cleBandeau.currentContext
          ?.findRenderObject();
      voulu = boite is RenderBox && boite.hasSize && boite.size.height > 0
          ? boite.size.height + 2 * AppSpacing.sm
          : _zones.reserve.value;
    }
    if (_zones.reserve.value != voulu) _zones.reserve.value = voulu;
  }

  /// Le bas le plus bas des cadres de visage ([CadreVisage]) poses dans la
  /// moitie haute de la salle, dans le repere de [repere] ; null sans cadre.
  double? _basDesVisages(RenderBox repere) {
    double? bas;
    void visiter(Element e) {
      if (e.widget is CadreVisage) {
        final RenderObject? objet = e.renderObject;
        if (objet is RenderBox &&
            objet.attached &&
            objet.hasSize &&
            !objet.size.isEmpty) {
          final Offset haut = objet.localToGlobal(
            Offset.zero,
            ancestor: repere,
          );
          if (haut.dy <= repere.size.height / 2) {
            final double fin = haut.dy + objet.size.height;
            if (bas == null || fin > bas!) bas = fin;
          }
        }
        return;
      }
      e.visitChildElements(visiter);
    }

    context.visitChildElements(visiter);
    return bas;
  }

  PiloteFinSeance _creerPropre() => _propre = PiloteFinSeance(
    seanceId: widget.seanceId,
    maintenant: () => ref.read(horlogeChronoProvider)(),
    heureServeurConnue: () => ref.read(sortieLocalePermiseProvider)(),
    heureConfirmee: () => ref.read(heureConfirmeeProvider)(),
    cloche: () => ref.read(joueurClocheProvider),
    memoire: () => ref.read(memoireClochesProvider),
    sonnees: () => ref.read(clochesSonneesProvider),
  );

  void _apresCoupure() => widget.surCoupure?.call();

  void _changement() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) setState(() {});
      });
      return;
    }
    setState(() {});
  }

  void _raccorder(PiloteFinSeance pilote) {
    _pilote = pilote
      ..addListener(_changement)
      ..ajouterApresCoupure(_apresCoupure);
  }

  void _decrocher() {
    _pilote
      ..removeListener(_changement)
      ..retirerApresCoupure(_apresCoupure);
  }

  void _configurer() => _pilote.configurer(
    seanceId: widget.seanceId,
    fin: widget.fin,
    enseignant: widget.enseignant,
    actif: widget.actif,
  );

  @override
  void initState() {
    super.initState();
    _zones.surChangement = _demanderMesure;
    _raccorder(widget.pilote ?? _creerPropre());
    // Revue adverse du 04/12 (B) : l'heure du serveur qui arrive ou change
    // relance l'evaluation ; la cloche et le compte a rebours suivent alors
    // la meme horloge que le chrono.
    ref
      ..listenManual<DateTime Function()>(
        horlogeChronoProvider,
        (DateTime Function()? _, DateTime Function() _) => _pilote.evaluer(),
      )
      ..listenManual<bool>(
        heureServeurConnueProvider,
        (bool? _, bool _) => _pilote.evaluer(),
      );
    _configurer();
  }

  @override
  void didUpdateWidget(CoucheFinSeance ancien) {
    super.didUpdateWidget(ancien);
    final PiloteFinSeance voulu = widget.pilote ?? _propre ?? _creerPropre();
    if (!identical(voulu, _pilote)) {
      _decrocher();
      if (widget.pilote != null) {
        _propre?.dispose();
        _propre = null;
      }
      _raccorder(voulu);
    }
    _configurer();
  }

  @override
  void dispose() {
    _decrocher();
    // Le pilote de l'appel reste : la salle reduite garde sa fin.
    _propre?.dispose();
    _zones.reserve.dispose();
    super.dispose();
  }

  /// Revue finale du 04/12 (point 5) : sous 600 points, une seule ligne
  /// serree, le titre seul ; la video de l'enseignant reste visible.
  bool _telephone = false;

  /// Vrai quand le bandeau porte « Entendre la cloche » : il recoit alors le
  /// toucher.
  bool _avecAction = false;

  Widget? _bandeau() {
    final PiloteFinSeance p = _pilote;
    final bool compact = _telephone;
    _avecAction = false;
    final t0 = t.salle.finSeance;
    final DateTime? coupure = p.coupure;
    final String? heure = coupure == null ? null : DepuisSalle.heure(coupure);
    switch (p.affiche) {
      case AfficheFinSeance.rien:
        return null;
      case AfficheFinSeance.coupure:
        return BandeauAttention(
          key: CoucheFinSeance.cleCoupure,
          titre: t0.coupureTitre,
          message: '',
          ton: TonEtat.alerte,
          compact: compact,
        );
      case AfficheFinSeance.compte:
        final int secondes = p.secondes;
        if (p.enseignant) {
          return _CompteFort(
            compact: compact,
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
              compact: compact,
            ),
          ),
        );
      case AfficheFinSeance.avertissement:
        return BandeauAttention(
          key: CoucheFinSeance.cleAvertissement,
          titre: titreFermeDans(coupure!, p.instant),
          message: t0.fermeDansCinq(heure: heure!),
          ton: TonEtat.alerte,
          compact: compact,
        );
      case AfficheFinSeance.finie:
        // Point 5 : le son a ete refuse (aucun geste avant la cloche) ; un
        // toucher sur « Entendre la cloche » la joue.
        _avecAction = p.clocheMuette;
        return BandeauAttention(
          key: CoucheFinSeance.cleFinie,
          titre: t0.finieTitre,
          // Sans heure de coupure servie, aucune heure n'est promise.
          message: heure == null ? '' : t0.fermeA(heure: heure),
          ton: TonEtat.accent,
          compact: compact,
          action: p.clocheMuette
              ? LienFleche(
                  key: CoucheFinSeance.cleEntendreCloche,
                  libelle: t0.entendreCloche,
                  fleche: false,
                  // Au telephone, le mot seul : la ligne reste une ligne.
                  icone: compact ? null : AppIcons.audio,
                  onPress: () => unawaited(_pilote.entendreCloche()),
                )
              : null,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    _telephone = MediaQuery.sizeOf(context).width < AppGabarit.seuilTablette;
    _pilote.dureeCourte = _telephone;
    final Widget? bandeau = _bandeau();
    _bandeauVisible = bandeau != null;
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
            // Le bandeau laisse passer le toucher vers la salle, sauf quand il
            // porte « Entendre la cloche ».
            child: IgnorePointer(
              ignoring: !_avecAction,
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
                      child: SignaleTaille(
                        key: _cleBandeau,
                        surTaille: _demanderMesure,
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
          ),
        ],
      ),
    );
  }
}

/// Le compte a rebours de l'enseignant : en grand, en tete de la salle, la
/// valeur d'abord (« 0:42 »), puis ce qui va se passer.

class _CompteFort extends StatelessWidget {
  const _CompteFort({required this.secondes, this.compact = false, super.key});

  final int secondes;

  /// Arbitrage du 04/12, 04:35 (point 2) : sous 600 points, une seule ligne,
  /// a la place et a la taille du bandeau compact : la valeur, puis le texte
  /// court ; la video de l'enseignant reste visible.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppColorPair paire = palette.paireDe(TonEtat.alerte);
    final String valeur =
        '${secondes ~/ 60}:${(secondes % 60).toString().padLeft(2, '0')}';
    // La valeur chiffree : toujours de gauche a droite.
    if (compact) {
      return Semantics(
        container: true,
        liveRegion: true,
        label: LibellesFinSeance.compteFort(),
        child: ExcludeSemantics(
          child: DecoratedBox(
            decoration: paire.decoration(borderRadius: AppRadius.arrondiMd),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: <Widget>[
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      valeur,
                      style: paire.applyTo(
                        textes.titleLarge ?? const TextStyle(),
                      ),
                    ),
                  ),
                  Ecart.hMd,
                  // SALLE-1E (24) : le meme texte a toutes les tailles (le
                  // titre et la suite), seule la mise en page change.
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        TexteSansCoupure(
                          t.salle.finSeance.compteSemantique,
                          maxLignes: 2,
                          style: paire.applyTo(
                            textes.titleSmall ?? const TextStyle(),
                          ),
                        ),
                        TexteSansCoupure(
                          t.salle.finSeance.compteEnseignant,
                          maxLignes: 2,
                          style: paire.applyTo(
                            textes.bodySmall ?? const TextStyle(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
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
