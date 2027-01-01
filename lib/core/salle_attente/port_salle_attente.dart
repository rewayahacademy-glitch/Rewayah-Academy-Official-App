/// Dans la salle, l'eleve lit ce qui se passe vraiment.
///
/// La pancarte de Praxis disait toujours « Votre enseignant arrive bientôt. »,
/// meme quand un remplacant etait recherche, qu'il arrivait, que la seance
/// etait reportee ou annulee. Le serveur dit l'etat d'attente de la seance
/// (`public.salle_etat_attente`, migration `20261220400000`) ; la salle le lit
/// pour l'eleve de la seance et pour le tuteur qui l'observe, et le relit tant
/// qu'elle attend. **Rien n'est calcule ici** : l'ordre des etats, le cycle du
/// remplacement, le report, le motif, tout vient du serveur.
///
/// Aucune promesse de delai : le serveur ne rend aucune heure d'arrivee.
/// Regarder n'ecrit rien : la lecture n'agit pas.
///
/// Sans source (tests, galerie), la lecture leve [CapaciteIndisponible] : la
/// salle garde alors sa phrase d'avant, jamais un etat invente.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, StreamProviderFamily;

import '../capacites/capacite_indisponible.dart';
import '../communications/visibilite_onglet.dart';
import '../i18n/strings.g.dart';
import '../reseau/service_reseau.dart';
import '../seance_annulee/motif_annulation.dart';

/// Ce qui se passe dans une seance qu'on attend.
enum SituationAttente {
  /// Rien d'ecrit : on attend l'enseignant de la classe.
  attenteTitulaire,

  /// L'enseignant n'est pas la : un remplacant est recherche (pre-alerte
  /// ouverte, ou absence declaree que personne n'a encore prise).
  remplacantCherche,

  /// Un remplacant a pris le cours (ou la direction l'a designe).
  remplacantArrive,

  /// Personne n'a donne le cours : il est reporte (nouvelle date a venir, ou
  /// fixee).
  reportee,

  /// La seance est annulee, avec son motif.
  annulee,

  /// La seance est finie : plus rien a attendre (l'ecran de fin le dit).
  terminee;

  /// Le nom ecrit par le serveur ; `null` pour une valeur inconnue.
  static SituationAttente? depuisSql(Object? valeur) => switch (valeur) {
    'attente_titulaire' => SituationAttente.attenteTitulaire,
    'remplacant_cherche' => SituationAttente.remplacantCherche,
    'remplacant_arrive' => SituationAttente.remplacantArrive,
    'reportee' => SituationAttente.reportee,
    'annulee' => SituationAttente.annulee,
    'terminee' => SituationAttente.terminee,
    _ => null,
  };
}

/// L'etat d'attente d'une seance, tel que le serveur le rend.
@immutable
class EtatAttenteSalle {
  /// Cree l'etat.
  const EtatAttenteSalle({
    required this.situation,
    this.motif,
    this.nouvelleDebut,
    this.depuis,
    this.enseignantPresent,
    this.enseignantVenu = false,
    this.parRemplacant = false,
    this.enseignantAbsent = false,
  });

  /// Lit la reponse de `salle_etat_attente` ; une reponse illisible leve
  /// [FormatException] (la salle garde alors sa phrase d'avant).
  factory EtatAttenteSalle.depuisJson(Map<String, dynamic> json) {
    final SituationAttente? situation = SituationAttente.depuisSql(
      json['etat'],
    );
    if (situation == null) {
      throw FormatException('Etat d attente inconnu : ${json['etat']}');
    }
    DateTime? date(Object? v) =>
        v is String ? DateTime.tryParse(v)?.toLocal() : null;
    return EtatAttenteSalle(
      situation: situation,
      motif: situation == SituationAttente.annulee
          ? MotifAnnulation.depuis(
              texte: json['motif'],
              code: json['motif_code'],
            )
          : null,
      nouvelleDebut: date(json['nouvelle_debut']),
      depuis: date(json['depuis']),
      enseignantPresent: json['enseignant_present'] as bool?,
      enseignantVenu: json['enseignant_venu'] == true,
      parRemplacant: json['par_remplacant'] == true,
      enseignantAbsent: json['enseignant_absent'] == true,
    );
  }

