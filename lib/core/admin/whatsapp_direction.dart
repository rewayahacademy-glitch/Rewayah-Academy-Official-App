// WHATSAPP-FAMILLE (23/11/2026) puis LOT 5A (14/12/2026, lignes 41 et 42 de
// l'inventaire) : le numero WhatsApp d'une famille vu par la direction, et ses
// deux gestes, « Demander le numero » et « Ajouter le numero ».
//
// Une seule lecture, `whatsapp_fiche_direction` (migration 20261214500000) :
// le numero, et ce qui est ecrit sur l'objet (qui l'a demande ou ajoute, et
// quand), et ce que le serveur permet (`peutDemander`, `peutAjouter`, ou la
// raison pour laquelle aucun geste ne peut aboutir). L'adaptateur lit, il ne
// calcule rien : direction active seulement, rien sous masquage d'identite,
// lecture journalisee cote serveur.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../gestion_eleves/reponse_geste.dart';

/// Ce que la direction lit : le numero d'une demande d'admission, ou celui du
/// titulaire du foyer d'un eleve.
typedef CibleWhatsapp = ({String? candidatureId, String? profilId});

/// Un geste ecrit sur l'objet : qui, et quand.
typedef FaitWhatsapp = ({String par, DateTime? le});

/// Pourquoi aucun geste ne peut aboutir sur ce numero.
enum RaisonWhatsapp {
  /// Aucune demande d'admission : le numero n'a pas de place ou s'ecrire.
  sansDemandeAdmission,

  /// La demande existe, mais la personne n'a pas encore de compte famille :
  /// on ne peut ni la prevenir ni ranger le numero sous son foyer.
  sansFamille,
}

/// La fiche du numero, telle que le serveur la rend.
class FicheWhatsapp {
  /// Cree la fiche.
  const FicheWhatsapp({
    this.masque = false,
    this.candidatureId,
    this.numero,
    this.raison,
    this.demande,
    this.demandeAujourdhui = false,
    this.ajout,
    this.ajoutParLaFamille = false,
    this.peutDemander = false,
    this.peutAjouter = false,
  });

  /// Lit la reponse de `whatsapp_fiche_direction`.
  factory FicheWhatsapp.depuisJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('fiche WhatsApp illisible');
    }
    FaitWhatsapp? fait(Object? v) {
      if (v is! Map) return null;
      final Object? par = v['par'];
      return (
        par: par is String ? par : '',
        le: DateTime.tryParse((v['le'] as String?) ?? ''),
      );
    }

    final Object? numero = json['numero'];
    final Object? ajout = json['ajout'];
    return FicheWhatsapp(
      masque: json['masque'] == true,
      candidatureId: json['candidature'] as String?,
      numero: numero is String && numero.isNotEmpty ? numero : null,
      raison: switch (json['raison']) {
        'sans_demande_admission' => RaisonWhatsapp.sansDemandeAdmission,
        'sans_famille' => RaisonWhatsapp.sansFamille,
        _ => null,
      },
      demande: fait(json['demande']),
      demandeAujourdhui: json['demandeAujourdhui'] == true,
      ajout: fait(ajout),
      ajoutParLaFamille: ajout is Map && ajout['source'] == 'famille',
      peutDemander: json['peutDemander'] == true,
      peutAjouter: json['peutAjouter'] == true,
    );
  }

  /// Vrai sous masquage d'identite : rien n'est montre.
  final bool masque;

  /// La demande d'admission sur laquelle le numero est range.
  final String? candidatureId;

  /// Le numero international (`+33612345678`), ou `null`.
  final String? numero;

  /// Pourquoi aucun geste ne peut aboutir ; nul sinon.
  final RaisonWhatsapp? raison;

  /// La derniere demande du numero (seulement tant qu'il manque).
  final FaitWhatsapp? demande;

  /// Vrai si le numero a deja ete demande aujourd'hui (une fois par jour).
  final bool demandeAujourdhui;

  /// Le dernier ajout du numero (seulement quand il est la).
  final FaitWhatsapp? ajout;

  /// Vrai si c'est la famille qui a donne le numero.
  final bool ajoutParLaFamille;

  /// Vrai si « Demander le numero » peut aboutir.
  final bool peutDemander;

  /// Vrai si « Ajouter le numero » (ou le corriger) peut aboutir.
  final bool peutAjouter;
}

/// La lecture du numero et ses deux gestes.
abstract interface class PortWhatsappDirection {
  /// La fiche du numero de [cible].
  Future<FicheWhatsapp> lire(CibleWhatsapp cible);

  /// `demander_whatsapp_famille` : la famille est prevenue dans
  /// l'application. Leve [GesteRefuse] ou [CapaciteManquante].
  Future<ReponseGeste> demander(String candidatureId, {required String cle});

  /// `ajouter_whatsapp_famille` : le numero est range sur la demande
  /// d'admission. Leve [GesteRefuse] ou [CapaciteManquante].
  Future<ReponseGeste> ajouter(
    String candidatureId,
    String numero, {
    required String motif,
    required String cle,
  });
}

/// L'adaptateur Supabase.
class WhatsappDirectionSupabase implements PortWhatsappDirection {
  /// Cree l'adaptateur.
  const WhatsappDirectionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<FicheWhatsapp> lire(CibleWhatsapp cible) async {
    final Object? brut = await _client.rpc<Object?>(
      'whatsapp_fiche_direction',
      params: <String, dynamic>{
        'p_candidature': ?cible.candidatureId,
        'p_profil': ?cible.profilId,
      },
    );
    return FicheWhatsapp.depuisJson(brut);
  }

  @override
  Future<ReponseGeste> demander(String candidatureId, {required String cle}) =>
      appelerGeste(_client, 'demander_whatsapp_famille', <String, Object?>{
        'p_candidature': candidatureId,
        'p_cle': cle,
      });

  @override
  Future<ReponseGeste> ajouter(
    String candidatureId,
    String numero, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'ajouter_whatsapp_famille', <String, Object?>{
    'p_candidature': candidatureId,
    'p_numero': numero,
    'p_motif': motif,
    'p_cle': cle,
  });
}

/// La source du numero, posee par `main.dart` ; `null` hors production.
final Provider<PortWhatsappDirection?> portWhatsappDirectionProvider =
    Provider<PortWhatsappDirection?>((Ref _) => null);

/// La fiche du numero d'une cible ; une source absente est une erreur, jamais
/// un numero vide.
final FutureProviderFamily<FicheWhatsapp, CibleWhatsapp>
whatsappDirectionProvider = FutureProvider.family<FicheWhatsapp, CibleWhatsapp>(
  (Ref ref, CibleWhatsapp cible) async {
    final PortWhatsappDirection? port = ref.watch(
      portWhatsappDirectionProvider,
    );
    if (port == null) {
      throw StateError('whatsapp : aucune source');
    }
    return port.lire(cible);
  },
);

/// Le lien qui ouvre la conversation WhatsApp avec [numero] : `wa.me`, le
/// numero sans le « + ».
Uri lienWhatsapp(String numero) =>
    Uri.https('wa.me', '/${numero.replaceAll(RegExp('[^0-9]'), '')}');