  /// Ce qui se passe.
  final SituationAttente situation;

  /// Le motif d'une seance annulee ; `null` quand le serveur n'en dit rien.
  final MotifAnnulation? motif;

  /// Le debut de la nouvelle seance d'une seance reportee, quand elle est
  /// fixee ; `null` : nouvelle date a venir.
  final DateTime? nouvelleDebut;

  /// Depuis quand, quand le serveur le sait (jamais affiche comme un delai).
  final DateTime? depuis;

  /// Vrai quand l'enseignant de la seance (le remplacant s'il a pris le cours)
  /// est dans la salle, par la regle de presence du remplacement ; `null` quand
  /// le serveur ne le dit pas (seance finie, serveur plus ancien).
  final bool? enseignantPresent;

  /// Vrai quand il est deja entre au moins une fois.
  final bool enseignantVenu;

  /// Vrai quand l'enseignant regarde est un remplacant.
  final bool parRemplacant;

  /// Vrai quand l'enseignant s'est declare absent et que personne ne cherche de
  /// remplacant (les alertes de la classe sont eteintes, 31/12/2026).
  final bool enseignantAbsent;

  /// L'absence a dire : declaree, et personne n'est en classe.
  bool get absenceADire => enseignantAbsent && !(enseignantPresent ?? false);

  @override
  bool operator ==(Object other) =>
      other is EtatAttenteSalle &&
      other.situation == situation &&
      other.motif == motif &&
      other.nouvelleDebut == nouvelleDebut &&
      other.depuis == depuis &&
      other.enseignantPresent == enseignantPresent &&
      other.enseignantVenu == enseignantVenu &&
      other.parRemplacant == parRemplacant &&
      other.enseignantAbsent == enseignantAbsent;

  @override
  int get hashCode => Object.hash(
    situation,
    motif,
    nouvelleDebut,
    depuis,
    enseignantPresent,
    enseignantVenu,
    parRemplacant,
    enseignantAbsent,
  );
}

/// La lecture de l'etat d'attente d'une seance.
abstract interface class PortSalleAttente {
  /// L'etat d'attente de [seanceId] pour la personne connectee (l'eleve de la
  /// seance, le tuteur d'un eleve de la seance) ; le serveur refuse tout autre.
  Future<EtatAttenteSalle> lire(String seanceId);
}

/// Sans source : la salle garde sa phrase d'avant.
class SalleAttenteIndisponible implements PortSalleAttente {
  /// Cree le port.
  const SalleAttenteIndisponible();

  @override
  Future<EtatAttenteSalle> lire(String seanceId) =>
      Future<EtatAttenteSalle>.error(
        const CapaciteIndisponible('LOT-ELV-2-BIS'),
      );
}

/// Le port employe par l'application (remplace dans `main.dart` par
/// l'adaptateur Supabase).
final Provider<PortSalleAttente> portSalleAttenteProvider =
    Provider<PortSalleAttente>((Ref ref) => const SalleAttenteIndisponible());

/// L'etat d'attente d'une seance. Lu seulement tant que la salle attend
/// (personne d'autre n'est la) : libere des qu'elle ne le regarde plus, il
/// se relit a neuf a la prochaine attente. Aucune relance automatique
/// (Riverpod 3) : la salle le relit elle-meme a son rythme.
final FutureProviderFamily<EtatAttenteSalle, String> etatAttenteSalleProvider =
    FutureProvider.autoDispose.family<EtatAttenteSalle, String>(
      (Ref ref, String seanceId) =>
          ref.watch(portSalleAttenteProvider).lire(seanceId),
      retry: (int _, Object _) => null,
    );

/// La cadence de relecture de [enseignantEnClasseProvider], celle de la salle
/// qui attend et des retards.
const Duration cadenceEnseignantEnClasse = Duration(seconds: 20);

/// L'enseignant est-il en classe ? L'etat servi d'une seance, tenu a jour pour
/// les accueils de l'eleve et de la famille (directeur, 23/12/2026 : « comme ça
/// on n'est pas obligé d'ouvrir la séance à chaque fois pour voir »).
///
/// Relu toutes les [cadenceEnseignantEnClasse] tant qu'un ecran le regarde et
/// que l'application est vue ; un ecran couvert par un autre ne demande rien ;
/// relu aussitot au retour. Hors ligne, lecture en
/// echec ou serveur qui ne le dit pas : `null`, jamais une ancienne reponse.
final StreamProviderFamily<EtatAttenteSalle?, String>
enseignantEnClasseProvider = StreamProvider.autoDispose
    .family<EtatAttenteSalle?, String>((Ref ref, String seanceId) {
      final StreamController<EtatAttenteSalle?> sortie =
          StreamController<EtatAttenteSalle?>();
      ref.onDispose(() => unawaited(sortie.close()));
      if (ref.watch(horsLigneProvider).value ?? false) {
        sortie.add(null);
        return sortie.stream;
      }
      final PortSalleAttente port = ref.watch(portSalleAttenteProvider);
      final PortVisibilite vue = ref.watch(portVisibiliteProvider);
      Timer? minuterie;
      // Une reponse arrivee apres une plus recente ne la remplace pas.
      int rang = 0;
      bool couvert = false;

      Future<void> lire() async {
        final int mien = ++rang;
        EtatAttenteSalle? lu;
        try {
          lu = await port.lire(seanceId);
        } on CapaciteIndisponible {
          minuterie?.cancel();
        } on Object {
          lu = null;
        }
        if (mien == rang && !sortie.isClosed) sortie.add(lu);
      }

      void suivre({required bool visible}) {
        minuterie?.cancel();
        if (!visible || couvert) return;
        minuterie = Timer.periodic(
          cadenceEnseignantEnClasse,
          (Timer _) => unawaited(lire()),
        );
        unawaited(lire());
      }

      final StreamSubscription<bool> ecoute = vue.changements().listen(
        (bool visible) => suivre(visible: visible),
      );
      ref.onDispose(() {
        minuterie?.cancel();
        unawaited(ecoute.cancel());
      });
      // Un autre ecran par-dessus (l'eleve est entre dans la salle) : l'accueil
      // reste monte dessous, plus rien n'est demande ; relu au retour.
      ref
        ..onCancel(() {
          couvert = true;
          minuterie?.cancel();
        })
        ..onResume(() {
          couvert = false;
          suivre(visible: vue.visible);
        });
      suivre(visible: vue.visible);
      return sortie.stream;
    }, retry: (int _, Object _) => null);

/// Vrai quand la [lecture] dit l'enseignant en classe. Pure.
bool estEnClasse(AsyncValue<EtatAttenteSalle?> lecture) =>
    lecture.value?.enseignantPresent ?? false;

/// La phrase « Votre enseignant est en classe. » et ses variantes ; `null` :
/// rien a dire. Pure.
///
/// [entreePossible] : l'eleve peut entrer. Avant, l'absence de l'enseignant est
/// normale et ne se dit pas ; sa presence, si. Aucun nom, aucune heure, aucun
/// delai.
String? phraseEnseignantEnClasse(
  EtatAttenteSalle? etat, {
  required bool tutoie,
  required bool entreePossible,
}) {
  final bool? present = etat?.enseignantPresent;
  if (etat == null || present == null) return null;
  final t0 = t.classe.enseignantEnClasse;
  if (present) {
    if (etat.parRemplacant) return t0.remplacant;
    return tutoie ? t0.presentTutoie : t0.present;
  }
  if (!entreePossible) return null;
  if (etat.absenceADire) return '${t0.absentTitre}. ${t0.absentSuite}';
  return switch (etat.situation) {
    SituationAttente.remplacantCherche when etat.enseignantVenu =>
      t0.remplacantCherche,
    SituationAttente.remplacantCherche =>
      t.h18.notifications.titulaireEnRetardFoyer,
    SituationAttente.remplacantArrive when !etat.enseignantVenu =>
      t.h18.notifications.remplacantArriveFoyer,
    SituationAttente.attenteTitulaire when !etat.enseignantVenu =>
      tutoie ? t0.pasEncoreTutoie : t0.pasEncore,
    SituationAttente.attenteTitulaire ||
    SituationAttente.remplacantArrive => tutoie ? t0.sortiTutoie : t0.sorti,
    SituationAttente.reportee ||
    SituationAttente.annulee ||
    SituationAttente.terminee => null,
  };
}
